import CheinRoute
import L15Account
import Foundation
import SwiftUI

// ui-1 st-privacy (WIP). Live data for 隐私与定位 › 你的数据 and the page `consent-record`.
// Reuses the tested Core clients: `PlayerGapService` (player grant) for /api/privacy/analytics/*, the
// `UsageConsentReadCoordinator` for /api/compliance/usage-records, and `LaunchFeatureFlagsReader` for personalDataCopy.
// Nothing here is compiled yet (no Xcode in the routine). Registration line is a Shared entry in the PR.

@MainActor final class PrivacyYourDataLive: PrivacyYourDataSource {
    private let session: AppSession
    private let gate: PrivacyAnalyticsGate
    private var records: UsageConsentReadCoordinator?
    private var recordsLease: UsageConsentReadPresentation?

    init(session: AppSession, gate: PrivacyAnalyticsGate = .shared) {
        self.session = session; self.gate = gate
    }

    private var accountID: Int? {
        guard session.isSignedIn, let context = session.currentRuntimeDependencyContext else { return nil }
        return context.session.accountID
    }

    // MARK: 使用数据

    private var host: URL? { session.regionalConfiguration?.apiConfiguration?.baseURL }
    private var offered: Bool { PlayerGapService.offersPrivacyAnalytics(baseURL: host) }

    /// The change that is on its way, and how many were sent. Shared, because the sign-in sync has its own instance.
    private static var usageWrite: Task<PrivacyUsageWrite, Never>?
    private static var usageWrites = 0

    func privacyUsage() async -> PrivacyUsageRead {
        guard offered else { return .hidden }
        // A change that is on its way is answered first, so this read holds its result.
        _ = await Self.usageWrite?.value
        guard let account = accountID else { return .onPhone(on: gate.deviceChoice ?? false) }
        await sendSignedOutChoice() // a choice from before sign-in goes first, so the row shows it
        guard let service = session.playerGapService else { return .hidden }
        let before = gate.memberChoice(account)
        let writes = Self.usageWrites
        let reply = await service.privacyAnalyticsState()
        guard accountID == account else { return .hidden }
        // A change went out meanwhile. For 关闭 the stored choice is already off, so comparing it is not enough: the old
        // "on" of this answer was stored again and usage events went out. Read once more, after that change.
        guard Self.usageWrites == writes else { return await privacyUsage() }
        // Changed while this read was on its way: the newer choice stands, an old "on" never comes back.
        guard gate.memberChoice(account) == before else {
            return .ready(on: gate.mayTrack(accountID: account, baseURL: host))
        }
        switch reply {
        case .state(let state):
            gate.recordServer(state, accountID: account)
            return .ready(on: gate.mayTrack(accountID: account, baseURL: host)) // `DEFAULT` shows off: this person never chose
        case .notOffered, .loginRequired, .tryAgain:
            // A read that did not work never shows a guessed value or an error: the row is left out. With the row gone
            // nobody could turn it off, so an earlier "on" stops too (the next good read brings the member's own choice back).
            if !gate.deviceUnsent { stopUntilRead(account) }
            return .hidden
        }
    }

    func privacyUsageSet(_ on: Bool) async -> PrivacyUsageWrite {
        guard let account = accountID else {
            gate.recordSignedOut(on)
            return .saved(on: on)
        }
        guard let service = session.playerGapService else { return .failed }
        let previous = gate.memberChoice(account)
        gate.forgetDevice()
        if !on {
            // Off stops at once: no new event is queued and the waiting ones are dropped, even before the server answers.
            gate.recordServer(PrivacyAnalyticsState(enabled: false, changedAt: nil, source: .member), accountID: account)
            Self.dropQueue(account)
        }
        let earlier = Self.usageWrite
        Self.usageWrites += 1
        let number = Self.usageWrites
        let write = Task<PrivacyUsageWrite, Never> { @MainActor in
            _ = await earlier?.value
            return await self.sendUsage(on, previous: previous, account: account, service: service)
        }
        Self.usageWrite = write
        let result = await write.value
        if Self.usageWrites == number { Self.usageWrite = nil }
        return result
    }

    private func sendUsage(_ on: Bool, previous: Bool?, account: Int, service: PlayerGapService) async -> PrivacyUsageWrite {
        guard accountID == account else { return .failed }
        let reply = await service.privacyAnalyticsSet(enabled: on)
        guard accountID == account else { return .failed }
        switch reply {
        case .state(let state):
            return confirmed(state, previous: previous, account: account)
        case .loginRequired:
            gate.setFailed(wanted: on, previous: previous, accountID: account); return .signInRequired
        case .tryAgain:
            // The answer may be lost although the change was saved: only what the server holds now counts.
            if case .state(let held) = await service.privacyAnalyticsState(), accountID == account,
               (held.source == .member && held.enabled) == on {
                return confirmed(held, previous: previous, account: account)
            }
            guard accountID == account else { return .failed }
            gate.setFailed(wanted: on, previous: previous, accountID: account); return .failed
        case .notOffered:
            gate.setFailed(wanted: on, previous: previous, accountID: account); return .failed
        }
    }

    private func confirmed(_ state: PrivacyAnalyticsState, previous: Bool?, account: Int) -> PrivacyUsageWrite {
        gate.recordServer(state, accountID: account)
        let saved = gate.mayTrack(accountID: account, baseURL: host)
        // Turned on: what waited from before this moment is not sent either.
        if !saved || previous != true { Self.dropQueue(account) }
        return .saved(on: saved)
    }

    /// Empties this account's stored queue directly: `session.analyticsEventClient` is nil while the privacy agreement is
    /// missing (#614), and the waiting events must still go.
    static func dropQueue(_ account: Int) {
        _ = AnalyticsDefaultsQueueStore().save([], accountID: account)
    }

    /// App start, sign-in and account switch. Drops what waited without the person's own "on", sends a choice made before
    /// sign-in, and otherwise reads the member's choice, which may have been made on another phone.
    func syncUsageChoice() async {
        guard let account = accountID else { return }
        guard offered else {
            // No switch on this host, so no stored choice either (it may come from a TEST build on the same phone).
            gate.forgetMember(account)
            gate.forgetDevice()
            Self.dropQueue(account)
            return
        }
        if gate.memberChoice(account) != true { Self.dropQueue(account) }
        if gate.deviceUnsent { await sendSignedOutChoice(); return }
        _ = await Self.usageWrite?.value
        guard accountID == account else { return }
        let before = gate.memberChoice(account)
        let writes = Self.usageWrites
        guard let service = session.playerGapService else { stopUntilRead(account); return }
        let reply = await service.privacyAnalyticsState()
        // Changed or signed out while this was on its way: the newer state stands.
        guard accountID == account, Self.usageWrites == writes, gate.memberChoice(account) == before, !gate.deviceUnsent else { return }
        guard case .state(let state) = reply else {
            // An older server (no switch), no sign-in or no answer: nothing is sent until a read works.
            stopUntilRead(account); return
        }
        gate.recordServer(state, accountID: account)
        if !gate.mayTrack(accountID: account, baseURL: host) { Self.dropQueue(account) }
    }

    /// No readable switch for this member right now: no stored "on" counts and nothing waiting goes out.
    private func stopUntilRead(_ account: Int) {
        gate.forgetMember(account)
        Self.dropQueue(account)
    }

    /// Right after sign-in: the signed-out choice goes out with `/set` before any waiting event (flush waits on the gate).
    func sendSignedOutChoice() async {
        guard gate.deviceUnsent, let choice = gate.deviceChoice, let account = accountID,
              let service = session.playerGapService else { return }
        if !choice { Self.dropQueue(account) }
        switch await service.privacyAnalyticsSet(enabled: choice) {
        case .state(let state):
            // Changed again while this was on its way: the newer choice stands.
            guard accountID == account, gate.deviceUnsent, gate.deviceChoice == choice else { return }
            gate.deviceChoiceSent(state, accountID: account)
            await session.analyticsEventClient?.flush()
        case .notOffered:
            // The server has no switch, so this member could not turn it off again: it stays off.
            gate.forgetDevice()
            gate.forgetMember(account)
            Self.dropQueue(account)
        case .loginRequired, .tryAgain:
            return // stays unsent; flush keeps waiting and the next registration tries again
        }
    }

    // MARK: 我的资料副本

    func privacyDataCopyOffered() async -> Bool {
        guard accountID != nil else { return false }
        // The page's own gate (switch, route, a proof this phone can give): the row never leads to 暂不支持. A read that
        // failed keeps the row, because the page has the error state and 重试.
        switch await MyDataCopyLive(session: session).dataCopyGate() {
        case .ready, .failed: return true
        case .signedOut, .unavailable: return false
        }
    }

    // MARK: 同意记录

    private func coordinator() -> (UsageConsentReadCoordinator, UsageConsentReadPresentation)? {
        if let records, let recordsLease, records.resume(recordsLease) { return (records, recordsLease) }
        guard accountID != nil, let made = session.makeUsageConsentReadCoordinator() else { return nil }
        let lease = made.beginPresentation()
        records = made; recordsLease = lease
        return (made, lease)
    }

    func consentRecords(before cursor: String?) async -> ConsentRecordRead {
        guard let (flow, lease) = coordinator(), let intent = flow.captureRead(lease) else { return .notOffered }
        let known = cursor == nil ? 0 : flow.items.count
        await flow.reload(more: cursor != nil, intent: intent)
        if let failure = flow.failure {
            return failure == .unavailable ? .notOffered : .failed
        }
        guard flow.loaded else { return .failed }
        let page = Array(flow.items.dropFirst(known)).map(Self.item)
        return .page(page, next: flow.nextBeforeId.map(String.init))
    }

    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginalRead {
        guard let (flow, lease) = coordinator(), let intent = flow.captureRead(lease) else { return .failed }
        await flow.read(id, intent: intent)
        guard let detail = flow.detail else { return .failed }
        guard detail.document.availability == "SOURCE_AVAILABLE" else { return .notKept }
        guard let title = detail.document.title, let content = detail.document.content else { return .failed }
        return .text(ConsentRecordOriginal(title: title, content: content, version: detail.document.version))
    }

    static func item(_ row: UsageConsentEvidence) -> ConsentRecordItem {
        let title: (String, String)
        switch row.docType {
        case "privacy_policy", "privacy": title = ("隐私政策", "Privacy policy")
        case "user_service_agreement", "user_agreement": title = ("用户协议", "Terms of service")
        default: title = (row.docType, row.docType)
        }
        return ConsentRecordItem(id: row.requestId, titleZh: title.0, titleEn: title.1, version: row.docVersion,
                                 date: row.displayDate, revoked: row.eventType == "REVOKE", sourceAvailable: row.sourceAvailable)
    }
}

@MainActor enum PrivacyYourDataLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(PrivacyYourDataSource.self, PrivacyYourDataLive(session: session))
    }
}

/// Brings the 使用数据 choice in line whenever an account becomes active (review of #705): `CheinDataLiveRegistry`
/// registers once per AppSession at app start, often before the saved sign-in is restored, so this cannot live there.
/// Attached in `NativeSessionRoot` with `.task(id: session.sessionRevision)`, which changes on sign-in, sign-out and an
/// account switch.
struct PrivacyAnalyticsSignInSync: ViewModifier {
    @ObservedObject var session: AppSession

    func body(content: Content) -> some View {
        content.task(id: session.sessionRevision) {
            guard session.isSignedIn else { return }
            await PrivacyYourDataLive(session: session).syncUsageChoice()
        }
    }
}
