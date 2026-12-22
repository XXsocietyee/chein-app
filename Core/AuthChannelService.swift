import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum AuthChannelError: Error, Equatable {
    case invalidPhone, invalidCode, invalidAppleCredential, rateLimited
    /// Backend `errorCode` SMS_DAILY_LIMIT / SMS_INTL_NOT_CONFIGURED (SmsVerificationService).
    case smsDailyLimit, smsRegionUnavailable
    /// `api/login/phone` refused the code: backend `error("验证码错误或已过期")` (ApiLoginController.loginPhone).
    case codeRejected
    /// `api/login/password` (chengyin `docs/api/password-sign-in.md`), by `errorCode` only.
    case passwordIncorrect, passwordLocked(retryAfterSeconds: Int), passwordSignInDisabled, passwordSignInUnavailable
    case accountFrozen, accountDeleted
    public static let codeRejectedMessage = "验证码错误或已过期"
    /// Maps the backend envelope `errorCode` (sent with code 500) to a typed SMS failure; nil keeps the generic path.
    public static func sms(errorCode: String?) -> AuthChannelError? {
        switch errorCode {
        case "SMS_RATE_LIMITED": return .rateLimited
        case "SMS_DAILY_LIMIT": return .smsDailyLimit
        case "SMS_INTL_NOT_CONFIGURED": return .smsRegionUnavailable
        // K2: backend format refusal (`^1\\d{10}$`) is the same user state as the local phone check.
        case "SMS_INVALID_PHONE": return .invalidPhone
        default: return nil
        }
    }
}

/// CN backend accepts an eleven-digit ASCII phone starting with 1. Its SMS service
/// generates six-digit one-time codes. Backend validation remains authoritative.
public enum AuthChannelInput {
    public static func phone(_ value: String) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // i18n r1: a US number arrives in E.164 (`+1` and 10 NANP digits) from `PhoneCountryCode.wireValue`.
        if result.hasPrefix("+1"), PhoneCountryCode.unitedStates.isValid(String(result.dropFirst(2))) { return result }
        guard result.utf8.count == 11, result.first == "1", result.utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw AuthChannelError.invalidPhone
        }
        return result
    }
    public static func code(_ value: String) throws -> String {
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.utf8.count == 6, result.utf8.allSatisfy({ (48...57).contains($0) }) else {
            throw AuthChannelError.invalidCode
        }
        return result
    }
}

@MainActor
public protocol AuthChannelServing {
    func sendSMSCode(phone: String) async throws
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult
    /// `POST /api/login/password`: the same answer as the code sign-in. One request, never repeated by itself.
    func loginWithPassword(phone: String, password: String) async throws -> LoginResult
    func loginWithApple(identityToken: String) async throws -> LoginResult
    /// P2-5: Apple returns the full name only on the first authorization; the backend names a new account from it.
    func loginWithApple(identityToken: String, givenName: String?, familyName: String?) async throws -> LoginResult
    /// `POST /api/login/apple/nonce`: a one-time 64-hex rawNonce, or nil when the backend does not offer it (404, refused
    /// route, network, malformed). nil means "sign in without a nonce"; it never blocks Apple sign-in.
    func appleLoginNonce() async -> String?
    /// Same as the name variant, plus the rawNonce whose SHA-256 went into `request.nonce` and Apple's authorizationCode.
    func loginWithApple(identityToken: String, givenName: String?, familyName: String?,
                        rawNonce: String?, authorizationCode: String?) async throws -> LoginResult
    func currentAccount(token: String) async throws -> Account
    func currentAccount(token: String, loginFallbackRole: String?) async throws -> Account
    /// Deregister posts the phone returned by `/api/user/info`, including a masked number.
    func sendBoundDeregistrationCode(phone: String) async throws
}

public extension AuthChannelServing {
    func loginWithPassword(phone: String, password: String) async throws -> LoginResult { throw APIError.notConfigured }
    func loginWithApple(identityToken: String, givenName: String?, familyName: String?) async throws -> LoginResult {
        try await loginWithApple(identityToken: identityToken)
    }
    func appleLoginNonce() async -> String? { nil }
    func loginWithApple(identityToken: String, givenName: String?, familyName: String?,
                        rawNonce: String?, authorizationCode: String?) async throws -> LoginResult {
        try await loginWithApple(identityToken: identityToken, givenName: givenName, familyName: familyName)
    }
    func currentAccount(token: String, loginFallbackRole: String?) async throws -> Account {
        try await currentAccount(token: token)
    }
    func sendBoundDeregistrationCode(phone: String) async throws {
        try await sendSMSCode(phone: phone)
    }
}

/// No retries, persistence, OAuth launch, production defaults or diagnostic credential
/// logging. Every mutation is called only by an explicit user action in the coordinator.
public struct AuthChannelService: AuthChannelServing {
    private let builder: AuthRequestBuilder
    private let transport: any HTTPTransport
    private let auth: AuthService
    public let allowLoginRoleFallback: Bool
    public init(configuration: APIConfiguration, transport: any HTTPTransport, allowLoginRoleFallback: Bool = false) {
        builder = AuthRequestBuilder(configuration: configuration)
        self.transport = transport
        auth = AuthService(configuration: configuration, transport: transport)
        self.allowLoginRoleFallback = allowLoginRoleFallback
    }
    private struct Envelope: Decodable {
        let code: Int
        let token: String?
        let data: Account?
    }
    private struct StatusEnvelope: Decodable { let code: Int; let errorCode: String?; let msg: String? }
    private func execute(_ endpoint: AuthEndpoint, fields: [String: String]) async throws -> Data {
        try Task.checkCancellation()
        return try await execute(endpoint, request: builder.make(endpoint, fields: fields))
    }
    private func execute(_ endpoint: AuthEndpoint, request: URLRequest) async throws -> Data {
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        if status == 401 { throw APIError.unauthorized }
        if status == 429 { throw AuthChannelError.rateLimited }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let body: StatusEnvelope
        do { body = try JSONDecoder().decode(StatusEnvelope.self, from: data) }
        catch { throw APIError.malformedResponse }
        if endpoint == .phonePassword, body.code != 200, let typed = PasswordSignInContract.signInError(errorCode: body.errorCode, data: data) { throw typed }
        if body.code == 401 { throw APIError.unauthorized }
        if body.code == 429 { throw AuthChannelError.rateLimited }
        if body.code != 200, let typed = AuthChannelError.sms(errorCode: body.errorCode) { throw typed }
        if endpoint == .phone, body.code == 500, body.msg == AuthChannelError.codeRejectedMessage { throw AuthChannelError.codeRejected }
        guard body.code == 200 else { throw APIError.businessCode(body.code) }
        return data
    }
    public func sendSMSCode(phone: String) async throws {
        _ = try await execute(.smsSend, fields: ["phone": AuthChannelInput.phone(phone)])
    }
    public func sendBoundDeregistrationCode(phone: String) async throws {
        let trimmed = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AuthChannelError.invalidPhone }
        try Task.checkCancellation()
        var request = try AccountPublishMPContract.smsSendRequest(baseURL: builder.configuration.baseURL, phone: trimmed)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        if status == 401 { throw APIError.unauthorized }
        if status == 429 { throw AuthChannelError.rateLimited }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let body: StatusEnvelope
        do { body = try JSONDecoder().decode(StatusEnvelope.self, from: data) }
        catch { throw APIError.malformedResponse }
        if body.code == 401 { throw APIError.unauthorized }
        if body.code == 429 { throw AuthChannelError.rateLimited }
        if body.code != 200, let typed = AuthChannelError.sms(errorCode: body.errorCode) { throw typed }
        guard body.code == 200 else { throw APIError.businessCode(body.code) }
    }
    public func loginWithPhone(phone: String, code: String) async throws -> LoginResult {
        try await login(.phone, fields: ["phone": AuthChannelInput.phone(phone), "code": AuthChannelInput.code(code)])
    }
    public func loginWithPassword(phone: String, password: String) async throws -> LoginResult {
        let request = try PasswordSignInContract.signInRequest(configuration: builder.configuration, phone: phone, password: password)
        return try Self.loginResult(await execute(.phonePassword, request: request))
    }
    public func loginWithApple(identityToken: String) async throws -> LoginResult {
        try await loginWithApple(identityToken: identityToken, givenName: nil, familyName: nil)
    }
    public func loginWithApple(identityToken: String, givenName: String?, familyName: String?) async throws -> LoginResult {
        // The opaque Apple credential is exchanged with the existing backend. This is
        // transport validation only, never a claim that the JWT signature was verified.
        guard AuthRequestBuilder.isValidToken(identityToken) else { throw AuthChannelError.invalidAppleCredential }
        var fields = ["identityToken": identityToken]
        // P2-5: `POST /api/login/apple` form fields `givenName` / `familyName` (backend uses them only for a new account).
        if let given = Self.appleNamePart(givenName) { fields["givenName"] = given }
        if let family = Self.appleNamePart(familyName) { fields["familyName"] = family }
        return try await login(.apple, fields: fields)
    }
    public func loginWithApple(identityToken: String, givenName: String?, familyName: String?,
                               rawNonce: String?, authorizationCode: String?) async throws -> LoginResult {
        guard AuthRequestBuilder.isValidToken(identityToken) else { throw AuthChannelError.invalidAppleCredential }
        var fields = ["identityToken": identityToken]
        if let given = Self.appleNamePart(givenName) { fields["givenName"] = given }
        if let family = Self.appleNamePart(familyName) { fields["familyName"] = family }
        if let rawNonce, Self.isAppleRawNonce(rawNonce) { fields["rawNonce"] = rawNonce }
        if let code = Self.appleAuthorizationCode(authorizationCode) { fields["authorizationCode"] = code }
        return try await login(.apple, fields: fields)
    }
    public func appleLoginNonce() async -> String? {
        struct NonceEnvelope: Decodable {
            struct Payload: Decodable { let rawNonce: String? }
            let code: Int
            let data: Payload?
        }
        do {
            try Task.checkCancellation()
            var request = try builder.make(.appleNonce)
            // Sign-in waits on this; a slow or missing endpoint falls back to no nonce quickly.
            request.timeoutInterval = 4
            let (data, status) = try await transport.send(request)
            guard (200..<300).contains(status),
                  let body = try? JSONDecoder().decode(NonceEnvelope.self, from: data),
                  body.code == 200, let raw = body.data?.rawNonce, Self.isAppleRawNonce(raw) else { return nil }
            return raw
        } catch {
            return nil
        }
    }
    /// `POST api/login/apple/nonce` exactly as `builder.make(.appleNonce)` builds it: UUID boundary, no Authorization,
    /// query or fields, the same headers. Pure; used by the app's composition transport.
    static func isAppleNonceRequest(_ request: URLRequest, configuration: APIConfiguration) -> Bool {
        let prefix = "multipart/form-data; boundary="
        guard request.httpMethod == "POST", request.httpBodyStream == nil,
              let url = request.url, url == configuration.url(for: .appleNonce), url.query == nil, url.fragment == nil,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix) else { return false }
        let boundary = String(type.dropFirst(prefix.count))
        guard UUID(uuidString: boundary)?.uuidString == boundary,
              let expected = try? AuthRequestBuilder(configuration: configuration).make(.appleNonce, boundary: boundary) else { return false }
        return request.httpBody == expected.httpBody && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
            && request.httpShouldHandleCookies == expected.httpShouldHandleCookies
    }
    /// Backend rawNonce shape: 64 lowercase hex characters.
    static func isAppleRawNonce(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    /// Apple's authorizationCode: trimmed, non-empty, at most 2048 UTF-8 bytes, printable ASCII; nil otherwise.
    static func appleAuthorizationCode(_ value: String?) -> String? {
        guard let code = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !code.isEmpty, code.utf8.count <= 2048, AuthRequestBuilder.isValidToken(code) else { return nil }
        return code
    }
    /// Optional `api/login/apple` fields, each admitted only in the exact shape `loginWithApple` sends.
    /// Another reviewed set of optional sign-in fields joins with one more `case` line here.
    static func isAppleLoginOptionalField(_ key: String, _ value: String) -> Bool {
        switch key {
        case "givenName", "familyName": return appleNamePart(value) == value
        case "rawNonce": return isAppleRawNonce(value)
        case "authorizationCode": return appleAuthorizationCode(value) == value
        default: return false
        }
    }
    /// Pure check of an `api/login/apple` multipart body: the fields when it is exactly a form `loginWithApple` sends
    /// (UUID boundary, a valid `identityToken`, only known optional fields, no duplicates, rebuilt byte for byte), else nil.
    /// Values are never logged.
    static func appleLoginFormFields(_ body: Data, url: URL, boundary: String) -> [String: String]? {
        guard UUID(uuidString: boundary)?.uuidString == boundary,
              let text = String(data: body, encoding: .utf8) else { return nil }
        let partPrefix = "--\(boundary)\r\nContent-Disposition: form-data; name=\""
        var rest = Substring(text), fields: [String: String] = [:]
        while rest.hasPrefix(partPrefix) {
            rest = rest.dropFirst(partPrefix.count)
            guard let nameEnd = rest.range(of: "\"\r\n\r\n", options: .literal) else { return nil }
            let name = String(rest[..<nameEnd.lowerBound])
            rest = rest[nameEnd.upperBound...]
            guard let valueEnd = rest.range(of: "\r\n", options: .literal) else { return nil }
            let value = String(rest[..<valueEnd.lowerBound])
            rest = rest[valueEnd.upperBound...]
            guard fields.updateValue(value, forKey: name) == nil else { return nil }
        }
        guard rest == "--\(boundary)--\r\n",
              let token = fields["identityToken"], AuthRequestBuilder.isValidToken(token),
              fields.allSatisfy({ $0.key == "identityToken" || isAppleLoginOptionalField($0.key, $0.value) }),
              let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: nil, boundary: boundary),
              canonical.httpBody == body else { return nil }
        return fields
    }
    /// Trimmed, control characters removed, at most 30 characters (the backend cap); nil when empty.
    static func appleNamePart(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = String(String.UnicodeScalarView(value.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        // Trimmed again: the cut can end on a space, and the transport check admits only a value this rule leaves unchanged.
        return String(cleaned.prefix(30)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private func login(_ endpoint: AuthEndpoint, fields: [String: String]) async throws -> LoginResult {
        try Self.loginResult(await execute(endpoint, fields: fields))
    }
    private static func loginResult(_ data: Data) throws -> LoginResult {
        let body: Envelope
        do { body = try JSONDecoder().decode(Envelope.self, from: data) }
        catch { throw APIError.malformedResponse }
        guard let token = body.token, AuthRequestBuilder.isValidToken(token),
              let account = body.data, account.id > 0 else { throw APIError.malformedResponse }
        return LoginResult(token: token, account: account)
    }
    public func currentAccount(token: String) async throws -> Account {
        try await currentAccount(token: token, loginFallbackRole: nil)
    }
    public func currentAccount(token: String, loginFallbackRole: String?) async throws -> Account {
        try Task.checkCancellation()
        var result = try await auth.currentAccount(token: token)
        if result.role.isEmpty, allowLoginRoleFallback,
           let fallback = loginFallbackRole, ["player", "club", "merchant"].contains(fallback) {
            result = result.withFallbackRole(fallback)
        }
        guard ["player", "club", "merchant"].contains(result.role) else { throw APIError.malformedResponse }
        try Task.checkCancellation()
        return result
    }
}
