import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: shares identical GET requests made through `URLSessionTransport`.
///
/// - In-flight de-dup: while a GET for the same URL + headers (so the same account token) is running, later callers
///   await that one response instead of sending another (pages that read the same endpoint on appear, a tab switched
///   back to while its read is still running).
/// - A short memory cache: a 2xx response is reused for `freshFor` seconds, so a page that re-appears straight away
///   does not refetch. Memory only, never persisted, keyed by the full header set (a different token never matches),
///   and dropped whenever any non-GET request goes through the transport (a write always invalidates).
///   Requests that ask for a non-default `cachePolicy` still share an in-flight request but never read the cache.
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

    private var inFlight: [Key: Task<Response, Error>] = [:]
    private var recent: [Key: Entry] = [:]
    /// Bumped on every invalidation, so a GET that started before a write never stores its (older) response.
    private var generation = 0

    func response(for key: Key, reuseRecent: Bool,
                  fetch: @escaping @Sendable () async throws -> Response) async throws -> Response {
        if reuseRecent, let hit = recent[key], Date().timeIntervalSince(hit.stored) < Self.freshFor {
            return hit.response
        }
        if let running = inFlight[key] {
            return try await running.value
        }
        let started = generation
        let task = Task { try await fetch() }
        inFlight[key] = task
        defer { if inFlight[key] == task { inFlight[key] = nil } }
        let response = try await task.value
        if started == generation, (200..<300).contains(response.status), response.data.count <= Self.maxBody {
            store(response, for: key)
        }
        return response
    }

    /// Drops every cached response (called around each write).
    func invalidate() {
        generation += 1
        recent.removeAll()
    }

    private func store(_ response: Response, for key: Key) {
        let now = Date()
        recent = recent.filter { now.timeIntervalSince($0.value.stored) < Self.freshFor }
        if recent.count >= Self.maxEntries { recent.removeAll() }
        recent[key] = Entry(stored: now, response: response)
    }
}
