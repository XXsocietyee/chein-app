import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ArModelImportPaths {
    public static let formats = "/api/ar-model/formats"
    public static let imports = "/api/ar-model/imports"
    public static let mine = "/api/ar-model/imports/mine"
    public static func detail(_ id: String) -> String { "/api/ar-model/imports/\(id)" }
    public static func variant(_ id: String, target: String) -> String { "/api/ar-model/imports/\(id)/variants/\(target)" }
}

public struct ArModelVariantFact: Equatable, Sendable {
    public let target: String
    public let format: String?
    public let status: String
    public let bytes: Int?
    public let faceCount: Int?
    public let reason: String?
}

public struct ArModelImportFact: Equatable, Sendable {
    public let importID: String
    public let sourceFormat: String
    public let sourceName: String
    public let sourceBytes: Int
    public let sha256: String?
    public let faceCount: Int?
    public let faceCountVerified: Bool
    public let note: String?
    public let status: String
    public let variants: [ArModelVariantFact]
}

public enum ArModelWriteOutcome: Equatable, Sendable {
    case confirmed(ArModelImportFact)
    case refused(String)
    case unavailable
}

public struct ArModelImportClient {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }

    public func formats(token: String) async -> [String]? {
        guard let data = await get(ArModelImportPaths.formats, query: [], token: token),
              let object = Self.envelope(data) else { return nil }
        if let rows = object["formats"] as? [String] { return rows }
        if let rows = object["items"] as? [[String: Any]] {
            return rows.compactMap { $0["format"] as? String ?? $0["id"] as? String }
        }
        return nil
    }

    public func mine(token: String) async -> [ArModelImportFact]? {
        guard let data = await get(ArModelImportPaths.mine, query: [URLQueryItem(name: "limit", value: "20")], token: token),
              let object = Self.envelope(data) else { return nil }
        let rows = object["items"] as? [[String: Any]] ?? object["imports"] as? [[String: Any]] ?? []
        return rows.compactMap(Self.fact)
    }

    public func detail(id: String, token: String) async -> ArModelImportFact? {
        guard let data = await get(ArModelImportPaths.detail(id), query: [], token: token),
              let object = Self.envelope(data) else { return nil }
        return Self.fact(object)
    }

    public func upload(data: Data, fileName: String, requestID: String, token: String) async -> ArModelWriteOutcome {
        guard data.count <= ArModelImportPolicy.maximumBytes else { return .refused("FILE_TOO_LARGE") }
        guard let request = try? makePUT(fileName: fileName, requestID: requestID, token: token, body: data) else {
            return .unavailable
        }
        guard admit(request) else { return .refused("not-admitted") }
        do {
            let (payload, status) = try await transport.send(request)
            guard (200...299).contains(status), let object = Self.envelope(payload), let fact = Self.fact(object) else {
                let message = Self.message(payload) ?? "upload"
                return status == 0 ? .unavailable : .refused(message)
            }
            return .confirmed(fact)
        } catch {
            return .unavailable
        }
    }

    public static func fact(_ object: [String: Any]) -> ArModelImportFact? {
        let id = text(object, "importId") ?? text(object, "id")
        guard let id, !id.isEmpty else { return nil }
        let variants = (object["variants"] as? [[String: Any]] ?? []).compactMap { row -> ArModelVariantFact? in
            guard let target = text(row, "target"), let status = text(row, "status") else { return nil }
            return ArModelVariantFact(target: target, format: text(row, "format"), status: status,
                                      bytes: int(row, "bytes"), faceCount: int(row, "faceCount"), reason: text(row, "reason"))
        }
        return ArModelImportFact(
            importID: id,
            sourceFormat: text(object, "sourceFormat") ?? "",
            sourceName: text(object, "sourceName") ?? "",
            sourceBytes: int(object, "sourceBytes") ?? 0,
            sha256: text(object, "sha256"),
            faceCount: int(object, "faceCount"),
            faceCountVerified: bool(object, "faceCountVerified") ?? false,
            note: text(object, "note"),
            status: text(object, "status") ?? "",
            variants: variants
        )
    }

    private func get(_ path: String, query: [URLQueryItem], token: String) async -> Data? {
        guard let request = try? make(method: "GET", path: path, query: query, token: token, body: nil, contentType: nil) else { return nil }
        guard admit(request) else { return nil }
        do {
            let (data, status) = try await transport.send(request)
            guard (200...299).contains(status) else { return nil }
            return data
        } catch {
            return nil
        }
    }

    private func makePUT(fileName: String, requestID: String, token: String, body: Data) throws -> URLRequest {
        let query = [
            URLQueryItem(name: "requestId", value: requestID),
            URLQueryItem(name: "fileName", value: fileName)
        ]
        return try make(method: "PUT", path: ArModelImportPaths.imports, query: query, token: token, body: body,
                        contentType: "application/octet-stream")
    }

    private func make(method: String, path: String, query: [URLQueryItem], token: String, body: Data?, contentType: String?) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token) else { throw ArModelImportIssue.malformed }
        var built = configuration.baseURL
        for part in path.split(separator: "/").map(String.init) where part != "prod-api" {
            built.appendPathComponent(part)
        }
        guard var components = URLComponents(url: built, resolvingAgainstBaseURL: false) else { throw ArModelImportIssue.malformed }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw ArModelImportIssue.malformed }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 60
        request.httpShouldHandleCookies = false
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        return request
    }

    private func admit(_ request: URLRequest) -> Bool {
        guard let url = request.url else { return false }
        do { try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request) } catch { return false }
        var path = url.path
        let basePath = configuration.baseURL.path
        let prefix = basePath.count > 1 && basePath.hasSuffix("/") ? String(basePath.dropLast()) : basePath
        if path.hasPrefix(prefix) { path = String(path.dropFirst(prefix.count)) }
        if !path.hasPrefix("/") { path = "/" + path }
        let key = ChinaReviewedRouteCapability.arModelGrantKey(ChinaReviewedRouteCapability.normalized(path))
        return ChinaReviewedRouteCapability.arModelOwnerGrant.contains(key)
    }

    private static func envelope(_ data: Data) -> [String: Any]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let code = root["code"] as? Int, code != 200 { return nil }
        return root["data"] as? [String: Any] ?? root
    }

    private static func message(_ data: Data) -> String? {
        (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["msg"] as? String
    }

    private static func text(_ object: [String: Any], _ key: String) -> String? {
        if let value = object[key] as? String { return value }
        if let value = object[key] as? NSNumber { return value.stringValue }
        return nil
    }

    private static func int(_ object: [String: Any], _ key: String) -> Int? {
        if let value = object[key] as? Int { return value }
        if let value = object[key] as? NSNumber { return value.intValue }
        return nil
    }

    private static func bool(_ object: [String: Any], _ key: String) -> Bool? {
        if let value = object[key] as? Bool { return value }
        if let value = object[key] as? NSNumber { return value.boolValue }
        return nil
    }
}
