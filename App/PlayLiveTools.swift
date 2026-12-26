import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The tools menu of the live play page (CheinUI `L19LiveTools.swift`): which tools exist for a run, and their pages.
/// Every page is the app's existing view on its existing coordinator, wired as `SessionPlayRuntimeView` wires it.
/// To add a tool: a case in `L19LiveToolID`, one `…Tool` function named in `tools`, one `…Page` function named in `page`.
@MainActor final class PlayLiveTools {
    private weak var session: AppSession?
    private var runs: [PlaySessionScope: PlayLiveToolsRun] = [:]

    init(session: AppSession) { self.session = session }

    private static var current: PlayLiveTools?

    /// One per app session, so a redraw keeps what the tools have read.
    static func of(_ session: AppSession) -> PlayLiveTools {
        if let current, current.session === session { return current }
        let created = PlayLiveTools(session: session)
        current = created
        return created
    }

    /// The rows in the design's order. A tool the server or the run does not say exists is nil and draws no row.
    /// Called from a view's body: the coordinators are `@Observable`, so an answer that lands later redraws the list.
    func tools(scope: PlaySessionScope) -> [L19LiveTool] {
        guard let session, let run = run(scope) else { return [] }
        // The play is being read again (or that read failed): the page keeps what it shows, and so does the menu.
        guard let snapshot = run.runtime?.snapshot else { return run.lastTools }
        run.look(session: session, snapshot: snapshot)
        let rows: [L19LiveTool?] = [
            runTool(run), journalTool(snapshot), entryCodeTool(), leadTool(run), teamTool(run), trailTool(run), treeBookTool(snapshot), castTool(run), cluesTool(run), thoughtsTool(run), casebookTool(run),
            journeyRewardsTool(run), backpackTool(run), storyTasksTool(run), teamBackpackTool(run), tradeTool(run), plansTool(run),
            characterTool(session, run), lifeTagsTool(run), recordTool(run), scoreTool(run, snapshot), leaderboardTool(run), contactTool(run), xmasCardTool(run, snapshot),
            reminderTool(snapshot)
        ]
        run.lastTools = rows.compactMap { $0 }
        return run.lastTools
    }

    func page(_ tool: L19LiveToolID, scope: PlaySessionScope) -> AnyView? {
        guard let session, let run = run(scope), let runtime = run.runtime else { return nil }
        let page: AnyView?
        switch tool {
        case .run: page = runPage(runtime)
        case .journal: page = AnyView(PlayLiveJournalPage(model: runtime))
        case .entryCode: page = AnyView(PlayLiveEntryCodePage(session: session))
        case .cast: page = AnyView(PlayLiveCastPage(model: runtime))
        case .reminder: page = nil
        case .clues: page = cluesPage(session, run, runtime)
        case .thoughts: page = AnyView(PlayLiveThoughtsPage(model: runtime))
        case .casebook: page = casebookPage(session, run)
        case .journeyRewards: page = journeyRewardsPage(session, run, runtime)
        case .backpack: page = backpackPage(session, run, tab: .items)
        case .storyTasks: page = backpackPage(session, run, tab: .game)
        case .team: page = teamPage(session, run, runtime)
        case .lead: page = leadPage(session, runtime)
        case .trail: page = trailPage(run)
        case .treeBook: page = treeBookPage(runtime)
        case .teamBackpack: page = teamBackpackPage(session, run)
        case .trade: page = tradePage(session, run)
        case .plans: page = plansPage(session, run, runtime)
        case .character: page = characterPage(session, run)
        case .lifeTags: page = PlayLiveTags.page(session: session, tags: run.tags, runtime: runtime, topicID: run.topicID)
        case .record: page = recordPage(run)
        case .score: page = PlayLiveScoreTool.round(runtime.snapshot, scope: run.scope).map { PlayLiveScoreTool.page($0, session: session) }
        case .leaderboard: page = leaderboardPage(session, runtime)
        case .contact: page = contactPage(run)
        case .xmasCard: page = xmasCardPage(runtime)
        }
        return page.map { hosted($0, session: session, run: run) }
    }

    /// The run values `SessionPlayRuntimeView` sets on its page, for the views that read them.
    private func hosted(_ page: AnyView, session: AppSession, run: PlayLiveToolsRun) -> AnyView {
        AnyView(page
            .environment(\.playThemeReplay, PlayThemeReplayBridge.binding(session: session, scope: run.scope, topicID: run.topicID))
            .environment(\.playRuntimeGap, PlayRuntimeGapBridge.binding(session: session, scope: run.scope, topicID: run.topicID))
            .environment(\.nativePlatformRuntime, session.nativePlatformRuntime)
            .privacySensitive())
    }

    /// The state of one run. `playExperience` hands out another coordinator after a sign-out, a new sign-in or a role
    /// change, and with it everything read for the earlier one goes.
    func run(_ scope: PlaySessionScope) -> PlayLiveToolsRun? {
        guard let runtime = session?.playExperience(for: scope) else { runs = [:]; return nil }
        if let known = runs[scope], known.runtime === runtime { return known }
        let created = PlayLiveToolsRun(scope: scope, runtime: runtime)
        runs[scope] = created
        return created
    }

    // MARK: 暂停这一局 / 继续这一局

    /// A run with a clock (city orientation), once its saved record is read, so the row says what is true now.
    private func runTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let runtime = run.runtime, run.clockRead, runtime.gameplayMode == .cityOrientation,
              runtime.snapshot?.result.allDone != true, runtime.clock.phase != .ended,
              runtime.canManageRun || PlayLiveRunWords.trouble(runtime) != nil else { return nil }
        let phase = runtime.clock.phase
        return L19LiveTool(id: .run, title: PlayLiveRunWords.action(phase),
                           subtitle: PlayLiveRunWords.trouble(runtime) ?? PlayLiveRunWords.detail(phase), symbol: "clock")
    }

    private func runPage(_ runtime: PlayExperienceCoordinator) -> AnyView? {
        AnyView(PlayLiveRunPage(model: runtime))
    }

    // MARK: 队伍 (PlayLiveTeamTools.swift)

    /// Only while the server names this player's team and its members.
    private func teamTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard case .activity = run.scope, let lead = run.runtime?.lead, lead.exists, !lead.members.isEmpty else { return nil }
        return L19LiveTool(id: .team, title: CheinCopy(zh: "队伍", en: "Team"), subtitle: PlayLiveTeamWords.arrived(lead), symbol: "person.3")
    }

    private func teamPage(_ session: AppSession, _ run: PlayLiveToolsRun, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        guard case .activity(let activityID) = run.scope else { return nil }
        return AnyView(PlayLiveTeamPage(model: runtime, activityID: activityID)
            .environment(\.playerGapService, session.playerGapService))
    }

    // MARK: 带队 (PlayLiveTeamTools.swift)

    /// Only while the server says this player leads: also before the team exists, for 开始行程.
    private func leadTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard case .activity = run.scope, run.runtime?.lead?.isLeader == true else { return nil }
        return L19LiveTool(id: .lead, title: PlayLiveTeamWords.lead,
                           subtitle: PlayLiveTeamWords.waiting(run.runtime?.lead?.skipRequests.count ?? 0) ?? CheinCopy(zh: "开始、放行、验票和结算", en: "Start, release, scan tickets, settle"), symbol: "flag")
    }

    private func leadPage(_ session: AppSession, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        AnyView(PlayLiveLeadPage(model: runtime).environment(\.playerGapService, session.playerGapService))
    }

    // MARK: 队友位置 (PlayLiveTeamTools.swift)

    /// Only while the page's own trail read says this team has it.
    private func trailTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let trail = run.trail?.model, trail.state.available else { return nil }
        return L19LiveTool(id: .trail, title: Self.words("playerGap.trail.title"),
                           subtitle: trail.showsSharingIndicator ? CheinCopy(zh: "正在共享大致位置", en: "Sharing your area") : nil, symbol: "location")
    }

    private func trailPage(_ run: PlayLiveToolsRun) -> AnyView? {
        AnyView(PlayLiveTrailPage(run: run))
    }

    // MARK: 树册 (PlayLiveXmasTools.swift)

    /// Only a run whose read carries the Christmas look.
    private func treeBookTool(_ snapshot: PlaySnapshot) -> L19LiveTool? {
        guard PlayLiveXmasHunt.isOn(snapshot) else { return nil }
        let trees = PlayLiveXmasHunt.trees(snapshot)
        guard !trees.isEmpty else { return nil }
        return L19LiveTool(id: .treeBook, title: PlayLiveXmasWords.book, subtitle: PlayLiveXmasWords.count(trees), symbol: "tree")
    }

    private func treeBookPage(_ runtime: PlayExperienceCoordinator) -> AnyView? {
        AnyView(PlayLiveTreeBookPage(model: runtime))
    }

    // MARK: 圣诞卡 (PlayLiveXmasTools.swift)

    /// Only a finished hunt. The live page then shows the finish page, which draws `xmasCardPage` itself.
    private func xmasCardTool(_ run: PlayLiveToolsRun, _ snapshot: PlaySnapshot) -> L19LiveTool? {
        guard PlayLiveXmasHunt.finale(snapshot, member: run.runtime?.soundMember) != nil else { return nil }
        return L19LiveTool(id: .xmasCard, title: PlayLiveXmasWords.card, subtitle: PlayLiveXmasWords.cardDetail, symbol: "gift")
    }

    private func xmasCardPage(_ runtime: PlayExperienceCoordinator) -> AnyView? {
        guard let snapshot = runtime.snapshot, PlayLiveXmasHunt.finale(snapshot, member: runtime.soundMember) != nil else { return nil }
        return AnyView(PlayLiveXmasCardRow(model: runtime))
    }

    // MARK: 本局线索 (the player's game with its commands, and 线索册: collected clues and evidence cards)

    private func cluesTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        let clues = run.backpack?.displayedBackpack?.clues ?? []
        let evidence = run.runtime?.snapshot.map(PlayRunKeepsakes.passTextEvidence(in:)) ?? []
        // The title is that of the page behind it: the player's game (`PlayPlayerSessionView`) or 线索册 (`PlayClueDrawer`).
        let row = L19LiveTool(id: .clues, title: Self.words(run.story.hasPlayerGame ? "playx.player.title" : "play.clues.title"),
                              subtitle: CheinCopy(zh: "你已经知道的", en: "What you know so far"), symbol: "magnifyingglass")
        if run.story.hasPlayerGame { return row }
        guard !clues.isEmpty || !evidence.isEmpty else { return nil }
        return row
    }

    private func cluesPage(_ session: AppSession, _ run: PlayLiveToolsRun, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        let book = AnyView(PlayClueDrawer(model: runtime, backpack: run.backpack, openBackpack: nil, pushed: true)
            .modifier(PlayLiveToolGround()))
        guard run.story.hasPlayerGame, let player = run.story.player else { return book }
        let clues = run.backpack?.displayedBackpack?.clues ?? []
        let evidence = runtime.snapshot.map(PlayRunKeepsakes.passTextEvidence(in:)) ?? []
        let scope = run.scope
        return AnyView(PlayLiveCluesPage(player: player, device: { nodeID in
            session.playDevice(scope: scope, nodeID: nodeID, lifetime: runtime.makeInteractionLifetime())
        }, book: clues.isEmpty && evidence.isEmpty ? nil : book))
    }

    // MARK: 背包

    /// As the old 游玩工具 row: only while the server's theme state has a session.
    private func backpackTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let bag = run.backpack?.displayedBackpack, bag.sessionID != nil else { return nil }
        return L19LiveTool(id: .backpack, title: Self.words("playx.backpack.title"), subtitle: Self.contents(bag), symbol: "backpack")
    }

    private static func contents(_ bag: PlayThemeBackpack) -> CheinCopy? {
        guard let zh = PlayToolsFacts.backpackSubtitle(bag, locale: Locale(identifier: "zh-Hans")),
              let en = PlayToolsFacts.backpackSubtitle(bag, locale: Locale(identifier: "en")) else { return nil }
        return CheinCopy(zh: zh, en: en)
    }

    private func backpackPage(_ session: AppSession, _ run: PlayLiveToolsRun, tab: PlayThemeBackpackView.Tab) -> AnyView? {
        run.backpack.map {
            AnyView(PlayLiveBackpackPage(model: $0, records: run.records, title: run.topicName, imageReader: session.journeyNarrativeImageReader, tab: tab))
        }
    }

    // MARK: 团队背包

    /// Only a team's run, and only after the server gave this activity's team backpack once. A team has no backpack of one
    /// player (`api/play/theme/state` refuses it), so this page also holds the team's values, tasks, hints and clues.
    private func teamBackpackTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.hasTeamBackpack else { return nil }
        return L19LiveTool(id: .teamBackpack, title: Self.words("play.teamBackpack.title"),
                           subtitle: run.exchange.teamBag.flatMap { Self.contents($0) }, symbol: "person.2")
    }

    private func teamBackpackPage(_ session: AppSession, _ run: PlayLiveToolsRun) -> AnyView? {
        run.teamBackpack.map {
            AnyView(PlayTeamBackpackView(model: $0, page: run.exchange.team, imageReader: session.journeyNarrativeImageReader))
        }
    }

    // MARK: 我的游玩记录

    /// Only after the server listed a run: a refused or empty list would open a page with nothing on it.
    private func recordTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard let records = run.records, records.isAvailable, !records.rows.isEmpty else { return nil }
        return L19LiveTool(id: .record, title: Self.words("playx.themeRecords.title"), symbol: "star")
    }

    private func recordPage(_ run: PlayLiveToolsRun) -> AnyView? {
        run.records.map { AnyView(PlayThemeRecordsView(model: $0, title: run.topicName)) }
    }

    // MARK: 同行者榜

    /// Only after the server answered this run's board once.
    private func scoreTool(_ run: PlayLiveToolsRun, _ snapshot: PlaySnapshot) -> L19LiveTool? {
        guard run.hasScore, PlayLiveScoreTool.round(snapshot, scope: run.scope) != nil else { return nil }
        return L19LiveTool(id: .score, title: PlayLiveScoreTool.title, subtitle: PlayLiveScoreTool.detail, symbol: PlayLiveScoreTool.symbol)
    }

    /// 新生活总结 (PlayLiveTagTools.swift), only after the server answered with something in it.
    private func lifeTagsTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.tags.hasSummary else { return nil }
        return L19LiveTool(id: .lifeTags, title: Self.words("playx.os.title"),
                           subtitle: run.tags.hasTags ? Self.words("playx.os.tags") : nil, symbol: "tag")
    }

    /// Free exploration has no board (MP index.wxml `mode!=2`).
    private func leaderboardTool(_ run: PlayLiveToolsRun) -> L19LiveTool? {
        guard run.hasBoard else { return nil }
        guard run.runtime?.gameplayMode != .freeExploration else { return nil }
        return L19LiveTool(id: .leaderboard, title: Self.words("playx.leaderboard"), symbol: "list.number")
    }

    private func leaderboardPage(_ session: AppSession, _ runtime: PlayExperienceCoordinator) -> AnyView? {
        AnyView(PlayCompanionBoardView(model: runtime, orientSessionID: PlayLiveToolsRun.orientSessionID(runtime.snapshot),
                                       orientRead: OrientScoreBoardRead.make(session: session))
            .modifier(PlayLiveToolGround()))
    }

    /// A row carries the title its page already has in the catalogue.
    static func words(_ key: String.LocalizationValue) -> CheinCopy {
        CheinCopy(zh: appLocalized(key, locale: Locale(identifier: "zh-Hans")), en: appLocalized(key, locale: Locale(identifier: "en")))
    }
}

/// What the tools know about one run. After each read of the play it asks once what only the server can say: the theme
/// state, the run's saved clock, and (until they have answered) the records, the team backpack and the board. These are the reads the
/// hosted pages make themselves, on the same coordinators.
@MainActor @Observable final class PlayLiveToolsRun {
    let scope: PlaySessionScope
    @ObservationIgnored private(set) weak var runtime: PlayExperienceCoordinator?
    /// `restoreRun` has answered at least once; before that the clock's phase is only its default.
    private(set) var clockRead = false
    private(set) var hasBoard = false
    private(set) var hasScore = false
    /// The team trail of the page that holds this run now (`PlayLiveTeamHost`). The page owns it; the tools only show it.
    var trail: TeamTrailHost?
    @ObservationIgnored private var gapService: PlayerGapService?
    @ObservationIgnored var lastTools: [L19LiveTool] = []
    @ObservationIgnored private(set) var topicID: Int?
    @ObservationIgnored private(set) var topicName: String?
    @ObservationIgnored private(set) var backpack: PlayThemeBackpackCoordinator?
    @ObservationIgnored private(set) var records: PlayThemeRecordsCoordinator?
    @ObservationIgnored private(set) var teamBackpack: PlayTeamBackpackCoordinator?
    @ObservationIgnored let story = PlayLiveStoryRun()
    @ObservationIgnored let tags = PlayLiveTagRun()
    /// 物资交换 and the other tools of `PlayLiveExchangeTools.swift`.
    @ObservationIgnored let exchange = PlayLiveExchangeRun()
    @ObservationIgnored private let auxiliary = PlayThemeAuxiliaryStore()
    @ObservationIgnored private var looked: PlayInteractionContext?
    @ObservationIgnored private var teamAnswered = false

    init(scope: PlaySessionScope, runtime: PlayExperienceCoordinator) {
        self.scope = scope
        self.runtime = runtime
    }

    /// One service for every visit of this run: a stop still on its way to the server (`TeamAreaStopRetry`) is found by
    /// the service it was sent with, so a new yes can wait for it.
    func trailService(_ session: AppSession) -> PlayerGapService? {
        if gapService == nil { gapService = session.playerGapService }
        return gapService
    }

    /// The team backpack exists once a read of it succeeded; a later failed read keeps the row, and the page says so.
    var hasTeamBackpack: Bool {
        guard let teamBackpack else { return false }
        if exchange.teamBag != nil { return true }
        if teamBackpack.phase == .ready || teamBackpack.phase == .empty { teamAnswered = true }
        return teamAnswered
    }

    /// City orientation with an orient session reads the orient board, as `PlayExperienceView.orientBoardSessionID`.
    static func orientSessionID(_ snapshot: PlaySnapshot?) -> Int? {
        guard let result = snapshot?.result, result.mode == 1, let id = result.routeState?.sessionID, id > 0 else { return nil }
        return id
    }

    /// Takes the coordinators for this snapshot and starts the reads, once per read of the play (`interactionContext`
    /// changes with each). Called while a view draws, so nothing observed is written before the tasks run.
    func look(session: AppSession, snapshot: PlaySnapshot) {
        topicID = snapshot.result.topicID
        topicName = snapshot.result.topicName
        let models = auxiliary.models(revision: session.sessionRevision, scope: scope, topicID: topicID,
                                      provider: session.playThemeAuxiliaryProvider)
        records = models.records
        backpack = models.backpack
        // `play/nodes` does not name the team; the run's own team read does (`exchange.team`).
        if case .activity(let activityID) = scope, (snapshot.result.teamID ?? 0) > 0 || exchange.teamBag != nil {
            if teamBackpack == nil { teamBackpack = session.playTeamBackpack(activityID: activityID) }
        } else {
            teamBackpack = nil
            teamAnswered = false
        }
        guard let runtime, let context = runtime.interactionContext, context != looked else { return }
        looked = context
        story.look(session: session, scope: scope, topicID: topicID)
        tags.look(session: session, runtime: runtime)
        exchange.look(session: session, scope: scope, snapshot: snapshot)
        if runtime.gameplayMode == .cityOrientation {
            Task {
                await runtime.restoreRun()
                if !clockRead { clockRead = true }
            }
        }
        if let backpack {
            let gap = PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: topicID)
            Task { [records] in
                await backpack.refresh()
                await story.lookTasks(hasThemeRun: backpack.displayedBackpack?.sessionID != nil, gap: gap)
                // The records list theme sessions, so a play without one is not asked.
                guard let records, records.rows.isEmpty, backpack.displayedBackpack?.sessionID != nil else { return }
                await records.open()
            }
        }
        if let teamBackpack, !teamAnswered { Task { await teamBackpack.reload() } }
        if !hasScore, let round = PlayLiveScoreTool.round(snapshot, scope: scope) {
            Task { if await PlayLiveScoreTool.answers(round, session: session) { hasScore = true } }
        }
        if !hasBoard {
            let orientID = Self.orientSessionID(snapshot), orientRead = OrientScoreBoardRead.make(session: session)
            Task { if await Self.boardAnswers(runtime, orientID: orientID, orientRead: orientRead) { hasBoard = true } }
        }
    }

    /// The same two reads as `PlayCompanionBoardView`: the orient board, else the play's.
    private static func boardAnswers(_ runtime: PlayExperienceCoordinator, orientID: Int?,
                                     orientRead: ((Int) async throws -> OrientSessionLeaderboard)?) async -> Bool {
        if let orientID, let orientRead, (try? await orientRead(orientID)) != nil { return true }
        return (try? await runtime.readLeaderboard()) != nil
    }
}

/// The player ground under a hosted page that was drawn on its own sheet before.
private struct PlayLiveToolGround: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(CYColor.bgPage)
    }
}

/// `PlayThemeBackpackView` as the play page opens it: imported games only where the server has them, 查看本局结果 to the records.
private struct PlayLiveBackpackPage: View {
    let model: PlayThemeBackpackCoordinator
    let records: PlayThemeRecordsCoordinator?
    let title: String?
    let imageReader: (any RetainedPublicImageReading)?
    /// The tab the page opens at.
    let tab: PlayThemeBackpackView.Tab
    @Environment(\.externalGameSession) private var externalGameSession
    /// 打开任务: the tools sheet closes, then the stop opens on the live page.
    @Environment(\.l19OpenStop) private var openStop

    var body: some View {
        PlayThemeBackpackView(model: model, externalGamesEnabled: ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession?.baseURL),
                              resultDestination: result, openStop: openStop, imageReader: imageReader, tab: tab,
                              title: tab == .game ? "playx.backpack.tab.game" : "playx.backpack.title")
    }

    private var result: (() -> AnyView)? {
        guard let records else { return nil }
        return { AnyView(PlayThemeRecordsView(model: records, title: title)) }
    }
}

/// The run clock's words (play-session.js `tools`: 暂停这一局 / 继续这一局 and their second lines).
@MainActor enum PlayLiveRunWords {
    static func action(_ phase: PlayRunClock.Phase) -> CheinCopy {
        switch phase {
        case .running: return CheinCopy(zh: "暂停这一局", en: "Pause this run")
        case .paused: return CheinCopy(zh: "继续这一局", en: "Resume this run")
        case .idle, .ended: return CheinCopy(zh: "开始计时", en: "Start the clock")
        }
    }

    /// The page carries the words of its row; an ended run has no row.
    static func title(_ phase: PlayRunClock.Phase) -> CheinCopy {
        phase == .ended ? CheinCopy(zh: "本局计时", en: "Run clock") : action(phase)
    }

    static func detail(_ phase: PlayRunClock.Phase) -> CheinCopy? {
        switch phase {
        case .running: return CheinCopy(zh: "计时停下，进度保留", en: "Stops the clock, keeps progress")
        case .paused: return CheinCopy(zh: "计时从暂停处接着走", en: "The clock picks up where it stopped")
        case .idle, .ended: return nil
        }
    }

    static func state(_ phase: PlayRunClock.Phase) -> CheinCopy {
        switch phase {
        case .running: return CheinCopy(zh: "计时中", en: "Running")
        case .paused: return CheinCopy(zh: "已暂停", en: "Paused")
        case .idle: return CheinCopy(zh: "未开始", en: "Not started")
        case .ended: return CheinCopy(zh: "已结束", en: "Ended")
        }
    }

    /// What went wrong with the saved clock, from the coordinator's own two flags.
    static func trouble(_ model: PlayExperienceCoordinator) -> CheinCopy? {
        switch (model.localRecoveryFailed, model.remoteRunSaveFailed) {
        case (true, true): return CheinCopy(zh: "计时没有保存", en: "Your time wasn't saved")
        case (true, false): return CheinCopy(zh: "计时暂时不可用", en: "The clock isn't available right now")
        case (false, true): return CheinCopy(zh: "计时没能同步，已保存在本机。", en: "Your time couldn't be synced. It's kept on this phone.")
        case (false, false): return nil
        }
    }
}

/// Pause and resume of the run on the coordinator's own `pauseRun` / `startRun`, the calls of `PlayExperienceView`.
@MainActor struct PlayLiveRunPage: View {
    let model: PlayExperienceCoordinator
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var asking = false
    @State private var busy = false
    /// `startRun` returns without a word when it may not start.
    @State private var refused = false

    private var phase: PlayRunClock.Phase { model.clock.phase }

    var body: some View {
        List {
            Section {
                clock
                if let trouble = PlayLiveRunWords.trouble(model) {
                    Label { Text(verbatim: trouble.text(lang)) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("play.live.run.trouble")
                }
                if refused {
                    Text(verbatim: CheinCopy(zh: "暂时无法计时，请稍后重试", en: "The clock can't run right now. Try again later.").text(lang))
                        .foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("play.live.run.refused")
                }
            }
            if phase != .ended {
                Section { action.listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CYColor.bgPage)
        .navigationTitle(Text(verbatim: PlayLiveRunWords.title(phase).text(lang)))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.impact, trigger: phase)
        .alert(Text(verbatim: CheinCopy(zh: "暂停这一局？", en: "Pause this run?").text(lang)), isPresented: $asking) {
            Button(CheinCopy(zh: "暂停", en: "Pause").text(lang)) { pause() }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            if let detail = PlayLiveRunWords.detail(.running) { Text(verbatim: detail.text(lang)) }
        }
        // Closing the sheet reads the play again; a save on its way ends first.
        .interactiveDismissDisabled(busy)
        .accessibilityIdentifier("play.live.run")
    }

    private var clock: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Text(verbatim: PlayLiveRunWords.state(phase).text(lang)).foregroundStyle(CYColor.textSecondary)
            if !typeSize.isAccessibilitySize { Spacer() }
            if phase == .running {
                // The coordinator's clock only stores a value on a pause; while it runs the time is read each second.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    time(model.clock.elapsed(monotonicNow: ProcessInfo.processInfo.systemUptime))
                }
            } else {
                time(model.clock.elapsedSeconds)
            }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(phase == .running ? .updatesFrequently : [])
        .accessibilityIdentifier("play.live.run.clock")
    }

    private func time(_ seconds: Int) -> some View {
        Text(verbatim: PlayRunElapsedText.format(seconds)).font(.title2.weight(.semibold)).monospacedDigit()
    }

    @ViewBuilder private var action: some View {
        if model.canManageRun {
            if phase == .running {
                Button { asking = true } label: { words(PlayLiveRunWords.action(phase)) }
                    .buttonStyle(.cy(.secondary))
                    .disabled(busy)
                    .accessibilityIdentifier("play.live.run.pause")
            } else {
                Button { start() } label: { words(PlayLiveRunWords.action(phase)) }
                    .buttonStyle(.cyPrimary)
                    .disabled(busy)
                    .accessibilityIdentifier("play.live.run.resume")
            }
        } else {
            // A save that is not settled: read the record again, as opening the play does.
            Button { check() } label: { words(CheinCopy(zh: "重新检查", en: "Check again")) }
                .buttonStyle(.cy(.secondary))
                .disabled(busy)
                .accessibilityIdentifier("play.live.run.check")
        }
    }

    private func words(_ copy: CheinCopy) -> some View {
        Text(verbatim: copy.text(lang)).frame(maxWidth: .infinity)
    }

    private func pause() {
        run { await model.pauseRun(now: ProcessInfo.processInfo.systemUptime, savedAt: Int64(Date().timeIntervalSince1970 * 1000)) }
    }

    private func start() {
        model.startRun(now: ProcessInfo.processInfo.systemUptime)
        refused = model.clock.phase != .running
    }

    private func check() { run { await model.restoreRun() } }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        guard !busy else { return }
        busy = true
        refused = false
        Task {
            await work()
            busy = false
        }
    }
}
