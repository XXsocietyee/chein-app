import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One problem the server (or the matching client check) reported on a field.
public struct FeatureAPIIssue: Codable, Equatable, Sendable {
    public var field: String
    public var code: String
    public var message: String
    public init(field: String, code: String, message: String) { self.field = field; self.code = code; self.message = message }
}

/// A refused or failed call on a flag-gated `/api/**` feature, read from the RuoYi `AjaxResult` envelope
/// (`{code, msg, errorCode?, data?}`; the HTTP status is 200 for business errors, so `code` decides).
public struct FeatureAPIError: Error, Equatable, Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        /// Flag off on the server (`404 功能未开放` / `COLLECTIBLE_DISABLED`) or not yet loaded on the client.
        case featureOff
        case signedOut
        /// The reviewed China production allowlist does not admit this route (TEST backend only for now).
        case notAdmitted
        case invalid, forbidden, notFound, conflict, server, network, malformed
    }
    public var kind: Kind
    public var code: Int
    public var errorCode: String?
    /// The server's `msg`: user-safe Chinese text.
    public var serverMessage: String?
    /// Flat string values from `data` (`feature`, `stage`, `stopIndex`, `availability` …).
    public var detail: [String: String]
    public var issues: [FeatureAPIIssue]

    public init(_ kind: Kind, code: Int = 0, errorCode: String? = nil, serverMessage: String? = nil,
                detail: [String: String] = [:], issues: [FeatureAPIIssue] = []) {
        self.kind = kind; self.code = code; self.errorCode = errorCode; self.serverMessage = serverMessage
        self.detail = detail; self.issues = issues
    }
}

/// Builds and reads the JSON calls of the creator and collectible contracts.
public struct FeatureAPIClient: @unchecked Sendable {
    public let baseURL: URL
    public let transport: any HTTPTransport
    public let token: @Sendable () -> String?
    /// The server flag from `POST /api/config/features`; false sends nothing.
    public let featureOn: @Sendable () async -> Bool

    public init(baseURL: URL, transport: any HTTPTransport, token: @escaping @Sendable () -> String?,
                featureOn: @escaping @Sendable () async -> Bool) {
        self.baseURL = baseURL; self.transport = transport; self.token = token; self.featureOn = featureOn
    }

    public enum Method: String, Sendable { case get = "GET", post = "POST" }

    public func request(_ method: Method, _ path: String, query: [URLQueryItem] = [], body: Data? = nil,
                        anonymous: Bool = false) throws -> URLRequest {
        let url = baseURL.appendingPathComponent(path)
        if ChinaReviewedRouteCapability.targetsChinaProduction(url), !ChinaReviewedRouteCapability.admitsChinaProductionCall(url) {
            throw FeatureAPIError(.notAdmitted)
        }
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if !query.isEmpty { parts?.queryItems = query }
        guard let target = parts?.url else { throw FeatureAPIError(.malformed) }
        var request = URLRequest(url: target, timeoutInterval: 20)
        request.httpMethod = method.rawValue
        request.httpShouldHandleCookies = false
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = token(), AuthRequestBuilder.isValidToken(token) {
            request.setValue(token, forHTTPHeaderField: "Authorization")
        } else if !anonymous {
            throw FeatureAPIError(.signedOut, code: 401)
        }
        if method == .post {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body ?? Data("{}".utf8)
        }
        return request
    }

    /// Sends one call and decodes `data` as `Value`.
    public func call<Value: Decodable>(_ method: Method, _ path: String, query: [URLQueryItem] = [], body: Data? = nil,
                                       anonymous: Bool = false, as type: Value.Type = Value.self) async throws -> Value {
        guard await featureOn() else { throw FeatureAPIError(.featureOff) }
        let built = try request(method, path, query: query, body: body, anonymous: anonymous)
        let data: Data, status: Int
        do { (data, status) = try await transport.send(built) } catch let error as FeatureAPIError { throw error } catch {
            throw FeatureAPIError(.network)
        }
        return try Self.decode(data, status: status, as: type)
    }

    public func post<Body: Encodable, Value: Decodable>(_ path: String, _ body: Body, anonymous: Bool = false,
                                                        as type: Value.Type = Value.self) async throws -> Value {
        try await call(.post, path, body: try Self.encoder.encode(body), anonymous: anonymous, as: type)
    }

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    public static let maximumResponseBytes = 2 * 1024 * 1024

    public static func decode<Value: Decodable>(_ data: Data, status: Int, as type: Value.Type = Value.self) throws -> Value {
        guard data.count <= maximumResponseBytes,
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw FeatureAPIError(status == 401 ? .signedOut : (500...599).contains(status) ? .server : .malformed, code: status)
        }
        let code = Self.int(root["code"]) ?? status
        guard code == 200, (200..<300).contains(status) else { throw failure(root, code: code == 200 ? status : code) }
        let payload: Any = root["data"] ?? NSNull()
        if Value.self == FeatureAPIEmpty.self, let empty = FeatureAPIEmpty() as? Value { return empty }
        guard JSONSerialization.isValidJSONObject(["v": payload]),
              let wrapped = try? JSONSerialization.data(withJSONObject: ["v": payload]),
              let value = try? JSONDecoder().decode(FeatureAPIBox<Value>.self, from: wrapped).v else {
            throw FeatureAPIError(.malformed, code: code)
        }
        return value
    }

    static func failure(_ root: [String: Any], code: Int) -> FeatureAPIError {
        let message = (root["msg"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let errorCode = root["errorCode"] as? String
        let data = root["data"] as? [String: Any] ?? [:]
        var detail: [String: String] = [:]
        for (key, value) in data {
            if let text = value as? String { detail[key] = text } else if let number = int(value) { detail[key] = String(number) }
        }
        var issues: [FeatureAPIIssue] = []
        for row in data["issues"] as? [[String: Any]] ?? [] {
            issues.append(FeatureAPIIssue(field: row["field"] as? String ?? "", code: row["code"] as? String ?? "",
                                          message: row["message"] as? String ?? ""))
        }
        let kind: FeatureAPIError.Kind
        switch code {
        case 401: kind = .signedOut
        case 404 where data["feature"] != nil || errorCode?.hasSuffix("_DISABLED") == true: kind = .featureOff
        case 404: kind = .notFound
        case 400, 422: kind = .invalid
        case 403: kind = .forbidden
        case 409, 429: kind = .conflict
        default: kind = .server
        }
        return FeatureAPIError(kind, code: code, errorCode: errorCode, serverMessage: message, detail: detail, issues: issues)
    }

    static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return number.intValue }
        if let text = value as? String { return Int(text) }
        return nil
    }

    /// `[A-Za-z0-9._:-]{8,64}` for creator calls, `[A-Za-z0-9_-]{8,64}` for collectibles: one id fits both.
    public static func newRequestID(_ prefix: String) -> String {
        let stem = prefix.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }.prefix(16)
        return String((stem + "-" + UUID().uuidString.lowercased()).prefix(64))
    }
}

/// For calls whose `data` is ignored.
public struct FeatureAPIEmpty: Decodable, Equatable, Sendable { public init() {} }

struct FeatureAPIBox<Value: Decodable>: Decodable { let v: Value }

extension LaunchFeatureFlags {
    /// Creator mini-templates, walk-to-record, fork and creator stats (chengyin #421 / #427).
    public static let miniTemplateKey = "miniTemplate"
    /// Scan-to-collectible (chengyin #425); needs USDZ uploads (#412) on the same deployment.
    public static let collectiblesKey = "collectibles"
    /// `.reality` uploads, `markerWidthCm` / `modelSizeCm` to players (chengyin #435, feature/ar-reveal-fields).
    public static let arRevealFieldsKey = "arRevealFields"
}
