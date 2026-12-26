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

// MARK: 伏笔

extension PlayLiveTools {
    /// MP index.wxml 伏笔: only the ones the server already sent for this run.
    func thoughtsTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let thoughts = run.runtime.map({ PlayToolsFacts.thoughts($0.storyThoughts) }), !thoughts.isEmpty else { return nil }
        let done = thoughts.filter(\.isDone).count
        return L19LiveTool(id: .thoughts, title: Self.words("playTools.thoughts.section"),
                           subtitle: CheinCopy(zh: "已应验 \(done)/\(thoughts.count)", en: "\(done) of \(thoughts.count) came true"), symbol: "sparkles")
    }
}

@MainActor struct PlayLiveThoughtsPage: View {
    let model: PlayExperienceCoordinator
    @Environment(\.cheinLang) private var lang

    /// 已应验, n/N 步, or 还没应验 where the server gives no count.
    static func state(_ thought: PlayStoryThoughtItem) -> CheinCopy {
        if thought.isDone { return CheinCopy(zh: "已应验", en: "Came true") }
        guard thought.needed > 0 else { return CheinCopy(zh: "还没应验", en: "Not yet") }
        return CheinCopy(zh: "\(thought.progress)/\(thought.needed) 步", en: "\(thought.progress) of \(thought.needed) steps")
    }

    var body: some View {
        let thoughts = PlayToolsFacts.thoughts(model.storyThoughts)
        List {
            ForEach(thoughts) { thought in
                LabeledContent {
                    Text(verbatim: Self.state(thought).text(lang)).monospacedDigit()
                } label: {
                    Text(verbatim: thought.name)
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .accessibilityElement(children: .combine)
            }
        }
        .overlay {
            // The play was read again without them while the page was up.
            if thoughts.isEmpty {
                CYEmptyState(systemImage: "sparkles", verbatimTitle: CheinCopy(zh: "现在没有伏笔", en: "Nothing here right now").text(lang))
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text("playTools.thoughts.section"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("play.live.thoughts")
    }
}

// MARK: 旅程手记 · 入场码 · 人物表 (play-session.js sheet `tools`)

extension PlayLiveTools {
    func journalTool(_ snapshot: PlaySnapshot) -> L19LiveTool? {
        guard !PlayJournal.rows(in: snapshot).isEmpty || !PlayJournal.attributes(in: snapshot).isEmpty else { return nil }
        return L19LiveTool(id: .journal, title: CheinCopy(zh: "旅程手记", en: "Journey notes"),
                           subtitle: CheinCopy(zh: "路过的站和它们的故事", en: "Your stops and their stories"), symbol: "book")
    }

    /// The registration is the page's (`l19PlayRegistration`), so the sheet drops this row when the link named none.
    func entryCodeTool() -> L19LiveTool? {
        L19LiveTool(id: .entryCode, title: CheinCopy(zh: "入场码", en: "Entry code"), symbol: "qrcode")
    }

    /// Only a play whose read names a cast (MP `cast.on`).
    func castTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let config = run.runtime.flatMap({ CastRuntimeFacts(raw: $0.castPayload).config }), !config.cast.isEmpty else { return nil }
        return L19LiveTool(id: .cast, title: CheinCopy(zh: "人物表", en: "Cast"),
                           subtitle: CheinCopy(zh: "这条线上的人", en: "The people on this route"), symbol: "person.2")
    }
}

@MainActor struct PlayLiveJournalPage: View {
    let model: PlayExperienceCoordinator

    var body: some View {
        PlayJournalListView(rows: model.snapshot.map(PlayJournal.rows(in:)) ?? [],
                            attributes: model.snapshot.map(PlayJournal.attributes(in:)) ?? [])
            .scrollContentBackground(.hidden)
            .background(CYColor.bgPage)
    }
}

/// The ticket wallet's own code page for the registration this play was opened from.
@MainActor struct PlayLiveEntryCodePage: View {
    let session: AppSession
    @Environment(\.l19PlayRegistration) private var registration
    /// Kept while the page is up: another coordinator would drop the code on screen.
    @State private var model: VerificationCodeCoordinator?

    var body: some View {
        ZStack {
            CYColor.bgPage.ignoresSafeArea()
            if let model { VerificationCodeView(model: model) }
        }
        .onAppear {
            guard model == nil, let registration else { return }
            model = session.makeVerificationCodeCoordinator(target: .init(kind: .ticket, id: registration))
        }
    }
}

@MainActor struct PlayLiveCastPage: View {
    let model: PlayExperienceCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let facts = CastRuntimeFacts(raw: model.castPayload)
        if let config = facts.config {
            CastPlaybillView(config: config, profile: facts.profile, routeName: model.snapshot?.result.topicName, reopened: true) { dismiss() }
                .toolbarColorScheme(.dark, for: .navigationBar)
        } else {
            // The run was read again without a cast while the page was up.
            CYEmptyState(systemImage: "person.2",
                         verbatimTitle: CheinCopy(zh: "现在没有人物表", en: "No cast to show right now").text(lang))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CYColor.bgPage)
                .accessibilityIdentifier("play.live.cast.none")
        }
    }
}
