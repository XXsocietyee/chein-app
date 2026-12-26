import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 本局计分 of a scored orienteering run on the live play page: the app's existing score page (score, ledger, appeal, dispute,
/// sync, settlement, board) at this run's own round. The tools menu decides whether the row stands (`PlayLiveTools`).
@MainActor enum PlayLiveScoreTool {
    static let title = CheinCopy(zh: "本局计分", en: "Round score")
    static let detail = CheinCopy(zh: "得分记录、申诉和结算", en: "Entries, appeals and settlement")
    static let symbol = "number.circle"

    /// The round the server names for this run. Nil for every other play.
    struct Round: Equatable {
        let sessionID: Int
        let topicID: Int
        /// 0 for a run of a theme.
        let activityID: Int
    }

    static func round(_ snapshot: PlaySnapshot?, scope: PlaySessionScope) -> Round? {
        guard let sessionID = PlayLiveToolsRun.orientSessionID(snapshot),
              let topicID = snapshot?.result.topicID, topicID > 0 else { return nil }
        var activityID = 0
        if case .activity(let id) = scope { activityID = id }
        return Round(sessionID: sessionID, topicID: topicID, activityID: activityID)
    }

    /// True once the server gave this round's score. Scoring off, a refusal and a failed read draw no row.
    static func answers(_ round: Round, session: AppSession) async -> Bool {
        guard let read = PlayToolsSessionStatsRead.make(session: session),
              let scope = try? OrientSessionScope(topicID: round.topicID, activityID: round.activityID, productType: 1),
              case .ready? = await read(round.sessionID, scope) else { return false }
        return true
    }

    static func page(_ round: Round, session: AppSession) -> AnyView {
        AnyView(OrientScoreDeepLinkScreen(session: session, topicID: round.topicID, activityID: round.activityID,
                                          sessionID: round.sessionID))
    }
}
