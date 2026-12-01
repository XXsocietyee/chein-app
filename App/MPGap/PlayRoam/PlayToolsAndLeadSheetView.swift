import SwiftUI

/// `PLAY-6` / `PLAY-8`: Play tools sheet (`游玩工具`) with captain lead actions at the top
/// (matching MP `pages/play/index.wxml:289-340`).
public struct PlayToolsAndLeadSheetView: View {
    public let lead: PlayLeadToolsState
    public let evidenceCount: Int
    public let thoughts: [PlayStoryThoughtItem]
    public let chapterCount: Int
    public let completedCount: Int
    public let remainingGamesCount: Int
    @Binding public var bgmEnabled: Bool
    @Binding public var narrationAutoplay: Bool
    @Binding public var reduceMotionOverride: Bool

    public var onVerifyMemberTicket: () -> Void = {}
    public var onShowGroupCode: () -> Void = {}
    public var onUnlockNextChapter: () -> Void = {}
    public var onReleaseStation: (PlayLeadSkipRequest) -> Void = { _ in }
    public var onLeadSettle: () -> Void = {}
    public var onOpenCast: () -> Void = {}
    public var onOpenEvidenceCards: () -> Void = {}
    public var onOpenRewards: () -> Void = {}
    public var onOpenEntryCode: () -> Void = {}
    public var onClose: () -> Void = {}
    /// PLAY-6a: false hides 内容 (cast / evidence / rewards / entry code) when the host has no destinations for them.
    public var showsContentRows: Bool = true
    /// MP 本局读数 (`wx:if="{{mode!=2}}"`): one static row 章节 N · 已完成 N · 还有游戏 N.
    public var showsReadings: Bool = false
    /// MP 游玩工具 人物表 (`cast.on`, `openCastBill`). Nil hides the row.
    public var openCastBill: (() -> Void)? = nil
    /// MP 游玩工具 各站奖励 (`topicId && !isPreview`, `openJourneyRewards` → GET /api/play/journey/backpack). Nil hides the row.
    public var rewardsDestination: (() -> AnyView)? = nil
    /// MP 游玩工具 我的角色 (after 本局读数, before 本局用时). Nil hides the row.
    var characterDestination: (() -> AnyView)? = nil
    /// MP `musicAvailable` (`hasMusic`: theme music or a chapter clip). False hides 背景音乐.
    var showsMusic: Bool = true
    /// MP 游玩工具 我的游玩记录 (`themeBag.inventoryEnabled && scope !== 'TEAM'`), right after 联系主办. Nil hides it.
    var recordsDestination: (() -> AnyView)? = nil
    /// MP 游玩工具 本局线索 (`gameModule.enabled`), after 人物表. Nil hides it.
    var gameModuleDestination: (() -> AnyView)? = nil
    /// MP 游玩工具 背包与任务 (`themeBag.sessionId`), after 各站奖励. Nil hides it.
    var backpackDestination: (() -> AnyView)? = nil
    /// PLAY-r11-2: 证据卡 (station name + passText of finished stations); empty hides the row.
    public var evidenceCards: [PlayEvidenceCard] = []
    /// mp-journey r3: MP 游玩工具 city rows 自动记录足迹 / 到点提醒 follow the location permission (`gpsOk`).
    /// nil hides both rows; tapping an off row asks for location (MP `onLocationRowTap`).
    public var locationOn: Bool? = nil
    public var onLocationRow: () -> Void = {}
    /// mp-journey r3: MP 游玩工具 队伍位置 (`lead.exists`, value arrived/total). Nil or not started hides the row.
    public var teamLead: PlayLeadProgress? = nil
    /// mp-journey r3: MP 游玩工具 旅程手记 (`buildJournal`). Nil hides the row.
    public var journalRows: [PlayJournalRow]? = nil
    public var journalAttributes: [PlayRouteAttribute] = []
    /// mp-journey r3: MP mode-2 我的权益 (`merchantCount` 家 · 已核销 `merchantDoneCount` 家). Nil hides the row.
    public var rights: PlayToolsRights? = nil
    public var onRights: () -> Void = {}
    /// mp-journey r3: MP mode 2 lists only 自动记录足迹, after 旅程手记, with its own copy. Non-nil switches to that row
    /// (true = perk-only topic: 走过的路会记下来). Needs `locationOn`.
    public var freeTrackPerkOnly: Bool? = nil
    /// mp-journey r3: MP 同行者榜 row (mode != 2), pushed; nil hides the row.
    public var boardDestination: (() -> AnyView)? = nil
    /// mp-journey r3: MP 游玩工具 本局用时 · 当前得分 (`sessStats`, mode 1 with an orient `routeState.sessionId`; both open
    /// 本局成绩), pushed right before 同行者榜. Nil hides the row.
    public var scoreDestination: (() -> AnyView)? = nil
    /// MP `sessStats` (`loadSessionStats`): nil before the read (one 本局用时 · 当前得分 link), `.loading` (static row with
    /// …), `.failed` (暂时没有读到 · 重试), `.ready` (本局用时 when there is an elapsed time, 当前得分, 同行者榜 第 N 名).
    public var sessionStats: PlayToolsSessionStats? = nil
    /// MP: scoring is off for this round (`ORIENT_SCORING_DISABLED` / `NOT_APPLICABLE`), so the score rows stay hidden.
    public var sessionStatsOff: Bool = false
    public var onRetrySessionStats: () -> Void = {}
    /// mp-journey r3: MP 游玩工具 入场码 (`wx:if="{{regId && !isPreview && !isMock}}"`, `openTicketFromTools` →
    /// `scene-qr-ticket`). The run's ticket registration id; nil or 0 hides the row.
    public var entryCodeRegistrationID: Int? = nil
    /// mp-journey-b r3: MP 游玩工具 联系主办 / 联系商家 (`wx:if="{{playContact}}"`, after the lead rows): dial only,
    /// the number stays off screen; tap asks 拨打「name」的电话？ first (`callPlayContact`). Nil hides the row.
    public var contact: PlayContact? = nil
    /// mp-journey-b r3: MP 队伍位置 tap = `leadBroadcastFromTools` → 队长广播 prompt (对全队说一句…) → `POST
    /// /api/club/lead/broadcast`; returns the server line (r.msg, else 已广播). Nil keeps the row as a value only.
    public var onTeamBroadcast: ((String) async -> String)? = nil
    @State private var confirmCall = false
    @State private var broadcastAsk = false
    @State private var broadcastText = ""
    @State private var broadcastBusy = false
    @State private var broadcastNote: String?
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale

    public init(
        lead: PlayLeadToolsState = PlayLeadToolsState(),
        evidenceCount: Int = 0,
        thoughts: [PlayStoryThoughtItem] = [],
        chapterCount: Int = 0,
        completedCount: Int = 0,
        remainingGamesCount: Int = 0,
        bgmEnabled: Binding<Bool> = .constant(true),
        narrationAutoplay: Binding<Bool> = .constant(false),
        reduceMotionOverride: Binding<Bool> = .constant(false),
        onVerifyMemberTicket: @escaping () -> Void = {},
        onShowGroupCode: @escaping () -> Void = {},
        onUnlockNextChapter: @escaping () -> Void = {},
        onReleaseStation: @escaping (PlayLeadSkipRequest) -> Void = { _ in },
        onLeadSettle: @escaping () -> Void = {},
        onOpenCast: @escaping () -> Void = {},
        onOpenEvidenceCards: @escaping () -> Void = {},
        onOpenRewards: @escaping () -> Void = {},
        onOpenEntryCode: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {},
        showsContentRows: Bool = true,
        showsReadings: Bool = false,
        openCastBill: (() -> Void)? = nil,
        rewardsDestination: (() -> AnyView)? = nil,
        evidenceCards: [PlayEvidenceCard] = [],
        locationOn: Bool? = nil,
        onLocationRow: @escaping () -> Void = {},
        teamLead: PlayLeadProgress? = nil,
        journalRows: [PlayJournalRow]? = nil,
        journalAttributes: [PlayRouteAttribute] = [],
        boardDestination: (() -> AnyView)? = nil,
        scoreDestination: (() -> AnyView)? = nil,
        sessionStats: PlayToolsSessionStats? = nil,
        sessionStatsOff: Bool = false,
        onRetrySessionStats: @escaping () -> Void = {},
        rights: PlayToolsRights? = nil,
        onRights: @escaping () -> Void = {},
        freeTrackPerkOnly: Bool? = nil,
        entryCodeRegistrationID: Int? = nil,
        contact: PlayContact? = nil,
        onTeamBroadcast: ((String) async -> String)? = nil
    ) {
        self.contact = contact
        self.onTeamBroadcast = onTeamBroadcast
        self.entryCodeRegistrationID = entryCodeRegistrationID
        self.freeTrackPerkOnly = freeTrackPerkOnly
        self.rights = rights
        self.onRights = onRights
        self.teamLead = teamLead
        self.journalRows = journalRows
        self.journalAttributes = journalAttributes
        self.boardDestination = boardDestination
        self.scoreDestination = scoreDestination
        self.sessionStats = sessionStats
        self.sessionStatsOff = sessionStatsOff
        self.onRetrySessionStats = onRetrySessionStats
        self.locationOn = locationOn
        self.onLocationRow = onLocationRow
        self.lead = lead
        self.evidenceCount = evidenceCount
        self.thoughts = thoughts
        self.chapterCount = chapterCount
        self.completedCount = completedCount
        self.remainingGamesCount = remainingGamesCount
        self._bgmEnabled = bgmEnabled
        self._narrationAutoplay = narrationAutoplay
        self._reduceMotionOverride = reduceMotionOverride
        self.onVerifyMemberTicket = onVerifyMemberTicket
        self.onShowGroupCode = onShowGroupCode
        self.onUnlockNextChapter = onUnlockNextChapter
        self.onReleaseStation = onReleaseStation
        self.onLeadSettle = onLeadSettle
        self.onOpenCast = onOpenCast
        self.onOpenEvidenceCards = onOpenEvidenceCards
        self.onOpenRewards = onOpenRewards
        self.onOpenEntryCode = onOpenEntryCode
        self.onClose = onClose
        self.showsContentRows = showsContentRows
        self.showsReadings = showsReadings
        self.openCastBill = openCastBill
        self.rewardsDestination = rewardsDestination
        self.evidenceCards = evidenceCards
    }

    private var entryRegistration: Int? {
        guard let id = entryCodeRegistrationID, id > 0 else { return nil }
        return id
    }

    public var body: some View {
        NavigationStack {
            Form {
                leadSection
                contactSection
                if let recordsDestination {
                    Section {
                        NavigationLink { recordsDestination() } label: { Label("playx.themeRecords.title", systemImage: "clock") }
                            .accessibilityIdentifier("playTools.records")
                    }
                }
                contentSection
                if let openCastBill {
                    Section {
                        Button(action: openCastBill) { Label("playTools.cast", systemImage: "person.2") }
                            .accessibilityIdentifier("playTools.cast")
                    }
                }
                if let gameModuleDestination {
                    Section {
                        NavigationLink { gameModuleDestination() } label: { Label("playTools.gameModule", systemImage: "magnifyingglass") }
                            .accessibilityIdentifier("playTools.gameModule")
                    }
                }
                evidenceSection
                if let rewardsDestination {
                    Section {
                        NavigationLink { rewardsDestination() } label: { Label("playTools.rewards", systemImage: "gift") }
                            .accessibilityIdentifier("playTools.rewards")
                    }
                }
                if let backpackDestination {
                    Section {
                        NavigationLink { backpackDestination() } label: { Label("playTools.backpackTasks", systemImage: "bag") }
                            .accessibilityIdentifier("playTools.backpack")
                    }
                }
                if !thoughts.isEmpty {
                    Section("playTools.thoughts.section") {
                        ForEach(thoughts) { item in
                            LabeledContent(item.name, value: item.statusText)
                        }
                    }
                }
                if showsReadings {
                    // MP pages/play/index.wxml 本局读数: a static row, the three numbers in one line.
                    Section {
                        Label {
                            Text("playTools.stats.section")
                            Text("playTools.stats.line \(chapterCount) \(completedCount) \(remainingGamesCount)").monospacedDigit()
                        } icon: { Image(systemName: "info.circle") }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playTools.stats")
                    }
                }
                if let characterDestination {
                    Section {
                        NavigationLink { characterDestination() } label: { Label("playTools.character", systemImage: "person.crop.square") }
                            .accessibilityIdentifier("playTools.character")
                    }
                }
                if scoreDestination != nil || boardDestination != nil {
                    Section {
                        if let scoreDestination, !sessionStatsOff {
                            sessionStatsRows(scoreDestination)
                        }
                        if let boardDestination {
                            NavigationLink {
                                boardDestination()
                            } label: {
                                LabeledContent {
                                    if let rank = boardRank { Text("playTools.boardRank \(rank)").monospacedDigit() }
                                } label: {
                                    Label("playx.leaderboard", systemImage: "person.3")
                                }
                            }
                            .accessibilityIdentifier("playTools.board")
                        }
                    }
                }
                teamPositionSection
                if let locationOn, freeTrackPerkOnly == nil {
                    // mp-journey r3 (MP pages/play/index.wxml 游玩工具, city orientation): 自动记录足迹, 到点提醒.
                    // Both follow the location permission; an off row reads dimmed and asks for location on tap.
                    Section {
                        locationRow("playTools.loc.track", on: locationOn,
                                    detail: locationOn ? "playTools.loc.track.on" : "playTools.loc.track.off",
                                    symbol: "point.topleft.down.to.point.bottomright.curvepath", identifier: "playTools.loc.track")
                        locationRow("playTools.loc.remind", on: locationOn,
                                    detail: locationOn ? "playTools.loc.remind.on" : "playTools.loc.remind.off",
                                    symbol: "bell", identifier: "playTools.loc.remind")
                    }
                }
                // mp-journey r3: MP 游玩工具 lists 入场码 then 旅程手记 after 本局读数 / 扫码到达 / 切换章节 / 队伍位置,
                // just above the preferences.
                if showsContentRows || journalRows != nil || rights != nil || entryRegistration != nil {
                    Section {
                        if let rights {
                            Button(action: onRights) {
                                LabeledContent {
                                    Text("playTools.rights.value \(rights.total) \(rights.redeemed)").monospacedDigit()
                                } label: {
                                    Label("playTools.rights", systemImage: "gift")
                                }
                            }
                            .accessibilityIdentifier("playTools.rights")
                        }
                        if let entryRegistration {
                            NavigationLink {
                                PlayEntryCodeDestination(registrationID: entryRegistration)
                            } label: {
                                Label("playTools.entryCode", systemImage: "ticket")
                            }
                            .accessibilityIdentifier("playTools.entryCode")
                        } else if showsContentRows {
                            Button("playTools.entryCode", action: onOpenEntryCode)
                                .accessibilityIdentifier("playTools.entryCode")
                        }
                        if let journalRows {
                            NavigationLink {
                                PlayJournalListView(rows: journalRows, attributes: journalAttributes)
                            } label: {
                                Label("playTools.journal", systemImage: "book.pages")
                            }
                            .accessibilityIdentifier("playTools.journal")
                        }
                    }
                }
                if let locationOn, let perkOnly = freeTrackPerkOnly {
                    Section {
                        locationRow("playTools.loc.track", on: locationOn,
                                    detail: locationOn ? (perkOnly ? "playTools.loc.free.on.perk" : "playTools.loc.free.on") : "playTools.loc.free.off",
                                    symbol: "point.topleft.down.to.point.bottomright.curvepath", identifier: "playTools.loc.track")
                    }
                }
                // MP pages/play/index.wxml 游玩工具, last three rows: 背景音乐 / 旁白 / 动态效果 (on = normal motion,
                // subtitle 已减少 / 正常播放). The MP shows no group title above them.
                Section {
                    if showsMusic {
                        Toggle("playTools.pref.bgm", isOn: $bgmEnabled)
                            .accessibilityIdentifier("playTools.pref.bgm")
                    }
                    Toggle("playTools.pref.voice", isOn: $narrationAutoplay)
                        .accessibilityIdentifier("playTools.pref.narration")
                    Toggle(isOn: Binding(get: { !reduceMotionOverride }, set: { reduceMotionOverride = !$0 })) {
                        Text("playTools.pref.motion")
                        Text(LocalizedStringKey(reduceMotionOverride ? "playTools.pref.motion.reduced" : "playTools.pref.motion.normal"))
                    }
                    .accessibilityIdentifier("playTools.pref.reduceMotion")
                }
            }
            .navigationTitle(Text("playTools.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done", action: onClose)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("playTools.sheet")
    }

    private func locationRow(_ title: LocalizedStringKey, on: Bool, detail: LocalizedStringKey, symbol: String,
                             identifier: String) -> some View {
        Button { if !on { onLocationRow() } } label: {
            LabeledContent {
                Text(on ? "playTools.loc.state.on" : "playTools.loc.state.off")
            } label: {
                Label { Text(title); Text(detail) } icon: { Image(systemName: symbol) }
            }
        }
        .foregroundStyle(on ? Color.primary : Color.secondary)
        .accessibilityIdentifier(identifier)
    }

    /// MP 同行者榜 `dv`: 第 N 名 once the score read has a rank.
    private var boardRank: Int? {
        if case .ready(_, _, let rank, _)? = sessionStats { return rank }
        return nil
    }

    /// MP `pages/play/index.wxml:349-356`: 本局用时 / 当前得分 both open 本局成绩.
    @ViewBuilder private func sessionStatsRows(_ destination: @escaping () -> AnyView) -> some View {
        switch sessionStats {
        case .ready(let elapsed, let score, _, _)?:
            if let elapsed {
                NavigationLink { destination() } label: {
                    LabeledContent {
                        Text(verbatim: elapsed).monospacedDigit()
                    } label: {
                        Label("playTools.sessionElapsed", systemImage: "clock")
                    }
                }
                .accessibilityIdentifier("playTools.sessionElapsed")
            }
            NavigationLink { destination() } label: {
                LabeledContent {
                    Text(verbatim: score).monospacedDigit()
                } label: {
                    Label("playTools.currentScore", systemImage: "star.circle")
                }
            }
            .accessibilityIdentifier("playTools.currentScore")
        case .loading?:
            LabeledContent {
                ProgressView()
            } label: {
                Label("playTools.sessionScore", systemImage: "clock")
            }
            .accessibilityIdentifier("playTools.sessionScore.loading")
        case .failed?:
            Button(action: onRetrySessionStats) {
                LabeledContent {
                    Text("playTools.sessionStatsRetry")
                } label: {
                    Label("playTools.sessionStatsFailed", systemImage: "arrow.clockwise")
                }
            }
            .accessibilityIdentifier("playTools.sessionScore.retry")
        case nil:
            NavigationLink { destination() } label: {
                Label("playTools.sessionScore", systemImage: "clock")
            }
            .accessibilityIdentifier("playTools.sessionScore")
        }
    }

    /// MP 队伍位置 (`lead.exists && !lead.freeEntry`): value `lead.arrived/lead.total`; the tap opens 队长广播
    /// (`leadBroadcastFromTools`), a one-line prompt sent to the whole team, then the team progress is read again.
    @ViewBuilder private var teamPositionSection: some View {
        if let teamLead, teamLead.exists, !teamLead.freeEntry {
            let arrived = teamLead.arrived ?? 0
            let total = teamLead.total ?? teamLead.members.count
            Section {
                if onTeamBroadcast != nil {
                    Button {
                        broadcastText = ""
                        broadcastAsk = true
                    } label: {
                        teamPositionLabel(arrived: arrived, total: total)
                    }
                    .disabled(broadcastBusy)
                    .accessibilityIdentifier("playTools.team")
                } else {
                    teamPositionLabel(arrived: arrived, total: total)
                        .accessibilityIdentifier("playTools.team")
                }
                if let broadcast = teamLead.broadcast, !broadcast.isEmpty {
                    LabeledContent("playTools.team.broadcast") { Text(verbatim: broadcast) }
                }
                if let broadcastNote {
                    Text(verbatim: broadcastNote).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .alert("playTools.team.broadcastTitle", isPresented: $broadcastAsk) {
                TextField("playTools.team.broadcastPlaceholder", text: $broadcastText)
                Button("playTools.team.broadcastSend") { sendTeamBroadcast() }
                Button("playx.cancel", role: .cancel) {}
            }
        }
    }

    private func teamPositionLabel(arrived: Int, total: Int) -> some View {
        LabeledContent {
            Text(verbatim: "\(arrived)/\(total)").monospacedDigit()
                .accessibilityLabel(Text("a11y.value.ofTotal \(Int(arrived)) \(Int(total))"))
        } label: {
            Label("playTools.team", systemImage: "person.3")
        }
    }

    private func sendTeamBroadcast() {
        let text = broadcastText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let onTeamBroadcast, !text.isEmpty, !broadcastBusy else { return }
        broadcastBusy = true
        Task {
            let note = await onTeamBroadcast(text)
            broadcastNote = note
            broadcastBusy = false
        }
    }

    /// MP `callPlayContact`: confirm with the name (else 商家 / 主办), then dial; no number on screen.
    @ViewBuilder private var contactSection: some View {
        if let contact {
            Section {
                Button { confirmCall = true } label: {
                    Label(LocalizedStringKey(contact.merchant ? "playTools.contact.merchant" : "playTools.contact.host"), systemImage: "phone")
                }
                .accessibilityIdentifier("playTools.contact")
            }
            .alert(Text("playTools.contact.prompt \(contactCallee(contact))"), isPresented: $confirmCall) {
                Button("playTools.contact.call") { dial(contact) }
                Button("playx.cancel", role: .cancel) {}
            }
        }
    }

    private func contactCallee(_ contact: PlayContact) -> String {
        if !contact.name.isEmpty { return contact.name }
        return appLocalized(contact.merchant ? "playTools.contact.merchantName" : "playTools.contact.hostName", locale: locale)
    }

    private func dial(_ contact: PlayContact) {
        let digits = contact.phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:" + digits) else { return }
        openURL(url)
    }

    @ViewBuilder private var leadSection: some View {
        if lead.exists && lead.isLeader {
            Section("playTools.lead.section") {
                Button("playTools.lead.scanMemberTicket", action: onVerifyMemberTicket)
                Button("playTools.lead.showGroupCode", action: onShowGroupCode)
                if !lead.isDirectorRun {
                    Button("playTools.lead.unlockNext", action: onUnlockNextChapter)
                }
                ForEach(lead.skipRequests) { req in
                    Button {
                        onReleaseStation(req)
                    } label: {
                        VStack(alignment: .leading) {
                            Text("playTools.lead.releaseStation")
                            Text(verbatim: "\(req.nickname) · \(req.nodeName)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Button("playTools.lead.settle", action: onLeadSettle)
            }
        }
    }

    /// PLAY-r11-2: MP play-help.wxml:58-66 证据卡 sheet, as a pushed system list.
    @ViewBuilder private var evidenceSection: some View {
        if !evidenceCards.isEmpty {
            Section {
                NavigationLink {
                    List(evidenceCards) { card in
                        VStack(alignment: .leading, spacing: 4) {
                            if let title = card.title { Text(verbatim: title).font(.headline) }
                            Text(verbatim: card.text).textSelection(.enabled)
                        }
                        .accessibilityIdentifier("playTools.evidence.\(card.id)")
                    }
                    .navigationTitle(Text("playTools.evidence"))
                    .navigationBarTitleDisplayMode(.inline)
                } label: {
                    LabeledContent("playTools.evidence") { Text(verbatim: "\(evidenceCards.count)").monospacedDigit() }
                }
                .accessibilityIdentifier("playTools.evidence.list")
            }
        }
    }

    /// Content rows show only when the host wires them (a no-op default would be a dead button).
    @ViewBuilder private var contentSection: some View {
        if showsContentRows {
            Section("playTools.content.section") {
                Button("playTools.cast", action: onOpenCast)
                if evidenceCount > 0 {
                    Button {
                        onOpenEvidenceCards()
                    } label: {
                        LabeledContent("playTools.evidence") { Text(verbatim: "\(evidenceCount)").monospacedDigit() }
                    }
                }
                Button("playTools.rewards", action: onOpenRewards)
            }
        }
    }
}

/// mp-journey r3: MP 旅程手记 sheet — one row per station: key (第 N 站 / 此刻 / 前路未知), title, first line.
/// Rows ahead of the next station stay closed and show a placeholder instead of their text (no spoilers).
struct PlayJournalListView: View {
    let rows: [PlayJournalRow]
    var attributes: [PlayRouteAttribute] = []
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        List {
            if rows.isEmpty && attributes.isEmpty {
                ContentUnavailableView("playTools.journal.empty", systemImage: "book.pages").listRowBackground(Color.clear)
            }
            if !attributes.isEmpty {
                Section {
                    ForEach(Array(attributes.enumerated()), id: \.offset) { _, attribute in
                        LabeledContent {
                            Text(verbatim: attribute.valueText).monospacedDigit()
                        } label: {
                            Text(verbatim: attribute.label)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .accessibilityIdentifier("playTools.journal.attributes")
            }
            ForEach(rows) { row in
                if let head = row.chapterHead, !head.isEmpty {
                    Text(verbatim: head).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        .listRowSeparator(.hidden)
                }
                if row.opensStory {
                    NavigationLink {
                        PlayJournalStoryView(row: row)
                    } label: {
                        rowLabel(row)
                    }
                    .accessibilityIdentifier("playTools.journal.\(row.id)")
                } else {
                    rowLabel(row)
                        .accessibilityIdentifier("playTools.journal.\(row.id)")
                }
            }
        }
        .navigationTitle(Text("playTools.journal"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rowLabel(_ row: PlayJournalRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            keyText(row.key)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(row.key == .now ? CYColor.brand : Color.secondary)
                .frame(minWidth: 64, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: row.title).font(.body)
                if row.redacted {
                    Text(verbatim: "xxxxxxxxx xxxxx xxxxxxxx xxxx").font(.subheadline)
                        .redacted(reason: .placeholder)
                        .accessibilityHidden(true)
                } else if let excerpt = row.excerpt {
                    Text(verbatim: excerpt).font(.subheadline).foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                }
            }
        }
        .foregroundStyle(row.opensStory ? Color.primary : Color.secondary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func keyText(_ key: PlayJournalRow.Key) -> some View {
        switch key {
        case .station(let number):
            Text("playTools.journal.station \(number)")
        case .step(let number):
            Text("playTools.journal.step \(number)")
        case .now:
            Text("playTools.journal.now")
        case .ahead:
            Text("playTools.journal.ahead")
        case .notYet:
            Text("playTools.journal.notYet")
        }
    }
}

/// MP `openStory` → `components/story-sheet`: the step (第 N 站 / 此刻 …) over the title, the cover only when there is one,
/// then the text split into paragraphs.
struct PlayJournalStoryView: View {
    let row: PlayJournalRow

    private var paragraphs: [String] {
        (row.story ?? "").components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    stepText.font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(verbatim: row.title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                }
                if let cover = row.coverURL, let url = URL(string: cover) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Rectangle().fill(.fill.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .clipShape(.rect(cornerRadius: CYRadius.card))
                    .accessibilityHidden(true)
                }
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(verbatim: paragraph).font(.body).textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle(Text(verbatim: row.title))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("playTools.journal.story")
    }

    private var stepText: Text {
        switch row.key {
        case .station(let number): return Text("playTools.journal.station \(number)")
        case .step(let number): return Text("playTools.journal.step \(number)")
        case .now: return Text("playTools.journal.now")
        case .ahead: return Text("playTools.journal.ahead")
        case .notYet: return Text("playTools.journal.notYet")
        }
    }
}

/// mp-journey r3: the 我的权益 counts for the free-exploration 游玩工具 row.
public struct PlayToolsRights: Equatable {
    public let total: Int
    public let redeemed: Int
    public init(total: Int, redeemed: Int) {
        self.total = total
        self.redeemed = redeemed
    }
}

/// MP `pages/play/index.js` `_applyRoute`: `doneCount` (finished stations) and `remainingGameCount` (stations with a
/// game template — `normNode` `hasTemplate`: an enabled advanced section, or validationMethod 1/2/3/4/6 — not yet done).
/// City orientation only; the 本局读数 row is hidden in mode 2.
enum PlayToolsReadings {
    static func doneStations(in snapshot: PlaySnapshot) -> Int {
        snapshot.visibleNodes.filter(snapshot.isDone).count
    }
    static func remainingGames(in snapshot: PlaySnapshot) -> Int {
        snapshot.visibleNodes.filter { hasTemplate($0) && !snapshot.isDone($0) }.count
    }
    static func hasTemplate(_ node: PlayNode) -> Bool {
        if hasAdvanced(node.advancedConfig) { return true }
        return [1, 2, 3, 4, 6].contains(node.validationMethod ?? 0)
    }
    /// MP: any section other than `schemaVersion` that is an object with a truthy `enabled`.
    static func hasAdvanced(_ config: PlayJSONValue?) -> Bool {
        guard var value = config else { return false }
        if case .string(let encoded) = value {
            guard let decoded = try? JSONDecoder().decode(PlayJSONValue.self, from: Data(encoded.utf8)) else { return false }
            value = decoded
        }
        guard case .object(let fields) = value else { return false }
        return fields.contains { key, section in
            guard key != "schemaVersion", case .object(let config) = section else { return false }
            switch config["enabled"] {
            case .bool(let on)?: return on
            case .number(let n)?: return n != 0
            case .string(let text)?: return !text.isEmpty
            case .object?, .array?: return true
            default: return false
            }
        }
    }
}
