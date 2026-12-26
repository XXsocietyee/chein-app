import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The story tools of the live play page's menu (`PlayLiveTools`): what they know about one run, and their wrappers.
/// Every page is the app's existing view on the coordinator `AppSession` already makes for the full play page.
@MainActor @Observable final class PlayLiveStoryRun {
    /// The player's own game of this activity (角色, 站点任务, 提示). Nil for a play without an activity.
    @ObservationIgnored private(set) var player: PlayPlayerGameCoordinator?
    /// Nil while the app's journey reads are off (`AppSession.journeyNarrative`).
    @ObservationIgnored private(set) var casebook: JourneyNarrativeCoordinator?
    /// Remembered: the hosted page clears its document when it closes.
    private(set) var hasCasebook = false
    private(set) var hasTasks = false

    /// The server has answered with this player's game, or a command of an earlier visit still waits for its result.
    var hasPlayerGame: Bool {
        guard let player else { return false }
        return (player.projection != nil && player.hasCurrentProjection) || player.pending != nil
    }

    /// Once per read of the play, as `PlayLiveToolsRun.look`: asks only for what has not answered yet, with the reads
    /// the hosted pages make themselves.
    func look(session: AppSession, scope: PlaySessionScope, topicID: Int?) {
        player = session.playPlayer(scope: scope)
        if let player, player.projection == nil, player.phase != "loading" { Task { await player.load() } }
        casebook = session.journeyNarrative(scope: scope, topicID: topicID, query: .casebook)
        if let casebook, !hasCasebook {
            Task {
                await casebook.load()
                if Self.hasContent(casebook.document) { hasCasebook = true }
            }
        }
    }

    /// The theme state the 任务 tab reads itself, asked until it holds a task. A team's tasks belong to the team backpack.
    func lookTasks(hasThemeRun: Bool, gap: PlayRuntimeGapProduction?) async {
        guard hasThemeRun, !hasTasks, let raw = await gap?.themeState(), raw["scope"].text != "TEAM" else { return }
        let state = PlayThemeGameplayCoordinator(rawView: raw)
        if !state.actionRows.isEmpty || !state.plans.isEmpty || state.challenge.awaitingChallenge { hasTasks = true }
    }

    /// The lists `JourneyNarrativeView` draws for a casebook; with none of them its page would be the one empty line.
    private static func hasContent(_ document: JourneyNarrativeDocument?) -> Bool {
        guard case .casebook(let value)? = document else { return false }
        return value.total > 0 || !value.facts.isEmpty || !value.relations.isEmpty || !value.costs.isEmpty || !value.log.isEmpty
    }
}

extension PlayLiveTools {
    // MARK: 案件册

    func casebookTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.story.casebook != nil, run.story.hasCasebook else { return nil }
        return L19LiveTool(id: .casebook, title: Self.words("journey.record.casebook"), symbol: "book.closed")
    }

    func casebookPage(_ session: AppSession, _ run: PlayLiveToolsRun) -> AnyView? {
        run.story.casebook.map { AnyView(JourneyNarrativeView(model: $0, imageReader: session.journeyNarrativeImageReader)) }
    }

    // MARK: 任务

    /// Its page is `backpackPage`, so it stands only while the backpack does.
    func storyTasksTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.story.hasTasks, run.backpack?.displayedBackpack?.sessionID != nil else { return nil }
        return L19LiveTool(id: .storyTasks, title: Self.words("playx.backpack.tab.game"), symbol: "checklist")
    }
}

/// 本局线索 of a run with a player game: the game page with the player's commands; 线索册 stands in the bar while it holds something.
struct PlayLiveCluesPage: View {
    let player: PlayPlayerGameCoordinator
    let device: (Int) -> PlayDeviceCaptureCoordinator
    let book: AnyView?

    var body: some View {
        PlayPlayerSessionView(model: player, deviceModel: device)
            .toolbar {
                if let book {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink { book } label: { Text("play.clues.title") }
                            .accessibilityIdentifier("play.live.clues.book")
                    }
                }
            }
    }
}
