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
        let scope: PlaySessionScope
    }

    static func round(_ snapshot: PlaySnapshot?, scope: PlaySessionScope) -> Round? {
        guard let sessionID = PlayLiveToolsRun.orientSessionID(snapshot),
              let topicID = snapshot?.result.topicID, topicID > 0 else { return nil }
        var activityID = 0
        if case .activity(let id) = scope { activityID = id }
        return Round(sessionID: sessionID, topicID: topicID, activityID: activityID, scope: scope)
    }

    /// True once the server gave this round's score. Scoring off, a refusal and a failed read draw no row.
    static func answers(_ round: Round, session: AppSession) async -> Bool {
        guard let read = PlayToolsSessionStatsRead.make(session: session),
              let orient = try? OrientSessionScope(topicID: round.topicID, activityID: round.activityID, productType: 1),
              case .ready? = await read(round.sessionID, orient) else { return false }
        return true
    }

    /// The tool's page. A finished run has no tools sheet: there it is one row for the finish page that opens the same
    /// page (结算, 成绩争议 and an appeal's answer come after the end), and nothing while the server gave no score.
    static func page(_ round: Round, session: AppSession) -> AnyView {
        let screen = OrientScoreDeepLinkScreen(session: session, topicID: round.topicID, activityID: round.activityID,
                                               sessionID: round.sessionID)
        guard let kept = PlayLiveTools.of(session).run(round.scope), let runtime = kept.runtime,
              runtime.snapshot?.availability == .completed else { return AnyView(screen) }
        let answer = PlayLiveScoreAnswer.of(runtime)
        answer.look(round, session: session)
        guard kept.hasScore || answer.hasScore else { return AnyView(EmptyView()) }
        return AnyView(PlayLiveScoreRow(screen: screen))
    }
}

/// Whether the server has a score for a finished run: the tools that ask during a run are not drawn after it.
@MainActor @Observable final class PlayLiveScoreAnswer {
    private(set) var hasScore = false
    @ObservationIgnored private weak var runtime: PlayExperienceCoordinator?
    @ObservationIgnored private var looked: PlayInteractionContext?
    private static var current: PlayLiveScoreAnswer?

    private init(runtime: PlayExperienceCoordinator) {
        self.runtime = runtime
    }

    /// Another run or another account has another coordinator, and starts without an answer.
    static func of(_ runtime: PlayExperienceCoordinator) -> PlayLiveScoreAnswer {
        if let current, current.runtime === runtime { return current }
        let created = PlayLiveScoreAnswer(runtime: runtime)
        current = created
        return created
    }

    /// Once per read of the play, until the score is there. Called while a view draws: nothing observed is written
    /// before the task runs.
    func look(_ round: PlayLiveScoreTool.Round, session: AppSession) {
        guard !hasScore, let context = runtime?.interactionContext, context != looked else { return }
        looked = context
        Task { if await PlayLiveScoreTool.answers(round, session: session) { hasScore = true } }
    }
}

/// 本局计分 on the finish page.
@MainActor private struct PlayLiveScoreRow: View {
    let screen: OrientScoreDeepLinkScreen
    @Environment(\.cheinLang) private var lang
    @State private var open = false

    var body: some View {
        CheinRow(PlayLiveScoreTool.title.text(lang), subtitle: PlayLiveScoreTool.detail.text(lang)) { open = true }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityIdentifier("play.finish.score")
            .sheet(isPresented: $open) {
                NavigationStack {
                    screen.toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("action.close") { open = false }
                                .accessibilityIdentifier("play.finish.score.close")
                        }
                    }
                }
            }
    }
}
