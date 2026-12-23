import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ComplianceFailure: Error, Equatable {
    case unavailable, invalidInput, staleSession, busy, unresolved, readbackMismatch, malformed
    case rejected(String)
}
public struct ComplianceSession: Equatable {
    public let accountID: Int
    public let epoch: UInt64
    public let market: String
    public let namespace: String
    public init(accountID: Int, epoch: UInt64, market: String, namespace: String) {
        self.accountID = accountID; self.epoch = epoch; self.market = market; self.namespace = namespace
    }
    public var valid: Bool { accountID > 0 && ["CN", "US"].contains(market) && !namespace.isEmpty }
    // Epoch fences callbacks; durable operations deliberately survive new authentication epochs.
    public var journalScope: String { "\(namespace)|\(market)|\(accountID)" }
}
public enum ComplianceSubject: Equatable {
    case signup, merchantOnsite(authoritativeMerchantID: Int), roamLocation, homeCityLocation, cancellation
    /// QA-412: the separate agreement for a checked stop photo (mini-program `separate-consent.js` photo).
    case photoModelProcessing
    public var docType: String {
        switch self {
        case .signup: return "activity_host_data_sharing"
        case .merchantOnsite: return "merchant_onsite_data_sharing"
        case .roamLocation, .homeCityLocation: return "privacy_policy"
        case .cancellation: return "account_cancellation_notice"
        case .photoModelProcessing: return SeparateConsentFeature.photo.docType
        }
    }
    public var scene: String {
        switch self {
        case .signup: return "activity_signup"
        case .merchantOnsite: return "merchant_redeem"
        case .roamLocation: return "roam_location"
        case .homeCityLocation: return "home_city_location"
        case .cancellation: return "account_cancel"
        case .photoModelProcessing: return SeparateConsentFeature.photo.scene
        }
    }
    public var scopeID: Int? { if case .merchantOnsite(let id) = self { return id }; return nil }
    public var scopeType: String? { scopeID == nil ? nil : "MERCHANT" }
    public var operation: String { "consent|\(docType)|\(scene)|\(scopeID.map(String.init) ?? "none")" }
    public func fields() throws -> [String: Any] {
        if let id = scopeID, id <= 0 { throw ComplianceFailure.invalidInput }
        var fields: [String: Any] = ["docType": docType, "scene": scene]
        if let id = scopeID { fields["scopeId"] = id; fields["scopeType"] = "MERCHANT" }
        // The version shown on this phone. The other documents send none.
        if isLocationScene { fields["docVersion"] = UsageConsentDocument.privacyPolicy.currentVersion }
        return fields
    }
}
public enum ComplianceEvent: String { case agree = "AGREE", revoke = "REVOKE" }
public struct ComplianceConsent: Decodable, Equatable {
    public let docType: String
    public let docVersion: String?
    public let scene: String?
    public let scopeType: String?
    public let scopeId: Int?
    public let eventType: String?
    public let occurredAt: String?
    public func matches(_ subject: ComplianceSubject, event: ComplianceEvent) -> Bool {
        docType == subject.docType && scene == subject.scene && scopeType == subject.scopeType && scopeId == subject.scopeID && eventType == event.rawValue
    }
}
public struct ComplianceDeregistration: Decodable, Equatable {
    public let status: String
    public let blockers: [String]
    public let executeAfter: String?
    /// Precheck only. Absent keeps the established SMS contract; the backend sends it for every precheck.
    public let verificationMethod: String?
    public let impact: AccountDeregistrationImpact?
    public var eligible: Bool { status == "ELIGIBLE" }
    public var blocked: Bool { status == "BLOCKED" }
    /// Current server state only, not a receipt attributing cancellation to a request ID.
    /// The backend returns CANCELLED; NORMAL means no application exists.
    public var cancellationConfirmed: Bool { status == "CANCELLED" }
    public var completed: Bool { status == "COMPLETED" }
    /// PENDING is the application state. The legacy WAITING state is pending only while it carries the
    /// server's executeAfter date; COMPLETED, CANCELLED and unknown states can retain executeAfter and
    /// must never expose a cancellation action.
    public var pending: Bool { status == "PENDING" || legacyPendingOverride || (status == "WAITING" && Self.isServerDate(executeAfter)) }
    /// Set only by the legacy (no original client) merchant-scoped service path, never by decoding.
    var legacyPendingOverride: Bool = false
    static func isServerDate(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        let full = ISO8601DateFormatter(); full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter(); plain.formatOptions = [.withInternetDateTime]
        return full.date(from: value) != nil || plain.date(from: value) != nil
    }
    public var startable: Bool { Self.startable.contains(status) }
    static let startable: Set<String> = ["NORMAL", "CANCELLED", "FAILED"]
    /// iOS verifies by SMS (phone accounts) or a fresh Sign in with Apple (APPLE, accounts with no phone).
    /// WECHAT reconfirmation needs a fresh mini-program wx.login code bound to the account's mini-program
    /// openid (backend `jscode2session`), which a native app cannot produce.
    public var verificationAvailableOnThisDevice: Bool { verificationMethod == nil || verificationMethod == "SMS" || verificationMethod == "APPLE" }
    public var verifiesWithApple: Bool { verificationMethod == "APPLE" }
    /// st-wechat-reconfirm: WeChat app reconfirmation while signed in (`wxcode`). Contract lane only.
    public var verifiesWithWeChatApp: Bool { verificationMethod == "WECHAT_APP" }
    enum CodingKeys: String, CodingKey { case status, blockers, executeAfter, verificationMethod, impact }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Missing status is unknown, never guessed NORMAL/eligible.
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "UNKNOWN"
        blockers = try c.decodeIfPresent([String].self, forKey: .blockers) ?? []
        executeAfter = try c.decodeIfPresent(String.self, forKey: .executeAfter)
        impact = try c.decodeIfPresent(AccountDeregistrationImpact.self, forKey: .impact)
        // A present but malformed method is never treated as the usable legacy SMS path.
        if c.contains(.verificationMethod), (try? c.decodeNil(forKey: .verificationMethod)) != true {
            verificationMethod = (try? c.decode(String.self, forKey: .verificationMethod)) ?? "UNKNOWN"
        } else { verificationMethod = nil }
    }
}
public enum ComplianceMarketingChannel: String, CaseIterable { case inApp = "IN_APP", coupon = "COUPON" }
public struct ComplianceMarketingConsent: Equatable, Identifiable {
    public let merchantRowId: Int
    public let merchantOwnerMemberId: Int
    public let merchantName: String?
    /// Raw `merchantLogo` from `GET /api/merchant/crm/marketing-consents`. A missing or blank key is "".
    public let merchantLogo: String
    public let inAppOptedIn: Bool
    public let couponOptedIn: Bool
    public var id: String { "\(merchantRowId)|\(merchantOwnerMemberId)" }
    public func value(_ channel: ComplianceMarketingChannel) -> Bool { channel == .inApp ? inAppOptedIn : couponOptedIn }
    public var valid: Bool { merchantRowId > 0 && merchantOwnerMemberId > 0 }
    public func operation(_ channel: ComplianceMarketingChannel) -> String { "marketing|\(id)|\(channel.rawValue)" }
    public init(merchantRowId: Int, merchantOwnerMemberId: Int, merchantName: String?, merchantLogo: String = "", inAppOptedIn: Bool, couponOptedIn: Bool) {
        self.merchantRowId = merchantRowId
        self.merchantOwnerMemberId = merchantOwnerMemberId
        self.merchantName = merchantName
        self.merchantLogo = merchantLogo
        self.inAppOptedIn = inAppOptedIn
        self.couponOptedIn = couponOptedIn
    }
}

extension ComplianceMarketingConsent: Decodable {
    enum CodingKeys: String, CodingKey {
        case merchantRowId, merchantOwnerMemberId, merchantName, merchantLogo, inAppOptedIn, couponOptedIn
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        merchantRowId = try values.decode(Int.self, forKey: .merchantRowId)
        merchantOwnerMemberId = try values.decode(Int.self, forKey: .merchantOwnerMemberId)
        merchantName = try values.decodeIfPresent(String.self, forKey: .merchantName)
        merchantLogo = (try values.decodeIfPresent(String.self, forKey: .merchantLogo) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        inAppOptedIn = try values.decode(Bool.self, forKey: .inAppOptedIn)
        couponOptedIn = try values.decode(Bool.self, forKey: .couponOptedIn)
    }
}

/// `POST /api/user/info` `{ member_id }` phone used by the deregister SMS step.
public struct DeregistrationBoundPhone: Equatable {
    public let phone: String
    public var tail: String { String(phone.suffix(4)) }
    /// pages/deregister scene: `验证码已发送至尾号 {{phoneMasked}} 的手机号`.
    public var sentNotice: String { "验证码已发送至尾号 \(tail) 的手机号" }
    public static let missingMessage = "请先绑定手机号后再获取验证码"
    public init(phone: String) { self.phone = phone }
}
/// P0-6 (App Store 5.1.1(v)): a fresh Sign in with Apple re-authentication for an account with no bound phone.
/// Sent to `POST /api/user/deregister/apply` as `identityToken` (+ optional `authorizationCode`); the backend
/// verifies it like `/api/login/apple` and requires its `sub` to equal the account's appleId. In memory only.
public struct DeregistrationAppleProof: Equatable {
    public let identityToken: String
    public let authorizationCode: String?
    /// st-account-delete: the one-time `rawNonce` whose SHA-256 went into this Apple request. Apply needs it;
    /// a proof without it never leaves the phone (`AccountDeleteApplyForm`). In memory only, never logged.
    public let rawNonce: String?
    /// Apple identity tokens are JWTs well under this size; anything larger is not a credential.
    static let maximumLength = 8192
    static func validToken(_ token: String) -> Bool {
        !token.isEmpty && token.utf8.count <= maximumLength && token == token.trimmingCharacters(in: .whitespacesAndNewlines)
            && token.split(separator: ".", omittingEmptySubsequences: false).count == 3
    }
    public init?(identityToken: String, authorizationCode: String?, rawNonce: String? = nil) {
        let token = identityToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, token.utf8.count <= Self.maximumLength,
              token.split(separator: ".", omittingEmptySubsequences: false).count == 3 else { return nil }
        if let rawNonce { guard AccountDeleteAppleNonce.isRawNonce(rawNonce) else { return nil } }
        self.rawNonce = rawNonce
        let code = authorizationCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.identityToken = token
        if let code, !code.isEmpty, code.utf8.count <= Self.maximumLength { self.authorizationCode = code } else { self.authorizationCode = nil }
    }
}
/// A review is bound to the account/session and authoritative load that the user saw.
public struct ComplianceMarketingReview: Equatable {
    public let row: ComplianceMarketingConsent
    public let channel: ComplianceMarketingChannel
    public let optedIn: Bool
    let session: ComplianceSession
    let revision: UUID
    let issuance: UUID?
}
/// Original request history is distinct from a separate latest consent-list projection.
public struct ComplianceMarketingSnapshot {
    public let rows: [ComplianceMarketingConsent]
    public let unresolvedOperations: Set<String>
    public let reconciledCurrentState: Bool
    public let originalResults: [MerchantMarketingConsentOriginalReceipt]
    public let currentAvailable: Bool
    public init(rows:[ComplianceMarketingConsent],unresolvedOperations:Set<String>,reconciledCurrentState:Bool,
                originalResults:[MerchantMarketingConsentOriginalReceipt]=[],currentAvailable:Bool=true){
        self.rows=rows;self.unresolvedOperations=unresolvedOperations;self.reconciledCurrentState=reconciledCurrentState
        self.originalResults=originalResults;self.currentAvailable=currentAvailable
    }
}
/// Only operation metadata is stored: never tokens, phone, SMS, legal document text or responses.
public struct CompliancePendingOperation: Codable, Equatable {
    public let scope: String
    public let operation: String
    public let requestID: String
    public let epoch: UInt64
    /// Missing original target or realm in old marketing rows stays UNKNOWN.
    public let marketingOptedIn: Bool?
    public let marketingRealm: String?
    /// Absent in old journals: never guess a realm, original protocol or impact revision.
    public let deregistrationRealm: String?
    public let deregistrationOriginalVersion: Int?
    public let deregistrationImpactRevision: String?
    public init(scope: String, operation: String, requestID: String, epoch: UInt64,
                marketingOptedIn: Bool? = nil, marketingRealm: String? = nil,
                deregistrationRealm: String? = nil, deregistrationOriginalVersion: Int? = nil,
                deregistrationImpactRevision: String? = nil) {
        self.scope = scope; self.operation = operation; self.requestID = requestID; self.epoch = epoch
        self.marketingOptedIn = marketingOptedIn; self.marketingRealm = marketingRealm
        self.deregistrationRealm = deregistrationRealm; self.deregistrationOriginalVersion = deregistrationOriginalVersion
        self.deregistrationImpactRevision = deregistrationImpactRevision
    }
}
@MainActor public protocol ComplianceJournaling: AnyObject {
    var isDurable: Bool { get }
    func pending(scope: String, operation: String) throws -> CompliancePendingOperation?
    func marketingPending(scope: String) throws -> [CompliancePendingOperation]
    func begin(_ operation: CompliancePendingOperation) throws
    func resolve(scope: String, operation: String) throws
    /// Durable mark that `apply` was handed to the transport. Absent on in-memory journals.
    func noteDeregistrationApplyDispatched(scope: String, requestID: String) throws
    func deregistrationApplyWasDispatched(scope: String, requestID: String) throws -> Bool
}
extension ComplianceJournaling {
    public var isDurable: Bool { false }
    public func marketingPending(scope: String) throws -> [CompliancePendingOperation] { throw ComplianceFailure.unavailable }
    public func noteDeregistrationApplyDispatched(scope: String, requestID: String) throws {}
    public func deregistrationApplyWasDispatched(scope: String, requestID: String) throws -> Bool { false }
}
/// Atomic durable journal. A corrupt/unreadable file fails closed; never silently resets locks.
@MainActor public final class ComplianceFileJournal: ComplianceJournaling {
    public let isDurable = true
    private let url: URL
    public init(url: URL) { self.url = url }
    private func read() throws -> [CompliancePendingOperation] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try JSONDecoder().decode([CompliancePendingOperation].self, from: Data(contentsOf: url))
    }
    private func write(_ rows: [CompliancePendingOperation]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if os(iOS)
        try JSONEncoder().encode(rows).write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(rows).write(to: url, options: .atomic)
        #endif
    }
    public func pending(scope: String, operation: String) throws -> CompliancePendingOperation? {
        let rows = try read().filter { $0.scope == scope && $0.operation == operation }
        guard rows.count <= 1 else { throw ComplianceFailure.malformed }
        return rows.first
    }
    public func marketingPending(scope: String) throws -> [CompliancePendingOperation] {
        let rows = try read().filter { $0.scope == scope && $0.operation.hasPrefix("marketing|") }
        guard Set(rows.map(\.operation)).count == rows.count else { throw ComplianceFailure.malformed }
        return rows
    }
    public func begin(_ operation: CompliancePendingOperation) throws {
        var rows = try read()
        guard !rows.contains(where: { $0.scope == operation.scope && $0.operation == operation.operation }) else { throw ComplianceFailure.unresolved }
        rows.append(operation); try write(rows)
    }
    public func resolve(scope: String, operation: String) throws { try write(read().filter { !($0.scope == scope && $0.operation == operation) }) }
    /// Sibling of the operation journal. A crash after this write and before the response
    /// is the lost-apply case: recovery may read status, and must not POST apply again.
    public func noteDeregistrationApplyDispatched(scope: String, requestID: String) throws {
        guard AccountDeregistrationOriginalClient.validUUID(requestID), !scope.isEmpty else { throw ComplianceFailure.invalidInput }
        var rows = try readDispatches()
        let note = DeregistrationApplyDispatch(scope: scope, requestID: requestID)
        guard !rows.contains(note) else { return }
        rows.append(note)
        try FileManager.default.createDirectory(at: dispatchURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if os(iOS)
        try JSONEncoder().encode(rows).write(to: dispatchURL, options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(rows).write(to: dispatchURL, options: .atomic)
        #endif
    }
    public func deregistrationApplyWasDispatched(scope: String, requestID: String) throws -> Bool {
        try readDispatches().contains(DeregistrationApplyDispatch(scope: scope, requestID: requestID))
    }
    private var dispatchURL: URL { url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".apply-dispatch") }
    private func readDispatches() throws -> [DeregistrationApplyDispatch] {
        guard FileManager.default.fileExists(atPath: dispatchURL.path) else { return [] }
        return try JSONDecoder().decode([DeregistrationApplyDispatch].self, from: Data(contentsOf: dispatchURL))
    }
}

/// Request id handed to `POST api/user/deregister/apply`. Not an acceptance receipt.
private struct DeregistrationApplyDispatch: Codable, Equatable {
    var scope: String
    var requestID: String
}

// MARK: - st-account-delete

/// st-account-delete (App Store 5.1.1(v)): which proof the delete page can send and exactly which form
/// fields `POST /api/user/deregister/apply` may carry. Pure rules, no I/O, nothing stored or logged.
public enum AccountDeleteProofMethod: String, CaseIterable, Sendable {
    case sms = "SMS"
    /// WeChat app sign-in code (`wxcode`). Not the mini-program `WECHAT` code, which a native app cannot make.
    case wechatApp = "WECHAT_APP"
    case apple = "APPLE"

    /// What every phone can do: SMS and Sign in with Apple.
    public static let thisPhone: Set<AccountDeleteProofMethod> = [.sms, .apple]

    /// st-wechat-reconfirm: `.wechatApp` joins only when WeChat is installed and the SDK is configured
    /// (`AccountDeleteWeChatReconfirm.isAvailable`). Otherwise WECHAT_APP is not offered and the one-line fallback stays.
    public static func thisPhone(weChatAppReady: Bool) -> Set<AccountDeleteProofMethod> {
        weChatAppReady ? thisPhone.union([.wechatApp]) : thisPhone
    }

    /// Server order, de-duplicated, filtered to what this phone can do. `availableMethods` wins when the
    /// server sends it as a list; otherwise the single `verificationMethod` (absent = SMS, the old contract).
    /// A malformed list (not an array of strings) offers nothing rather than guessing.
    public static func offered(availableMethods: Any?, verificationMethod: Any?,
                               phoneCan: Set<AccountDeleteProofMethod> = thisPhone) -> [AccountDeleteProofMethod] {
        let raw: [String]
        if let list = availableMethods, !(list is NSNull) {
            guard let strings = list as? [String] else { return [] }
            raw = strings
        } else if verificationMethod == nil || verificationMethod is NSNull {
            raw = ["SMS"]
        } else if let single = verificationMethod as? String {
            raw = [single]
        } else {
            return []
        }
        var seen = Set<AccountDeleteProofMethod>()
        return raw.compactMap { AccountDeleteProofMethod(rawValue: $0) }
            .filter { phoneCan.contains($0) && seen.insert($0).inserted }
    }
}

/// st-wechat-reconfirm: a signed-in member confirms who they are with WeChat, only to delete the account.
/// Each request is tied to its purpose (the adapter's separate entry), the member id and a fresh `state`.
/// A reply with another state, after the member changed or signed out, or after `timeoutNanoseconds` is dropped.
/// One request at a time. Cancel in WeChat returns `.cancelled` (back to the page, no error). Closing the page calls
/// `cancel()`, and a code that arrives after that is dropped. Back in the app with no reply within `returnGrace`
/// (`noteAppActive(true)`) also ends as `.cancelled`, so the button works again; WeChat's own reply arrives as the
/// app opens, so a real reply is not cut off. The code is
/// returned once and is never logged or stored here; any failure needs a new code (and a new requestId).
@MainActor
public final class AccountDeleteWeChatReconfirm {
    public enum Outcome: Equatable {
        case code(String)
        case cancelled
        case failed
    }
    private struct Attempt {
        let id: UUID
        let state: String
        let memberID: Int
        let continuation: CheckedContinuation<Outcome, Never>
    }
    private let adapter: (any WeChatAppDeleteReconfirming)?
    private let member: () -> Int?
    private let timeoutNanoseconds: UInt64
    private var attempt: Attempt?
    private var timeoutTask: Task<Void, Never>?
    private let returnGraceNanoseconds: UInt64
    private var returnGraceTask: Task<Void, Never>?

    public init(adapter: (any WeChatAppDeleteReconfirming)?, member: @escaping () -> Int?,
                // The page's time limit for one WeChat round trip: 120 s, the same as the sign-in coordinator.
                timeoutNanoseconds: UInt64 = 120_000_000_000,
                // Back in the app without a reply: end as cancelled after 5 s.
                returnGraceNanoseconds: UInt64 = 5_000_000_000) {
        self.adapter = adapter; self.member = member; self.timeoutNanoseconds = timeoutNanoseconds
        self.returnGraceNanoseconds = returnGraceNanoseconds
    }

    /// WeChat installed and supported, SDK linked and configured. False: WECHAT_APP is not offered.
    public var isAvailable: Bool { adapter?.isAccountDeleteReconfirmAvailable == true }
    public var isRunning: Bool { attempt != nil }

    public func run(memberID: Int) async -> Outcome {
        guard attempt == nil, let adapter, memberID > 0, member() == memberID, isAvailable else { return .failed }
        let request = WeChatAppAuthorizationRequest(attemptID: UUID(), state: UUID().uuidString + UUID().uuidString)
        return await withCheckedContinuation { (continuation: CheckedContinuation<Outcome, Never>) in
            attempt = Attempt(id: request.attemptID, state: request.state, memberID: memberID, continuation: continuation)
            let limit = timeoutNanoseconds
            timeoutTask = Task { [self] in
                do { try await Task.sleep(nanoseconds: limit) } catch { return }
                finish(request.attemptID, .failed)
            }
            adapter.startAccountDeleteReconfirm(request, memberID: memberID) { [weak self] state, outcome in
                self?.receive(request.attemptID, state: state, outcome: outcome)
            }
        }
    }

    /// The page closed or the session changed: the running request ends as cancelled and its reply is dropped.
    public func cancel() {
        guard let id = attempt?.id else { return }
        finish(id, .cancelled)
    }

    /// The app became active (true) or stopped being active (false) while a request runs. Active with no reply within
    /// the grace time ends the request as `.cancelled`; leaving again (going to WeChat) stops that clock.
    public func noteAppActive(_ active: Bool) {
        returnGraceTask?.cancel(); returnGraceTask = nil
        guard active, let id = attempt?.id else { return }
        let grace = returnGraceNanoseconds
        returnGraceTask = Task { [self] in
            do { try await Task.sleep(nanoseconds: grace) } catch { return }
            finish(id, .cancelled)
        }
    }

    private func receive(_ id: UUID, state: String?, outcome: WeChatAppAuthorizationOutcome) {
        // A reply for an earlier, finished or timed-out request is dropped.
        guard let current = attempt, current.id == id else { return }
        // The member changed or signed out while WeChat was open.
        guard member() == current.memberID else { finish(id, .failed); return }
        switch outcome {
        case .code(let code):
            guard state == current.state else { finish(id, .failed); return }
            finish(id, .code(code))
        case .cancelled:
            finish(id, state == current.state ? .cancelled : .failed)
        case .denied, .unavailable, .launchFailed:
            finish(id, .failed)
        }
    }

    private func finish(_ id: UUID, _ outcome: Outcome) {
        guard let current = attempt, current.id == id else { return }
        attempt = nil
        timeoutTask?.cancel(); timeoutTask = nil
        returnGraceTask?.cancel(); returnGraceTask = nil
        adapter?.cancel(attemptID: id)
        current.continuation.resume(returning: outcome)
    }
}

/// The exact field sets the app may send to `api/user/deregister/apply`:
/// - `requestId` + `smscode`
/// - `requestId` + `wxcode`
/// - `requestId` + `identityToken` + `rawNonce` (+ `authorizationCode`)
/// Each may also carry `method`, only when it names that same proof (sent when the precheck had `availableMethods`).
/// Anything else, including two proofs at once, is refused.
public enum AccountDeleteApplyForm {
    public static let maximumRequestIDLength = 64

    public static func accepts(_ fields: [String: String]) -> Bool {
        guard let requestID = fields["requestId"], validRequestID(requestID) else { return false }
        var keys = Set(fields.keys)
        keys.remove("requestId")
        // `method` is optional; when present it must be a known method (checked against the proof below).
        var method: AccountDeleteProofMethod?
        if keys.remove("method") != nil, let raw = fields["method"] {
            guard let known = AccountDeleteProofMethod(rawValue: raw) else { return false }
            method = known
        }
        let proof: AccountDeleteProofMethod
        switch keys {
        case ["smscode"]: proof = .sms
        case ["wxcode"]: proof = .wechatApp
        case ["identityToken", "rawNonce"], ["identityToken", "rawNonce", "authorizationCode"]: proof = .apple
        default: return false
        }
        if let method { guard method == proof else { return false } }
        switch proof {
        case .sms:
            guard let code = fields["smscode"], (try? AuthChannelInput.code(code)) == code else { return false }
        case .wechatApp:
            guard let code = fields["wxcode"], printable(code, max: 4096) else { return false }
        case .apple:
            guard let token = fields["identityToken"], DeregistrationAppleProof.validToken(token),
                  let nonce = fields["rawNonce"], AccountDeleteAppleNonce.isRawNonce(nonce) else { return false }
            if let code = fields["authorizationCode"] { guard printable(code, max: 2048) else { return false } }
        }
        return true
    }

    static func validRequestID(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.count <= maximumRequestIDLength
    }

    static func printable(_ value: String, max: Int) -> Bool {
        !value.isEmpty && value.utf8.count <= max && value.utf8.allSatisfy { $0 > 0x20 && $0 < 0x7f }
    }
}

/// `POST /api/login/apple/nonce` (anonymous): a one-time `rawNonce`. The Apple request gets
/// `nonce = sha256hex(rawNonce)` and apply gets the raw value. Ported from PR #488 (`crit/apple-nonce`,
/// `AppleLoginNonceHash.sha256Hex` and `AuthChannelService.appleLoginNonce`); only the parts the delete page needs.
/// Never logged; held in memory for one attempt only.
public enum AccountDeleteAppleNonce {
    public static let path = "api/login/apple/nonce"

    public static func request(baseURL: URL) throws -> URLRequest {
        var request = try AuthRequestBuilder.makeFormRequest(url: baseURL.appendingPathComponent(path), fields: [:], token: nil)
        // The delete page waits on this; a slow or missing endpoint fails fast and the page offers a retry.
        request.timeoutInterval = 4
        return request
    }

    /// The rawNonce, or nil for anything else (404 on an older backend, refused route, malformed body).
    public static func rawNonce(from data: Data, status: Int) -> String? {
        guard (200..<300).contains(status),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["code"] as? NSNumber)?.intValue == 200,
              let payload = root["data"] as? [String: Any],
              let raw = payload["rawNonce"] as? String, isRawNonce(raw) else { return nil }
        return raw
    }

    /// Backend rawNonce shape: 64 lowercase hex characters.
    public static func isRawNonce(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    #if canImport(CryptoKit)
    /// `ASAuthorizationAppleIDRequest.nonce`: lowercase hex SHA-256 of the UTF-8 rawNonce.
    public static func sha256Hex(_ rawNonce: String) -> String {
        SHA256.hash(data: Data(rawNonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    #endif
}

/// Apply refusals the page treats specially. Read from `errorCode` at the top level or inside `data`.
public enum AccountDeleteRefusal: Equatable {
    /// Any `DEREGISTER_APPLE_*`: new nonce, new Apple request, new requestId.
    case apple
    /// `DEREGISTER_APPLE_WRONG_ACCOUNT`: this Apple ID does not belong to this account.
    case appleWrongAccount
    /// `DEREGISTER_WECHAT_APP_FAILED`: ask again.
    case weChatApp

    public static let wrongAccountKey = "compliance.apple.wrongAccount"
    public static let weChatAppFailedKey = "compliance.wechatApp.failed"
    public static let nonceUnavailableKey = "compliance.apple.nonceUnavailable"

    public static func from(_ body: Data) -> AccountDeleteRefusal? {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        let raw = (root["errorCode"] as? String) ?? ((root["data"] as? [String: Any])?["errorCode"] as? String)
        guard let code = raw?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if code == "DEREGISTER_APPLE_WRONG_ACCOUNT" { return .appleWrongAccount }
        if code.hasPrefix("DEREGISTER_APPLE_") { return .apple }
        if code == "DEREGISTER_WECHAT_APP_FAILED" { return .weChatApp }
        return nil
    }

    /// The localization key the coordinator shows; nil keeps the coordinator's own Apple text.
    public var messageKey: String? {
        switch self {
        case .apple: return nil
        case .appleWrongAccount: return Self.wrongAccountKey
        case .weChatApp: return Self.weChatAppFailedKey
        }
    }
}
