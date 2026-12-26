import Foundation
import L19Games
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Joining a play by the invitation of its link (mini-program pages/play/index `_consumeInviteCode`), through the
/// PlayCircle coordinator the older play page uses (`SessionPlayRuntimeView.consumeInviteCode`): the offers are read,
/// then one `api/circle-theme/session/join`. The coordinator keeps its own guards (signed-in owner, offers read, no
/// open group, write grant). The code is never logged or kept.
@MainActor final class L19PlayInviteLive: L19PlayInviteData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func l19JoinInvite(topicID: Int, code: String) async -> L19InviteOutcome {
        guard let session, session.isSignedIn else { return .signedOut }
        guard let circle = session.productionPlayCircle(topicID: topicID) ?? session.playCircle(topicID: topicID) else { return .notOpen }
        await circle.loadOffers()
        if circle.card != nil { return .alreadyInGroup }
        if circle.phase == "unknownOpen" { return .unconfirmed }
        guard circle.phase == "ready" else { return Self.outcome(circle.issue) }
        // Fewer than three offers: the theme is not open for playing together, and `open` would send nothing.
        guard circle.offers.count >= 3 else { return .notOpen }
        await circle.open(inviteCode: code)
        if circle.card != nil { return .joined }
        if circle.phase == "unknownOpen" { return .unconfirmed }
        return Self.outcome(circle.issue)
    }

    static func outcome(_ issue: PlayExperienceError?) -> L19InviteOutcome {
        switch issue {
        case .rejected(_, let message)?: return .refused(message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        case .unauthorized?: return .signedOut
        case .disabled?, .unsupported?: return .notOpen
        default: return .failed
        }
    }
}
