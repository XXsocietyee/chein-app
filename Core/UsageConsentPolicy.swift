import Foundation

/// Mini-program app.js + utils/compliance/usage-consent.js: before sign-in the user sees a
/// privacy gate (暂不同意 / 同意并继续) with an unchecked agreement checkbox. Agreeing stores
/// the document versions locally; declining keeps guest browsing without any sign-in.
/// A version bump makes the stored choice stale, so the gate shows again. A refusal is stored the same way:
/// later launches stay quiet until a document version changes or the person opens the gate by signing in.
public enum UsageConsentDocument: String, CaseIterable, Codable {
    case privacyPolicy = "privacy_policy"
    case userServiceAgreement = "user_service_agreement"

    /// Versions the mini-program stores (cy_usage_choice_v1) and the server whitelists for
    /// scene app_launch. The server remains authoritative and rejects a stale version.
    public var currentVersion: String {
        switch self {
        case .privacyPolicy: return "v2.1"
        case .userServiceAgreement: return "v2.2"
        }
    }
}

public protocol UsageConsentStorage: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Data?, forKey key: String)
}

/// Mini-program privacy page when agree cannot be recorded because the viewer is signed out.
public enum UsageConsentOfflineRecord: Equatable, Sendable {
    public static let signedOutCopy = "已同意，联网后会自动补记同意记录"
    case none
    case owedWhileSignedOut
}

public enum UsageConsentFailure: Error, Equatable {
    /// Mini-program: 请先阅读并勾选用户服务协议
    case agreementNotChecked
}

/// One record per document for scene app_launch, with a request ID that stays
/// stable across relaunches until the server confirms it (uncertain outcomes reuse it).
public struct UsageConsentRecordRequest: Equatable {
    public let accountID: Int
    public let document: UsageConsentDocument
    public let requestID: String
    public let event: ComplianceEvent
    public let scene = "app_launch"
    public var eventType: String { event.rawValue }
    /// The version shown on this phone. An owed record of another version is replaced, so this is always the current one.
    public var docVersion: String { document.currentVersion }
}

public final class UsageConsentPolicy {
    static let choiceKey = "questify.usageConsent.choice.v1"
    static let refusalKey = "questify.usageConsent.refusal.v1"
    /// Changes when a stored agreement is withdrawn while nobody is signed in.
    static let withdrawalKey = "questify.usageConsent.withdrawal.v1"
    /// Per account, by document: the AGREE request ID, `confirmed.` (the ID the server confirmed), `version.` (of that
    /// AGREE), `revoke.` (an owed REVOKE request ID) and `revokeVersion.`; plus the last `withdrawal` taken into account.
    static func pendingKey(accountID: Int) -> String { "questify.usageConsent.pending.v1." + String(accountID) }

    private let storage: UsageConsentStorage
    private let makeRequestID: () -> String
    public init(storage: UsageConsentStorage, makeRequestID: @escaping () -> String = { "consent-" + UUID().uuidString.lowercased() }) {
        self.storage = storage; self.makeRequestID = makeRequestID
    }

    /// True when the versions stored under `key` are exactly the current ones.
    private func matchesCurrentVersions(_ key: String) -> Bool {
        guard let data = storage.data(forKey: key),
              let stored = try? JSONDecoder().decode([String: String].self, from: data) else { return false }
        return UsageConsentDocument.allCases.allSatisfy { stored[$0.rawValue] == $0.currentVersion }
    }

    private func storeCurrentVersions(_ key: String) {
        let versions = Dictionary(uniqueKeysWithValues: UsageConsentDocument.allCases.map { ($0.rawValue, $0.currentVersion) })
        storage.set(try? JSONEncoder().encode(versions), forKey: key)
    }

    /// Granted only when every current document version matches what was agreed.
    public var granted: Bool { matchesCurrentVersions(Self.choiceKey) }

    /// Refused (or withdrawn) for the current document versions. A new version of either document clears it.
    public var refused: Bool { !granted && matchesCurrentVersions(Self.refusalKey) }

    public func agree(agreementChecked: Bool) throws {
        guard agreementChecked else { throw UsageConsentFailure.agreementNotChecked }
        storeCurrentVersions(Self.choiceKey)
        storage.set(nil, forKey: Self.refusalKey)
    }

    /// Mini-program declineUsageConsent removes the stored choice; browsing stays available.
    /// The refused versions are kept on this device, so the launch gate does not ask again. Withdrawing in Settings is the same.
    /// Withdrawing an agreement drops this account's owed AGREE records and owes one REVOKE per document. Without an
    /// account, each account that already has a record here owes it when it is next signed in.
    public func decline(accountID: Int? = nil) {
        if granted {
            if let accountID, accountID > 0 {
                var ledger = settledLedger(accountID: accountID)
                withdraw(&ledger)
                save(ledger, accountID: accountID)
            } else {
                storage.set(Data(makeRequestID().utf8), forKey: Self.withdrawalKey)
            }
        }
        storage.set(nil, forKey: Self.choiceKey)
        storeCurrentVersions(Self.refusalKey)
    }

    /// The next record owed to the server for this account, at most one per document. An owed REVOKE comes before a
    /// newer AGREE, so the server's newest record is the person's last choice. Request IDs are saved before they are
    /// returned; a lost response is retried with the same ID instead of a new record.
    public func pendingRecords(accountID: Int) -> [UsageConsentRecordRequest] {
        guard accountID > 0 else { return [] }
        let ledger = settledLedger(accountID: accountID)
        guard loadLedger(accountID: accountID) == ledger else { return [] }
        let granted = self.granted
        return UsageConsentDocument.allCases.compactMap { document in
            let name = document.rawValue
            if let id = ledger["revoke." + name] {
                return UsageConsentRecordRequest(accountID: accountID, document: document, requestID: id, event: .revoke)
            }
            guard granted, let id = ledger[name], ledger["confirmed." + name] != id else { return nil }
            return UsageConsentRecordRequest(accountID: accountID, document: document, requestID: id, event: .agree)
        }
    }

    /// Only an exact server echo of the same request ID, document, scene, event and current version confirms, and only
    /// while that record is still owed.
    public func confirm(_ request: UsageConsentRecordRequest, echoedRequestID: String?, echoedDocType: String?,
                        echoedScene: String?, echoedEventType: String?, echoedVersion: String?) -> Bool {
        guard echoedRequestID == request.requestID, echoedDocType == request.document.rawValue,
              echoedScene == request.scene, echoedEventType == request.eventType,
              echoedVersion == request.docVersion else { return false }
        var ledger = loadLedger(accountID: request.accountID)
        let name = request.document.rawValue
        switch request.event {
        case .agree:
            guard ledger[name] == request.requestID else { return false }
            ledger["confirmed." + name] = request.requestID
        case .revoke:
            guard ledger["revoke." + name] == request.requestID else { return false }
            ledger["revoke." + name] = nil
            ledger["revokeVersion." + name] = nil
        }
        save(ledger, accountID: request.accountID)
        return true
    }

    /// The server stored this record under another document version, so its request ID is used up: sending it again
    /// returns that old record and never confirms. The record stays owed under a new ID.
    public func renew(_ request: UsageConsentRecordRequest) {
        var ledger = loadLedger(accountID: request.accountID)
        let key = (request.event == .revoke ? "revoke." : "") + request.document.rawValue
        guard ledger[key] == request.requestID else { return }
        ledger[key] = makeRequestID()
        save(ledger, accountID: request.accountID)
    }

    /// Brings the account's records in line with the choice on this device, and saves them when something changed.
    private func settledLedger(accountID: Int) -> [String: String] {
        let stored = loadLedger(accountID: accountID)
        var ledger = stored
        if let data = storage.data(forKey: Self.withdrawalKey) {
            let withdrawal = String(decoding: data, as: UTF8.self)
            if ledger["withdrawal"] != withdrawal {
                withdraw(&ledger)
                ledger["withdrawal"] = withdrawal
            }
        }
        let granted = self.granted
        for document in UsageConsentDocument.allCases {
            let name = document.rawValue, version = document.currentVersion
            if ledger["revoke." + name] != nil, ledger["revokeVersion." + name] != version {
                ledger["revoke." + name] = makeRequestID()
                ledger["revokeVersion." + name] = version
            }
            if ledger[name] != nil, let agreed = ledger["version." + name], agreed != version {
                ledger[name] = nil
                ledger["confirmed." + name] = nil
            }
            if granted {
                if ledger[name] == nil { ledger[name] = makeRequestID() }
                ledger["version." + name] = version
            }
        }
        if ledger != stored { save(ledger, accountID: accountID) }
        return ledger
    }

    /// A REVOKE that is still owed stays the only one: no AGREE after it can have been sent yet.
    private func withdraw(_ ledger: inout [String: String]) {
        for document in UsageConsentDocument.allCases {
            let name = document.rawValue
            guard ledger[name] != nil else { continue }
            ledger[name] = nil
            ledger["confirmed." + name] = nil
            ledger["version." + name] = nil
            if ledger["revoke." + name] == nil {
                ledger["revoke." + name] = makeRequestID()
                ledger["revokeVersion." + name] = document.currentVersion
            }
        }
    }

    private func loadLedger(accountID: Int) -> [String: String] {
        guard let data = storage.data(forKey: Self.pendingKey(accountID: accountID)) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }
    private func save(_ ledger: [String: String], accountID: Int) {
        storage.set(try? JSONEncoder().encode(ledger), forKey: Self.pendingKey(accountID: accountID))
    }
}

/// Decides whether the launch gate is shown. Signed-in restorations are not interrupted;
/// a refusal keeps the gate closed until a document version changes or an explicit sign-in attempt.
public enum UsageConsentGateDecision {
    public static func showAtLaunch(granted: Bool, signedIn: Bool, refused: Bool) -> Bool {
        !granted && !signedIn && !refused
    }
    public static func signInRequiresGate(granted: Bool) -> Bool { !granted }
}

/// pages/privacy/index consent record. The device choice stays on `UsageConsentPolicy`.
/// The roam-location row is read through the existing latest-consent contract.
/// A missing route stays hidden and is not marked live. Unknown numbers are an em dash.
public enum PrivacyProtectionNumberFact: Equatable, Sendable {
    case unknown
    case value(Int)

    public static let unknownDisplay = "—"

    public var literal: Int? {
        if case .value(let number) = self { return number }
        return nil
    }

    public var displayText: String {
        switch self {
        case .unknown: return Self.unknownDisplay
        case .value(let number): return String(number)
        }
    }

    /// A canonical integer, including 0, stays a value. UNKNOWN, blank, and a padded or
    /// fractional token stay unknown. Nothing here substitutes 0.
    public static func parse(_ token: String?) -> PrivacyProtectionNumberFact {
        guard let token else { return .unknown }
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), String(value) == trimmed else { return .unknown }
        return .value(value)
    }
}

public enum PrivacyProtectionPageAccessibility {
    public static let title = "privacy.page.title"
    public static let body = "privacy.page.body"
    public static let guide = "authEntry.privacy.guide"
    public static let agreement = "authEntry.privacy.agreement"
    public static let offlineSignedOut = "usageConsent.offline.signedOut"
    public static let guideUnavailable = "privacy.page.guideUnavailable"
    /// mp-settings r3: MP pages/privacy settled-state controls (首页城市自动定位 · 附近的人 · 漫游定位 · 待审媒体).
    public static let moreSettings = "privacy.page.moreSettings"
    public static let consentStatus = "authEntry.privacy.consentStatus"
    public static let consentGranted = "privacy.page.consentGranted"
    public static let consentMissing = "privacy.page.consentMissing"
    public static let consentWithdrawn = "privacy.page.consentWithdrawn"
    public static let manage = "privacy.page.manage"
    public static let withdrawConsent = "authEntry.privacy.withdrawConsent"
    public static let revoke = "privacy.page.revoke"
    public static let collectionScopeTitle = "privacy.guide.collection_scope.title"
    public static let collectionScopeDetail = "privacy.guide.collection_scope.detail"
    public static let permissionUsageTitle = "privacy.guide.permission_usage.title"
    public static let permissionUsageDetail = "privacy.guide.permission_usage.detail"
    public static let revokeAndDeregisterTitle = "privacy.guide.revoke_and_deregister.title"
    public static let revokeAndDeregisterDetail = "privacy.guide.revoke_and_deregister.detail"
    public static let loading = "privacy.page.state.loading"
    public static let empty = "privacy.page.state.empty"
    public static let error = "privacy.page.state.error"
    public static let unknown = "privacy.page.state.unknown"
    public static let ready = "privacy.page.state.ready"
    public static let summaryItems = "privacy.guide.summaryItems"
}

public struct PrivacyProtectionPageFailure: Equatable, Sendable {
    public let token: String
    public init(token: String) { self.token = token }
}

public struct PrivacyProtectionPageSnapshot: Equatable, Sendable {
    public let deviceAgreementGranted: Bool
    public let serverConsentHidden: Bool
    public let roamLocationEvent: String?
    public let usageRecordHistoryHidden: Bool
    public var showsDeviceWithdrawal: Bool { deviceAgreementGranted }
}

public enum PrivacyProtectionPagePhase: Equatable, Sendable {
    case loading
    case empty
    case error(PrivacyProtectionPageFailure)
    case unknown
    case ready(PrivacyProtectionPageSnapshot)

    public var accessibilityIdentifier: String {
        switch self {
        case .loading: return PrivacyProtectionPageAccessibility.loading
        case .empty: return PrivacyProtectionPageAccessibility.empty
        case .error: return PrivacyProtectionPageAccessibility.error
        case .unknown: return PrivacyProtectionPageAccessibility.unknown
        case .ready: return PrivacyProtectionPageAccessibility.ready
        }
    }
}

@MainActor public protocol PrivacyProtectionLatestConsentReading: AnyObject {
    func latestRoamConsent(session: ComplianceSession) async throws -> ComplianceConsent?
}

extension AccountComplianceService: PrivacyProtectionLatestConsentReading {
    public func latestRoamConsent(session: ComplianceSession) async throws -> ComplianceConsent? {
        try await latest(.roamLocation, session: session)
    }
}

@MainActor public final class PrivacyProtectionPageModel {
    public private(set) var phase: PrivacyProtectionPagePhase = .loading
    public private(set) var serverConsentHidden = true
    private let policy: UsageConsentPolicy
    private let consent: (any PrivacyProtectionLatestConsentReading)?
    private let session: () -> ComplianceSession?
    private var generation: UInt64 = 0
    private var lastConsent: ComplianceConsent?

    public init(policy: UsageConsentPolicy, consent: (any PrivacyProtectionLatestConsentReading)? = nil,
                session: @escaping () -> ComplianceSession? = { nil }) {
        self.policy = policy
        self.consent = consent
        self.session = session
    }

    public var deviceAgreementGranted: Bool { policy.granted }

    /// Usage-record history is hidden while that route is missing. This does not mark it live.
    public static var usageRecordHistoryHidden: Bool {
        ChinaReviewedRouteCapability.mark(for: UsageConsentReadRoute.history) != .liveInProduction
    }

    public static var latestConsentRouteIsLive: Bool {
        ChinaReviewedRouteCapability.mark(for: PlayStoreDayService.consentLatestPath) == .liveInProduction
    }

    public var usageRecordHistoryHidden: Bool { Self.usageRecordHistoryHidden }

    /// Nil while the usage-record route is missing, including when the fact is 0 or unknown.
    public func usageRecordCountText(_ fact: PrivacyProtectionNumberFact) -> String? {
        guard !Self.usageRecordHistoryHidden else { return nil }
        return fact.displayText
    }

    public func reload() async {
        generation &+= 1
        let stamp = generation
        phase = .loading
        guard let consent, let session = session(), session.valid, Self.latestConsentRouteIsLive else {
            apply(consent: nil, serverHidden: true)
            return
        }
        do {
            let latest = try await consent.latestRoamConsent(session: session)
            guard stamp == generation else { return }
            guard !Task.isCancelled, self.session() == session else {
                fail("failed")
                return
            }
            apply(consent: latest, serverHidden: false)
        } catch let error as ComplianceFailure {
            guard stamp == generation else { return }
            if case .unavailable = error {
                apply(consent: nil, serverHidden: true)
            } else {
                fail(Self.token(for: error))
            }
        } catch {
            guard stamp == generation else { return }
            fail("failed")
        }
    }

    /// Local device withdrawal only. This model does not post a consent; `UsageConsentRecorder` sends what is owed.
    public func withdrawDeviceConsent() {
        guard policy.granted else { return }
        policy.decline()
        switch phase {
        case .loading, .error, .unknown:
            return
        case .empty, .ready:
            apply(consent: lastConsent, serverHidden: serverConsentHidden)
        }
    }

    private func apply(consent: ComplianceConsent?, serverHidden: Bool) {
        lastConsent = consent
        serverConsentHidden = serverHidden
        if let consent {
            phase = classify(consent)
            return
        }
        phase = policy.granted ? .ready(snapshot(event: nil, serverHidden: serverHidden)) : .empty
    }

    private func classify(_ consent: ComplianceConsent) -> PrivacyProtectionPagePhase {
        let agreed = consent.matches(.roamLocation, event: .agree)
        let revoked = consent.matches(.roamLocation, event: .revoke)
        guard agreed != revoked, let event = consent.eventType else { return .unknown }
        return .ready(snapshot(event: event, serverHidden: false))
    }

    private func snapshot(event: String?, serverHidden: Bool) -> PrivacyProtectionPageSnapshot {
        .init(deviceAgreementGranted: policy.granted, serverConsentHidden: serverHidden,
              roamLocationEvent: event, usageRecordHistoryHidden: Self.usageRecordHistoryHidden)
    }

    private func fail(_ token: String) {
        lastConsent = nil
        serverConsentHidden = false
        phase = .error(.init(token: token))
    }

    private static func token(for error: ComplianceFailure) -> String {
        guard case .rejected(let message) = error else { return "failed" }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "failed" : trimmed
    }
}

#if DEBUG
public enum PrivacyProtectionPageFixtureData {
    public static let agreed = #"{"docType":"privacy_policy","scene":"roam_location","eventType":"AGREE","docVersion":"v2.1"}"#
    public static let revoked = #"{"docType":"privacy_policy","scene":"roam_location","eventType":"REVOKE","docVersion":"v2.1"}"#
    public static let unknownEvent = #"{"docType":"privacy_policy","scene":"roam_location","eventType":"UNKNOWN"}"#
    public static let unknownCountToken = "UNKNOWN"
    public static let literalZeroCountToken = "0"
    public static let paddedZeroCountToken = "00"
    public static func consent(_ json: String) throws -> ComplianceConsent {
        try JSONDecoder().decode(ComplianceConsent.self, from: Data(json.utf8))
    }
}
#endif
