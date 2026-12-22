import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 登录的设备 (lane st-devices, BRIEF-3). Backend draft contract — not live, not on TEST:
/// - `POST /api/session/devices/list` (no body) → `devices[]`, this phone first.
/// - `POST /api/session/devices/revoke` `{"deviceId": "…"}` → `revoked` = 1.
/// - `POST /api/session/devices/revoke-others` (no body) → `revoked` = how many.
/// Errors: `SESSION_DEVICE_NOT_FOUND`, `SESSION_DEVICE_IS_CURRENT`, `SESSION_DEVICES_RATE_LIMITED` (HTTP or code 429).
/// Limits: 30 lists and 10 sign-outs a minute. There is no location field and none is read.
/// Pure request builders and parsers; the app sends through its composition transport (which refuses the
/// routes until they are admitted, see the PR's "Needs a decision").
public struct SessionDevice: Equatable, Sendable {
    public enum ClientType: String, Sendable {
        case app = "APP"
        case miniProgram = "MINI_PROGRAM"
        case unknown = "UNKNOWN"
    }

    public let deviceID: String
    /// Market name sent at sign-in (`iPhone 17`); nil when the server has none.
    public let deviceName: String?
    public let clientType: ClientType
    public let system: String?
    public let signedInAt: Date?
    /// To the hour on the server.
    public let lastActiveAt: Date?
    public let current: Bool

    public init(deviceID: String, deviceName: String?, clientType: ClientType, system: String?,
                signedInAt: Date?, lastActiveAt: Date?, current: Bool) {
        self.deviceID = deviceID
        self.deviceName = deviceName
        self.clientType = clientType
        self.system = system
        self.signedInAt = signedInAt
        self.lastActiveAt = lastActiveAt
        self.current = current
    }
}

public enum SessionDevicesFailure: Error, Equatable, Sendable {
    /// 401: the session ended.
    case signedOut
    /// The server (or the app's route gate) does not offer the feature: hide it, never show an error.
    case unavailable
    /// `SESSION_DEVICES_RATE_LIMITED` / 429.
    case rateLimited
    /// `SESSION_DEVICE_NOT_FOUND`: read the list again.
    case notFound
    /// `SESSION_DEVICE_IS_CURRENT`: the page never offers this; kept so it is not reported as a network error.
    case isCurrent
    /// Transport failure or a 5xx.
    case network
    /// Any other business error or an unreadable answer.
    case rejected
}

public enum SessionDevicesContract {
    public static let listPath = "api/session/devices/list"
    public static let revokePath = "api/session/devices/revoke"
    public static let revokeOthersPath = "api/session/devices/revoke-others"

    // MARK: Requests

    public static func listRequest(baseURL: URL, token: String) throws -> URLRequest {
        try request(baseURL: baseURL, path: listPath, body: nil, token: token)
    }

    public static func revokeRequest(baseURL: URL, token: String, deviceID: String) throws -> URLRequest {
        guard isValidDeviceID(deviceID) else { throw APIError.invalidRequest }
        let body = try JSONSerialization.data(withJSONObject: ["deviceId": deviceID], options: [.sortedKeys])
        return try request(baseURL: baseURL, path: revokePath, body: body, token: token)
    }

    public static func revokeOthersRequest(baseURL: URL, token: String) throws -> URLRequest {
        try request(baseURL: baseURL, path: revokeOthersPath, body: nil, token: token)
    }

    /// Non-empty, at most 128 characters, printable ASCII without quotes or backslashes.
    public static func isValidDeviceID(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 128
            && value.utf8.allSatisfy { $0 > 0x20 && $0 < 0x7f && $0 != 0x22 && $0 != 0x5c }
    }

    private static func request(baseURL: URL, path: String, body: Data?, token: String) throws -> URLRequest {
        guard baseURL.scheme == "https", baseURL.host != nil, AuthRequestBuilder.isValidToken(token) else {
            throw APIError.invalidRequest
        }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        return request
    }

    // MARK: Answers

    /// `devices[]` (top level or under `data`). Rows without a `deviceId` are dropped; the current phone is put first.
    public static func parseList(status: Int, body: Data) -> Result<[SessionDevice], SessionDevicesFailure> {
        switch envelope(status: status, body: body) {
        case .failure(let failure):
            return .failure(failure)
        case .success(let object):
            let raw = (object["data"] as? [String: Any])?["devices"] ?? object["devices"] ?? (object["data"] as? [Any])
            guard let rows = raw as? [Any] else { return .failure(.rejected) }
            let devices = rows.compactMap { ($0 as? [String: Any]).flatMap(device) }
            return .success(devices.filter(\.current) + devices.filter { !$0.current })
        }
    }

    /// `revoked` (top level or under `data`): how many sessions ended.
    public static func parseRevoked(status: Int, body: Data) -> Result<Int, SessionDevicesFailure> {
        switch envelope(status: status, body: body) {
        case .failure(let failure):
            return .failure(failure)
        case .success(let object):
            let raw = (object["data"] as? [String: Any])?["revoked"] ?? object["revoked"]
            guard let count = integer(raw), count >= 0 else { return .failure(.rejected) }
            return .success(count)
        }
    }

    /// Maps a thrown transport error: the route gate's refusal means the feature is not offered.
    public static func failure(for error: Error) -> SessionDevicesFailure {
        switch error as? APIError {
        case .notConfigured?, .invalidConfiguration?:
            return .unavailable
        case .unauthorized?:
            return .signedOut
        case .invalidRequest?, .malformedResponse?, .businessCode?:
            return .rejected
        case .httpStatus(let code)?:
            return httpFailure(code) ?? .network
        case nil:
            return .network
        }
    }

    static func errorFailure(_ code: String?) -> SessionDevicesFailure? {
        switch code {
        case "SESSION_DEVICE_NOT_FOUND": .notFound
        case "SESSION_DEVICE_IS_CURRENT": .isCurrent
        case "SESSION_DEVICES_RATE_LIMITED": .rateLimited
        default: nil
        }
    }

    /// 404 / 405 / 409 / 501: an older server without the routes, or the feature switched off.
    static func httpFailure(_ status: Int) -> SessionDevicesFailure? {
        switch status {
        case 401: .signedOut
        case 404, 405, 409, 501: .unavailable
        case 429: .rateLimited
        default: nil
        }
    }

    private static func envelope(status: Int, body: Data) -> Result<[String: Any], SessionDevicesFailure> {
        let object = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        if let typed = errorFailure(object?["errorCode"] as? String) { return .failure(typed) }
        if let failure = httpFailure(status) { return .failure(failure) }
        guard (200..<300).contains(status) else { return .failure(.network) }
        guard let object else { return .failure(.rejected) }
        if let code = integer(object["code"]) {
            if code == 401 { return .failure(.signedOut) }
            if code == 429 { return .failure(.rateLimited) }
            if code == 404 || code == 409 { return .failure(.unavailable) }
            guard code == 200 || code == 0 else { return .failure(.rejected) }
        }
        return .success(object)
    }

    private static func device(_ row: [String: Any]) -> SessionDevice? {
        guard let id = text(row["deviceId"]), isValidDeviceID(id) else { return nil }
        let type = (row["clientType"] as? String).flatMap(SessionDevice.ClientType.init(rawValue:)) ?? .unknown
        return SessionDevice(
            deviceID: id,
            deviceName: text(row["deviceName"]).map { String($0.prefix(40)) },
            clientType: type,
            system: text(row["system"]).map { String($0.prefix(40)) },
            signedInAt: date(row["signedInAt"]),
            lastActiveAt: date(row["lastActiveAt"]),
            current: row["current"] as? Bool ?? false
        )
    }

    private static func text(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        let cleaned = String(String.UnicodeScalarView(raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private static func integer(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? Double, number.isFinite, number == number.rounded() { return Int(number) }
        if let raw = value as? String { return Int(raw) }
        return nil
    }

    /// ISO 8601 (with or without fractions / offset), `yyyy-MM-dd HH:mm:ss` in China time, or epoch seconds / millis.
    static func date(_ value: Any?) -> Date? {
        if let number = value as? Double, number.isFinite, number > 0 {
            return Date(timeIntervalSince1970: number > 100_000_000_000 ? number / 1000 : number)
        }
        if let number = value as? Int, number > 0 {
            let seconds = Double(number)
            return Date(timeIntervalSince1970: seconds > 100_000_000_000 ? seconds / 1000 : seconds)
        }
        guard let raw = text(value) else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: raw) { return date }
        let plain = DateFormatter()
        plain.locale = Locale(identifier: "en_US_POSIX")
        plain.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm"] {
            plain.dateFormat = format
            if let date = plain.date(from: raw) { return date }
        }
        return nil
    }
}
