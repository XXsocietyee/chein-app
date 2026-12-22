import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, Int)
}

/// Optional transport capability returning normalized response header values alongside status/data
/// so retry policies can inspect `Retry-After` and `X-Request-Id` without breaking `HTTPTransport`.
public protocol HTTPMetadataTransport: HTTPTransport {
    func sendWithHeaders(_ request: URLRequest) async throws -> (data: Data, status: Int, headers: [String: String])
}

/// Prevent following redirects with credentials. Authentication APIs must respond directly.
private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

public final class URLSessionTransport: HTTPMetadataTransport {
    private let session: URLSession
    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        session = URLSession(configuration: configuration, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }
    /// Returns an inert task only. The typed Progress forwarder checks its fence
    /// immediately before resume; the ordinary transport API is unchanged.
    func makeNativeChannelProgressTask(request: URLRequest,
        completion: @escaping @Sendable (Data?, URLResponse?, Error?) -> Void) -> URLSessionDataTask {
        session.dataTask(with: request, completionHandler: completion)
    }
    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        let (data, status, _) = try await sendWithHeaders(request)
        return (data, status)
    }

    public func sendWithHeaders(_ request: URLRequest) async throws -> (data: Data, status: Int, headers: [String: String]) {
        let outgoing = ChinaReviewedRouteAdaptation.adapt(request) ?? request
        try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(outgoing)
        // PERF-1224: identical GETs share one in-flight request and a 2 s memory copy; any write drops the copies.
        guard let key = HTTPGetCoalescer.Key(outgoing) else {
            return try await HTTPGetCoalescer.aroundWrite(outgoing) { try await perform(outgoing) }
        }
        let shared: HTTPGetCoalescer.Response
        do {
            shared = try await HTTPGetCoalescer.shared.response(
                for: key, reuseRecent: outgoing.cachePolicy == .useProtocolCachePolicy
            ) { [self] in
                let (data, status, headers) = try await self.perform(outgoing)
                return HTTPGetCoalescer.Response(data: data, status: status, headers: headers)
            }
        } catch is CancellationError {
            // A caller that leaves a shared request sees the same error a cancelled URLSession request gives.
            throw URLError(.cancelled)
        }
        // A caller cancelled while sharing another's request still sees the cancellation it would have seen before.
        if Task.isCancelled { throw URLError(.cancelled) }
        return (shared.data, shared.status, shared.headers)
    }

    private func perform(_ outgoing: URLRequest) async throws -> (data: Data, status: Int, headers: [String: String]) {
        let (data, response) = try await session.data(for: outgoing)
        guard let http = response as? HTTPURLResponse else { throw APIError.malformedResponse }
        RequestReferenceLedger.shared.record(http) // OWN-OPT-072: id and path only.
        AppUpdateRequiredSignal.observe(status: http.statusCode, body: data, path: http.url?.path ?? outgoing.url?.path ?? "") // st-update: marked 426 → update cover.
        var headers: [String: String] = [:]
        for (rawKey, rawValue) in http.allHeaderFields {
            if let key = rawKey as? String, let value = rawValue as? String {
                headers[key.lowercased()] = value
            }
        }
        return (data, http.statusCode, headers)
    }
}

public struct AuthService {
    private let builder: AuthRequestBuilder
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        builder = AuthRequestBuilder(configuration: configuration)
        self.transport = transport
    }
    private struct Envelope: Decodable {
        let code: Int
        let token: String?
        let data: Account?
        let appUser: Account?
    }
    private func execute(_ endpoint: AuthEndpoint, fields: [String: String] = [:], token: String? = nil) async throws -> Envelope {
        let request = try builder.make(endpoint, fields: fields, token: token)
        let (data, status) = try await transport.send(request)
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let envelope: Envelope
        do { envelope = try JSONDecoder().decode(Envelope.self, from: data) }
        catch { throw APIError.malformedResponse }
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else { throw APIError.businessCode(envelope.code) }
        return envelope
    }
    public func login(username: String, password: String) async throws -> LoginResult {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !password.isEmpty else { throw APIError.invalidRequest }
        let response = try await execute(.password, fields: ["username":username,"password":password])
        guard let token=response.token, AuthRequestBuilder.isValidToken(token),
              let account=response.data, account.id > 0 else { throw APIError.malformedResponse }
        return LoginResult(token: token, account: account)
    }
    public func currentAccount(token: String) async throws -> Account {
        let response = try await execute(.userInfo, token: token)
        guard let account = response.appUser, account.id > 0 else { throw APIError.malformedResponse }
        return account
    }
    public func logout(token: String) async throws { _ = try await execute(.logout, token: token) }
}
