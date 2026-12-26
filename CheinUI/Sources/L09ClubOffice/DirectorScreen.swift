import CheinDesign
import CheinRoute
import SwiftUI

/// `club-director` — 活动导演台, the host console for one session of a game topic
/// (`proto/pages/clubs-b/club-director.js`; the mini-program folded it into topic-detail). Opened from the club's
/// 管理 tab (活动导演台 on a game project → sheet 选择场次) and from `club-workbench`.
/// States are the prototype's: running (H4 进行中 · 结束活动), confirmed (H3 已确认 · 开始准备 → preparing), selfrun
/// (进行中 · 去核销), ended (H6 · 查看结算报告 → recap), preparing (D1 准备总览), recap (D9 活动复盘), series (E1 场次系列),
/// loading (`.cdirect-sk`), error, network, empty; merchants / merchant-invite open the 商家 / 邀请商家 sheets over the
/// running console; f-empty … f-loading are the 邀请商家 kit form and merchant-confirm is that form with the centred
/// confirm card up. Old links keep working through the prototype's aliases (live / normal → running, not-started →
/// confirmed, offline → network); paused → running and no-permission → error. Pop-ups are the kit's: A
/// alerts for the confirms, C / D sheets, toasts through `office.report`. With `L09DirectorData` registered (a
/// signed-in leader) the page is `DirectorLiveScreen`: the same parts with the session's data; the samples below stay
/// for the review host. DEBUG `live-*` states show the live page with scripted answers (`L09DirectorLiveSample`).
struct DirectorScreen: View {
    static let states: [String] = [
        "running", "confirmed", "selfrun", "ended", "preparing", "recap", "series", "loading", "error", "network", "empty",
        "merchants", "merchant-invite", "merchant-confirm", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"
    ]

    /// The prototype's `ALIAS` for old state names (paused → running, no-permission → error).
    static func canonical(_ state: String) -> String {
        switch state {
        case "normal", "live", "unknown", "paused": "running"
        case "not-started": "confirmed"
        case "offline": "network"
        case "no-permission": "error"
        default: state
        }
    }

    @State private var state: String
    /// The state as linked, before the prototype's aliases (`live-*`, `recap` for the live D9 push).
    private let requested: String
    private let activityID: Int?
    @State private var boardOn = true
    /// The prototype's `D`: 向导 picked, 现场事件 on 暂停本站, 定向广播 to 三队, the four switches.
    @State private var role = 1
    @State private var who = ""
    @State private var mode = 0
    @State private var scope = 1
    @State private var broadcastTeams: Set<String> = ["san"]
    @State private var broadcastRole = "guide"
    @State private var memberFilter = "all"
    @State private var openToMerchants = true
    @State private var playerBroadcast = true
    @State private var pinned = true
    @State private var membersOnly = false
    @State private var broadcast = CheinData.samplesAllowed ? "第 3 站商家临时排队，先去第 4 站，回头再补。" : ""
    @State private var sheet: L09DirPill?
    @State private var ask: L09DirAsk?
    @State private var asking = false
    @State private var blocked = 0
    @State private var cancelled = false
    /// 定向广播 opened from 成员: the HTML's second layer (no 范围 label, 发送).
    @State private var broadcastLayer = false
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params

    /// 编辑主题内容 with the session's real theme id when the link names one (#935 opens the live theme page).
    private var themeLink: String {
        guard let topicID = L09Params.int(params, "topicId") else { return "club-topic-detail" }
        return CheinLink.to("club-topic-detail") + "?topicId=\(topicID)"
    }
    @Environment(\.cheinLang) private var lang

    init(state: String, activityID: Int? = nil) {
        requested = state
        self.activityID = activityID
        let start = DirectorScreen.canonical(state)
        let known = DirectorScreen.states.contains(start)
        let page = known ? start : "running"
        // merchants / merchant-invite: the running console with that sheet open (`bind` in the prototype).
        switch page {
        case "merchants":
            _state = State(initialValue: "running")
            _sheet = State(initialValue: .merchants)
        case "merchant-invite":
            _state = State(initialValue: "running")
            _sheet = State(initialValue: .invite)
        default:
            _state = State(initialValue: page)
        }
    }

    private var offline: Bool { state == "network" }

    /// The 邀请商家 kit form is its own page (back + help), not the console.
    private var isForm: Bool { state.hasPrefix("f-") || state == "merchant-confirm" }

    private var activity: L09DirActivity { L09DirFixture.activity }

    private var navTitle: CheinCopy? {
        switch state {
        case "preparing": CheinCopy(zh: "准备总览", en: "Prep overview")
        case "recap": CheinCopy(zh: "活动复盘", en: "Event recap")
        case "series": CheinCopy(zh: "场次系列", en: "Session series")
        case "network", "no-permission", "loading", "error", "empty": CheinCopy(zh: "活动导演台", en: "Event director desk")
        default: nil
        }
    }

    private var isActivityPage: Bool { ["confirmed", "running", "selfrun", "paused", "ended"].contains(state) }

    /// The live console's data: the app's provider, or in DEBUG the scripted one for the `live-*` picture states.
    @MainActor private var liveData: L09DirectorData? {
        #if DEBUG
        if requested.hasPrefix("live") { return L09DirectorLiveSample.shared(for: requested) }
        #endif
        return CheinData.resolve(L09DirectorData.self)
    }

    /// The session the live console reads: the link's `activityId` (the scripted session in the DEBUG picture states).
    @MainActor private var liveActivityID: Int? {
        #if DEBUG
        if requested.hasPrefix("live") { return L09DirectorLiveSample.activityID }
        #endif
        return activityID ?? L09Params.int(params, "activityId")
    }

    var body: some View {
        if let liveData {
            DirectorLiveScreen(
                data: liveData,
                activityID: liveActivityID,
                recapPage: requested == "recap" || requested == "live-recap",
                recapState: requested.hasPrefix("live") ? "live-recap" : "recap"
            )
        } else if isForm {
            L09DirInviteForm(
                initial: state,
                asPage: true,
                onBack: { backToMerchants() },
                onSent: { backToMerchants() }
            )
            .id(state)
        } else {
            console
        }
    }

    /// The form's back and its sent: the console with the 商家 sheet (prototype `then: { state: 'merchants' }`).
    private func backToMerchants() {
        withAnimation(CheinMotion.push) { state = "running" }
        sheet = .merchants
    }

    private var console: some View {
        OfficePage(
            title: navTitle ?? CheinCopy(zh: "活动导演台", en: "Event director desk"),
            navTitle: navTitle,
            showsLargeTitle: navTitle != nil,
            bleedsTop: isActivityPage && !activity.isEmpty,
            scrolledTitle: isActivityPage && !activity.isEmpty ? activity.title : nil
        ) {
            Group {
                switch state {
                case "network":
                    offlineStatus
                case "loading":
                    // `.cdirect-sk`: four 68pt raised blocks, no caption.
                    OfficeLoading(label: CheinCopy(zh: "正在加载", en: "Loading"), kind: .panels, showsLabel: false)
                        .padding(.top, CheinSpace.side)
                case "error":
                    errorStatus
                case "empty":
                    emptyStatus
                case "preparing":
                    prepPage
                case "recap":
                    recapPage
                case "series":
                    seriesPage
                default:
                    activityPage
                }
            }
            .animation(CheinMotion.push, value: state)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isActivityPage, !activity.isEmpty {
                L09DirFoot(title: footTitle, enabled: true, onRules: { open(.rules) }, action: footAction)
            }
        }
        .clubSheet(item: $sheet, kind: { $0.tall ? .tall : .medium }) { item in
            halfSheet(item)
        }
        .officeAlert(isPresented: $asking) {
            ask.map { ask in
                OfficeDialog(
                    title: ask.title,
                    message: ask.message,
                    confirm: ask.confirm,
                    destructive: ask.destructive,
                    cancelTitle: ask.cancel,
                    onConfirm: {
                        asking = false
                        confirm(ask)
                    }
                )
            }
        }
        .cheinHaptic(.warning, trigger: blocked)
    }

    // MARK: - States

    /// `network` (offline alias): the kit error box with 重新连接.
    private var offlineStatus: some View {
        OfficeStatus(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
            detail: CheinCopy(zh: "活动导演台暂时无法打开", en: "The director desk can't open right now"),
            actionTitle: CheinCopy(zh: "重新连接", en: "Reconnect"),
            hugAction: true,
            action: { withAnimation(CheinMotion.push) { state = "running" } }
        )
    }

    /// `error`: the kit error box, 重新加载 back into the console.
    private var errorStatus: some View {
        OfficeStatus(
            symbol: "exclamationmark.triangle",
            title: CheinCopy(zh: "导演台读取失败", en: "Couldn't load the director desk"),
            detail: CheinCopy(zh: "活动导演台暂时无法打开", en: "The director desk can't open right now"),
            actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
            action: { withAnimation(CheinMotion.push) { state = "running" } }
        )
    }

    /// `empty` (and a console with no activity): 还没有活动 → 俱乐部管理.
    private var emptyStatus: some View {
        OfficeStatus(
            symbol: "tray",
            title: CheinCopy(zh: "还没有活动", en: "No activity yet"),
            detail: CheinCopy(zh: "在俱乐部管理里开一场", en: "Open one in club management"),
            actionTitle: CheinCopy(zh: "俱乐部管理", en: "Club management"),
            action: { office.open("club-workbench") }
        )
    }

    /// H3 (已确认) / H4 (进行中) / H6 (已结束): hero, 核销, 主题, 接下来 and — while running — 现场.
    @ViewBuilder private var activityPage: some View {
        if activity.isEmpty {
            emptyStatus
        } else {
            let ended = state == "ended"
            VStack(alignment: .leading, spacing: 0) {
                L09DirHero(activity: activity, status: heroStatus, ended: ended) { round in
                    switch round {
                    case .merchants: open(.merchants)
                    case .members: open(.members)
                    case .code: open(.code)
                    case .more: open(.more)
                    }
                }
                if state != "confirmed" {
                    L09DirSection(
                        title: CheinCopy(zh: "核销", en: "Redemption"),
                        jump: CheinCopy(zh: "台账", en: "Ledger"),
                        onJump: { office.open("club-checkin") }
                    )
                    L09DirStats(items: [
                        (ended ? "0" : activity.pending, CheinCopy(zh: "待我核销", en: "To redeem")),
                        (ended ? activity.total : activity.verified, CheinCopy(zh: "我已核销", en: "Redeemed by me")),
                        (activity.total, CheinCopy(zh: "本场总人数", en: "In this session"))
                    ])
                }
                L09DirSection(title: CheinCopy(zh: "主题", en: "Theme"))
                // club-topic-story has no live page: the card opens it only in the review host.
                L09DirThemeCard(activity: activity) { if CheinData.samplesAllowed { office.open("club-topic-story") } }
                if !activity.slots.isEmpty {
                    L09DirSection(title: CheinCopy(zh: "接下来", en: "Up next"))
                    L09DirNextCard(slots: activity.slots)
                }
                if state == "running" || state == "paused", !activity.tools.isEmpty {
                    L09DirSection(title: CheinCopy(zh: "现场", en: "On site"))
                    L09DirToolsCard(tools: activity.tools) { tool in
                        switch tool.target {
                        case .liveBoard: office.open("club-live-board")
                        case .sheet(let pill): open(pill)
                        }
                    }
                }
            }
        }
    }

    private var heroStatus: CheinCopy {
        switch state {
        case "confirmed": CheinCopy(zh: "已确认", en: "Confirmed")
        case "ended": CheinCopy(zh: "已结束", en: "Ended")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        default: CheinCopy(zh: "进行中", en: "Live")
        }
    }

    private var footTitle: CheinCopy {
        switch state {
        case "confirmed": CheinCopy(zh: "开始准备", en: "Start preparing")
        case "selfrun": CheinCopy(zh: "去核销", en: "Go to redemption")
        case "ended": CheinCopy(zh: "查看结算报告", en: "View settlement report")
        case "paused": CheinCopy(zh: "恢复本局", en: "Resume this session")
        default: CheinCopy(zh: "结束活动", en: "End event")
        }
    }

    private func footAction() {
        switch state {
        case "confirmed": confirm(.prepare) // HTML 开始准备 goes straight to 准备总览
        case "selfrun": office.open("club-checkin")
        case "ended": withAnimation(CheinMotion.push) { state = "recap" }
        case "paused": present(.resume)
        default: present(.end)
        }
    }

    /// D1 准备总览: 站点准备, 队伍与角色, 开始活动 and the warn line.
    private var prepPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09DirKicker(copy: CheinCopy(zh: "站点准备", en: "Stop readiness"))
            L09DirLines(lines: L09DirFixture.prepStops)
            L09DirKicker(copy: CheinCopy(zh: "队伍与角色", en: "Teams and roles"))
            L09DirLines(lines: L09DirFixture.prepTeams)
            Button(CheinCopy(zh: "开始活动", en: "Start event").text(lang)) { tryStart() }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
            if !L09DirFixture.prepStops.isEmpty {
                OfficeText(copy: L09DirFixture.prepWarn, style: .caption, color: CheinColor.warning, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.s)
            }
        }
    }

    /// D9 活动复盘: 活动漏斗, 完成情况, 榜单 (对玩家显示榜单 asks before it flips).
    private var recapPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09DirKicker(copy: CheinCopy(zh: "活动漏斗", en: "Event funnel"))
            L09DirStats(items: L09DirFixture.funnel)
            L09DirKicker(copy: CheinCopy(zh: "完成情况", en: "Completion"))
            L09DirLines(lines: L09DirFixture.completion)
            L09DirKicker(copy: CheinCopy(zh: "榜单", en: "Leaderboard"))
            L09DirLines(lines: boardLines) { line in
                // HTML `dirBoard`: the row switches the leaderboard directly.
                if line.id == 0 { boardOn.toggle() }
            }
        }
        .transition(.opacity)
    }

    private var boardLines: [L09DirLine] {
        [
            L09DirLine(id: 0, title: CheinCopy(zh: "对玩家显示榜单", en: "Show leaderboard to players"),
                       value: boardOn ? CheinCopy(zh: "显示榜单", en: "Shown") : CheinCopy(zh: "不显示榜单", en: "Hidden"),
                       tone: boardOn ? .ok : .plain),
            L09DirLine(id: 1, title: CheinCopy(zh: "榜单状态", en: "Leaderboard status"),
                       value: boardOn ? CheinCopy(zh: "已生效", en: "Live") : CheinCopy(zh: "未生效", en: "Not live"))
        ]
    }

    /// E1 场次系列: 日期清单, 重复方式, 容量与候补, 本场管理 (取消本场 asks first).
    private var seriesPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09DirKicker(copy: CheinCopy(zh: "日期清单", en: "Dates"))
            L09DirLines(lines: L09DirFixture.seriesDates) { line in
                switch line.id {
                case 1, 2: office.report(CheinCopy(zh: "已打开 \(line.title.zh)", en: "Opened \(line.title.en)"), .selection)
                case 4: office.report(CheinCopy(zh: "添加日期", en: "Add a date"), .selection)
                default: break
                }
            }
            L09DirKicker(copy: CheinCopy(zh: "重复方式", en: "Repeat"))
            L09DirLines(lines: L09DirFixture.seriesRepeat)
            L09DirKicker(copy: CheinCopy(zh: "容量与候补", en: "Capacity and waitlist"))
            L09DirLines(lines: L09DirFixture.seriesCapacity)
            L09DirKicker(copy: CheinCopy(zh: "本场管理", en: "This session"))
            OfficeCard {
                L09DirRow(title: CheinCopy(zh: "本场名册", en: "Session roster"), value: L09DirFixture.seriesRoster)
                if cancelled {
                    L09DirRow(title: CheinCopy(zh: "取消本场", en: "Cancel this session"), value: CheinCopy(zh: "已取消", en: "Canceled"))
                        .overlay(alignment: .top) { L09DirHairline() }
                } else {
                    OfficeLine(title: CheinCopy(zh: "取消本场", en: "Cancel this session").text(lang), titleColor: CheinColor.destructive) {
                        present(.cancelSession)
                    }
                    .overlay(alignment: .top) { L09DirHairline() }
                }
            }
        }
    }

    // MARK: - Sheets

    @ViewBuilder private func halfSheet(_ item: L09DirPill) -> some View {
        switch item {
        case .teams:
            // D5 队伍进度: the teams, 队伍协作, 现场看板 → 队伍状态.
            OfficeSheet(title: L09DirPill.teams.title, onClose: { sheet = nil }) {
                sheetCard(L09DirSheetFixture.teams)
                L09DirGroupTitle(copy: CheinCopy(zh: "队伍协作", en: "Team collaboration"), inset: false)
                sheetCard(L09DirSheetFixture.collaboration)
                L09DirGroupTitle(copy: CheinCopy(zh: "现场看板", en: "Live board"), inset: false)
                VStack(spacing: 0) {
                    L09DirRow(title: CheinCopy(zh: "队伍状态", en: "Team status"), chevron: true) {
                        sheet = nil
                        office.open("club-live-board")
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        case .unlock:
            // D4 章节控制: three chapter rows; 确认解锁章节 with 解锁后不可撤回.
            OfficeSheet(title: L09DirPill.unlock.title, onClose: { sheet = nil }) {
                sheetCard(L09DirSheetFixture.chapters)
                OfficeText(copy: CheinCopy(zh: "解锁后不可撤回", en: "Unlocking can't be undone"), style: .footnote, color: CheinColor.warning, alignment: .center)
                    .frame(maxWidth: .infinity)
                // The sample writes nothing: its confirm (and toast) stays in previews only.
                if CheinData.samplesAllowed {
                    CheinButton(CheinCopy(zh: "确认解锁章节", en: "Unlock chapter").text(lang), haptic: .success) {
                        sheet = nil
                        let name: CheinCopy = L09DirSheetFixture.unlockedChapter
                        office.report(CheinCopy(zh: "已解锁「\(name.zh)」", en: "Unlocked \"\(name.en)\""), .success)
                    }
                }
            }
        case .roles:
            // D6 角色分配: 选择成员, 分配固定角色, 角色接管 and 确认分配.
            OfficeTallSheet(title: L09DirPill.roles.title) {
                L09DirGroupTitle(copy: CheinCopy(zh: "选择成员", en: "Choose a member"), inset: false)
                VStack(spacing: 0) {
                    ForEach(L09DirSheetFixture.rolePeople) { person in
                        L09DirRow(title: person.title, subtitle: person.subtitle, value: who == person.id ? CheinCopy(zh: "已选", en: "Selected") : person.value,
                                  tone: who == person.id ? .ok : person.tone) {
                            who = person.id
                        }
                        .accessibilityAddTraits(who == person.id ? .isSelected : [])
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L09DirGroupTitle(copy: CheinCopy(zh: "分配固定角色", en: "Assign a fixed role"), inset: false)
                chipRow(L09DirSheetFixture.roleChips, selected: $role)
                L09DirGroupTitle(copy: CheinCopy(zh: "角色接管", en: "Role takeover"), inset: false)
                VStack(spacing: 0) {
                    L09DirRow(title: L09DirSheetFixture.takeover, value: CheinCopy(zh: "接管", en: "Take over"), tone: .hi) {
                        office.report(CheinCopy(zh: "来源角色待确认时不可接管", en: "Can't take over while the source role is unconfirmed"), .warning)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            } dock: {
                if CheinData.samplesAllowed {
                CheinButton(CheinCopy(zh: "确认分配", en: "Confirm assignment").text(lang), haptic: .success) {
                    sheet = nil
                    let person: L09DirSheetRow? = L09DirSheetFixture.rolePeople.first { $0.id == who } ?? L09DirSheetFixture.rolePeople.first
                    guard let person, L09DirSheetFixture.roleChips.indices.contains(role) else { return }
                    let job: CheinCopy = L09DirSheetFixture.roleChips[role]
                    office.report(CheinCopy(zh: "已分配：\(person.title.zh) · \(job.zh)", en: "Assigned: \(person.title.en) · \(job.en)"), .success)
                }
                }
            }
        case .incidents:
            // D8 现场事件: the events, 处理方式 chips, 确认处理.
            OfficeSheet(title: L09DirPill.incidents.title, onClose: { sheet = nil }) {
                sheetCard(L09DirSheetFixture.incidents)
                L09DirGroupTitle(copy: CheinCopy(zh: "处理方式", en: "Resolution"), inset: false)
                chipRow(L09DirSheetFixture.modes, selected: $mode)
                if CheinData.samplesAllowed {
                    CheinButton(CheinCopy(zh: "确认处理", en: "Confirm handling").text(lang), haptic: .success) {
                        sheet = nil
                        guard L09DirSheetFixture.modes.indices.contains(mode) else { return }
                        let label: CheinCopy = L09DirSheetFixture.modes[mode]
                        office.report(CheinCopy(zh: "已按「\(label.zh)」处理", en: "Handled: \(label.en)"), .success)
                    }
                }
            }
        case .broadcast:
            // D7 定向广播: 范围 chips and their list, 内容, 发送前预览, 确认发送.
            OfficeTallSheet(title: L09DirPill.broadcast.title) {
                if !broadcastLayer {
                    L09DirGroupTitle(copy: CheinCopy(zh: "范围", en: "Scope"), inset: false)
                }
                chipRow(L09DirSheetFixture.scopes, selected: $scope)
                VStack(spacing: 0) {
                    ForEach(scopeRows) { row in
                        L09DirRow(title: row.title, subtitle: row.subtitle,
                                  value: scopePicked(row.id) ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select"),
                                  tone: scopePicked(row.id) ? .ok : .hi,
                                  action: scope == 0 ? nil : ({ pickScopeRow(row.id) } as () -> Void))
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L09DirGroupTitle(copy: CheinCopy(zh: "内容", en: "Message"), inset: false)
                CheinTextField(CheinCopy(zh: "广播内容", en: "Broadcast message").text(lang), text: $broadcast, limit: 80, submitLabel: .done)
                VStack(spacing: 0) {
                    L09DirRow(title: CheinCopy(zh: "发送前预览", en: "Preview before sending"), value: previewCount)
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            } dock: {
                // The sample broadcast reaches nobody, so 确认发送 (and its 已发送给 n 人) stays in previews only.
                if CheinData.samplesAllowed {
                    // `dock(…, !ready)`: off until someone is chosen and the message has text.
                    CheinButton(broadcastLayer ? CheinCopy(zh: "发送", en: "Send").text(lang) : CheinCopy(zh: "确认发送", en: "Confirm and send").text(lang),
                                enabled: receivers != nil && !broadcast.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                haptic: .success) { sendBroadcast() }
                }
            }
        case .members:
            // C1 成员: counts, filter chips, the members (phone + copy, status), then 定向广播.
            OfficeTallSheet(title: L09DirPill.members.title) {
                memberCounts
                // `chips(FILTERS, …, true)`: the four filters as one row of equal cells; wrapped chips when large text
                // no longer fits one row.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        ForEach(L09DirSheetFixture.memberFilters, id: \.0) { filter in
                            fillChip(filter.1.text(lang), on: memberFilter == filter.0) { memberFilter = filter.0 }
                        }
                    }
                    OfficeWrap(spacing: OfficeFilterChip.spacing) {
                        ForEach(L09DirSheetFixture.memberFilters, id: \.0) { filter in
                            OfficeFilterChip(filter.1.text(lang), isOn: memberFilter == filter.0) { memberFilter = filter.0 }
                        }
                    }
                }
                let shown: [L09DirMember] = L09DirSheetFixture.members.filter { memberFilter == "all" || $0.tag == memberFilter }
                if shown.isEmpty {
                    OfficeText(copy: CheinCopy(zh: "这个筛选下还没有成员", en: "No members for this filter"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.side)
                } else {
                    ForEach(shown) { person in memberRow(person) }
                }
                // `.cdirect-band` and `.cdirect-entry`: the broadcast opens as the second layer (`broadcastLayer`).
                Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5)
                    .padding(.top, CheinSpace.side)
                    .accessibilityHidden(true)
                OfficeLine(
                    title: L09DirPill.broadcast.title.text(lang),
                    subtitle: CheinCopy(zh: "选队伍发一条现场通知。", en: "Send an on-site notice to chosen teams.").text(lang),
                    showsChevron: true
                ) {
                    broadcastLayer = true
                    sheet = .broadcast
                }
                .padding(.horizontal, -CheinSpace.side)
            } dock: {
                EmptyView()
            }
        case .merchants:
            L09DirMerchantsSheet(
                subtitle: activity.title,
                onClose: { sheet = nil },
                onInvite: { sheet = .invite }
            )
        case .invite:
            L09DirInviteSheet(
                onClose: { sheet = .merchants },
                onSent: { sheet = .merchants }
            )
        case .code:
            OfficeSheet(title: L09DirPill.code.title, onClose: { sheet = nil }) {
                VStack(spacing: 0) {
                    Image(systemName: "qrcode")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.black)
                        .padding(18)
                        .frame(width: 200, height: 200)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityLabel(Text(CheinCopy(zh: "团码", en: "Group code").text(lang)))
                    OfficeText(copy: activity.title, style: .body, weight: .bold, alignment: .center)
                        .padding(.top, 14)
                    OfficeText(copy: L09DirSheetFixture.codeLine, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                OfficeText(copy: CheinCopy(zh: "仅限本场", en: "This session only"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
        case .more:
            // C3 更多: the rows, 开放商家对接 / 现场 / 在俱乐部页的展示 switches, then 结束主题.
            OfficeTallSheet(title: L09DirPill.more.title) {
                VStack(spacing: 0) {
                    L09DirRow(title: CheinCopy(zh: "编辑主题内容", en: "Edit theme content"), chevron: true) { sheet = nil; office.open(themeLink) }
                    if CheinData.samplesAllowed {
                        L09DirRow(title: CheinCopy(zh: "剧情与玩法", en: "Story and play"), value: L09DirSheetFixture.storyValue, chevron: true) { sheet = nil; office.open("club-topic-story") }
                    }
                    L09DirRow(title: CheinCopy(zh: "核销台账", en: "Redemption ledger"), chevron: true) { sheet = nil; office.open("club-checkin") }
                    L09DirRow(title: CheinCopy(zh: "场次管理", en: "Sessions"), value: CheinCopy(zh: "6 场", en: "6"), chevron: true) {
                        sheet = nil
                        withAnimation(CheinMotion.push) { state = "series" }
                    }
                    L09DirRow(title: L09DirPill.rules.title, chevron: true) { sheet = L09DirPill.rules }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L09DirGroupTitle(copy: CheinCopy(zh: "开放商家对接", en: "Merchant partnerships"), inset: false)
                switchCard([(CheinCopy(zh: "开放商家承接", en: "Open to merchants"), $openToMerchants)])
                L09DirGroupTitle(copy: CheinCopy(zh: "现场", en: "On site"), inset: false)
                switchCard([(CheinCopy(zh: "允许队员广播", en: "Let team members broadcast"), $playerBroadcast)])
                L09DirGroupTitle(copy: CheinCopy(zh: "在俱乐部页的展示", en: "On the club page"), inset: false)
                switchCard([
                    (CheinCopy(zh: "置顶在俱乐部主页", en: "Pin on the club page"), $pinned),
                    (CheinCopy(zh: "只对成员可见", en: "Members only"), $membersOnly)
                ])
                if CheinData.samplesAllowed {
                // `.cdirect-band` then `.cdirect-end`: a hairline, then the left-aligned danger title and its line.
                Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5)
                    .padding(.top, CheinSpace.side)
                    .accessibilityHidden(true)
                Button {
                    sheet = nil
                    present(.endTheme)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        OfficeText(copy: CheinCopy(zh: "结束主题", en: "End theme"), style: .body, weight: .bold, color: CheinColor.destructive)
                        OfficeText(copy: CheinCopy(zh: "未核销的票原价退回", en: "Unredeemed tickets are refunded in full"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(OfficePressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                }
            } dock: {
                EmptyView()
            }
        case .rules:
            OfficeTallSheet(title: L09DirPill.rules.title) {
                ForEach(Array(L09DirFixture.rules.enumerated()), id: \.offset) { _, group in
                    L09DirGroupTitle(copy: group.0, inset: false)
                    VStack(spacing: 0) {
                        ForEach(Array(group.1.enumerated()), id: \.offset) { index, rule in
                            VStack(alignment: .leading, spacing: 4) {
                                OfficeText(copy: rule.0, style: .subhead, weight: .bold, color: rule.2.color)
                                if let detail = rule.1 {
                                    OfficeText(copy: detail, style: .caption, color: CheinColor.textSecondary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 15)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(alignment: .top) {
                                if index > 0 { Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5).padding(.leading, 14) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
            } dock: {
                EmptyView()
            }
        default:
            EmptyView()
        }
    }

    private func sheetCard(_ rows: [L09DirSheetRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                L09DirRow(title: row.title, subtitle: row.subtitle, value: row.value, tone: row.tone)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func chipRow(_ items: [CheinCopy], selected: Binding<Int>) -> some View {
        OfficeWrap(spacing: OfficeFilterChip.spacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                OfficeFilterChip(item.text(lang), isOn: selected.wrappedValue == index) { selected.wrappedValue = index }
            }
        }
    }

    private func switchCard(_ rows: [(CheinCopy, Binding<Bool>)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: CheinSpace.side) {
                    OfficeText(copy: row.0, style: .body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Toggle("", isOn: row.1)
                        .labelsHidden()
                        .toggleStyle(CheinToggleStyle())
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .accessibilityLabel(Text(row.0.text(lang)))
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .overlay(alignment: .top) { if index > 0 { L09DirHairline() } }
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .cheinHaptic(.selection, trigger: rows.map { $0.1.wrappedValue })
    }

    /// 成员 row: initial, name, time, masked phone with 复制, status (and its time).
    private func memberRow(_ person: L09DirMember) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            OfficeMark(name: person.name.zh, diameter: 44)
            VStack(alignment: .leading, spacing: 2) {
                OfficeText(copy: person.name, style: .body, weight: .bold)
                Text(person.when)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                HStack(spacing: 4) {
                    Text(person.phone)
                        .font(.chein(.footnote).monospacedDigit())
                        .foregroundStyle(CheinColor.textSecondary)
                    Button {
                        OfficePasteboard.copy(person.phone)
                        office.report(CheinCopy(zh: "已复制", en: "Copied"), .success)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(OfficePressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "复制手机号", en: "Copy phone number").text(lang)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                OfficeText(copy: person.status, style: .subhead, weight: .semibold, color: person.tone.color)
                if let time = person.time {
                    Text(time)
                        .font(.chein(.caption).monospacedDigit())
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var scopeRows: [L09DirSheetRow] {
        L09DirSheetFixture.scopeRows.indices.contains(scope) ? L09DirSheetFixture.scopeRows[scope] : []
    }

    private func scopePicked(_ id: String) -> Bool {
        switch scope {
        case 0: return true
        case 1: return broadcastTeams.contains(id)
        default: return broadcastRole == id
        }
    }

    private func pickScopeRow(_ id: String) {
        if scope == 1 {
            if broadcastTeams.contains(id) { broadcastTeams.remove(id) } else { broadcastTeams.insert(id) }
        } else {
            broadcastRole = id
        }
    }

    /// The receivers the chosen scope reaches (`bcPreview`), nil while none is chosen.
    private var receivers: (people: Int, teams: Int)? {
        let counts: [String: Int] = L09DirSheetFixture.scopeCounts
        switch scope {
        case 0: return (counts["all"] ?? 0, 2)
        case 1:
            guard !broadcastTeams.isEmpty else { return nil }
            let people: Int = broadcastTeams.reduce(0) { (sum: Int, id: String) -> Int in sum + (counts[id] ?? 0) }
            return (people, broadcastTeams.count)
        default:
            return (counts[broadcastRole] ?? 0, 1)
        }
    }

    private var previewCount: CheinCopy {
        guard let receivers else { return CheinCopy(zh: "未选择", en: "None") }
        return CheinCopy(zh: "\(receivers.people) 人 · \(receivers.teams) 队", en: "\(cheinCount(receivers.people, "person", "people")) · \(cheinCount(receivers.teams, "team", "teams"))")
    }

    // MARK: - Actions

    private func open(_ pill: L09DirPill) {
        guard !offline else { return }
        broadcastLayer = false
        sheet = pill
    }

    /// `.cdirect-chips.fill .cdirect-chip`: an equal cell of the 成员 filter row.
    private func fillChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textSecondary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.hit - CheinRadius.xs)
                .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// `.cdirect-counts`: 已售 · 待核销 (warning) · 已核销 (success).
    private var memberCounts: some View {
        HStack(spacing: CheinRadius.s) {
            ForEach(Array(L09DirSheetFixture.countParts.enumerated()), id: \.offset) { _, part in
                OfficeText(copy: part.0, style: .footnote, color: part.1 == .plain ? CheinColor.textTertiary : part.1.color)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func present(_ item: L09DirAsk) {
        ask = item
        asking = true
    }

    /// HTML `dirStart`: a stop not ready opens 还有 1 个站点未准备 · 去看看 (→ 商家); otherwise the event starts.
    private func tryStart() {
        if L09DirFixture.prepStops.contains(where: { $0.tone == .warn }) {
            blocked += 1
            present(.notReady)
            return
        }
        confirm(.start)
    }

    private func confirm(_ item: L09DirAsk) {
        switch item {
        case .prepare:
            withAnimation(CheinMotion.push) { state = "preparing" }
        case .start:
            withAnimation(CheinMotion.push) { state = "running" }
            if CheinData.samplesAllowed { office.report(CheinCopy(zh: "活动已开始", en: "Event started"), .success) }
        case .pauseRun:
            withAnimation(CheinMotion.push) { state = "paused" }
            if CheinData.samplesAllowed { office.report(CheinCopy(zh: "本局已暂停", en: "This session is paused"), .warning) }
        case .resume:
            withAnimation(CheinMotion.push) { state = "running" }
            if CheinData.samplesAllowed { office.report(CheinCopy(zh: "本局已继续", en: "This session has resumed"), .success) }
        case .end:
            withAnimation(CheinMotion.push) { state = "ended" }
        case .hideBoard, .showBoard:
            boardOn.toggle()
        case .offline:
            if CheinData.samplesAllowed { office.report(CheinCopy(zh: "已开始离线记录", en: "Offline notes started"), .success) }
        case .cancelSession:
            // HTML `dirCancelOk`: the row turns 已取消, no toast.
            cancelled = true
        case .endTheme:
            if CheinData.samplesAllowed { office.report(CheinCopy(zh: "主题已结束", en: "Theme ended"), .success) }
        case .notReady:
            sheet = .merchants
        case .pauseStation:
            break
        }
    }

    /// HTML `dirBcSend`: no receivers or no text says so; otherwise 已发送给 n 人.
    private func sendBroadcast() {
        let text = broadcast.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let receivers, !text.isEmpty else {
            office.report(CheinCopy(zh: "接收范围待确认时不能发送", en: "Choose who receives it first"), .warning)
            return
        }
        sheet = nil
        // Previews only: the button is hidden in Release and live sessions (the broadcast reaches nobody).
        guard CheinData.samplesAllowed else { return }
        office.report(CheinCopy(zh: "已发送给 \(receivers.people) 人", en: "Sent to \(cheinCount(receivers.people, "person", "people"))"), .success)
    }
}

/// Title block under the page title: 寻宝猎人 · 豫园篇 and `今天 14:00 · <status>`.
struct L09DirHead: View {
    let state: String

    private var status: CheinCopy {
        switch state {
        case "ended": CheinCopy(zh: "已结束", en: "Ended")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        case "confirmed": CheinCopy(zh: "待开局", en: "Ready to start")
        case "network": CheinCopy(zh: "网络未连接", en: "You're offline")
        default: CheinCopy(zh: "进行中", en: "In progress")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            OfficeText(copy: L09DirFixture.title, style: .title3, weight: .bold)
            OfficeText(
                copy: CheinCopy(zh: "今天 14:00 · \(status.zh)", en: "Today 14:00 · \(status.en)"),
                style: .footnote,
                color: CheinColor.textTertiary
            )
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }
}

/// `.group-title` inside the console and its sheets.
struct L09DirGroupTitle: View {
    let copy: CheinCopy
    var inset: Bool = true

    var body: some View {
        OfficeText(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, inset ? CheinSpace.side + CheinSpace.side : 0)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
    }
}

/// A hairline between two rows of one card.
struct L09DirHairline: View {
    var body: some View {
        Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5).padding(.leading, CheinSpace.side)
    }
}

#Preview("club-director") {
    OfficeStateGallery(states: DirectorScreen.states) { DirectorScreen(state: $0) }
}

#Preview("club-director confirmed") {
    OfficeHost { DirectorScreen(state: "confirmed") }
}

#Preview("club-director selfrun") {
    OfficeHost { DirectorScreen(state: "selfrun") }
}

#Preview("club-director preparing") {
    OfficeHost { DirectorScreen(state: "preparing") }
}

#Preview("club-director recap") {
    OfficeHost { DirectorScreen(state: "recap") }
}

#Preview("club-director series") {
    OfficeHost { DirectorScreen(state: "series") }
}

#Preview("club-director network") {
    OfficeHost { DirectorScreen(state: "network") }
}

#Preview("club-director merchants") {
    OfficeHost { DirectorScreen(state: "merchants") }
}

#Preview("club-director merchant-invite") {
    OfficeHost { DirectorScreen(state: "merchant-invite") }
}

#Preview("club-director merchant-confirm") {
    OfficeHost { DirectorScreen(state: "merchant-confirm") }
}

#Preview("club-director f-empty") {
    OfficeHost { DirectorScreen(state: "f-empty") }
}

#Preview("club-director f-focused") {
    OfficeHost { DirectorScreen(state: "f-focused") }
}

#Preview("club-director f-filled") {
    OfficeHost { DirectorScreen(state: "f-filled") }
}

#Preview("club-director f-error") {
    OfficeHost { DirectorScreen(state: "f-error") }
}

#Preview("club-director f-loading") {
    OfficeHost { DirectorScreen(state: "f-loading") }
}
