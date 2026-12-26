import Foundation

public enum ComplianceStep: Equatable { case idle, notice, blocked, verify, verificationUnavailable, review, pending, completed, freshLogin, denied, unknown }
public enum ComplianceRoamCleanup: Equatable { case idle, serverConfirmed, trackingStopped, complete }
/// Server `privacy_policy` / `roam_location` state from the latest row. Unknown until read.
public enum ComplianceRoamConsent: Equatable { case unknown, agreed, notAgreed }
public struct ComplianceState {
    public var step: ComplianceStep = .idle
    public var status: ComplianceDeregistration?
    public var localCancellationConsent: AccountDeregistrationConsentReadState = .unread
    public var originalApplication: AccountDeregistrationOriginalReceipt?
    public var originalApplicationRequestID: String?
    public var marketing: [ComplianceMarketingConsent] = []
    public var marketingUnresolved: Set<String> = []
    public var marketingLoaded = false
    public var marketingCurrentConfirmed = false
    public var marketingOriginalResults: [MerchantMarketingConsentOriginalReceipt] = []
    public var busy = false
    public var smsSent = false
    /// Set after the bound-phone SMS send. Nil until that send succeeds.
    public var smsNotice: String?
    public var error: String?
    public var roamCleanup: ComplianceRoamCleanup = .idle
    public var roamConsent: ComplianceRoamConsent = .unknown
    public init() {}
}
/// Inject existing roam controller/privacy store; ordering is server readback -> stop -> clear.
@MainActor public protocol ComplianceRoamEffects: AnyObject {
    func stopTracking() async throws
    func clearMapPrivacy() async throws
    func invalidateMapPrivacyCaches()
}
/// Original screen and queued intent identity, not an approval or a persisted request.
public struct AccountDeregistrationPresentation: Equatable {
    fileprivate let id = UUID()
    fileprivate let session: ComplianceSession?
    fileprivate let issuance: UUID?
}
public struct AccountDeregistrationIntent {
    fileprivate let generation: UInt64
    fileprivate let session: ComplianceSession
    fileprivate let issuance: UUID?
}
public struct AccountMarketingPresentation: Equatable {
    fileprivate let id = UUID()
    fileprivate let session: ComplianceSession?
    fileprivate let issuance: UUID?
}
public struct AccountMarketingReadIntent {
    fileprivate let generation: UInt64
    fileprivate let session: ComplianceSession
    fileprivate let issuance: UUID?
}
@MainActor public final class AccountComplianceCoordinator {
    public private(set) var state = ComplianceState()
    public var onChange: ((ComplianceState) -> Void)?
    private let service: AccountComplianceService
    private let auth: any AuthChannelServing
    private let effects: any ComplianceRoamEffects
    private let current: () -> ComplianceSession?
    private let invalidateSession: (ComplianceSession) async -> Void
    private var generation: UInt64 = 0
    private var marketingPresentation: AccountMarketingPresentation?
    private var marketingPresentationActive = false
    private var marketingRunning = false
    private var marketingSession: ComplianceSession?
    private var marketingRevision = UUID()
    public var marketingOriginalRevision: UUID? { service.marketingOriginalRevision }
    private var deregistrationPresentation: AccountDeregistrationPresentation?
    private var deregistrationPresentationActive = false
    public var deregistrationOriginalRevision: UUID? { service.deregistrationOriginalRevision }
    /// Source cooling-off clock. Pending stays cancellable after this becomes true; the explanation changes.
    public func coolingOffHasPassed(now: Date) -> Bool {
        DeregistrationStatusRules.executeAfterPassed(state.status?.executeAfter, now: now)
    }
    private var reviewSession: ComplianceSession?
    private var reviewIssuance: UUID?
    private var noticeAccepted = false
    private var requestID = UUID().uuidString.lowercased()
    private var boundSMSSentAt: Date?
    /// MP wave2 3b68bd58: 60 s after a bound-phone code went out, 重新发送 stays disabled. The send time survives a
    /// pause (going to background), so the lock does not depend on `state.smsSent`.
    public func smsResendLocked(at now: Date = Date()) -> Bool {
        guard let sent = boundSMSSentAt else { return false }
        return now.timeIntervalSince(sent) < 60
    }
    private var reviewCode: String? // In memory only; cleared on apply, invalidation and failed SMS.
    /// P0-6: fresh Sign in with Apple proof for an APPLE (no phone) account. In memory only, cleared like reviewCode.
    private var reviewAppleProof: DeregistrationAppleProof?
    /// The verification proof the review step holds: an SMS code after a send, or a fresh Apple proof.
    /// st-wechat-reconfirm: the one-time WeChat code of a signed-in reconfirmation. In memory only, cleared like reviewCode.
    private var reviewWeChatCode: String?
    private var hasReviewProof: Bool { reviewAppleProof != nil || (state.smsSent && reviewCode != nil) }
    /// st-wechat-reconfirm: the contract lane also accepts the WeChat code. The service lane (`apply`) keeps `hasReviewProof`,
    /// so it can never submit with a WeChat code.
    private var hasContractReviewProof: Bool { hasReviewProof || reviewWeChatCode != nil }
    /// The contract lane posts this proof itself; nil outside the review step.
    public var reviewedAppleProof: DeregistrationAppleProof? { state.step == .review ? reviewAppleProof : nil }
    /// st-wechat-reconfirm: the contract lane posts this as the WeChat app code field; nil outside the review step.
    public var reviewedWeChatAppCode: String? { state.step == .review ? reviewWeChatCode : nil }
    private var retainedNPCChatData: NPCChatDataCoordinator?
    /// Dormant: nil keeps NPC log deletion OFF; the service also needs its own endpoint approval.
    public var npcChatLogDeletion: NPCChatLogDeletionService?
    public init(service: AccountComplianceService, auth: any AuthChannelServing, effects: any ComplianceRoamEffects,
                current: @escaping () -> ComplianceSession?, invalidateSession: @escaping (ComplianceSession) async -> Void) {
        self.service = service; self.auth = auth; self.effects = effects; self.current = current; self.invalidateSession = invalidateSession
    }
    public func invalidate() { marketingPresentation = nil; marketingPresentationActive = false; marketingRunning = false; marketingSession = nil; marketingRevision = UUID(); deregistrationPresentation = nil; deregistrationPresentationActive = false; retainedNPCChatData?.invalidate(); retainedNPCChatData = nil; generation &+= 1; state = .init(); noticeAccepted = false; reviewSession = nil; reviewIssuance = nil; reviewCode = nil; reviewAppleProof = nil; reviewWeChatCode = nil; requestID = UUID().uuidString.lowercased(); onChange?(state) }
    /// Signed-out sheet. The screen closes before sign-in; this only selects the step.
    public func noteSignedOut() {
        guard !state.busy else { return }
        state.step = .freshLogin
        state.error = nil
        changed()
    }
    /// The signed-in identity cannot read the cancellation conditions.
    public func noteAccessDenied() {
        guard !state.busy else { return }
        state.step = .denied
        state.error = nil
        changed()
    }
    public func beginDeregistrationPresentation() -> AccountDeregistrationPresentation {
        invalidate()
        let value = AccountDeregistrationPresentation(session: current(), issuance: service.deregistrationOriginalRevision)
        deregistrationPresentation = value; deregistrationPresentationActive = true
        return value
    }
    public func ownsDeregistrationPresentation(_ value: AccountDeregistrationPresentation) -> Bool {
        deregistrationPresentation == value && deregistrationPresentationActive &&
            current() == value.session && service.deregistrationOriginalRevision == value.issuance
    }
    public func pauseDeregistrationPresentation(_ value: AccountDeregistrationPresentation) {
        guard deregistrationPresentation == value else { return }
        invalidate(); deregistrationPresentation = value
    }
    public func resumeDeregistrationPresentation(_ value: AccountDeregistrationPresentation) -> Bool {
        guard deregistrationPresentation == value, current() == value.session,
              service.deregistrationOriginalRevision == value.issuance else { return false }
        deregistrationPresentationActive = true; return true
    }
    public func captureDeregistrationIntent(_ value: AccountDeregistrationPresentation) -> AccountDeregistrationIntent? {
        guard ownsDeregistrationPresentation(value), let session = current(), session.valid else { return nil }
        return AccountDeregistrationIntent(generation: generation, session: session, issuance: service.deregistrationOriginalRevision)
    }
    public func isCurrentDeregistrationIntent(_ intent: AccountDeregistrationIntent) -> Bool {
        !Task.isCancelled && generation == intent.generation && current() == intent.session &&
            service.deregistrationOriginalRevision == intent.issuance
    }
    private func acceptsDeregistrationIntent(_ intent: AccountDeregistrationIntent?) -> Bool {
        !Task.isCancelled && (intent.map(isCurrentDeregistrationIntent) ?? true)
    }
    public func beginMarketingPresentation() -> AccountMarketingPresentation {
        invalidate() // The shared coordinator has one current screen owner, across destinations.
        let value = AccountMarketingPresentation(session: current(), issuance: service.marketingOriginalRevision)
        marketingPresentation = value; marketingPresentationActive = true; return value
    }
    public func ownsMarketingPresentation(_ value: AccountMarketingPresentation) -> Bool {
        marketingPresentation == value && marketingPresentationActive && current() == value.session &&
            service.marketingOriginalRevision == value.issuance
    }
    public func pauseMarketingPresentation(_ value: AccountMarketingPresentation) {
        guard marketingPresentation == value else { return }
        invalidate(); marketingPresentation = value
    }
    public func resumeMarketingPresentation(_ value: AccountMarketingPresentation) -> Bool {
        guard marketingPresentation == value, current() == value.session,
              service.marketingOriginalRevision == value.issuance else { return false }
        marketingPresentationActive = true; return true
    }
    public func captureMarketingRead(_ value: AccountMarketingPresentation) -> AccountMarketingReadIntent? {
        guard ownsMarketingPresentation(value), let session = current(), session.valid else { return nil }
        return AccountMarketingReadIntent(generation: generation, session: session, issuance: service.marketingOriginalRevision)
    }
    public func isCurrentMarketingRead(_ intent: AccountMarketingReadIntent) -> Bool {
        !Task.isCancelled && generation == intent.generation && current() == intent.session &&
            service.marketingOriginalRevision == intent.issuance
    }
    /// Revoking marketing authority must retire its screen without cancelling a new C08 owner.
    public func retireMarketingSource() {
        guard marketingPresentation != nil || marketingRunning || marketingSession != nil else { return }
        invalidate()
    }
    public func makeNPCChatDataCoordinator() -> NPCChatDataCoordinator {
        retainedNPCChatData?.invalidate()
        var deleteLogs: ((ComplianceSession) async throws -> NPCChatLogDeletionOutcome)?
        if npcChatLogDeletion != nil {
            deleteLogs = { [weak self] session in
                guard let deletion = self?.npcChatLogDeletion else { throw NPCChatDataFailure.unavailable }
                return try await deletion.delete(session: session)
            }
        }
        let value = NPCChatDataCoordinator(current: current, available: { [weak self] session in
            self?.service.canReadNPCChatData(session: session) == true
        }, read: { [weak self] session in
            guard let self else { throw NPCChatDataFailure.staleSession }
            return try await self.service.readNPCChatData(session: session)
        }, deletionAvailable: { [weak self] session in
            self?.npcChatLogDeletion?.canDelete(session: session) == true
        }, deleteLogs: deleteLogs)
        retainedNPCChatData = value; return value
    }
    private func changed() { onChange?(state) }
    private func run(deregistration: Bool = false, _ action: (ComplianceSession, UInt64) async throws -> Void) async {
        guard (!deregistration || !Task.isCancelled), !state.busy, let session = current(), session.valid else { return }
        let stamp = generation; let issuance = service.deregistrationOriginalRevision
        state.busy = true; state.error = nil; changed()
        do { try await action(session, stamp) }
        catch {
            if deregistration, generation == stamp, current() != session { invalidate(); return }
            guard current() == session, generation == stamp else { return }
            if deregistration, error as? ComplianceFailure == .staleSession { invalidate(); return }
            guard !deregistration || service.deregistrationOriginalRevision == issuance else { invalidate(); return }
            if deregistration {
                state.localCancellationConsent = (try? service.readDeregistrationConsent(session: session)) ?? .unread
                if !state.localCancellationConsent.allowsNewConsent {
                    noticeAccepted = false; state.smsSent = false; reviewCode = nil; reviewSession = nil
                }
            }
            if deregistration && (error as? APIError == .unauthorized || error as? MerchantBusinessFailure == .denied) {
                state.status = nil; state.originalApplication = nil; reviewCode = nil; reviewSession = nil
                noticeAccepted = false; state.smsSent = false; state.step = .unknown; state.localCancellationConsent = .unread
            }
            if case ComplianceFailure.rejected(let message) = error { state.error = message }
            else if error as? ComplianceFailure == .unavailable { state.error = "compliance.unavailable" }
            else if error as? ComplianceFailure == .unresolved || error as? ComplianceFailure == .readbackMismatch { state.error = "compliance.unknown" }
            else { state.error = "compliance.failed" }
        }
        if deregistration && (state.step == .freshLogin || state.step == .completed) && !state.busy {
            return
        }
        if deregistration, generation == stamp, current() != session { invalidate(); return }
        guard current() == session, generation == stamp else { return }
        guard !deregistration || service.deregistrationOriginalRevision == issuance else { invalidate(); return }
        state.busy = false; changed()
    }
    public func restorePostInvalidationConfirmation(step: ComplianceStep, status: ComplianceDeregistration?) {
        guard step == .freshLogin || step == .completed else { return }
        state.step = step
        state.status = status
        state.busy = false
        changed()
    }
    private func runMarketing(_ action: (ComplianceSession, UInt64) async throws -> Void) async {
        guard !Task.isCancelled, !state.busy, let session = current(), session.valid else { return }
        let stamp = generation, issuance = service.marketingOriginalRevision
        marketingRunning = true; state.busy = true; state.error = nil; changed()
        do { try await action(session, stamp) }
        catch {
            guard generation == stamp else { return }
            guard current() == session, service.marketingOriginalRevision == issuance,
                  !(error is CancellationError), error as? ComplianceFailure != .staleSession else { invalidate(); return }
            if error as? APIError == .unauthorized || error as? MerchantBusinessFailure == .denied {
                state.marketing = []; state.marketingLoaded = false; state.marketingOriginalResults = []
                state.marketingUnresolved = []; marketingSession = nil; marketingRevision = UUID()
            }
            if case ComplianceFailure.rejected(let message) = error { state.error = message }
            else if error as? ComplianceFailure == .unavailable { state.error = "compliance.unavailable" }
            else if error as? ComplianceFailure == .unresolved || error as? ComplianceFailure == .readbackMismatch { state.error = "compliance.unknown" }
            else { state.error = "compliance.failed" }
        }
        guard generation == stamp else { return }
        guard current() == session, service.marketingOriginalRevision == issuance, !Task.isCancelled else { invalidate(); return }
        marketingRunning = false; state.busy = false; changed()
    }
    private func marketingFence(_ session: ComplianceSession, _ stamp: UInt64, issuance: UUID?) throws {
        try fence(session, stamp)
        guard service.marketingOriginalRevision == issuance else { throw ComplianceFailure.staleSession }
    }
    private func fence(_ session: ComplianceSession, _ stamp: UInt64) throws {
        guard generation == stamp, current() == session else { throw ComplianceFailure.staleSession }
        try service.check(session)
    }
    private func deregistrationFence(_ session: ComplianceSession, _ stamp: UInt64, issuance: UUID?) throws {
        try fence(session, stamp)
        guard service.deregistrationOriginalRevision == issuance else { throw ComplianceFailure.staleSession }
    }
    public func load(intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), !state.busy else { return }
        generation &+= 1
        reviewCode = nil; reviewSession = nil; reviewIssuance = nil; noticeAccepted = false; state.smsSent = false
        state.status = nil; state.originalApplication = nil; state.originalApplicationRequestID = nil; state.step = .unknown
        state.localCancellationConsent = .unread
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
            self.changed()
            self.state.originalApplicationRequestID = try self.service.unresolved("deregister", session: session)?.requestID
            let original = try await self.service.recoverOriginalApplication(session: session,
                whileCurrent: { self.generation == stamp && self.current() == session })
            try self.deregistrationFence(session, stamp, issuance: issuance); self.state.originalApplication = original
            if let original, !original.settled { self.state.step = .unknown; return }
            if let original, original.settled && !original.accepted { self.requestID = UUID().uuidString.lowercased() }
            let result = try await self.service.recoverDeregistrationStatus(session: session,
                whileCurrent: { self.generation == stamp && self.current() == session }); try self.deregistrationFence(session, stamp, issuance: issuance)
            self.state.status = result
            let application = try self.service.unresolved("deregister", session: session)
            let cancellation = try self.service.unresolved("deregisterCancel", session: session)
            if cancellation != nil { self.state.step = .unknown }
            else if result.completed { self.state.step = .completed }
            // Reading status never signs out a replacement session. Only a fresh login can cancel.
            else if result.pending, application?.epoch == session.epoch { self.state.step = .freshLogin }
            else if application != nil, !result.pending { self.state.step = .unknown }
            else { self.state.step = result.pending ? .pending : result.completed ? .completed : result.blocked ? .blocked : result.startable ? .notice : .unknown }
        }
    }
    public func precheckAndAgree(documentRead: Bool, explicitAgreement: Bool, expectedConsentVersion: String? = nil, recordConsent: Bool = true, intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), documentRead, explicitAgreement, state.localCancellationConsent.allowsNewConsent,
              state.step == .notice || state.step == .blocked else { return }
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
            guard self.state.localCancellationConsent.allowsNewConsent else { throw ComplianceFailure.unresolved }
            let result = try await self.service.precheck(session: session); try self.deregistrationFence(session, stamp, issuance: issuance)
            self.state.status = result
            switch DeregistrationStatusRules.evaluatePrecheck(result) {
            case .malformed:
                self.state.step = .unknown
                return
            case .blocked:
                self.state.step = .blocked
                return
            case .eligible(let method):
                guard method == .sms || method == .apple else { self.state.step = .verificationUnavailable; return }
            }
            if let impact = result.impact {
                guard impact.valid(for: session.accountID), impact.confirmable else { self.state.step = .blocked; return }
            } else if issuance != nil {
                self.state.step = .blocked; return
            }
            guard result.eligible else { self.state.step = result.blocked ? .blocked : .unknown; return }
            // No consent is recorded when this device cannot complete the server's verification method.
            guard result.verificationAvailableOnThisDevice else { self.state.step = .verificationUnavailable; return }
            if recordConsent {
                do {
                    _ = try await self.service.consent(.cancellation, event: .agree, requestID: self.requestID, session: session,
                        expectedConsentVersion: expectedConsentVersion,
                        whileCurrent: { self.generation == stamp && self.current() == session })
                    try self.deregistrationFence(session, stamp, issuance: issuance)
                    self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
                    guard self.state.localCancellationConsent.allowsNewConsent else { throw ComplianceFailure.unresolved }
                    self.noticeAccepted = true; self.state.step = .verify
                } catch {
                    try self.deregistrationFence(session, stamp, issuance: issuance)
                    self.noticeAccepted = false; self.state.smsSent = false
                    self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
                    throw error
                }
            } else {
                // Mini-program records AGREE inside apply(), after SMS. Notice only reads the precheck.
                self.noticeAccepted = true; self.state.step = .verify; self.state.error = nil
            }
        }
    }
    public func sendSMS(phone: String, explicitlyRequested: Bool, intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), explicitlyRequested, noticeAccepted, state.localCancellationConsent.allowsNewConsent, state.step == .verify else { return }
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            self.state.smsSent = false; self.reviewCode = nil
            try self.deregistrationFence(session, stamp, issuance: issuance)
            self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
            guard self.state.localCancellationConsent.allowsNewConsent else { throw ComplianceFailure.unresolved }
            try await self.auth.sendSMSCode(phone: AuthChannelInput.phone(phone))
            try self.deregistrationFence(session, stamp, issuance: issuance); self.state.smsSent = true
        }
    }
    /// `pages/deregister` sendSms: read `POST /api/user/info` `{member_id}`, then `POST /api/sms/send` `{phone}` of that number.
    /// A successful send blocks another request for 60 seconds. An empty phone does not call SMS.
    public func sendBoundPhoneSMS(explicitlyRequested: Bool, now: Date = Date(), intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), explicitlyRequested, noticeAccepted, state.localCancellationConsent.allowsNewConsent, state.step == .verify else { return }
        if smsResendLocked(at: now) { return }
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            self.state.smsSent = false; self.state.smsNotice = nil; self.reviewCode = nil
            try self.deregistrationFence(session, stamp, issuance: issuance)
            self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
            guard self.state.localCancellationConsent.allowsNewConsent else { throw ComplianceFailure.unresolved }
            guard let bound = try await self.service.boundPhone(session: session) else {
                self.state.error = DeregistrationBoundPhone.missingMessage
                return
            }
            try self.deregistrationFence(session, stamp, issuance: issuance)
            try await self.auth.sendBoundDeregistrationCode(phone: bound.phone)
            try self.deregistrationFence(session, stamp, issuance: issuance)
            self.boundSMSSentAt = now
            self.state.smsSent = true
            self.state.smsNotice = bound.sentNotice
            self.state.error = nil
        }
    }
    public func prepareReview(code: String) {
        guard !state.busy, noticeAccepted, state.localCancellationConsent.allowsNewConsent, state.smsSent, state.step == .verify else { return }
        do { reviewCode = try AuthChannelInput.code(code); reviewSession = current(); reviewIssuance = service.deregistrationOriginalRevision; state.step = .review; state.error = nil }
        catch { state.error = "compliance.codeRequired" }; changed()
    }
    /// P0-6: an APPLE account (no bound phone) re-authenticates with Sign in with Apple instead of an SMS code.
    /// The view passes the fresh credential; nothing is sent until the user confirms on the review step.
    /// st-account-delete: `rawNonce` is the one-time value whose SHA-256 went into this Apple request.
    public func prepareAppleReview(identityToken: String, authorizationCode: String?, rawNonce: String? = nil,
                                   intent: AccountDeregistrationIntent? = nil) {
        guard acceptsDeregistrationIntent(intent), !state.busy, noticeAccepted, state.localCancellationConsent.allowsNewConsent,
              state.step == .verify, state.status?.verifiesWithApple == true else { return }
        guard let proof = DeregistrationAppleProof(identityToken: identityToken, authorizationCode: authorizationCode, rawNonce: rawNonce) else {
            reviewAppleProof = nil
            state.error = Self.appleReauthFailed
            changed()
            return
        }
        reviewCode = nil; reviewWeChatCode = nil
        reviewAppleProof = proof
        reviewSession = current(); reviewIssuance = service.deregistrationOriginalRevision
        state.step = .review
        state.error = nil
        changed()
    }
    /// The Apple sheet ended without a credential. A user cancel is silent; any other failure is shown.
    public func noteAppleReauthFailed(cancelled: Bool) {
        guard !state.busy, state.step == .verify else { return }
        reviewAppleProof = nil
        state.error = cancelled ? nil : Self.appleReauthFailed
        changed()
    }
    /// st-wechat-reconfirm: a WECHAT_APP account confirms with a one-time code from the signed-in WeChat reconfirmation.
    /// Contract lane only (it alone sends the WeChat app code). Nothing is sent until apply; the code is never stored.
    public func prepareWeChatAppReview(code: String, intent: AccountDeregistrationIntent? = nil) {
        guard acceptsDeregistrationIntent(intent), !state.busy, noticeAccepted, state.localCancellationConsent.allowsNewConsent,
              state.step == .verify, state.status?.verifiesWithWeChatApp == true else { return }
        guard AccountDeleteApplyForm.printable(code, max: 4096) else {
            reviewWeChatCode = nil
            state.error = AccountDeleteRefusal.weChatAppFailedKey
            changed()
            return
        }
        reviewCode = nil; reviewAppleProof = nil
        reviewWeChatCode = code
        reviewSession = current(); reviewIssuance = service.deregistrationOriginalRevision
        state.step = .review
        state.error = nil
        changed()
    }
    /// The WeChat reconfirmation ended without a code. Cancel in WeChat is silent; any other failure asks again.
    public func noteWeChatAppReconfirmFailed(cancelled: Bool) {
        guard !state.busy, state.step == .verify else { return }
        reviewWeChatCode = nil
        state.error = cancelled ? nil : AccountDeleteRefusal.weChatAppFailedKey
        changed()
    }
    public static let appleReauthFailed = "compliance.apple.reauthFailed"
    public static let appleReauthRejected = "compliance.apple.reauthRejected"
    public func backToVerification() { guard !state.busy else { return }; reviewCode = nil; reviewAppleProof = nil; reviewWeChatCode = nil; state.step = .verify; changed() }
    private func requireFreshLogin(_ session: ComplianceSession) async {
        // An accepted application revokes the submitting session. Preserve its journal for recovery.
        state.step = .freshLogin; state.busy = false; state.smsSent = false
        noticeAccepted = false; reviewSession = nil; reviewIssuance = nil
        changed()
        guard current() == session else { return }
        await invalidateSession(session)
    }
    public func apply(explicitlyConfirmed: Bool, recordNoticeConsent: Bool = false, expectedConsentVersion: String? = nil, intent: AccountDeregistrationIntent? = nil) async {
        guard explicitlyConfirmed, noticeAccepted, state.step == .review, hasReviewProof else { return }
        guard acceptsDeregistrationIntent(intent), state.localCancellationConsent.allowsNewConsent,
              reviewSession == current(), reviewIssuance == service.deregistrationOriginalRevision else { return }
        let code = reviewCode ?? ""
        let appleProof = reviewAppleProof
        reviewCode = nil; reviewAppleProof = nil; reviewWeChatCode = nil
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            do {
                if recordNoticeConsent {
                    _ = try await self.service.consent(.cancellation, event: .agree, requestID: self.requestID, session: session,
                        expectedConsentVersion: expectedConsentVersion,
                        whileCurrent: { self.generation == stamp && self.current() == session })
                    try self.deregistrationFence(session, stamp, issuance: issuance)
                }
                let result = try await self.service.apply(smscode: code, requestID: self.requestID, session: session, impact: self.state.status?.impact,
                    appleProof: appleProof, whileCurrent: { self.generation == stamp && self.current() == session })
                try self.deregistrationFence(session, stamp, issuance: issuance); self.state.status = result
                if result.blocked { self.state.step = .blocked; self.noticeAccepted = false; self.state.smsSent = false }
                else if result.pending {
                    await self.requireFreshLogin(session)
                } else if result.completed {
                    self.state.step = .completed; self.state.busy = false; self.state.smsSent = false; self.noticeAccepted = false; self.changed()
                    await self.invalidateSession(session)
                } else { self.state.step = .unknown }
            } catch {
                try self.deregistrationFence(session, stamp, issuance: issuance)
                self.state.localCancellationConsent = try self.service.readDeregistrationConsent(session: session)
                if !self.state.localCancellationConsent.allowsNewConsent {
                    self.state.step = .unknown; self.noticeAccepted = false; self.state.smsSent = false
                    throw error
                }
                self.state.originalApplicationRequestID = try self.service.unresolved("deregister", session: session)?.requestID
                if self.state.originalApplicationRequestID != nil { self.state.step = .unknown }
                else {
                    self.state.step = .notice; self.noticeAccepted = false; self.state.smsSent = false
                    self.requestID = UUID().uuidString.lowercased()
                }
                throw error
            }
        }
    }
    public func cancel(explicitlyConfirmed: Bool, intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), explicitlyConfirmed, state.step == .pending else { return }
        let issuance = service.deregistrationOriginalRevision
        await run(deregistration: true) { session, stamp in
            do {
                let result = try await self.service.cancel(session: session,
                    whileCurrent: { self.generation == stamp && self.current() == session }); try self.deregistrationFence(session, stamp, issuance: issuance)
                self.state.status = result; self.state.step = .notice; self.noticeAccepted = false
                self.state.smsSent = false; self.requestID = UUID().uuidString.lowercased()
            } catch {
                try self.deregistrationFence(session, stamp, issuance: issuance)
                if try self.service.unresolved("deregisterCancel", session: session) != nil { self.state.step = .unknown }
                throw error
            }
        }
    }
    /// View already posted the contract body. These methods only move the screen state.
    public func beginContractWrite(intent: AccountDeregistrationIntent?) -> Bool {
        guard acceptsDeregistrationIntent(intent), !state.busy, current()?.valid == true else { return false }
        state.busy = true
        state.error = nil
        changed()
        return true
    }
    public func endContractWrite() {
        guard state.busy else { return }
        state.busy = false
        changed()
    }
    public func adoptContractPrecheck(_ precheck: AccountPublishMPContract.DeregisterPrecheck, documentRead: Bool, explicitAgreement: Bool, intent: AccountDeregistrationIntent? = nil) {
        guard acceptsDeregistrationIntent(intent), documentRead, explicitAgreement, state.localCancellationConsent.allowsNewConsent,
              state.step == .notice || state.step == .blocked else { return }
        guard let result = decodedDeregistration(status: precheck.status, blockers: precheck.blockers, method: precheck.verificationMethod, executeAfter: nil) else {
            state.step = .unknown
            changed()
            return
        }
        state.status = result
        switch DeregistrationStatusRules.evaluatePrecheck(result) {
        case .malformed:
            state.step = .unknown
            changed()
            return
        case .blocked:
            state.step = .blocked
            changed()
            return
        case .eligible(let method):
            // st-wechat-reconfirm: WECHAT_APP reaches here only when the precheck was read with WeChat ready on this phone.
            guard method == .sms || method == .apple || method == .wechatApp else { state.step = .verificationUnavailable; changed(); return }
        }
        if let impact = result.impact {
            guard let session = current(), impact.valid(for: session.accountID), impact.confirmable else { state.step = .blocked; changed(); return }
        } else if service.deregistrationOriginalRevision != nil {
            state.step = .blocked
            changed()
            return
        }
        guard result.eligible else { state.step = result.blocked ? .blocked : .unknown; changed(); return }
        guard result.verificationAvailableOnThisDevice || result.verifiesWithWeChatApp else { state.step = .verificationUnavailable; changed(); return }
        noticeAccepted = true
        state.step = .verify
        state.error = nil
        changed()
    }
    public func adoptContractBoundSMS(phone: String?, now: Date = Date(), intent: AccountDeregistrationIntent? = nil) {
        guard acceptsDeregistrationIntent(intent), noticeAccepted, state.localCancellationConsent.allowsNewConsent, state.step == .verify else { return }
        if smsResendLocked(at: now) { return }
        guard let phone else {
            state.error = DeregistrationBoundPhone.missingMessage
            state.smsSent = false
            changed()
            return
        }
        boundSMSSentAt = now
        state.smsSent = true
        state.smsNotice = DeregistrationBoundPhone(phone: phone).sentNotice
        state.error = nil
        changed()
    }
    /// Records cancellation AGREE on the existing consent client, then returns. The apply body is sent by the view.
    public func prepareContractApplyConsent(recordNoticeConsent: Bool, expectedConsentVersion: String?, intent: AccountDeregistrationIntent? = nil) async -> Bool {
        guard acceptsDeregistrationIntent(intent), noticeAccepted, state.step == .review, hasContractReviewProof,
              state.localCancellationConsent.allowsNewConsent,
              reviewSession == current(), reviewIssuance == service.deregistrationOriginalRevision,
              let session = current() else { return false }
        guard recordNoticeConsent else { return true }
        do {
            _ = try await service.consent(.cancellation, event: .agree, requestID: requestID, session: session, expectedConsentVersion: expectedConsentVersion)
            return true
        } catch {
            state.step = .notice
            noticeAccepted = false
            state.smsSent = false
            requestID = UUID().uuidString.lowercased()
            changed()
            return false
        }
    }
    /// `refusal` is the server's explicit refusal text (wrong code, Apple identity mismatch): nothing was
    /// applied, so the screen returns to verification with a clear error instead of the unknown state.
    public func adoptContractApply(_ outcome: AccountPublishMPContract.DeregisterApplyOutcome?, refusal: String? = nil, intent: AccountDeregistrationIntent? = nil) async {
        guard acceptsDeregistrationIntent(intent), noticeAccepted, state.step == .review, hasContractReviewProof,
              let session = current(), session == reviewSession,
              reviewIssuance == service.deregistrationOriginalRevision else { return }
        let usedApple = reviewAppleProof != nil
        reviewCode = nil; reviewAppleProof = nil; reviewWeChatCode = nil
        if outcome == nil, let refusal {
            state.step = .verify
            state.smsSent = false
            // st-account-delete: DEREGISTER_APPLE_WRONG_ACCOUNT keeps its own text; other Apple refusals the generic one.
            state.error = usedApple && refusal != AccountDeleteRefusal.wrongAccountKey ? Self.appleReauthRejected : refusal
            changed()
            return
        }
        switch outcome {
        case .blocked(let blockers):
            state.status = decodedDeregistration(status: "BLOCKED", blockers: blockers, method: "UNAVAILABLE", executeAfter: nil)
            state.step = .blocked
            noticeAccepted = false
            state.smsSent = false
        case .pending(let when):
            state.status = decodedDeregistration(status: "PENDING", blockers: [], method: nil, executeAfter: when.isEmpty ? nil : when)
            await requireFreshLogin(session)
            return
        case nil:
            state.step = .unknown
        }
        changed()
    }
    public func adoptContractCancel(cancelled: Bool, intent: AccountDeregistrationIntent? = nil) {
        guard acceptsDeregistrationIntent(intent), state.step == .pending else { return }
        if cancelled {
            state.status = decodedDeregistration(status: "CANCELLED", blockers: [], method: nil, executeAfter: nil)
            state.step = .notice
            noticeAccepted = false
            state.smsSent = false
            requestID = UUID().uuidString.lowercased()
        } else {
            state.step = .unknown
        }
        changed()
    }
    private func decodedDeregistration(status: String, blockers: [String], method: String?, executeAfter: String?) -> ComplianceDeregistration? {
        var object: [String: Any] = ["status": status, "blockers": blockers]
        if let method { object["verificationMethod"] = method }
        if let executeAfter { object["executeAfter"] = executeAfter }
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(ComplianceDeregistration.self, from: data)
    }
    public func loadMarketing(intent: AccountMarketingReadIntent? = nil) async {
        guard !Task.isCancelled, !state.busy, intent.map(isCurrentMarketingRead) ?? true else { return }
        generation &+= 1
        let issuance = service.marketingOriginalRevision
        await runMarketing { session, stamp in
            self.marketingRevision = UUID(); self.marketingSession = nil
            self.state.marketingLoaded = false; self.state.marketingCurrentConfirmed = false; self.state.marketing = []; self.state.marketingOriginalResults = []
            let snapshot = try await self.service.recoverMarketing(session: session,
                whileCurrent: { self.generation == stamp && self.current() == session && self.service.marketingOriginalRevision == issuance })
            try self.marketingFence(session, stamp, issuance: issuance)
            self.state.marketing = snapshot.rows; self.state.marketingUnresolved = snapshot.unresolvedOperations
            self.marketingSession = session
            self.state.marketingLoaded = snapshot.currentAvailable; self.state.marketingCurrentConfirmed = false
            self.state.marketingOriginalResults = snapshot.originalResults
        }
    }
    public func reviewMarketing(_ row: ComplianceMarketingConsent, channel: ComplianceMarketingChannel, optedIn: Bool) -> ComplianceMarketingReview? {
        guard !Task.isCancelled, !state.busy, state.marketingLoaded, let session = marketingSession, current() == session,
              state.marketing.contains(row), row.value(channel) != optedIn,
              !state.marketingUnresolved.contains(row.operation(channel)),
              service.canChangeMarketing(row, channel: channel, optedIn: optedIn, session: session) else { return nil }
        return .init(row: row, channel: channel, optedIn: optedIn, session: session, revision: marketingRevision, issuance: service.marketingOriginalRevision)
    }
    public func setMarketing(_ review: ComplianceMarketingReview, explicitlyConfirmed: Bool = false) async {
        guard !Task.isCancelled, explicitlyConfirmed, !state.busy, state.marketingLoaded,
              service.marketingOriginalRevision == review.issuance,
              current() == review.session, marketingSession == review.session, marketingRevision == review.revision,
              state.marketing.contains(review.row), review.row.value(review.channel) != review.optedIn,
              !state.marketingUnresolved.contains(review.row.operation(review.channel)) else { return }
        // Consume this review before suspension. Delayed/double confirmation cannot reuse it.
        let submittedRevision = UUID(); marketingRevision = submittedRevision
        let row = review.row; let channel = review.channel; let optedIn = review.optedIn
        let issuance = review.issuance
        await runMarketing { session, stamp in
            guard session == review.session, self.marketingRevision == submittedRevision else { throw ComplianceFailure.staleSession }
            self.state.marketingCurrentConfirmed = false
            do {
                let snapshot = try await self.service.setMarketing(row, channel: channel, optedIn: optedIn, requestID: UUID().uuidString, session: session,
                    whileCurrent: { self.generation == stamp && self.current() == session && self.service.marketingOriginalRevision == issuance })
                try self.marketingFence(session, stamp, issuance: issuance)
                self.state.marketing = snapshot.rows; self.state.marketingLoaded = snapshot.currentAvailable
                self.state.marketingOriginalResults = snapshot.originalResults
                self.state.marketingUnresolved = try self.service.pendingMarketingOperations(session: session)
                self.state.marketingCurrentConfirmed = false
            } catch {
                try self.marketingFence(session, stamp, issuance: issuance)
                self.state.marketing=[];self.state.marketingLoaded=false;self.state.marketingOriginalResults=[]
                do { self.state.marketingUnresolved = try self.service.pendingMarketingOperations(session: session) }
                catch { self.state.marketingLoaded = false; throw error }
                if self.state.marketingUnresolved.contains(row.operation(channel)) { throw ComplianceFailure.unresolved }
                throw error
            }
        }
    }
    public func revokeRoam(explicitlyConfirmed: Bool) async {
        guard explicitlyConfirmed else { return }
        await run { session, stamp in
            if self.state.roamCleanup == .idle {
                if try self.service.unresolved(ComplianceSubject.roamLocation.operation, session: session) != nil {
                    _ = try await self.service.reconcileConsent(.roamLocation, event: .revoke, session: session)
                } else if let latest = try await self.service.latest(.roamLocation, session: session), latest.matches(.roamLocation, event: .revoke) {
                    // After relaunch, resume local effects from authoritative consent without a duplicate write.
                } else { _ = try await self.service.consent(.roamLocation, event: .revoke, requestID: UUID().uuidString, session: session) }
                try self.fence(session, stamp); self.state.roamCleanup = .serverConfirmed
            }
            if self.state.roamCleanup == .serverConfirmed {
                try await self.effects.stopTracking(); try self.fence(session, stamp); self.state.roamCleanup = .trackingStopped
            }
            if self.state.roamCleanup == .trackingStopped {
                do { try await self.effects.clearMapPrivacy(); try self.fence(session, stamp) }
                catch { try self.fence(session, stamp); self.effects.invalidateMapPrivacyCaches(); throw error }
                self.effects.invalidateMapPrivacyCaches(); self.state.roamCleanup = .complete
            }
            self.state.roamConsent = .notAgreed
        }
    }
    /// E2E-20261112 F3. Reads the latest `roam_location` row so settings can offer Agree when not yet consented.
    public func loadRoamConsent() async {
        await run { session, stamp in
            let latest = try await self.service.latest(.roamLocation, session: session)
            try self.fence(session, stamp)
            self.state.roamConsent = Self.isCurrentRoamAgree(latest) ? .agreed : .notAgreed
            // Agreed again since the last withdrawal (another phone): that withdrawal is over. A kept `.complete` made the
            // next 撤回 send nothing and still report success.
            if self.state.roamConsent == .agreed { self.state.roamCleanup = .idle }
        }
    }
    /// Explicit settings Agree: records `privacy_policy` / `roam_location` / `AGREE`.
    public func agreeRoam(explicitlyConfirmed: Bool) async {
        guard explicitlyConfirmed else { return }
        await run { session, stamp in
            _ = try await self.recordRoamLocationAgree(session: session)
            try self.fence(session, stamp)
            self.state.roamConsent = .agreed; self.state.roamCleanup = .idle
        }
    }
    /// The roam "Agree and go" path, before `/api/roam/reveal`: records `roam_location` AGREE unless the latest row already
    /// is a current-version AGREE with no unresolved write. Same contract as the mini-program `utils/compliance`:
    /// `expectedRequestId` from the latest row (empty when none), and an unresolved request id is reused, not regenerated.
    public func ensureRoamLocationAgree() async throws {
        guard let session = current(), session.valid else { throw ComplianceFailure.staleSession }
        _ = try await recordRoamLocationAgree(session: session)
        guard current() == session else { throw ComplianceFailure.staleSession }
        state.roamConsent = .agreed; state.roamCleanup = .idle; changed()
    }
    private func recordRoamLocationAgree(session: ComplianceSession) async throws -> ComplianceConsent {
        if try service.unresolved(ComplianceSubject.roamLocation.operation, session: session) == nil,
           let latest = try await service.latest(.roamLocation, session: session), Self.isCurrentRoamAgree(latest) {
            return latest
        }
        return try await service.consent(.roamLocation, event: .agree, requestID: UUID().uuidString.lowercased(), session: session)
    }
    private static func isCurrentRoamAgree(_ consent: ComplianceConsent?) -> Bool {
        guard let consent, consent.matches(.roamLocation, event: .agree) else { return false }
        return consent.docVersion == UsageConsentDocument.privacyPolicy.currentVersion
    }
    /// Latest `privacy_policy` / `home_city_location` row. Empty data is no row, not an agreement.
    public func latestHomeCityLocationConsent() async throws -> HomeCityLocationConsentBaseline {
        guard let session = current(), session.valid else { throw ComplianceFailure.staleSession }
        return try await service.homeCityLocationBaseline(session: session)
    }
    /// Existing consent write: `privacy_policy` / `home_city_location` / `AGREE`, with the preflight request id.
    public func recordHomeCityLocationAgree() async throws -> ComplianceConsent {
        guard let session = current(), session.valid else { throw ComplianceFailure.staleSession }
        return try await service.consent(.homeCityLocation, event: .agree, requestID: UUID().uuidString.lowercased(), session: session)
    }
    /// Same consent write as the mini-program privacy page's 关闭: `privacy_policy` / `home_city_location` / `REVOKE`.
    public func recordHomeCityLocationRevoke() async throws -> ComplianceConsent {
        guard let session = current(), session.valid else { throw ComplianceFailure.staleSession }
        return try await service.consent(.homeCityLocation, event: .revoke, requestID: UUID().uuidString.lowercased(), session: session)
    }
}
