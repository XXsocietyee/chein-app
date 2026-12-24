import Foundation

/// QA-412. The server refuses a photo at a checked photo stop until the member has a current separate agreement
/// `photo_model_processing` / `object_photo` (ConsentGuard.requireCurrentAgreement, called by PhotoCheckIntentService
/// and PhotoCheckVisionService; refusal code 400 with `data.reason` PHOTO_MODEL_CONSENT_REQUIRED). The server checks
/// it at the submit (SUBMIT_PHOTO_CHECK), but the app asks before the upload (mini-program
/// `_ensurePhotoConsent(...).then(upload)`): a player who refuses has not sent us the photo.
public enum PhotoCheckPolicy {
    public static let checkAction = "SUBMIT_PHOTO_CHECK"
    public static let consentRequiredReason = "PHOTO_MODEL_CONSENT_REQUIRED"

    /// The one switch for the AI photo check: off in every market in 1.0. The agreement code stays; changing this
    /// one line is enough to open it again.
    public static let modelCheckEnabled = false
    /// The one rule for the AI photo check: the switch and the player's market. Everything that asks, uploads or
    /// submits a photo for checking reads this. `enabled` exists for tests only.
    public static func allowsModelCheck(market: RegionalMarket?, enabled: Bool = modelCheckEnabled) -> Bool {
        enabled && market == .china
    }
    /// The separate agreement is asked exactly where the model check runs.
    public static func asksForModelAgreement(market: RegionalMarket?, enabled: Bool = modelCheckEnabled) -> Bool {
        allowsModelCheck(market: market, enabled: enabled)
    }
    /// The same rule with the server's own answer for this stop (`photoCheck.agreementRequired`, chengyin #532).
    /// Both must allow it: the player's market (rule B) and the server (by the place of the route). Missing (an older
    /// server) means ask; false means no AI check runs at this stop, so no question. The field never switches the
    /// check on where the market has none.
    public static func asksForModelAgreement(market: RegionalMarket?, agreementRequired: Bool?,
                                             enabled: Bool = modelCheckEnabled) -> Bool {
        asksForModelAgreement(market: market, enabled: enabled) && agreementRequired != false
    }
    /// `photoCheck.agreementRequired` on the stop's segment: true / false, nil when the server does not send it.
    public static func agreementRequired(segment: PlayWireValue) -> Bool? { segment["agreementRequired"].bool }
    /// The server recorded the photo without a model check (verdict RECORDED, or `photoVerified` not true on a
    /// recorded pass): never shown as checked.
    public static func recordedWithoutCheck(segment: PlayWireValue) -> Bool {
        segment["passed"].bool == true && segment["verdict"].text == "RECORDED" && segment["photoVerified"].bool != true
    }

    /// Only a checked stop sends the photo to a model. A record-only stop (mode RECORD) writes SUBMIT_PHOTO_RECORD
    /// and no model sees it, so it is never asked (QA-412 D).
    public static func sendsPhotoToModel(action: String, mode: String?) -> Bool {
        action == checkAction && !isRecordOnly(mode: mode)
    }
    public static func isRecordOnly(mode: String?) -> Bool { (mode ?? "").uppercased() == "RECORD" }
}

/// `api/play/advanced/action` answered PHOTO_MODEL_CONSENT_REQUIRED. The coordinator turns it back into the ordinary
/// rejection after noting which photo it was for.
public struct PlayPhotoModelConsentRefusal: Error, Equatable, Sendable {
    public let code: Int
    public let message: String?
    /// `data.intentNotExecuted`: the server proved the photo intent was never prepared (no side effect).
    public let notExecuted: Bool
    public init(code: Int, message: String?, notExecuted: Bool = false) {
        self.code = code; self.message = message; self.notExecuted = notExecuted
    }
}

/// The photo the server refused for a missing agreement, at the stop state it was sent for.
public struct PlayPhotoModelConsentRefused: Equatable, Sendable {
    public let sessionID: Int
    public let version: Int
    /// Idempotency key of the refused request (the durable path keeps that exact request for an exact replay).
    public let key: String
    public let imageURL: String?
    /// The server proved nothing ran for this request (`data.intentNotExecuted`).
    public let notExecuted: Bool
    /// Once per stop state: a second refusal at the same state never leads to a further automatic resubmit.
    public var stateKey: String { "\(sessionID):\(version)" }
    public init(sessionID: Int, version: Int, key: String, imageURL: String?, notExecuted: Bool = false) {
        self.sessionID = sessionID; self.version = version; self.key = key; self.imageURL = imageURL; self.notExecuted = notExecuted
    }
}

/// Reads and saves the photo agreement for the signed-in account. The app's implementation is
/// `AccountCompliancePhotoModelConsent` (the existing `AccountComplianceService`); tests inject a fake.
@MainActor public protocol PhotoModelConsentRecording: AnyObject {
    /// The account the next read or write is for; nil when signed out.
    var accountID: Int? { get }
    /// True only when the server's latest row is AGREE. Throws when it cannot be read.
    func hasAgreement() async throws -> Bool
    /// Saves AGREE and returns only after the server confirmed it. An earlier answer that was lost is reconciled,
    /// never sent as a second agreement.
    func recordAgreement() async throws
}

/// Mini-program `requestSeparateConsent('photo', current)` plus `pages/play/index.js` `_ensurePhotoConsent`, without
/// any view. One instance per app session; it remembers an agreement for one account only.
@MainActor public final class PhotoModelConsentGate {
    public struct Ticket: Equatable, Sendable {
        let id: UUID
        public let accountID: Int
    }
    public enum Start: Equatable, Sendable {
        /// The server already has the agreement for this account (or this session saved it): submit.
        case proceed
        /// Show the question; answer it with `finish`.
        case ask(Ticket)
        /// No AI photo check in this market: never ask, never submit a photo for checking.
        case noModelCheck
        case signedOut
    }
    public enum Finish: Equatable, Sendable {
        /// AGREE is confirmed by the server and the page is still the same: submit now.
        case proceed
        /// 拒绝: nothing is recorded and nothing is sent.
        case declined
        /// Account or page changed while asking (or after saving): nothing is submitted.
        case reconfirm
        /// The save failed or was not confirmed: nothing is submitted.
        case failed
    }

    private let market: () -> RegionalMarket?
    private let currentRecorder: () -> (any PhotoModelConsentRecording)?
    private var agreedAccountID: Int?
    private var openTicket: Ticket?
    private var retriedStates: Set<String> = []
    /// Set by `forget` (the server refused a photo for a missing agreement): the latest row is not trusted again
    /// until a new 单独同意 is saved, so a later tap still asks instead of skipping on an old AGREE row.
    private var latestDistrusted = false

    private let modelCheckEnabled: Bool
    /// `modelCheckEnabled` defaults to the real rule (`PhotoCheckPolicy.modelCheckEnabled`); tests switch it on to
    /// exercise the agreement code.
    public init(market: @escaping () -> RegionalMarket?, recorder: @escaping () -> (any PhotoModelConsentRecording)?,
                modelCheckEnabled: Bool = PhotoCheckPolicy.modelCheckEnabled) {
        self.market = market; currentRecorder = recorder; self.modelCheckEnabled = modelCheckEnabled
    }

    public var allowsModelCheck: Bool { PhotoCheckPolicy.allowsModelCheck(market: market(), enabled: modelCheckEnabled) }

    /// Called when the player taps send on a checked photo stop, never when a page opens. The market is read now,
    /// at the tap. `agreementRequired` is the stop's server field (nil when absent). `askAgain` (after the server's
    /// PHOTO_MODEL_CONSENT_REQUIRED) skips the memory, the latest read and the field: the server already said no.
    public func begin(agreementRequired: Bool? = nil, askAgain: Bool = false) async -> Start {
        let playerMarket = market()
        guard PhotoCheckPolicy.allowsModelCheck(market: playerMarket, enabled: modelCheckEnabled) else { return .noModelCheck }
        if !askAgain, !PhotoCheckPolicy.asksForModelAgreement(market: playerMarket, agreementRequired: agreementRequired,
                                                              enabled: modelCheckEnabled) {
            return .proceed   // the server says no AI check runs at this stop: the photo is only recorded
        }
        guard let recorder = currentRecorder(), let account = recorder.accountID, account > 0 else { return .signedOut }
        if askAgain || latestDistrusted {
            agreedAccountID = nil
            let ticket = Ticket(id: UUID(), accountID: account)
            openTicket = ticket
            return .ask(ticket)
        }
        if agreedAccountID == account { return .proceed }
        // Another account is always asked again.
        agreedAccountID = nil
        // A failed read asks rather than skips.
        let agreed = (try? await recorder.hasAgreement()) == true
        guard currentRecorder()?.accountID == account else { return .signedOut }
        if agreed { agreedAccountID = account; return .proceed }
        let ticket = Ticket(id: UUID(), accountID: account)
        openTicket = ticket
        return .ask(ticket)
    }

    /// The player's answer. `pageStillCurrent` is read before the save and again after it.
    public func finish(_ ticket: Ticket, answer: SeparateConsentFeature.Answer, pageStillCurrent: @MainActor () -> Bool) async -> Finish {
        guard openTicket == ticket else { return .reconfirm }
        openTicket = nil
        let recorder = currentRecorder()
        let owner = recorder?.accountID == ticket.accountID && pageStillCurrent()
        switch SeparateConsentFeature.decide(accountID: recorder?.accountID, ownerStillCurrent: owner, answer: answer) {
        case .declined: return .declined
        case .reconfirm: return .reconfirm
        case .notCompleted: return .failed
        case .record:
            guard let recorder else { return .reconfirm }
            do { try await recorder.recordAgreement() } catch { return .failed }
            guard currentRecorder()?.accountID == ticket.accountID else { return .reconfirm }
            agreedAccountID = ticket.accountID; latestDistrusted = false
            return pageStillCurrent() ? .proceed : .reconfirm
        }
    }

    /// The question went away without an answer (page closed): nothing is recorded.
    public func abandon(_ ticket: Ticket) { if openTicket == ticket { openTicket = nil } }

    /// The server still answered PHOTO_MODEL_CONSENT_REQUIRED: what was remembered no longer counts.
    public func forget() { agreedAccountID = nil; latestDistrusted = true }

    /// Entry point for withdrawing the agreement from outside play (the Settings switch, QA-419): clears what is
    /// remembered for the current account, so its next checked stop asks again (the latest row is not trusted until
    /// a new 单独同意). Only one account is ever remembered. Sends nothing; the REVOKE itself is
    /// `AccountCompliancePhotoModelConsent.recordWithdrawal()`.
    public func forgetAgreementForCurrentAccount() {
        guard let account = currentRecorder()?.accountID, account > 0 else { return }
        agreedAccountID = nil; latestDistrusted = true
    }

    /// One automatic resubmit per stop state after a new 单独同意. False for any later refusal at the same state.
    public func claimResubmit(_ refused: PlayPhotoModelConsentRefused) -> Bool {
        retriedStates.insert(refused.stateKey).inserted
    }
}

/// `PhotoModelConsentRecording` on the existing compliance client: `latest`, `consent` and `reconcileConsent` on
/// `api/compliance/consents(/latest)`. No second consent client.
@MainActor public final class AccountCompliancePhotoModelConsent: PhotoModelConsentRecording {
    private let context: () -> (AccountComplianceService, ComplianceSession)?
    private static let subject = ComplianceSubject.photoModelProcessing
    public init(context: @escaping () -> (AccountComplianceService, ComplianceSession)?) { self.context = context }

    public var accountID: Int? {
        guard let current = context(), current.1.valid else { return nil }
        return current.1.accountID
    }
    public func hasAgreement() async throws -> Bool {
        guard let current = context() else { throw ComplianceFailure.staleSession }
        // An unsettled earlier write is settled by the save, not counted as an agreement here.
        if try current.0.unresolved(Self.subject.operation, session: current.1) != nil { return false }
        let latest = try await current.0.latest(Self.subject, session: current.1)
        return latest?.matches(Self.subject, event: .agree) == true
    }
    public func recordAgreement() async throws {
        guard let current = context() else { throw ComplianceFailure.staleSession }
        let service = current.0, session = current.1
        if try service.unresolved(Self.subject.operation, session: session) != nil {
            // A lost answer: read the server first. Only when it shows no AGREE is the same request sent again
            // (same request id, which the server keeps once).
            if (try? await service.reconcileConsent(Self.subject, event: .agree, session: session)) != nil { return }
        }
        _ = try await service.consent(Self.subject, event: .agree, requestID: UUID().uuidString.lowercased(), session: session)
    }
    /// Entry point for the Settings switch (QA-419): REVOKE for `photo_model_processing` / `object_photo` on the same
    /// client, confirmed by the server's read-back. Pair it with `PhotoModelConsentGate.forgetAgreementForCurrentAccount()`.
    public func recordWithdrawal() async throws {
        guard let current = context() else { throw ComplianceFailure.staleSession }
        _ = try await current.0.consent(Self.subject, event: .revoke, requestID: UUID().uuidString.lowercased(), session: current.1)
    }
}
