import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: every request that can change server state passes this fence when it starts and again when it ends.
/// `HTTPGetCoalescer` only shares or reuses a GET that started in the current generation, so a read issued after a
/// write has completed never receives data fetched before (or during) that write. Synchronous and process-wide, so
/// any transport can call it (`URLSessionTransport`, `ResponseLimitedHTTPTransport` uploads, the exact-route
/// services that own their `URLSession`, and the App's direct `URLSession.shared` writers).
public enum HTTPWriteFence {
    private final class State: @unchecked Sendable {
        let lock = NSLock()
        var generation = 0
    }

    private static let state = State()

    static var generation: Int {
        state.lock.lock()
        defer { state.lock.unlock() }
        return state.generation
    }

    /// True for anything other than a body-less GET / HEAD.
    public static func isWrite(_ request: URLRequest) -> Bool {
        let method = (request.httpMethod ?? "GET").uppercased()
        return !(method == "GET" || method == "HEAD") || request.httpBody != nil || request.httpBodyStream != nil
    }

    /// Drops every shared or recent GET. Call when a write starts and when it ends.
    public static func bump() {
        state.lock.lock()
        state.generation &+= 1
        state.lock.unlock()
    }

    /// Runs `body`, fencing it on both sides when `request` is a write.
    public static func around<T>(_ request: URLRequest, _ body: () async throws -> T) async rethrows -> T {
        guard isWrite(request) else { return try await body() }
        bump()
        defer { bump() }
        return try await body()
    }
}

/// PERF-1224: shares identical GET requests made through `URLSessionTransport`.
///
/// - In-flight de-dup: while a GET for the same URL + headers (so the same account token) is running, later callers
///   await that one response instead of sending another.
/// - A short memory cache: a successful response (2xx, and a JSON envelope whose `code` is 200 / `success` is not
///   false) is reused for `freshFor` seconds. Memory only, never persisted, keyed by the full header set.
/// - Both are tied to the `HTTPWriteFence` generation: any write anywhere in the process retires them.
/// - Requests that ask for a non-default `cachePolicy` still share an in-flight request but never read the cache.
/// - A cancelled caller stops waiting at once; when the last waiter leaves, the shared request is cancelled.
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
        let generation: Int
        let response: Response
    }

    private final class Flight {
        let generation: Int
        let task: Task<Response, Error>
        var waiters = 0
        init(generation: Int, task: Task<Response, Error>) {
            self.generation = generation
            self.task = task
        }
    }

    private var inFlight: [Key: Flight] = [:]
    private var recent: [Key: Entry] = [:]

    func response(for key: Key, reuseRecent: Bool,
                  fetch: @escaping @Sendable () async throws -> Response) async throws -> Response {
        let generation = HTTPWriteFence.generation
        if reuseRecent, let hit = recent[key], hit.generation == generation,
           Date().timeIntervalSince(hit.stored) < Self.freshFor {
            return hit.response
        }
        let flight: Flight
        if let running = inFlight[key], running.generation == generation {
            flight = running
        } else {
            let started = Flight(generation: generation, task: Task { try await fetch() })
            inFlight[key] = started
            flight = started
            Task { await self.finish(key, started) }
        }
        flight.waiters += 1
        do {
            let response = try await Self.wait(for: flight.task)
            flight.waiters -= 1
            return response
        } catch {
            flight.waiters -= 1
            if Task.isCancelled, flight.waiters == 0 {
                flight.task.cancel()
                if inFlight[key] === flight { inFlight[key] = nil }
            }
            throw error
        }
    }

    /// Bookkeeping once the shared request ends, whoever is (still) waiting for it.
    private func finish(_ key: Key, _ flight: Flight) async {
        let result = try? await flight.task.value
        if inFlight[key] === flight { inFlight[key] = nil }
        guard let result, flight.generation == HTTPWriteFence.generation, Self.cacheable(result) else { return }
        let now = Date()
        recent = recent.filter { now.timeIntervalSince($0.value.stored) < Self.freshFor }
        if recent.count >= Self.maxEntries { recent.removeAll() }
        recent[key] = Entry(stored: now, generation: flight.generation, response: result)
    }

    /// Only successful bodies: 2xx, at most 1 MB, and when the body is a JSON envelope, `code == 200` and
    /// `success != false` (an HTTP 200 carrying a business error is never reused).
    static func cacheable(_ response: Response) -> Bool {
        guard (200..<300).contains(response.status), response.data.count <= maxBody else { return false }
        guard let first = response.data.first(where: { !($0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09) }),
              first == UInt8(ascii: "{") else { return true }
        guard let object = try? JSONSerialization.jsonObject(with: response.data) as? [String: Any] else { return false }
        if let code = object["code"] {
            guard let number = code as? NSNumber, number.intValue == 200 else { return false }
        }
        if let success = object["success"] as? Bool, !success { return false }
        return true
    }

    /// Awaits a shared task but returns as soon as the caller is cancelled (`URLError(.cancelled)`, as before).
    private static func wait(for task: Task<Response, Error>) async throws -> Response {
        let gate = ResumeOnce()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Response, Error>) in
                gate.install(continuation)
                Task {
                    do { gate.resume(.success(try await task.value)) } catch { gate.resume(.failure(error)) }
                }
            }
        } onCancel: {
            gate.resume(.failure(URLError(.cancelled)))
        }
    }

    /// Resumes a continuation exactly once, whichever of completion or cancellation comes first.
    private final class ResumeOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Response, Error>?
        private var pending: Result<Response, Error>?
        private var done = false

        func install(_ continuation: CheckedContinuation<Response, Error>) {
            lock.lock()
            if let pending {
                done = true
                self.pending = nil
                lock.unlock()
                continuation.resume(with: pending)
                return
            }
            self.continuation = continuation
            lock.unlock()
        }

        func resume(_ result: Result<Response, Error>) {
            lock.lock()
            guard !done else { lock.unlock(); return }
            guard let continuation else {
                if pending == nil { pending = result }
                lock.unlock()
                return
            }
            done = true
            self.continuation = nil
            lock.unlock()
            continuation.resume(with: result)
        }
    }
}
