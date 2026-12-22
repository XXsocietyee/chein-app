import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Records the two launch agreements on the server for the signed-in account, as the mini-program's `syncPending` does.
/// Nothing on screen waits for it or shows its result.
@MainActor enum UsageConsentRecording {
    private static weak var session: AppSession?
    private static var recorder: UsageConsentRecorder?

    /// The account a choice made now belongs to; nil for a guest.
    static var accountID: Int? { session?.account?.id }

    static func attach(_ owner: AppSession) {
        guard session !== owner || recorder == nil else { return }
        session = owner
        recorder = UsageConsentRecorder(policy: { UsageConsentEnvironment.policy },
                                        current: { [weak owner] in owner?.usageConsentContext()?.1 },
                                        sender: { [weak owner] record, scope in
            guard let service = owner?.usageConsentContext()?.0 else { throw ComplianceFailure.unavailable }
            return try await service.recordUsageConsent(record, session: scope)
        })
    }

    /// One occasion: a sign-in, a restored sign-in, a return to the foreground, or a choice made while signed in.
    static func send() {
        guard !UsageConsentEnvironment.isFixture else { return }
        recorder?.send()
    }
}

extension AppSession {
    /// Nil for a guest, and where account compliance is not enabled for this deployment.
    fileprivate func usageConsentContext() -> (AccountComplianceService, ComplianceSession)? {
        guard composition.isAccountComplianceEnabled, account != nil, token != nil else { return nil }
        return complianceSignupContext()
    }
}

/// Sends what is owed when an account becomes active (also a restored one) and when the app returns from the background.
struct UsageConsentRecordTrigger: ViewModifier {
    let session: AppSession
    let accountID: Int?
    @Environment(\.scenePhase) private var phase
    @State private var leftForeground = false

    func body(content: Content) -> some View {
        content
            .onChange(of: accountID, initial: true) { _, id in
                UsageConsentRecording.attach(session)
                if id != nil { UsageConsentRecording.send() }
            }
            .onChange(of: phase) { _, next in
                if next == .background { leftForeground = true }
                guard next == .active, leftForeground else { return }
                leftForeground = false
                UsageConsentRecording.send()
            }
    }
}
