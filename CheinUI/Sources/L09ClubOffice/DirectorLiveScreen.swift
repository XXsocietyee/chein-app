import CheinDesign
import CheinRoute
import SwiftUI

/// `club-director` for a live leader: the approved page (`DirectorScreen` parts) with the session's data from
/// `L09DirectorData`. States: loading, error, offline, signed out, no permission, missing link, and the console by
/// stage (H3 已确认 · 开始准备, D1 准备总览 · 开始活动, H4 进行中 / 已暂停 · 结束活动, H5 已结束 · 查看结算报告, D9 活动复盘).
/// A write is off while it runs; after the answer the page shows the read that followed. A lost answer is one line with
/// 查看结果 and locks the controls until it is settled; a revision conflict reads again and says 活动已更新，请重试.
/// While the event runs the page reads again every 15 s (and on pull); it stops when the page is gone.
struct DirectorLiveScreen: View {
    let data: L09DirectorData
    let activityID: Int?
    /// D9 opened as its own pushed page (`club-director?state=recap`).
    let recapPage: Bool
    /// The state the 查看结算报告 push names (`recap`; the DEBUG picture states use `live-recap`).
    var recapState: String = "recap"

    @State private var live: L09DirLiveState = .loading
    /// The event's cover and dates, read beside the console (never waited for).
    @State private var hero: L09DirHeroInfo?
    @State private var sequencer = L09BoardSequencer()
    @State private var sheet: L09DirPill?
    @State private var ask: L09DirAsk?
    @State private var asking = false
    @State private var signingIn = false
    @State private var sentTick = 0
    /// The intent behind the open confirm (结束活动, 暂停本站 / 兜底完成).
    @State private var pendingIntent: L09DirIntent?
    /// The intent whose answer is still open (sending or lost), so 查看结果 / 重新发送 can finish it (定向广播's text).
    @State private var openIntent: L09DirIntent?
    // 章节控制
    @State private var chapterID: Int?
    // 角色分配
    @State private var memberKey: String?
    @State private var roleCode: String?
    @State private var takeoverKey: String?
    @State private var takeoverTarget: Int?
    @State private var takeoverReason = ""
    // 现场事件
    @State private var incidentID: String?
    @State private var incidentMode: L09DirIncidentLive.Mode?
    @State private var incidentReason = ""
    // 定向广播
    @State private var scope = 0
    @State private var broadcastTeam: Int?
    @State private var broadcastRole: String?
    @State private var broadcastText = ""

    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    private var desk: L09DirDesk? { live.desk }
    private var locked: Bool { L09DirLivePlan.locked(live.write) }

    var body: some View {
        OfficePage(
            title: navTitle ?? CheinCopy(zh: "活动导演台", en: "Event director desk"),
            navTitle: navTitle,
            showsLargeTitle: navTitle != nil,
            bleedsTop: isHeroPage,
            scrolledTitle: isHeroPage ? heroActivity.title : nil
        ) {
            content
                .animation(CheinMotion.push, value: desk?.stage)
        }
        .refreshable {
            guard L09DirLivePlan.pullReads(live.write) else { return }
            await reload(loud: true)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
        .clubSheet(item: $sheet, kind: { (pill: L09DirPill) -> CheinPresentationKind in
            pill.tall || pill == .incidents ? .tall : .medium
        }) { item in
            liveSheet(item)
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
                        if let intent = pendingIntent { send(intent) }
                        pendingIntent = nil
                    }
                )
            }
        }
        .sheet(isPresented: $signingIn) {
            L09Live.data?.l09SignInView()
        }
        .cheinHaptic(.medium, trigger: sentTick)
        .task(id: activityID) {
            guard let activityID else { return }
            hero = await data.l09DirectorHero(activityID: activityID)
        }
        .task(id: activityID) {
            await reload()
            // The loop lives as long as the page: it reads only while the event runs (so it starts after 开始活动 or a
            // first read that failed and was retried) and ends when the page is gone.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled else { return }
                if L09DirLivePlan.readsOnTick(desk, write: live.write) { await reload() }
            }
        }
    }

    // MARK: Reads and writes

    /// `loud`: a pull to refresh that fails says 加载失败; the 15 s read stays quiet.
    private func reload(loud: Bool = false) async {
        guard let activityID else {
            live = L09DirLiveState(desk: nil, failure: .missingParam, write: .idle)
            return
        }
        // A command on its way brings the desk with its answer: a read now would take its place and lose that answer.
        guard live.write != .sending else { return }
        let ticket = sequencer.next()
        let next: L09DirLiveState = await data.l09Director(activityID: activityID)
        guard sequencer.accept(ticket) else { return }
        let kept = L09DirLivePlan.keepLastDesk(shown: live.desk, next: next)
        withAnimation(CheinMotion.push) { live = kept }
        if loud, next.failure != nil, kept.desk != nil {
            office.report(CheinCopy(zh: "加载失败", en: "Couldn't load"), .warning)
        }
    }

    private func send(_ intent: L09DirIntent) {
        guard let activityID, !locked else { return }
        let before = desk
        sentTick += 1
        live = L09DirLiveState(desk: live.desk, failure: nil, write: .sending)
        openIntent = intent
        Task { @MainActor in
            let ticket = sequencer.next()
            let next: L09DirLiveState = await data.l09DirectorSend(activityID: activityID, intent)
            guard sequencer.accept(ticket) else { return }
            withAnimation(CheinMotion.push) { live = next }
            finish(intent, next.write)
            if let line = L09DirLivePlan.report(next.write, intent: intent, desk: before) {
                office.report(line.0, line.1)
            }
        }
    }

    private func settle() {
        guard let activityID else { return }
        let resend: Bool
        if case .unknown(let again) = live.write { resend = again } else { return }
        live = L09DirLiveState(desk: live.desk, failure: nil, write: .sending)
        Task { @MainActor in
            let ticket = sequencer.next()
            let next: L09DirLiveState = await data.l09DirectorSettle(activityID: activityID)
            guard sequencer.accept(ticket) else { return }
            withAnimation(CheinMotion.push) { live = next }
            if let intent = openIntent { finish(intent, next.write) }
            switch next.write {
            case .applied: office.report(CheinCopy(zh: "已生效", en: "Applied"), .success)
            case .rejected: office.report(CheinCopy(zh: "操作未生效", en: "Not applied"), .warning)
            case .conflict: office.report(CheinCopy(zh: "活动已更新，请重试", en: "The event was updated. Try again"), .warning)
            case .unknown:
                if !resend { break }
                office.report(L09DirLivePlan.unknownLine, .warning)
            default: break
            }
        }
    }

    /// An answer for `intent`: a sent 定向广播 clears its text only once APPLIED; a settled answer closes the intent.
    private func finish(_ intent: L09DirIntent, _ write: L09DirWrite) {
        if case .broadcast = intent, write == .applied { broadcastText = "" }
        if case .unknown = write { return }
        if write != .sending { openIntent = nil }
    }

    private func confirmThen(_ ask: L09DirAsk, _ intent: L09DirIntent) {
        pendingIntent = intent
        self.ask = ask
        asking = true
    }

    // MARK: Page

    private var navTitle: CheinCopy? {
        if recapPage { return CheinCopy(zh: "活动复盘", en: "Event recap") }
        guard let desk else { return CheinCopy(zh: "活动导演台", en: "Event director desk") }
        return desk.stage == .preparing ? CheinCopy(zh: "准备总览", en: "Prep overview") : nil
    }

    private var isHeroPage: Bool {
        guard !recapPage, let desk else { return false }
        return desk.stage != .preparing
    }

    private var heroActivity: L09DirActivity {
        let title: String = desk?.title ?? ""
        let titleCopy = title.isEmpty ? CheinCopy(zh: "活动导演台", en: "Event director desk") : CheinCopy(zh: title, en: title)
        var tags: [CheinCopy] = []
        if let desk {
            let counts = desk.teams.map(\.memberCount)
            if !counts.isEmpty, counts.allSatisfy({ $0 != nil }) {
                let people = counts.compactMap { $0 }.reduce(0, +)
                tags.append(CheinCopy(zh: "本场 \(people) 人", en: "\(people) in this session"))
            }
            if !desk.teams.isEmpty { tags.append(CheinCopy(zh: "\(desk.teams.count) 队", en: "\(cheinCount(desk.teams.count, "team", "teams"))")) }
        }
        let empty = CheinCopy(zh: "", en: "")
        let dates: CheinCopy = hero?.dates.map { CheinCopy(zh: $0, en: hero?.datesEn ?? $0) } ?? empty
        return L09DirActivity(cover: hero?.coverURL ?? "", title: titleCopy, dates: dates, redeem: empty, tags: tags, pending: "", verified: "",
                              total: "", themeLine: empty, themePills: [], slots: [], tools: [])
    }

    @ViewBuilder private var content: some View {
        if let desk {
            if recapPage {
                recap(desk)
            } else if desk.stage == .preparing {
                prep(desk)
            } else {
                console(desk)
            }
        } else if let failure = live.failure {
            status(failure)
        } else {
            OfficeLoading(label: CheinCopy(zh: "正在加载", en: "Loading"), kind: .panels, showsLabel: false)
                .padding(.top, CheinSpace.side)
        }
    }

    @ViewBuilder private func status(_ failure: L09DirFailure) -> some View {
        switch failure {
        case .offline:
            OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                         detail: CheinCopy(zh: "活动导演台暂时无法打开", en: "The director desk can't open right now"),
                         actionTitle: CheinCopy(zh: "重新连接", en: "Reconnect"), hugAction: true,
                         action: { Task { @MainActor in await reload() } })
        case .error:
            OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "导演台读取失败", en: "Couldn't load the director desk"),
                         detail: CheinCopy(zh: "活动导演台暂时无法打开", en: "The director desk can't open right now"),
                         actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                         action: { Task { @MainActor in await reload() } })
        case .signedOut:
            L09SignedOutStatus(detail: CheinCopy(zh: "登录后使用活动导演台", en: "Sign in to use the director desk")) { signingIn = true }
        case .noPermission:
            OfficeStatus(symbol: "lock", title: CheinCopy(zh: "当前身份不能使用导演台", en: "Your role can't use the director desk"),
                         actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
        case .notPrepared:
            OfficeStatus(symbol: "clock", title: CheinCopy(zh: "本场游戏尚未准备", en: "This session's game isn't prepared yet"),
                         actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
        case .missingParam:
            OfficeStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                         actionTitle: CheinCopy(zh: "返回", en: "Back"), primary: false, action: { office.back() })
        }
    }

    /// H3 / H4 / H5: hero and — while running or paused — 现场.
    private func console(_ desk: L09DirDesk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L09DirHero(activity: heroActivity, status: L09DirLivePlan.heroStatus(desk.stage), ended: desk.stage == .ended,
                       rounds: L09DirLivePlan.rounds(desk)) { _ in }
            meetTime(desk)
            let tools: [L09DirLivePlan.Tool] = L09DirLivePlan.tools(desk)
            if !tools.isEmpty {
                L09DirSection(title: CheinCopy(zh: "现场", en: "On site"))
                L09DirToolsCard(tools: tools.enumerated().map { (pair: (offset: Int, element: L09DirLivePlan.Tool)) -> L09DirTool in
                    L09DirTool(id: pair.offset, symbol: L09DirLivePlan.toolSymbol(pair.element),
                               title: L09DirLivePlan.toolTitle(pair.element), value: L09DirLivePlan.toolValue(pair.element, desk),
                               target: pill(pair.element).map(L09DirTool.Target.sheet) ?? .liveBoard)
                }) { tool in
                    switch tool.target {
                    case .liveBoard: openLiveBoard()
                    case .sheet(let target): open(target)
                    }
                }
            }
            // 场次控制: the shared-run operations and 默认结局收尾, where the provider has them.
            if let ops = data as? L09DirectorRunOps, let activityID, L09DirRunPlan.reads(desk.stage) {
                L09DirRunSection(ops: ops, activityID: activityID, consoleLocked: locked) { await reload() }
                    .id(activityID)
            }
        }
    }

    /// 集合时间, where the provider has it (hidden once the session has ended).
    @ViewBuilder private func meetTime(_ desk: L09DirDesk) -> some View {
        if let source = data as? L09DirectorMeetTime, let activityID, desk.stage != .ended {
            L09DirMeetSection(source: source, activityID: activityID, stage: desk.stage, consoleLocked: locked) { await reload() }
                .id(activityID)
        }
    }

    /// The tool's sheet; nil for 队伍状态, which is a push to `club-live-board` with this session's id.
    private func pill(_ tool: L09DirLivePlan.Tool) -> L09DirPill? {
        switch tool {
        case .liveBoard: nil
        case .teams: .teams
        case .unlock: .unlock
        case .roles: .roles
        case .incidents: .incidents
        case .broadcast: .broadcast
        }
    }

    private func open(_ target: L09DirPill) {
        resetInputs(for: target)
        sheet = target
    }

    private func openLiveBoard() {
        guard let activityID else { return }
        sheet = nil
        office.open("club-live-board?activityId=\(activityID)")
    }

    /// D1 准备总览: 站点准备, 队伍与角色, 开始活动 and the warn line.
    private func prep(_ desk: L09DirDesk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            meetTime(desk)
            let stops: [L09DirLine] = L09DirLivePlan.prepStops(desk)
            if !stops.isEmpty {
                L09DirKicker(copy: CheinCopy(zh: "站点准备", en: "Stop readiness"))
                L09DirLines(lines: stops)
            }
            L09DirKicker(copy: CheinCopy(zh: "队伍与角色", en: "Teams and roles"))
            L09DirLines(lines: L09DirLivePlan.prepTeams(desk)) { line in
                switch line.id {
                case 0 where !desk.teams.isEmpty: open(.teams)
                case 1, 2:
                    if desk.controls.contains(.assign) || desk.controls.contains(.takeover) { open(.roles) }
                default: break
                }
            }
            // The approved page always shows 开始活动; it is on only while the server lets it start (`allows(START)`).
            CheinButton(CheinCopy(zh: "开始活动", en: "Start event").text(lang), enabled: desk.controls.contains(.start) && !locked, haptic: .medium) {
                send(.start)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            if let warn = L09DirLivePlan.prepWarn(desk) {
                OfficeText(copy: warn, style: .caption, color: CheinColor.warning, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinRadius.s)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    /// D9 活动复盘: 活动漏斗, 完成情况, 榜单 (the row switches it), and the export.
    @ViewBuilder private func recap(_ desk: L09DirDesk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let recap = desk.recap {
                L09DirKicker(copy: CheinCopy(zh: "活动漏斗", en: "Event funnel"))
                L09DirStats(items: L09DirLivePlan.funnel(recap))
                L09DirKicker(copy: CheinCopy(zh: "完成情况", en: "Completion"))
                L09DirLines(lines: L09DirLivePlan.completion(recap))
            }
            if let visible = desk.leaderboardVisible {
                let canSwitch = desk.controls.contains(.leaderboard) && !locked
                L09DirKicker(copy: CheinCopy(zh: "榜单", en: "Leaderboard"))
                L09DirLines(lines: L09DirLivePlan.board(visible, canSwitch: canSwitch), onTap: canSwitch ? { (line: L09DirLine) -> Void in
                    if line.id == 0 { send(.leaderboard(visible: !visible)) }
                } : nil)
            }
            if desk.controls.contains(.recapExport) {
                OfficeCard {
                    OfficeLine(title: CheinCopy(zh: "复制复盘", en: "Copy recap").text(lang)) { exportRecap() }
                }
                .padding(.top, CheinSpace.titleToContent)
            }
            if desk.recap == nil, desk.leaderboardVisible == nil {
                OfficeStatus(symbol: "clock", title: CheinCopy(zh: "复盘生成中", en: "Recap in progress"),
                             actionTitle: CheinCopy(zh: "刷新", en: "Refresh"), primary: false,
                             action: { Task { @MainActor in await reload() } })
            }
        }
        .transition(.opacity)
    }

    private func exportRecap() {
        guard let activityID else { return }
        Task { @MainActor in
            if let text = await data.l09DirectorRecapExport(activityID: activityID) {
                OfficePasteboard.copy(text)
                office.report(CheinCopy(zh: "已复制", en: "Copied"), .success)
            } else {
                office.report(CheinCopy(zh: "复盘导出失败", en: "Couldn't export the recap"), .warning)
            }
        }
    }

    // MARK: Bottom

    @ViewBuilder private var bottom: some View {
        VStack(spacing: 0) {
            if case .unknown(let resend) = live.write { unknownLine(resend: resend) }
            if let desk, isHeroPage {
                let foot: L09DirLivePlan.Foot? = L09DirLivePlan.foot(desk)
                L09DirFoot(title: foot.map(L09DirLivePlan.footTitle), enabled: !locked, busy: live.write == .sending,
                           onRules: { sheet = .rules }) {
                    switch foot {
                    case .prepare?: send(.prepare)
                    case .finish?: confirmThen(.end, .finish)
                    case .recap?:
                        guard let activityID else { return }
                        office.open("club-director?activityId=\(activityID)&state=\(recapState)")
                    case nil: break
                    }
                }
            }
        }
    }

    /// A lost answer: one line with 查看结果 (重新发送 once the server held no result).
    private func unknownLine(resend: Bool) -> some View {
        HStack(spacing: CheinSpace.side) {
            OfficeText(copy: L09DirLivePlan.unknownLine, style: .subhead, weight: .semibold, color: CheinColor.warning)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(L09DirLivePlan.settleTitle(resend: resend).text(lang)) { settle() }
                .buttonStyle(CheinButtonStyle(.secondary))
                .frame(minHeight: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .combine)
    }

    // MARK: Sheets

    private func resetInputs(for target: L09DirPill) {
        switch target {
        case .unlock: chapterID = desk?.chapters.count == 1 ? desk?.chapters.first?.id : nil
        case .roles:
            memberKey = nil; roleCode = nil; takeoverKey = nil; takeoverTarget = nil; takeoverReason = ""
        case .incidents:
            let first = desk?.incidents.first { !$0.modes.isEmpty }
            incidentID = first?.id; incidentMode = first?.modes.first; incidentReason = ""
        case .broadcast:
            scope = 0; broadcastTeam = nil; broadcastRole = nil
        default: break
        }
    }

    @ViewBuilder private func liveSheet(_ item: L09DirPill) -> some View {
        if let desk {
            switch item {
            case .teams: teamsSheet(desk)
            case .unlock: unlockSheet(desk)
            case .roles: rolesSheet(desk)
            case .incidents: incidentsSheet(desk)
            case .broadcast: broadcastSheet(desk)
            case .rules: rulesSheet
            default: EmptyView()
            }
        }
    }

    private func card(_ rows: [L09DirSheetRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                L09DirRow(title: row.title, subtitle: row.subtitle, value: row.value, tone: row.tone)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    /// D5 队伍进度: the teams, 队伍协作, 现场看板 → 队伍状态.
    private func teamsSheet(_ desk: L09DirDesk) -> some View {
        OfficeSheet(title: L09DirPill.teams.title, onClose: { sheet = nil }) {
            card(L09DirLivePlan.teamRows(desk))
            L09DirGroupTitle(copy: CheinCopy(zh: "队伍协作", en: "Team collaboration"), inset: false)
            card(L09DirLivePlan.collaboration(desk))
            L09DirGroupTitle(copy: CheinCopy(zh: "现场看板", en: "Live board"), inset: false)
            VStack(spacing: 0) {
                L09DirRow(title: CheinCopy(zh: "队伍状态", en: "Team status"), chevron: true) { openLiveBoard() }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    /// D4 章节控制: the chapters the server lets this desk open; 确认解锁章节 with 解锁后不可撤回.
    private func unlockSheet(_ desk: L09DirDesk) -> some View {
        OfficeSheet(title: L09DirPill.unlock.title, onClose: { sheet = nil }) {
            VStack(spacing: 0) {
                ForEach(desk.chapters) { chapter in
                    let picked = chapterID == chapter.id
                    let title: String = chapter.title ?? ""
                    L09DirRow(title: title.isEmpty ? CheinCopy(zh: "未命名章节", en: "Untitled chapter") : CheinCopy(zh: title, en: title),
                              subtitle: chapter.waitingTeams.map { CheinCopy(zh: "\($0) 队在等", en: "\(cheinCount($0, "team", "teams")) waiting") },
                              value: picked ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "解锁", en: "Unlock"),
                              tone: picked ? .ok : .hi) { chapterID = chapter.id }
                        .accessibilityAddTraits(picked ? .isSelected : [])
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            OfficeText(copy: CheinCopy(zh: "解锁后不可撤回", en: "Unlocking can't be undone"), style: .footnote, color: CheinColor.warning, alignment: .center)
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "确认解锁章节", en: "Unlock chapter").text(lang), enabled: chapterID != nil && !locked, haptic: .medium) {
                guard let chapterID else { return }
                sheet = nil
                send(.unlock(chapterID: chapterID, reason: ""))
            }
        }
    }

    /// D6 角色分配: 选择成员, 分配固定角色, 角色接管 and 确认分配 (确认接管 while a takeover is open).
    private func rolesSheet(_ desk: L09DirDesk) -> some View {
        let sources: [L09DirMemberLive] = L09DirLivePlan.takeoverSources(desk)
        let source: L09DirMemberLive? = sources.first { $0.id == takeoverKey }
        return OfficeTallSheet(title: L09DirPill.roles.title) {
            if desk.controls.contains(.assign) {
                L09DirGroupTitle(copy: CheinCopy(zh: "选择成员", en: "Choose a member"), inset: false)
                VStack(spacing: 0) {
                    ForEach(desk.members) { member in
                        let picked = memberKey == member.id
                        let role: String = member.roleName ?? ""
                        L09DirRow(title: L09DirLivePlan.memberName(member.name),
                                  subtitle: L09DirLivePlan.memberSubtitle(member),
                                  value: picked ? CheinCopy(zh: "已选", en: "Selected")
                                      : (role.isEmpty ? CheinCopy(zh: "待分配", en: "Unassigned") : CheinCopy(zh: role, en: role)),
                                  tone: picked ? .ok : (role.isEmpty ? .warn : .hi)) {
                            memberKey = member.id
                            takeoverKey = nil
                        }
                        .accessibilityAddTraits(picked ? .isSelected : [])
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                if !desk.roles.isEmpty {
                    L09DirGroupTitle(copy: CheinCopy(zh: "分配固定角色", en: "Assign a fixed role"), inset: false)
                    OfficeWrap(spacing: OfficeFilterChip.spacing) {
                        ForEach(desk.roles) { role in
                            OfficeFilterChip(role.label, isOn: roleCode == role.code) { roleCode = role.code }
                        }
                    }
                }
            }
            if !sources.isEmpty {
                L09DirGroupTitle(copy: CheinCopy(zh: "角色接管", en: "Role takeover"), inset: false)
                VStack(spacing: 0) {
                    ForEach(sources) { item in
                        let team: String = item.teamName ?? ""
                        let role: String = item.roleName ?? ""
                        let label = [team, role].filter { !$0.isEmpty }.joined(separator: " · ")
                        L09DirRow(title: CheinCopy(zh: "接管「\(label)」", en: "Take over \"\(label)\""),
                                  value: takeoverKey == item.id ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "接管", en: "Take over"),
                                  tone: takeoverKey == item.id ? .ok : .hi) {
                            takeoverKey = item.id
                            takeoverTarget = nil
                            memberKey = nil
                        }
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                if let source {
                    L09DirGroupTitle(copy: CheinCopy(zh: "接管给", en: "Hand to"), inset: false)
                    OfficeWrap(spacing: OfficeFilterChip.spacing) {
                        ForEach(L09DirLivePlan.takeoverTargets(desk, source: source)) { target in
                            OfficeFilterChip(L09DirLivePlan.memberName(target.name).text(lang), isOn: takeoverTarget == target.memberID) {
                                takeoverTarget = target.memberID
                            }
                        }
                    }
                    CheinTextField(CheinCopy(zh: "接管原因", en: "Reason for takeover").text(lang), text: $takeoverReason, limit: 200, submitLabel: .done)
                }
            }
        } dock: {
            if let source {
                CheinButton(CheinCopy(zh: "确认接管", en: "Confirm takeover").text(lang),
                            enabled: takeoverTarget != nil && L09DirLivePlan.reasonValid(takeoverReason) && !locked, haptic: .medium) {
                    guard let target = takeoverTarget else { return }
                    sheet = nil
                    send(.takeover(teamID: source.teamID, sourceMemberID: source.memberID, targetMemberID: target, reason: takeoverReason))
                }
            } else if desk.controls.contains(.assign) {
                let member: L09DirMemberLive? = desk.members.first { $0.id == memberKey }
                CheinButton(CheinCopy(zh: "确认分配", en: "Confirm assignment").text(lang),
                            enabled: member != nil && roleCode != nil && !locked, haptic: .medium) {
                    guard let member, let roleCode else { return }
                    sheet = nil
                    send(.assign(teamID: member.teamID, memberID: member.memberID, roleCode: roleCode))
                }
            }
        }
    }

    /// D8 现场事件: the events, 处理方式 (only what the row allows), the on-site reason, 确认处理.
    private func incidentsSheet(_ desk: L09DirDesk) -> some View {
        let picked: L09DirIncidentLive? = desk.incidents.first { $0.id == incidentID }
        let modes: [L09DirIncidentLive.Mode] = picked?.modes ?? []
        let needsReason = incidentMode.map(L09DirLivePlan.modeNeedsReason) ?? false
        return OfficeTallSheet(title: L09DirPill.incidents.title) {
            VStack(spacing: 0) {
                ForEach(desk.incidents) { incident in
                    let on = incidentID == incident.id
                    let open = !incident.modes.isEmpty
                    L09DirRow(title: L09DirLivePlan.incidentTitle(incident.kind), subtitle: L09DirLivePlan.incidentSubtitle(incident),
                              value: open ? (on ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "处理", en: "Handle")) : nil,
                              tone: on ? .ok : (incident.kind == .rejected ? .bad : .warn),
                              action: open ? ({
                                  incidentID = incident.id
                                  incidentMode = incident.modes.first
                                  incidentReason = ""
                              } as () -> Void) : nil)
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            if !modes.isEmpty {
                L09DirGroupTitle(copy: CheinCopy(zh: "处理方式", en: "Resolution"), inset: false)
                OfficeWrap(spacing: OfficeFilterChip.spacing) {
                    ForEach(modes, id: \.self) { mode in
                        OfficeFilterChip(L09DirLivePlan.modeTitle(mode).text(lang), isOn: incidentMode == mode) { incidentMode = mode }
                    }
                }
                if needsReason {
                    CheinTextField(CheinCopy(zh: "现场原因", en: "On-site reason").text(lang), text: $incidentReason, limit: 200, submitLabel: .done)
                }
            }
        } dock: {
            if let picked, let mode = incidentMode {
                CheinButton(CheinCopy(zh: "确认处理", en: "Confirm handling").text(lang),
                            enabled: (!needsReason || L09DirLivePlan.reasonValid(incidentReason)) && !locked, haptic: .medium) {
                    handle(picked, mode: mode)
                }
            }
        }
    }

    private func handle(_ incident: L09DirIncidentLive, mode: L09DirIncidentLive.Mode) {
        let reason = incidentReason.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .resume:
            guard let node = incident.nodeID else { return }
            sheet = nil
            send(.resumeStation(nodeID: node))
        case .pause, .fallback:
            guard let node = incident.nodeID else { return }
            sheet = nil
            confirmThen(.pauseStation, .pauseStation(nodeID: node, reason: reason, fallbackPlan: mode == .fallback))
        case .reject:
            guard let id = incident.submissionID else { return }
            sheet = nil
            send(.reject(submissionID: id, reason: reason))
        }
    }

    /// D7 定向广播: 范围 全部 / 队伍 / 角色, its rows, 内容, 发送前预览, 确认发送.
    private func broadcastSheet(_ desk: L09DirDesk) -> some View {
        let audience: L09DirAudience? = {
            switch scope {
            case 0: return .all
            case 1: return broadcastTeam.map(L09DirAudience.team)
            default: return broadcastRole.map(L09DirAudience.role)
            }
        }()
        let receivers = L09DirLivePlan.receivers(desk, audience: audience)
        let text = broadcastText.trimmingCharacters(in: .whitespacesAndNewlines)
        let scopes: [CheinCopy] = [CheinCopy(zh: "全部", en: "All"), CheinCopy(zh: "队伍", en: "Teams"), CheinCopy(zh: "角色", en: "Roles")]
        return OfficeTallSheet(title: L09DirPill.broadcast.title) {
            L09DirGroupTitle(copy: CheinCopy(zh: "范围", en: "Scope"), inset: false)
            OfficeWrap(spacing: OfficeFilterChip.spacing) {
                ForEach(Array(scopes.enumerated()), id: \.offset) { index, item in
                    if index != 2 || !desk.roles.isEmpty {
                        OfficeFilterChip(item.text(lang), isOn: scope == index) { scope = index }
                    }
                }
            }
            VStack(spacing: 0) {
                switch scope {
                case 0:
                    L09DirRow(title: CheinCopy(zh: "全部在场成员", en: "Everyone on site"),
                              subtitle: receivers.map { _ in L09DirLivePlan.preview(receivers) },
                              value: CheinCopy(zh: "已选", en: "Selected"), tone: .ok)
                case 1:
                    ForEach(Array(desk.teams.enumerated()), id: \.element.id) { index, team in
                        if let id = team.teamID {
                            let on = broadcastTeam == id
                            L09DirRow(title: L09DirLivePlan.teamName(team, index: index),
                                      subtitle: team.memberCount.map { CheinCopy(zh: "\($0) 人", en: "\(cheinCount($0, "person", "people"))") },
                                      value: on ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select"),
                                      tone: on ? .ok : .hi) { broadcastTeam = id }
                        }
                    }
                default:
                    ForEach(desk.roles) { role in
                        let on = broadcastRole == role.code
                        L09DirRow(title: CheinCopy(zh: role.label, en: role.label),
                                  subtitle: role.count.map { CheinCopy(zh: "\($0) 人", en: "\(cheinCount($0, "person", "people"))") },
                                  value: on ? CheinCopy(zh: "已选", en: "Selected") : CheinCopy(zh: "选择", en: "Select"),
                                  tone: on ? .ok : .hi) { broadcastRole = role.code }
                    }
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "内容", en: "Message"), inset: false)
            CheinTextField(CheinCopy(zh: "广播内容", en: "Broadcast message").text(lang), text: $broadcastText,
                           limit: L09DirLivePlan.broadcastLimit, submitLabel: .done)
            VStack(spacing: 0) {
                L09DirRow(title: CheinCopy(zh: "发送前预览", en: "Preview before sending"), value: L09DirLivePlan.previewLine(desk, audience: audience))
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        } dock: {
            CheinButton(CheinCopy(zh: "确认发送", en: "Confirm and send").text(lang),
                        enabled: L09DirLivePlan.canSend(desk, audience: audience) && !text.isEmpty && !locked, haptic: .medium) {
                guard let audience else { return }
                sheet = nil
                // The message stays until the answer is applied, so a refused one is not lost.
                send(.broadcast(audience, content: text))
            }
        }
    }

    /// J8 退出与暂停规则 (product rules, the same in the sample and live).
    private var rulesSheet: some View {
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
    }
}
