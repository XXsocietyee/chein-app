import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Phone number and password. Server: chengyin `docs/api/password-sign-in.md`.
// Decisions use `errorCode` only, never the message text. Nothing here logs, prints or stores a password or a code.

public enum PasswordSignInContract {
    public static let statusPath = "api/user/login-password/status"
    public static let sendCodePath = "api/user/login-password/send-code"
    public static let setPath = "api/user/login-password/set"
    /// Key in `POST /api/config/features`. Missing or anything but an exact `true` is off.
    public static let featureFlagKey = "passwordSignIn"
    /// Longest wait the app shows; a larger number from the server is cut to it.
    static let longestLock = 86_400

    /// `device`: the phone's market name and system version, as the code sign-in sends them (`SignInDeviceFields`).
    public static func signInRequest(configuration: APIConfiguration, phone: String, password: String,
                                     device: SignInDeviceFields? = nil) throws -> URLRequest {
        let number = try AccountPhoneLinkService.mainlandPhone(phone)
        guard LoginPasswordRules.canSend(password) else { throw AuthChannelError.passwordIncorrect }
        let fields = ["phone": number, "password": password]
        return try request(configuration.url(for: .phonePassword), fields: device?.merged(into: fields) ?? fields, token: nil)
    }
    public static func statusRequest(configuration: APIConfiguration, token: String) throws -> URLRequest {
        try memberRequest(configuration, statusPath, fields: nil, token: token)
    }
    public static func sendCodeRequest(configuration: APIConfiguration, token: String) throws -> URLRequest {
        try memberRequest(configuration, sendCodePath, fields: nil, token: token)
    }
    public static func setRequest(configuration: APIConfiguration, code: String, password: String, token: String) throws -> URLRequest {
        guard LoginPasswordRules.canSend(password) else { throw APIError.invalidRequest }
        return try memberRequest(configuration, setPath, fields: ["code": AuthChannelInput.code(code), "password": password], token: token)
    }

    private static func memberRequest(_ configuration: APIConfiguration, _ path: String, fields: [String: String]?, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.unauthorized }
        return try request(configuration.baseURL.appendingPathComponent(path), fields: fields, token: token)
    }
    private static func request(_ url: URL, fields: [String: String]?, token: String?) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        if let fields {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            // The password goes out as typed: no trimming, no Unicode normalisation.
            request.httpBody = try encoder.encode(fields)
        }
        return request
    }

    // MARK: transport checks: a request passes only when it is exactly the one built above

    /// `POST /api/login/password`: `phone` and `password`, and the two device fields in the shape the app sends; no session.
    public static func acceptsSignIn(_ request: URLRequest, configuration: APIConfiguration) -> Bool {
        guard request.url == configuration.url(for: .phonePassword),
              let fields = decodedFields(request.httpBody),
              Set(fields.keys).subtracting([SignInDeviceFields.nameKey, SignInDeviceFields.versionKey]) == ["phone", "password"],
              let phone = fields["phone"], let password = fields["password"] else { return false }
        // A bad name or version, or a version without a name, builds another body and is refused below.
        let device = SignInDeviceFields(deviceName: fields[SignInDeviceFields.nameKey], systemVersion: fields[SignInDeviceFields.versionKey])
        guard let expected = try? signInRequest(configuration: configuration, phone: phone, password: password, device: device) else { return false }
        return same(request, expected)
    }
    /// The three `/api/user/login-password/*` routes with the member's own token: `code` and `password` on `set`, no body on the others.
    public static func acceptsMember(_ request: URLRequest, configuration: APIConfiguration, token: String?) -> Bool {
        guard let token, let url = request.url else { return false }
        let expected: URLRequest?
        if url == configuration.baseURL.appendingPathComponent(statusPath) {
            expected = try? statusRequest(configuration: configuration, token: token)
        } else if url == configuration.baseURL.appendingPathComponent(sendCodePath) {
            expected = try? sendCodeRequest(configuration: configuration, token: token)
        } else if url == configuration.baseURL.appendingPathComponent(setPath) {
            guard let fields = decodedFields(request.httpBody), Set(fields.keys) == ["code", "password"],
                  let code = fields["code"], let password = fields["password"] else { return false }
            expected = try? setRequest(configuration: configuration, code: code, password: password, token: token)
        } else {
            expected = nil
        }
        return expected.map { same(request, $0) } ?? false
    }
    private static func decodedFields(_ body: Data?) -> [String: String]? {
        guard let body, body.count <= 1024 else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: body)
    }
    private static func same(_ request: URLRequest, _ expected: URLRequest) -> Bool {
        request.httpBodyStream == nil && request.url == expected.url && request.httpMethod == expected.httpMethod
            && request.httpBody == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }

    // MARK: answers

    /// nil: an `errorCode` this app does not know; the shared sign-in handling decides.
    static func signInError(errorCode: String?, data: Data) -> AuthChannelError? {
        switch errorCode {
        case "PASSWORD_INCORRECT": return .passwordIncorrect
        case "PASSWORD_LOCKED":
            struct Body: Decodable { struct Wait: Decodable { let retryAfterSeconds: Int }; let data: Wait }
            guard let seconds = (try? JSONDecoder().decode(Body.self, from: data))?.data.retryAfterSeconds, seconds > 0 else { return .rateLimited }
            return .passwordLocked(retryAfterSeconds: min(seconds, longestLock))
        case "PASSWORD_SIGN_IN_DISABLED": return .passwordSignInDisabled
        case "PASSWORD_SIGN_IN_UNAVAILABLE": return .passwordSignInUnavailable
        case "ACCOUNT_FROZEN": return .accountFrozen
        case "ACCOUNT_DELETED": return .accountDeleted
        default: return nil
        }
    }
}

/// The server's rules, checked here first. The server stays authoritative (common passwords, the member's own number).
public enum LoginPasswordRules {
    public enum Problem: Equatable { case tooSimple, tooLong }
    static let length = 8...64
    static let maxBytes = 72

    /// nil when the password may be offered to the server.
    public static func problem(_ password: String) -> Problem? {
        let scalars = password.unicodeScalars
        if scalars.count > length.upperBound || password.utf8.count > maxBytes { return .tooLong }
        if scalars.count < length.lowerBound || hasControl(password) || Set(scalars).count == 1 { return .tooSimple }
        return nil
    }
    /// What a request may carry at all.
    static func canSend(_ password: String) -> Bool {
        !password.isEmpty && password.unicodeScalars.count <= length.upperBound && password.utf8.count <= maxBytes && !hasControl(password)
    }
    private static func hasControl(_ password: String) -> Bool {
        password.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }
}

public struct LoginPasswordStatus: Equatable {
    public let enabled: Bool
    /// The member has a bound number that can get a code.
    public let available: Bool
    public let isSet: Bool
    /// Masked, whatever the server sent.
    public let phoneMasked: String?
    public var isOffered: Bool { enabled && available }

    public init(enabled: Bool, available: Bool, isSet: Bool, phoneMasked: String?) {
        self.enabled = enabled; self.available = available; self.isSet = isSet
        self.phoneMasked = phoneMasked.flatMap { $0.contains("*") ? $0 : AccountPhoneMask.text($0) }
    }
}

public enum LoginPasswordFailure: Error, Equatable {
    case wrongCode, invalidPassword
    /// `PASSWORD_PHONE_REQUIRED` / `PASSWORD_SIGN_IN_DISABLED`: hide the entry.
    case phoneRequired, disabled
    case codeNotSent, codeTooSoon, dailyLimit
    /// The sign-in that sent the request is over.
    case signInExpired
    /// The request never left the device.
    case unreachable
    /// No usable answer. A password may or may not be saved; nothing is sent again.
    case network
    /// The server refused without an `errorCode` this app knows.
    case refused
}

@MainActor
public protocol LoginPasswordServing {
    func status(token: String) async -> Result<LoginPasswordStatus, LoginPasswordFailure>
    /// nil when the code is on its way.
    func sendCode(token: String) async -> LoginPasswordFailure?
    /// nil when the password is saved. This session keeps its token (contract, section 4).
    func save(code: String, password: String, token: String) async -> LoginPasswordFailure?
}

/// One request per call: no retry, no persistence.
public struct LoginPasswordService: LoginPasswordServing {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }

    public func status(token: String) async -> Result<LoginPasswordStatus, LoginPasswordFailure> {
        switch await send({ try PasswordSignInContract.statusRequest(configuration: configuration, token: token) }) {
        case .success(let body):
            guard let status = body.status else { return .failure(.network) }
            return .success(status)
        case .failure(let failure): return .failure(failure)
        }
    }
    public func sendCode(token: String) async -> LoginPasswordFailure? {
        switch await send({ try PasswordSignInContract.sendCodeRequest(configuration: configuration, token: token) }) {
        case .success: return nil
        case .failure(let failure): return failure
        }
    }
    public func save(code: String, password: String, token: String) async -> LoginPasswordFailure? {
        switch await send({ try PasswordSignInContract.setRequest(configuration: configuration, code: code, password: password, token: token) }) {
        case .success: return nil
        case .failure(let failure): return failure
        }
    }

    private struct Envelope: Decodable {
        let code: Int
        let errorCode: String?
        let status: LoginPasswordStatus?
        private enum CodingKeys: String, CodingKey { case code, errorCode, data }
        private enum StatusKeys: String, CodingKey { case enabled, available, set, phoneMasked }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            code = try c.decode(Int.self, forKey: .code)
            errorCode = try? c.decode(String.self, forKey: .errorCode)
            guard let data = try? c.nestedContainer(keyedBy: StatusKeys.self, forKey: .data) else { status = nil; return }
            // Anything but an exact `true` is no.
            func yes(_ key: StatusKeys) -> Bool { (try? data.decode(Bool.self, forKey: key)) == true }
            status = LoginPasswordStatus(enabled: yes(.enabled), available: yes(.available), isSet: yes(.set),
                                         phoneMasked: try? data.decode(String.self, forKey: .phoneMasked))
        }
    }

    private func send(_ make: () throws -> URLRequest) async -> Result<Envelope, LoginPasswordFailure> {
        let request: URLRequest
        do { request = try make() }
        catch APIError.unauthorized { return .failure(.signInExpired) }
        catch AuthChannelError.invalidCode { return .failure(.wrongCode) }
        catch { return .failure(.invalidPassword) }
        do {
            let (data, status) = try await transport.send(request)
            return Self.reply(data: data, status: status)
        } catch {
            // The route gate refuses before anything is sent: this build may not call the route.
            if case .notConfigured? = error as? APIError { return .failure(.disabled) }
            return .failure(OfflineIdempotentWriteQueue.isPreSendUnreachable(error) ? .unreachable : .network)
        }
    }

    private static func reply(data: Data, status: Int) -> Result<Envelope, LoginPasswordFailure> {
        if status == 401 { return .failure(.signInExpired) }
        if status == 429 { return .failure(.codeTooSoon) }
        guard (200..<300).contains(status), let body = try? JSONDecoder().decode(Envelope.self, from: data) else { return .failure(.network) }
        if body.code == 200 { return .success(body) }
        switch body.errorCode {
        case "SMS_CODE_INCORRECT": return .failure(.wrongCode)
        case "PASSWORD_INVALID": return .failure(.invalidPassword)
        case "PASSWORD_PHONE_REQUIRED": return .failure(.phoneRequired)
        case "PASSWORD_SIGN_IN_DISABLED": return .failure(.disabled)
        case "SMS_NOT_SENT": return .failure(.codeNotSent)
        case "SMS_RATE_LIMITED": return .failure(.codeTooSoon)
        case "SMS_DAILY_LIMIT": return .failure(.dailyLimit)
        default: return .failure(body.code == 401 ? .signInExpired : .refused)
        }
    }
}
