#if DEBUG
import Foundation

/// A private TEST status projection. Only the server can authorize a particular public release.
struct StudioPublisherGrant: Decodable, Equatable {
    enum Status: String, Codable {
        case none = "NONE", pending = "PENDING", active = "ACTIVE", rejected = "REJECTED"
        case withdrawn = "WITHDRAWN", revoked = "REVOKED", expired = "EXPIRED"
    }

    let grantId: Int
    let status: Status
    let identityRegistered: Bool
    let reason: String
    let appliedAt: Int64?
    let expiresAt: Int64?

    var valid: Bool {
        guard reason.unicodeScalars.count <= 200 else { return false }
        if status == .none {
            return grantId == 0 && reason.isEmpty && appliedAt == nil && expiresAt == nil
        }
        guard grantId > 0, let appliedAt, appliedAt > 0 else { return false }
        switch status {
        case .active, .expired, .revoked:
            guard let expiresAt else { return false }
            return expiresAt > appliedAt
        default: return expiresAt == nil
        }
    }

    var canApply: Bool {
        valid && identityRegistered && status != .pending && status != .active
    }

    func active(at now: Date) -> Bool {
        guard valid, status == .active, identityRegistered, let expiresAt else { return false }
        return Self.date(expiresAt) > now
    }

    static func date(_ milliseconds: Int64) -> Date {
        Date(timeIntervalSince1970: Double(milliseconds) / 1_000)
    }

    func follows(_ previous: Self?) -> Bool {
        guard valid else { return false }
        guard let previous else { return true }
        if grantId != previous.grantId { return grantId > previous.grantId }
        guard appliedAt == previous.appliedAt else { return false }
        if let priorExpiry = previous.expiresAt, priorExpiry != expiresAt { return false }
        switch previous.status {
        case .pending: return status != .none
        case .active: return [.active, .expired, .revoked].contains(status)
        default: return previous.status == status
        }
    }
}

/// Personal publishing uses the existing topic registration wire only inside a signed-in TEST visit.
/// Never put a name or identity number in grant commands, retries, logs or local draft storage.
enum StudioPersonalRegistration {
    enum Intent { case status, register }
    @TaskLocal static var intent: Intent?
    struct Receipt: Decodable { let registered: Bool }

    static func request(name: String, card: String, consent: Bool, configuration: APIConfiguration,
                        token: String) throws -> URLRequest {
        let identity = try PublishingIdentity.registration(name: name, idCard: card, consent: consent,
            source: "topic_publish", region: .china, registered: false,
            currentYear: Calendar(identifier: .gregorian).component(.year, from: Date()))
        var request = try OperationAdapterHTTP.json(configuration: configuration, path: identity.path,
            body: JSONEncoder().encode(identity.fields), token: token)
        request.httpShouldHandleCookies = false
        return request
    }

    static func status(configuration: APIConfiguration, token: String) throws -> URLRequest {
        var request = try OperationAdapterHTTP.json(configuration: configuration,
            path: PublisherIdentityRegistrationWire.statusPath, body: Data("{}".utf8), token: token)
        request.httpShouldHandleCookies = false
        return request
    }

    static func accepts(_ request: URLRequest, configuration: APIConfiguration) -> Bool {
        guard let intent, !request.httpShouldHandleCookies, request.httpBodyStream == nil,
              (request.httpBody?.count ?? 0) <= 1024,
              let path = PublisherIdentityRegistrationWire.path(request, configuration: configuration)
        else { return false }
        switch intent {
        case .status: return path == PublisherIdentityRegistrationWire.statusPath && request.httpBody == Data("{}".utf8)
        case .register: return path == PublisherIdentityRegistrationWire.registerPath
        }
    }
}

enum StudioPublisherGrantRoute: Equatable {
    struct Apply: Codable, Equatable {
        let requestId: UUID
        let accepted: Bool
        let expectedGrantId: Int
    }
    struct Withdraw: Codable, Equatable {
        let requestId: UUID
        let grantId: Int
        let expectedStatus: StudioPublisherGrant.Status
    }
    case status
    case apply(Apply)
    case withdraw(Withdraw)

    func allowed(after prior: StudioPublisherGrant?) -> Bool {
        switch self {
        case .status: return true
        case .apply(let input):
            return prior?.canApply == true && input.accepted && input.expectedGrantId == prior?.grantId
        case .withdraw(let input):
            return prior?.valid == true && input.grantId == prior?.grantId && prior?.status == input.expectedStatus &&
                (input.expectedStatus == .pending || input.expectedStatus == .active)
        }
    }

    /// Retries may see a newer application. Never attribute that later outcome to this action.
    func accepts(_ result: StudioPublisherGrant, after prior: StudioPublisherGrant?) -> Bool {
        guard allowed(after: prior), result.follows(prior) else { return false }
        switch self {
        case .status: return true
        case .apply(let input): return result.grantId > input.expectedGrantId
        case .withdraw(let input):
            if result.grantId > input.grantId { return true }
            return prior?.status == .pending ? result.status == .withdrawn : result.status == .revoked
        }
    }

    func request(baseURL: URL, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let name: String, body: Data?
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        switch self {
        case .status:
            name = "status"
            body = nil
        case .apply(let input):
            guard input.accepted, input.expectedGrantId >= 0 else { throw APIError.invalidRequest }
            name = "apply"
            body = try encoder.encode(input)
        case .withdraw(let input):
            guard input.grantId > 0, input.expectedStatus == .pending || input.expectedStatus == .active
            else { throw APIError.invalidRequest }
            name = "withdraw"
            body = try encoder.encode(input)
        }
        var request = URLRequest(url: baseURL.appendingPathComponent("api/studio/publisher/" + name),
                                 cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpShouldHandleCookies = false
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        return request
    }

    static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        guard !request.httpShouldHandleCookies, request.httpBodyStream == nil, let url = request.url,
              let token = request.value(forHTTPHeaderField: "Authorization") else { return false }
        let route: Self
        switch url.lastPathComponent {
        case "status": route = .status
        case "apply":
            guard let body = request.httpBody, body.count <= 512,
                  let input = try? JSONDecoder().decode(Apply.self, from: body) else { return false }
            route = .apply(input)
        case "withdraw":
            guard let body = request.httpBody, body.count <= 512,
                  let input = try? JSONDecoder().decode(Withdraw.self, from: body) else { return false }
            route = .withdraw(input)
        default: return false
        }
        guard let expected = try? route.request(baseURL: baseURL, token: token) else { return false }
        return url.absoluteString == expected.url?.absoluteString && request.httpMethod == expected.httpMethod &&
            request.httpBody == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
}
#endif
