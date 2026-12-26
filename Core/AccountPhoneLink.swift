import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Linking a phone to the signed-in account.
// Server: chengyin `docs/api/account-link.md` sections 1, 2 and 5. Storyboard: `handoff/ACCOUNT-LINK-STORYBOARD-1222.md`.
// Decisions use `errorCode` / `result` only, never the message text. Nothing here logs, prints or stores the code,
// the ticket or the number.

public enum AccountPhoneLinkContract {
    public static let linkPath = "api/account/phone/link"
    public static let confirmPath = "api/account/phone/link/confirm"
    /// Key in `POST /api/config/features`. Missing or anything but an exact `true` is off.
    public static let featureFlagKey = "accountLink"

    /// Transport check: only the exact request `AccountPhoneLinkService` builds, with the member's own token: `phone` and
    /// `code` for the link, `linkTicket` for the confirmation.
    public static func accepts(_ request: URLRequest, configuration: APIConfiguration, token: String?) -> Bool {
        guard let token, let url = request.url, request.httpBodyStream == nil,
              let body = request.httpBody, body.count <= 1024 else { return false }
        let path: String, names: [String]
        if url == configuration.baseURL.appendingPathComponent(linkPath) {
            path = linkPath; names = ["phone", "code"]
        } else if url == configuration.baseURL.appendingPathComponent(confirmPath) {
            path = confirmPath; names = ["linkTicket"]
        } else {
            return false
        }
        let pairs = String(decoding: body, as: UTF8.self).split(separator: "&", omittingEmptySubsequences: false)
        guard pairs.count == names.count else { return false }
        var fields: [(String, String)] = []
        for (pair, name) in zip(pairs, names) {
            guard pair.hasPrefix(name + "="), let value = String(pair.dropFirst(name.count + 1)).removingPercentEncoding,
                  acceptsValue(value, of: name) else { return false }
            fields.append((name, value))
        }
        guard let expected = try? AccountPhoneLinkService.request(baseURL: configuration.baseURL, path: path, fields: fields, token: token) else { return false }
        return url == expected.url && request.httpMethod == expected.httpMethod && body == expected.httpBody
            && request.allHTTPHeaderFields == expected.allHTTPHeaderFields
    }
    private static func acceptsValue(_ value: String, of name: String) -> Bool {
        switch name {
        case "phone": return (try? AccountPhoneLinkService.mainlandPhone(value)) == value
        case "code": return (try? AuthChannelInput.code(value)) == value
        default: return AuthRequestBuilder.isValidToken(value)
        }
    }
}

/// The server's one-time ticket. The value can be taken once; every description is redacted.
@MainActor
public final class AccountPhoneLinkTicket: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    private var value: String?
    public init?(_ raw: String?) {
        guard let raw, AuthRequestBuilder.isValidToken(raw) else { return nil }
        value = raw
    }
    /// The value, the first time only.
    func take() -> String? {
        defer { value = nil }
        return value
    }
    public var isSpent: Bool { value == nil }
    public nonisolated var description: String { "AccountPhoneLinkTicket(redacted)" }
    public nonisolated var debugDescription: String { description }
    public nonisolated var customMirror: Mirror { Mirror(self, children: [:]) }
}

public enum AccountPhoneLinkFailure: Error, Equatable {
    /// `ACCOUNT_LINK_CODE_INVALID`: wrong, expired or too many tries (the server does not say which).
    case wrongCode
    case invalidPhone
    /// `ACCOUNT_LINK_TICKET_INVALID`: expired, used, or no longer valid for this account or number.
    case ticketExpired
    case busy
    /// `ACCOUNT_LINK_DISABLED`: hide the entry.
    case disabled
    case rateLimited
    /// The sign-in that sent the request is over.
    case signInExpired
    /// The request never left the device, or the first step got no usable answer. Nothing is linked as far as we know.
    case network
    /// The confirm request may have reached the server but no usable answer came back. Never send the ticket again.
    case replyLost
    /// The server refused without an `errorCode` this app knows.
    case refused
}

public enum AccountPhoneLinkReply {
    /// The number was free. The old token is dead.
    case linked(LoginResult)
    /// The number already belongs to this account. The current token stays.
    case alreadyLinked
    /// Two accounts became one. The old token is dead and the member id may differ.
    case joined(LoginResult)
    case confirmNeeded(AccountPhoneLinkTicket)
    /// `reviewOpen`: a support case exists, so an order may use the number that was just verified.
    case supportNeeded(reviewOpen: Bool)
    case failed(AccountPhoneLinkFailure)
}

@MainActor
public protocol AccountPhoneLinkServing {
    func sendCode(phone: String) async throws
    func link(phone: String, code: String, token: String) async -> AccountPhoneLinkReply
    func confirm(_ ticket: AccountPhoneLinkTicket, token: String) async -> AccountPhoneLinkReply
    /// The full account for a new token (role, points, level), as sign-in reads it. Nil when it cannot be read now.
    func account(for result: LoginResult) async -> Account?
}

/// One request per call: no retry, no persistence.
public struct AccountPhoneLinkService: AccountPhoneLinkServing {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    /// Sends the SMS and reads the new account with the code phone sign-in already uses.
    private let auth: any AuthChannelServing

    public init(configuration: APIConfiguration, transport: any HTTPTransport, auth: any AuthChannelServing) {
        self.configuration = configuration
        self.transport = transport
        self.auth = auth
    }

    public func sendCode(phone: String) async throws {
        try await auth.sendSMSCode(phone: Self.mainlandPhone(phone))
    }

    public func link(phone: String, code: String, token: String) async -> AccountPhoneLinkReply {
        let fields: [(String, String)]
        do {
            fields = [("phone", try Self.mainlandPhone(phone)), ("code", try AuthChannelInput.code(code))]
        } catch AuthChannelError.invalidCode {
            return .failed(.wrongCode)
        } catch {
            return .failed(.invalidPhone)
        }
        return await send(AccountPhoneLinkContract.linkPath, fields: fields, token: token, confirming: false)
    }

    public func confirm(_ ticket: AccountPhoneLinkTicket, token: String) async -> AccountPhoneLinkReply {
        guard let value = ticket.take() else { return .failed(.ticketExpired) }
        return await send(AccountPhoneLinkContract.confirmPath, fields: [("linkTicket", value)], token: token, confirming: true)
    }

    public func account(for result: LoginResult) async -> Account? {
        let known = ["player", "club", "merchant"].contains(result.account.role) ? result.account.role : nil
        guard let account = try? await auth.currentAccount(token: result.token, loginFallbackRole: known),
              account.id == result.account.id else { return nil }
        return account
    }

    /// Only an 11-digit mainland number can be linked. A `+1` number is a valid sign-in, not a valid link.
    nonisolated static func mainlandPhone(_ raw: String) throws -> String {
        let phone = try AuthChannelInput.phone(raw)
        guard !phone.hasPrefix("+") else { throw AuthChannelError.invalidPhone }
        return phone
    }

    nonisolated static func request(baseURL: URL, path: String, fields: [(String, String)], token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.unauthorized }
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = try fields.map { name, value -> String in
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) else { throw APIError.invalidRequest }
            return "\(name)=\(encoded)"
        }.joined(separator: "&")
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.httpBody = Data(body.utf8)
        return request
    }

    private func send(_ path: String, fields: [(String, String)], token: String, confirming: Bool) async -> AccountPhoneLinkReply {
        let request: URLRequest
        do { request = try Self.request(baseURL: configuration.baseURL, path: path, fields: fields, token: token) }
        catch APIError.unauthorized { return .failed(.signInExpired) }
        catch { return .failed(.refused) }
        do {
            let (data, status) = try await transport.send(request)
            return Self.reply(data: data, status: status, confirming: confirming)
        } catch {
            // The route gate refuses before anything is sent: this build may not call the route.
            if case .notConfigured? = error as? APIError { return .failed(.disabled) }
            if OfflineIdempotentWriteQueue.isPreSendUnreachable(error) { return .failed(.network) }
            return .failed(confirming ? .replyLost : .network)
        }
    }

    private struct Envelope: Decodable {
        let code: Int
        let errorCode: String?
        let result: String?
        let nextStep: String?
        let linkTicket: String?
        let reviewOpen: Bool?
        let token: String?
        let data: Account?

        private enum CodingKeys: String, CodingKey { case code, errorCode, result, nextStep, linkTicket, reviewOpen, token, data }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            code = try c.decode(Int.self, forKey: .code)
            errorCode = try? c.decode(String.self, forKey: .errorCode)
            result = try? c.decode(String.self, forKey: .result)
            nextStep = try? c.decode(String.self, forKey: .nextStep)
            linkTicket = try? c.decode(String.self, forKey: .linkTicket)
            reviewOpen = try? c.decode(Bool.self, forKey: .reviewOpen)
            token = try? c.decode(String.self, forKey: .token)
            data = try? c.decode(Account.self, forKey: .data)
        }
    }

    /// `confirming`: an answer that cannot be read leaves the outcome open, so it counts as lost.
    @MainActor
    static func reply(data: Data, status: Int, confirming: Bool) -> AccountPhoneLinkReply {
        let unreadable = AccountPhoneLinkFailure.unreadable(confirming: confirming)
        if status == 401 { return .failed(.signInExpired) }
        if status == 429 { return .failed(.rateLimited) }
        guard (200..<300).contains(status), let body = try? JSONDecoder().decode(Envelope.self, from: data) else {
            return .failed(unreadable)
        }
        if body.code == 200 {
            if body.result == "ALREADY_LINKED" { return .alreadyLinked }
            // LINKED and JOINED end the old sign-in, so an answer without a usable new one cannot be called a success.
            guard let token = body.token, AuthRequestBuilder.isValidToken(token), let account = body.data, account.id > 0 else {
                return .failed(unreadable)
            }
            switch body.result {
            case "LINKED": return .linked(LoginResult(token: token, account: account))
            case "JOINED": return .joined(LoginResult(token: token, account: account))
            default: return .failed(unreadable)
            }
        }
        if body.code == 401 { return .failed(.signInExpired) }
        if body.code == 429 { return .failed(.rateLimited) }
        switch body.errorCode {
        case "ACCOUNT_LINK_DISABLED": return .failed(.disabled)
        case "ACCOUNT_LINK_PHONE_INVALID": return .failed(.invalidPhone)
        case "ACCOUNT_LINK_CODE_INVALID": return .failed(.wrongCode)
        case "ACCOUNT_LINK_CONFIRM_REQUIRED":
            guard body.nextStep == "CONFIRM", let ticket = AccountPhoneLinkTicket(body.linkTicket) else { return .failed(.refused) }
            return .confirmNeeded(ticket)
        case "ACCOUNT_LINK_TICKET_INVALID": return .failed(.ticketExpired)
        case "ACCOUNT_LINK_REVIEW_REQUIRED": return .supportNeeded(reviewOpen: body.reviewOpen == true)
        case "ACCOUNT_LINK_IDENTIFIER_CONFLICT", "ACCOUNT_LINK_ACCOUNT_UNAVAILABLE": return .supportNeeded(reviewOpen: false)
        case "ACCOUNT_LINK_BUSY": return .failed(.busy)
        default: return .failed(.refused)
        }
    }
}

private extension AccountPhoneLinkFailure {
    static func unreadable(confirming: Bool) -> AccountPhoneLinkFailure { confirming ? .replyLost : .network }
}

/// The only form in which this flow hands a number to a screen, apart from the order's own phone.
public enum AccountPhoneMask {
    /// 138****8001, or nil when it is not an 11-digit mainland number.
    public static func text(_ phone: String) -> String? {
        guard phone.utf8.count == 11, phone.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }
}
