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
    @ObservationIgnored private(set) var rewards: JourneyNarrativeCoordinator?
    private(set) var hasRewards = false
    private(set) var hasTasks = false
    /// The run (`route.sessionID`) these answers belong to. 再玩一次, here or on another phone, starts another one.
    @ObservationIgnored private var runID: Int?
    @ObservationIgnored private var tasksOutdated = false

    /// The server has answered with this player's game, or a command of an earlier visit still waits for its result.
    var hasPlayerGame: Bool {
        guard let player else { return false }
        return (player.projection != nil && player.hasCurrentProjection) || player.pending != nil
    }

    /// Once per read of the play, as `PlayLiveToolsRun.look`: asks only for what has not answered yet, with the reads
    /// the hosted pages make themselves.
    func look(session: AppSession, scope: PlaySessionScope, topicID: Int?) {
        let run = session.playExperience(for: scope)?.snapshot?.route?.sessionID
        // Another run: everything is asked again, and its answers replace those of the earlier run.
        let another = Self.isAnotherRun(run, after: runID)
        if let run { runID = run }
        if another { tasksOutdated = true }
        player = session.playPlayer(scope: scope)
        if let player, another || player.projection == nil, player.phase != "loading" { Task { await player.load() } }
        casebook = session.journeyNarrative(scope: scope, topicID: topicID, query: .casebook)
        if let casebook, another || !hasCasebook {
            Task {
                await casebook.load()
                let has = Self.hasContent(casebook.document)
                if has != hasCasebook, has || another { hasCasebook = has }
            }
        }
        rewards = session.journeyNarrative(scope: scope, topicID: topicID, query: .backpack)
        if let rewards, another || !hasRewards {
            Task {
                await rewards.load()
                let has = Self.hasContent(rewards.document)
                if has != hasRewards, has || another { hasRewards = has }
            }
        }
    }

    /// A read without a run id says nothing about the run.
    static func isAnotherRun(_ run: Int?, after known: Int?) -> Bool {
        guard let run, let known else { return false }
        return run != known
    }

    /// The theme state the 任务 tab reads itself, asked until it holds a task. A team's tasks belong to the team backpack.
    func lookTasks(hasThemeRun: Bool, gap: PlayRuntimeGapProduction?) async {
        guard hasThemeRun, !hasTasks || tasksOutdated, let raw = await gap?.themeState() else { return }
        tasksOutdated = false
        var has = false
        if raw["scope"].text != "TEAM" {
            let state = PlayThemeGameplayCoordinator(rawView: raw)
            has = !state.actionRows.isEmpty || !state.plans.isEmpty || state.challenge.awaitingChallenge
        }
        if has != hasTasks { hasTasks = has }
    }

    /// What `JourneyNarrativeView` draws for a casebook or for the rewards; without any its page would be one empty line.
    private static func hasContent(_ document: JourneyNarrativeDocument?) -> Bool {
        switch document {
        case .casebook(let value)?:
            return value.total > 0 || !value.facts.isEmpty || !value.relations.isEmpty || !value.costs.isEmpty || !value.log.isEmpty
        case .backpack(let items)?:
            return items.contains { $0.reward?.isEmpty == false && $0.status != "none" }
        default: return false
        }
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

    // MARK: 各站奖励

    func journeyRewardsTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.story.rewards != nil, run.story.hasRewards else { return nil }
        let done = run.runtime?.snapshot.map { PlayToolsFacts.stationCounts($0).done } ?? 0
        return L19LiveTool(id: .journeyRewards, title: Self.words("playTools.rewards"),
                           subtitle: Self.words("playTools.rewards.subtitle \(done)"), symbol: "gift")
    }

    /// The rows are named after the stops, as the full play page names them.
    func journeyRewardsPage(_ session: AppSession, _ run: PlayLiveToolsRun, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        let stops = runtime.snapshot?.visibleNodes ?? []
        let names = Dictionary(stops.compactMap { stop in stop.playerName.map { (stop.id, $0) } }, uniquingKeysWith: { first, _ in first })
        return run.story.rewards.map {
            AnyView(JourneyNarrativeView(model: $0, imageReader: session.journeyNarrativeImageReader, nodeNames: names))
        }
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
