import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: shares identical GET requests made through `URLSessionTransport`.
///
/// - In-flight de-dup: while a GET for the same URL + headers (so the same account token) is running, later callers
///   await that one response instead of sending another (pages that read the same endpoint on appear, a tab switched
///   back to while its read is still running). A GET that started before the last invalidation is never shared with a
///   caller who asks after it: that caller starts its own request.
/// - A short memory cache: a successful response (2xx and, for an AjaxResult envelope, `code == 200`) is reused for
///   `freshFor` seconds, so a page that re-appears straight away does not refetch. Memory only, never persisted, keyed
///   by the full header set (a different token never matches), and dropped whenever a non-GET request goes out through
///   `URLSessionTransport` or any other transport wrapped in `aroundWrite` (a write always invalidates).
///   Requests that ask for a non-default `cachePolicy` still share an in-flight request but never read the cache.
/// - A caller whose task is cancelled stops waiting at once with `CancellationError`; the shared request goes on for
///   the others.
///
/// It runs after `ChinaReviewedRouteAdaptation` / `ChinaReviewedRouteCapability`, so host selection is unchanged.
actor HTTPGetCoalescer {
    static let shared = HTTPGetCoalescer()

    /// Kept below every polling interval in the app (the shortest is 5 s).
    static let freshFor: TimeInterval = 2
    private static let maxEntries = 64
    private static let maxBody = 1_048_576

    struct Key: Hashable, Sendable {
        let url: String
        let headers: [String: String]

        /// Nil for anything that is not a body-less GET.
        init?(_ request: URLRequest) {
            let method = (request.httpMethod ?? "GET").uppercased()
            guard method == "GET", request.httpBody == nil, request.httpBodyStream == nil,
                  let url = request.url?.absoluteString else { return nil }
            self.url = url
            headers = request.allHTTPHeaderFields ?? [:]
        }
    }

    struct Response: Sendable {
        let data: Data
        let status: Int
        let headers: [String: String]
    }

    private struct Entry {
        let stored: Date
        let response: Response
    }

    private struct Running {
        let id: UInt64
        let generation: Int
    }

    private var inFlight: [Key: Running] = [:]
    /// Callers waiting on each running fetch, by fetch id, then by caller id.
    private var waiting: [UInt64: [UInt64: CheckedContinuation<Response, Error>]] = [:]
    private var recent: [Key: Entry] = [:]
    /// Bumped on every invalidation, so a GET that started before a write is neither stored nor handed to a later caller.
    private var generation = 0
    private var nextID: UInt64 = 0

    func response(for key: Key, reuseRecent: Bool,
                  fetch: @escaping @Sendable () async throws -> Response) async throws -> Response {
        if reuseRecent, let hit = recent[key], Date().timeIntervalSince(hit.stored) < Self.freshFor {
            return hit.response
        }
        try Task.checkCancellation()
        let run: UInt64
        if let running = inFlight[key], running.generation == generation {
            run = running.id
        } else {
            // Replaces a fetch from before the last invalidation; its callers keep waiting on it.
            run = makeID()
            inFlight[key] = Running(id: run, generation: generation)
            waiting[run] = [:]
            let started = generation
            // Not tied to any caller: it runs to the end, stores and cleans up even if every caller has left.
            Task {
                let result = await Self.capture(fetch)
                await self.complete(run, key: key, started: started, result: result)
            }
        }
        let caller = makeID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Response, Error>) in
                // Same actor job as the check above, so a cancellation always finds this continuation.
                waiting[run, default: [:]][caller] = continuation
            }
        } onCancel: {
            Task { await self.leave(caller, from: run) }
        }
    }

    /// How many callers wait on the request that a new caller for `key` would join (tests use it to order steps).
    func callers(waitingOn key: Key) -> Int {
        guard let running = inFlight[key], running.generation == generation else { return 0 }
        return waiting[running.id]?.count ?? 0
    }

    /// Drops every cached response and stops sharing running GETs with new callers (called around each write).
    func invalidate() {
        generation += 1
        recent.removeAll()
    }

    /// A body worth reusing: HTTP 2xx, within the size bound, and, when the body is an AjaxResult-style JSON object
    /// with a numeric `code`, that code is 200 (the success rule Core uses everywhere). Other bodies only need 2xx.
    static func isReusable(_ response: Response) -> Bool {
        guard (200..<300).contains(response.status), response.data.count <= maxBody else { return false }
        struct Status: Decodable { let code: Int }
        guard response.data.first(where: { !Self.isJSONSpace($0) }) == UInt8(ascii: "{"),
              let status = try? JSONDecoder().decode(Status.self, from: response.data) else { return true }
        return status.code == 200
    }

    private static func isJSONSpace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x0A || byte == 0x0D || byte == 0x09
    }

    private static func capture(_ fetch: @Sendable () async throws -> Response) async -> Result<Response, Error> {
        do { return .success(try await fetch()) } catch { return .failure(error) }
    }

    private func makeID() -> UInt64 {
        nextID += 1
        return nextID
    }

    private func complete(_ run: UInt64, key: Key, started: Int, result: Result<Response, Error>) {
        // Only the entry this fetch created; a newer fetch for the same key stays in flight.
        if inFlight[key]?.id == run { inFlight[key] = nil }
        if started == generation, case .success(let response) = result, Self.isReusable(response) {
            store(response, for: key)
        }
        let callers = waiting.removeValue(forKey: run) ?? [:]
        for continuation in callers.values { continuation.resume(with: result) }
    }

    private func leave(_ caller: UInt64, from run: UInt64) {
        guard let continuation = waiting[run]?.removeValue(forKey: caller) else { return }
        continuation.resume(throwing: CancellationError())
    }

    private func store(_ response: Response, for key: Key) {
        let now = Date()
        recent = recent.filter { now.timeIntervalSince($0.value.stored) < Self.freshFor }
        if recent.count >= Self.maxEntries { recent.removeAll() }
        recent[key] = Entry(stored: now, response: response)
    }
}

extension HTTPGetCoalescer {
    /// For transports that reach the backend outside `URLSessionTransport`: a request that is not a body-less GET drops
    /// the shared GETs before it is sent and again once it ends, whatever the outcome. GETs pass straight through.
    static func aroundWrite<T>(_ request: URLRequest, on coalescer: HTTPGetCoalescer = .shared,
                               isolation: isolated (any Actor)? = #isolation,
                               _ send: () async throws -> T) async throws -> T {
        guard Key(request) == nil else { return try await send() }
        await coalescer.invalidate()
        do {
            let result = try await send()
            await coalescer.invalidate()
            return result
        } catch {
            await coalescer.invalidate()
            throw error
        }
    }
}
