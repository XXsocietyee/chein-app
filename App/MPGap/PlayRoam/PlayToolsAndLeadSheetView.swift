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
    /// PLAY-r11-2: 证据卡 (station name + passText of finished stations); empty hides the row.
    public var evidenceCards: [PlayEvidenceCard] = []
    /// MP 游玩工具 我的游玩记录 (`openPSheet` record), subtitle 用时、站数和答题, right after 联系主办. Nil hides it.
    public var recordsDestination: (() -> AnyView)? = nil
    /// MP 游玩工具 本局线索 (`gameModule.enabled`, `openGameModuleFromTools`), subtitle 你已经知道的答案和选择. Nil hides it.
    public var gameModuleDestination: (() -> AnyView)? = nil
    /// MP 游玩工具 人物表 (`cast.on`, `openCastBill`), subtitle 这条线上的人. Nil hides the row. Set through `configured`.
    public var openCastBill: (() -> Void)? = nil
    /// MP 游玩工具 各站奖励 (`topicId`, `openJourneyRewards` → GET /api/play/journey/backpack), subtitle 已完成 N 站.
    /// Nil hides the row. Set through `configured`.
    public var rewardsDestination: (() -> AnyView)? = nil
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
    /// G8 tools_popups #14 (MP index.wxml:523-532): 背景音乐 only with `musicAvailable`, 旁白 only with `narrationAvailable`.
    public var showsMusic = true
    public var showsNarration = true
    /// G8 tools_popups #12 (MP index.wxml:510 `gpsLowAcc`): 到点提醒 reads 定位精度不足 · 可扫码完成.
    public var lowAccuracy = false
    /// G8 tools_popups #10 (MP index.wxml:437 我的角色, `hudChar.state === 'ok'`): pushes the character card. Nil hides the row.
    public var characterDestination: (() -> AnyView)? = nil
    /// G8 tools_popups #7 (MP index.wxml:416 背包与任务 + status line). Nil hides the row.
    public var backpackRow: PlayToolsBackpackRow? = nil
    /// G8 tools_popups #2 (MP index.wxml:376-405): the captain rows. `leadTicketScan` replaces the plain 扫成员票核销
    /// button with the existing scan flow; `leadGroupCodeDestination` pushes 展示整团码 inside the sheet.
    public var leadBusy = false
    public var leadUnlockReady = true
    public var leadTicketScan: AnyView? = nil
    public var leadGroupCodeDestination: (() -> AnyView)? = nil
    @State private var confirmCall = false
    @State private var broadcastAsk = false
    @State private var broadcastText = ""
    @State private var broadcastBusy = false
    @State private var broadcastNote: String?
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sessionStatsPhaseKey: Int {
        switch sessionStats {
        case .ready?: return 1
        case .loading?: return 2
        case .failed?: return 3
        case nil: return 0
        }
    }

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
        self.evidenceCards = evidenceCards
    }

    /// Sets the G8 optional rows without growing the initialiser.
    public func configured(_ change: (inout PlayToolsAndLeadSheetView) -> Void) -> PlayToolsAndLeadSheetView {
        var copy = self
        change(&copy)
        return copy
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
                        NavigationLink { recordsDestination() } label: {
                            Label {
                                Text("playx.themeRecords.title")
                                Text("playTools.records.subtitle")
                            } icon: { Image(systemName: "clock") }
                        }
                        .accessibilityIdentifier("playTools.records")
                    }
                }
                contentSection
                if let openCastBill {
                    Section {
                        Button(action: openCastBill) {
                            Label {
                                Text("playTools.cast")
                                Text("playTools.cast.subtitle")
                            } icon: { Image(systemName: "person.2") }
                        }
                        .accessibilityIdentifier("playTools.castBill")
                    }
                }
                if let gameModuleDestination {
                    Section {
                        NavigationLink { gameModuleDestination() } label: {
                            Label {
                                Text("playTools.gameModule")
                                Text("playTools.gameModule.subtitle")
                            } icon: { Image(systemName: "magnifyingglass") }
                        }
                        .accessibilityIdentifier("playTools.gameModule")
                    }
                }
                evidenceSection
                if !thoughts.isEmpty {
                    Section("playTools.thoughts.section") {
                        ForEach(thoughts) { item in
                            LabeledContent(item.name, value: item.statusText)
                        }
                    }
                }
                if chapterCount > 0 {
                    // G8 tools_popups #9 (MP index.wxml:426-431): one static row 本局读数 · 章节 N · 已完成 N · 还有游戏 N
                    // (已完成 = finished stations, 还有游戏 = game stations not yet done).
                    Section {
                        Label {
                            Text("playTools.stats.section")
                            Text("playTools.stats.line \(chapterCount) \(completedCount) \(remainingGamesCount)")
                                .cyNumericRoll(Double(completedCount))
                        } icon: { Image(systemName: "info.circle") }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playTools.stats")
                    }
                }
                if scoreDestination != nil || boardDestination != nil || characterDestination != nil {
                    Section {
                        if let characterDestination {
                            NavigationLink { characterDestination() } label: {
                                Label("advancedTeam.myRole", systemImage: "person.crop.circle")
                            }
                            .accessibilityIdentifier("playTools.character")
                        }
                        if let scoreDestination, !sessionStatsOff {
                            sessionStatsRows(scoreDestination)
                        }
                        if let boardDestination {
                            NavigationLink {
                                boardDestination()
                            } label: {
                                LabeledContent {
                                    if let rank = boardRank {
                                        Text("playTools.boardRank \(rank)")
                                            .cyNumericRoll(Double(rank))
                                    }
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
                                    detail: locationOn ? (lowAccuracy ? "playx.device.lowAccuracy" : "playTools.loc.remind.on") : "playTools.loc.remind.off",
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
                                    Text("playTools.rights.value \(rights.total) \(rights.redeemed)")
                                        .cyNumericRoll(Double(rights.redeemed))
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
                // MP pages/play/index.wxml:523-537 游玩工具: 背景音乐 / 旁白 only when the run has music / a voice (sound-prefs.js),
                // then 动态效果 (on = normal motion; subtitle 已减少 / 正常播放).
                Section("playTools.preferences.section") {
                    if showsMusic {
                        Toggle("playTools.pref.bgm", isOn: $bgmEnabled)
                            .cyHaptic(.selection, trigger: bgmEnabled)
                            .accessibilityIdentifier("playTools.pref.bgm")
                    }
                    if showsNarration {
                        Toggle("playTools.pref.narration", isOn: $narrationAutoplay)
                            .cyHaptic(.selection, trigger: narrationAutoplay)
                            .accessibilityIdentifier("playTools.pref.narration")
                    }
                    Toggle(isOn: Binding(get: { !reduceMotionOverride }, set: { reduceMotionOverride = !$0 })) {
                        Text("playTools.pref.motion")
                        Text(LocalizedStringKey(reduceMotionOverride ? "playTools.pref.motion.reduced" : "playTools.pref.motion.normal"))
                            .cyTextSwap(value: reduceMotionOverride)
                    }
                    .cyHaptic(.selection, trigger: reduceMotionOverride)
                    .accessibilityIdentifier("playTools.pref.reduceMotion")
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text("playTools.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done", action: onClose)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("playTools.sheet")
        .cyModal(isPresented: broadcastAsk, onDismiss: { broadcastAsk = false }) {
            CYModalPanel("playTools.team.broadcastTitle") {
                TextField("playTools.team.broadcastPlaceholder", text: $broadcastText)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x3)
                    .background(
                        CYDS.Tone.raised,
                        in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    )
            } footer: {
                VStack(spacing: 10) {
                    Button {
                        broadcastAsk = false
                        sendTeamBroadcast()
                    } label: {
                        Text("playTools.team.broadcastSend")
                    }
                    .buttonStyle(.cy(.primary, busy: broadcastBusy))
                    .disabled(broadcastText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || broadcastBusy)

                    Button {
                        broadcastAsk = false
                    } label: {
                        Text("playx.cancel")
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(broadcastBusy)
                }
            }
        }
    }

    private func locationRow(_ title: LocalizedStringKey, on: Bool, detail: LocalizedStringKey, symbol: String,
                             identifier: String) -> some View {
        // G8 tools_popups #13 (MP index.js:8252-8255): on or off, the row follows the location permission, so a tap
        // opens this app's Settings page (MP: 跟着定位权限走，去微信设置里改 / ask for location).
        Button { onLocationRow() } label: {
            LabeledContent {
                Text(on ? "playTools.loc.state.on" : "playTools.loc.state.off")
                    .cyTextSwap(value: on)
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
        Group {
            switch sessionStats {
            case .ready(let elapsed, let score, _, _)?:
                if let elapsed {
                    NavigationLink { destination() } label: {
                        LabeledContent {
                            Text(verbatim: elapsed).monospacedDigit()
                                .cyTextSwap(value: elapsed)
                        } label: {
                            Label("playTools.sessionElapsed", systemImage: "clock")
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("playTools.sessionElapsed")
                }
                NavigationLink { destination() } label: {
                    LabeledContent {
                        Text(verbatim: score).monospacedDigit()
                            .cyTextSwap(value: score)
                    } label: {
                        Label("playTools.currentScore", systemImage: "star.circle")
                    }
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                .accessibilityIdentifier("playTools.currentScore")
            case .loading?:
                // MP index.wxml sessStats loading: static text row, value …, spoken label only.
                LabeledContent {
                    Text(verbatim: "…")
                } label: {
                    Label("playTools.sessionScore", systemImage: "clock")
                        .cyShimmer(active: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: ChannelCopy.text(
                    "正在读取本局用时与得分",
                    "Reading run time and current score",
                    locale: locale
                )))
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                .accessibilityIdentifier("playTools.sessionScore.loading")
            case .failed?:
                Button(action: onRetrySessionStats) {
                    LabeledContent {
                        Text("playTools.sessionStatsRetry")
                    } label: {
                        Label("playTools.sessionStatsFailed", systemImage: "arrow.clockwise")
                    }
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                .accessibilityIdentifier("playTools.sessionScore.retry")
            case nil:
                NavigationLink { destination() } label: {
                    Label("playTools.sessionScore", systemImage: "clock")
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                .accessibilityIdentifier("playTools.sessionScore")
            }
        }
        .cyMotion(.smooth, value: sessionStatsPhaseKey)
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
                        .cyTextSwap(value: broadcastNote)
                        .cyFeedback(.success, trigger: broadcastNote)
                }
            }
            .cyShimmer(active: broadcastBusy)
        }
    }

    private func teamPositionLabel(arrived: Int, total: Int) -> some View {
        LabeledContent {
            Text(verbatim: "\(arrived)/\(total)")
                .cyNumericRoll(Double(arrived))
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
            // G11: the call confirm is a sheet with pinned buttons (was a system alert); same copy.
            .modifier(PlayResolvedConfirmSheet(
                isPresented: $confirmCall,
                title: appLocalized("playTools.contact.prompt \(contactCallee(contact))", locale: locale),
                confirmTitle: appLocalized("playTools.contact.call", locale: locale),
                cancelTitle: appLocalized("playx.cancel", locale: locale),
                isDestructive: false,
                identifier: "playTools.contact.call",
                onConfirm: { dial(contact) }
            ))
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
                if let leadTicketScan {
                    leadTicketScan
                } else {
                    Button("playTools.lead.scanMemberTicket", action: onVerifyMemberTicket)
                        .disabled(leadBusy)
                }
                if let leadGroupCodeDestination {
                    NavigationLink { leadGroupCodeDestination() } label: {
                        Label("playTools.lead.showGroupCode", systemImage: "qrcode")
                    }
                    .accessibilityIdentifier("playTools.lead.showGroupCode")
                } else {
                    Button("playTools.lead.showGroupCode", action: onShowGroupCode)
                }
                if !lead.isDirectorRun {
                    Button("playTools.lead.unlockNext") {
                        CYHaptic.primaryPress()
                        onUnlockNextChapter()
                    }
                        .cyShimmer(active: leadBusy)
                        .disabled(leadBusy || !leadUnlockReady)
                        .accessibilityIdentifier("playTools.lead.unlockNext")
                }
                ForEach(lead.skipRequests) { req in
                    Button {
                        CYHaptic.primaryPress()
                        onReleaseStation(req)
                    } label: {
                        VStack(alignment: .leading) {
                            Text("playTools.lead.releaseStation")
                            Text(verbatim: "\(req.nickname) · \(req.nodeName)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .cyShimmer(active: leadBusy)
                    .disabled(leadBusy)
                    .accessibilityIdentifier("playTools.lead.release.\(req.id)")
                }
                Button("playTools.lead.settle") {
                    CYHaptic.primaryPress()
                    onLeadSettle()
                }
                    .cyShimmer(active: leadBusy)
                    .disabled(leadBusy)
                    .accessibilityIdentifier("playTools.lead.settle")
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
                    LabeledContent("playTools.evidence") { Text("playTools.evidence.count \(evidenceCards.count)").monospacedDigit() }
                }
                .accessibilityIdentifier("playTools.evidence.list")
            }
        }
        // MP index.wxml:414 各站奖励 (`openJourneyRewards`), between 证据卡 and 背包与任务.
        if let rewardsDestination {
            Section {
                NavigationLink { rewardsDestination() } label: {
                    Label {
                        Text("playTools.rewards")
                        Text("playTools.rewards.subtitle \(completedCount)")
                    } icon: { Image(systemName: "gift") }
                }
                .accessibilityIdentifier("playTools.rewardsList")
            }
        }
        // G8 tools_popups #7 (MP index.wxml:416): 背包与任务 with its status line, right after 证据卡 / 各站奖励.
        if let backpackRow {
            Section {
                NavigationLink { backpackRow.destination() } label: {
                    Label {
                        Text("背包与任务")
                        if let subtitle = backpackRow.subtitle { Text(verbatim: subtitle) }
                    } icon: { Image(systemName: "backpack") }
                }
                .accessibilityIdentifier("playTools.backpack")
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
                        LabeledContent("playTools.evidence") { Text("playTools.evidence.count \(evidenceCount)").monospacedDigit() }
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
            Self.keyText(row.key)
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

    @ViewBuilder static func keyText(_ key: PlayJournalRow.Key) -> some View {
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

/// MP `openStory`: the station's full text with its cover.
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
                // MP components/story-sheet/index.wxml:7-8: the step label (第 N 站 / 我的第 K 步 / 此刻) above the text.
                PlayJournalListView.keyText(row.key)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("playTools.journal.story.step")
                if let cover = row.coverURL, let url = URL(string: cover) {
                    CYAsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Rectangle().fill(.fill.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .clipShape(.rect(cornerRadius: CYRadius.card))
                    .accessibilityHidden(true)
                }
                // MP story-sheet `sts__p`: one block per paragraph.
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(verbatim: paragraph)
                        .font(.body)
                        .textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle(Text(verbatim: row.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// G8 tools_popups #7: MP 游玩工具 背包与任务 — the status line (`zeroHpView` / 已归零 / 有待领取物品 / values) and the
/// page it opens.
public struct PlayToolsBackpackRow {
    public let subtitle: String?
    public let destination: () -> AnyView
    public init(subtitle: String?, destination: @escaping () -> AnyView) {
        self.subtitle = subtitle
        self.destination = destination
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
