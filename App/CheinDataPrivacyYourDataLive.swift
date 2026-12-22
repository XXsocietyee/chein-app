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

    func privacyUsage() async -> PrivacyUsageRead {
        guard let account = accountID else { return .onPhone(on: gate.deviceChoice ?? true) }
        guard let service = session.playerGapService else { return .hidden }
        switch await service.privacyAnalyticsState() {
        case .state(let state):
            guard accountID == account else { return .hidden }
            gate.recordServer(state, accountID: account)
            return .ready(on: state.enabled)
        case .notOffered, .loginRequired, .tryAgain:
            // A read that did not work never shows a guessed value or an error: the row is left out.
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
        if !on {
            // Off stops at once: no new event is queued and the waiting ones are dropped, even before the server answers.
            gate.recordServer(PrivacyAnalyticsState(enabled: false, changedAt: nil, source: .member), accountID: account)
            Self.dropQueue(account)
        }
        let reply = await service.privacyAnalyticsSet(enabled: on)
        guard accountID == account else { return .failed }
        switch reply {
        case .state(let state):
            gate.recordServer(state, accountID: account)
            if !state.enabled { Self.dropQueue(account) }
            return .saved(on: state.enabled)
        case .loginRequired:
            restore(previous, account: account); return .signInRequired
        case .notOffered, .tryAgain:
            restore(previous, account: account); return .failed
        }
    }

    /// Empties this account's stored queue directly: `session.analyticsEventClient` is nil while the privacy agreement is
    /// missing (#614), and the waiting events must still go.
    static func dropQueue(_ account: Int) {
        _ = AnalyticsDefaultsQueueStore().save([], accountID: account)
    }

    private func restore(_ previous: Bool?, account: Int) {
        guard let previous else { return }
        gate.recordServer(PrivacyAnalyticsState(enabled: previous, changedAt: nil, source: .member), accountID: account)
    }

    /// Right after sign-in: the signed-out choice goes out with `/set` before any waiting event (flush waits on the gate).
    func sendSignedOutChoice() async {
        guard gate.deviceUnsent, let choice = gate.deviceChoice, let account = accountID,
              let service = session.playerGapService else { return }
        if !choice { Self.dropQueue(account) }
        switch await service.privacyAnalyticsSet(enabled: choice) {
        case .state(let state):
            guard accountID == account else { return }
            gate.deviceChoiceSent(state, accountID: account)
            await session.analyticsEventClient?.flush()
        case .notOffered:
            // The server has no switch: keep the person's choice on this phone for this member only.
            gate.deviceChoiceSent(PrivacyAnalyticsState(enabled: choice, changedAt: nil, source: .member), accountID: account)
            await session.analyticsEventClient?.flush()
        case .loginRequired, .tryAgain:
            return // stays unsent; flush keeps waiting and the next registration tries again
        }
    }

    // MARK: 我的资料副本

    func privacyDataCopyOffered() async -> Bool {
        guard accountID != nil, let reader = session.g6FeatureFlagsReader() else { return false }
        guard case .loaded(let flags) = await reader.load(token: session.token) else { return false }
        // NOTE: LaunchFeatureFlags.knownKeys must list "personalDataCopy" (PR "Needs a decision"); until then this is false.
        return flags.isOn("personalDataCopy")
    }

    // MARK: 我同意过的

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

    func consentRecordOriginal(_ id: String) async -> ConsentRecordOriginal? {
        guard let (flow, lease) = coordinator(), let intent = flow.captureRead(lease) else { return nil }
        await flow.read(id, intent: intent)
        guard let detail = flow.detail, detail.document.availability == "SOURCE_AVAILABLE",
              let title = detail.document.title, let content = detail.document.content else { return nil }
        return ConsentRecordOriginal(title: title, content: content, version: detail.document.version)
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

/// Sends a signed-out 使用数据 choice whenever an account becomes active (review of #705): `CheinDataLiveRegistry`
/// registers once per AppSession at app start, often before the saved sign-in is restored, so the send cannot live there.
/// Attached in `NativeSessionRoot` with `.task(id: session.sessionRevision)`, which changes on sign-in, sign-out and an
/// account switch.
struct PrivacyAnalyticsSignInSync: ViewModifier {
    @ObservedObject var session: AppSession

    func body(content: Content) -> some View {
        content.task(id: session.sessionRevision) {
            guard session.isSignedIn, PrivacyAnalyticsGate.shared.deviceUnsent else { return }
            await PrivacyYourDataLive(session: session).sendSignedOutChoice()
        }
    }
}
