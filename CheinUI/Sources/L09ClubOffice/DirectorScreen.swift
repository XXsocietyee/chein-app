import CheinDesign
import CheinRoute
import SwiftUI

/// `club-director` — 活动导演台, the host console for one session of a game topic
/// (`proto/pages/clubs-b/club-director.js`; the mini-program folded it into topic-detail). Opened from the club's
/// 管理 tab (活动导演台 on a game project → sheet 选择场次) and from `club-workbench`.
/// States: not-started (准备总览), live (teams, pills, leaderboard), paused (banner), ended (复盘), no-permission,
/// offline (pills disabled, 开始离线记录). Pop-ups are the kit's: A alerts for the confirms, C sheets, D sheets
/// for 角色分配 and the three with a textarea, toasts through `office.report`. Sample data only — there is no live provider yet.
struct DirectorScreen: View {
    static let states: [String] = ["not-started", "live", "paused", "ended", "no-permission", "offline"]

    @State private var state: String
    @State private var boardOn = true
    @State private var prepared = false
    @State private var chapter = 0
    @State private var member = 0
    @State private var role = 0
    @State private var scope = 0
    @State private var unlockReason = ""
    @State private var broadcast = ""
    @State private var pauseReason = ""
    @State private var sheet: L09DirPill?
    @State private var full: L09DirPill?
    @State private var ask: L09DirAsk?
    @State private var asking = false
    @State private var blocked = 0
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _state = State(initialValue: DirectorScreen.states.contains(state) ? state : "not-started")
    }

    private var offline: Bool { state == "offline" }

    /// One native sheet for the half and full pills, so 现场事件 → 暂停本站 swaps the sheet instead of stacking two.
    private var shown: Binding<L09DirPill?> {
        Binding(get: { full ?? sheet }, set: { next in
            if next == nil {
                sheet = nil
                full = nil
            }
        })
    }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "活动导演台", en: "Event director desk")) {
            if state == "no-permission" {
                noPermission
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    L09DirHead(state: state)
                    if state == "ended" {
                        L09DirRecap(onCopy: copyRecap)
                    } else {
                        banner
                        if state == "not-started" {
                            prepBody
                        } else {
                            liveBody
                        }
                        actions
                    }
                }
                .animation(CheinMotion.push, value: state)
            }
        }
        .clubSheet(item: shown, kind: { $0.full || $0 == .roles ? .tall : .medium }) { item in
            if item.full { fullSheet(item) } else { halfSheet(item) }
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

    private var noPermission: some View {
        OfficeStatus(
            symbol: "lock",
            title: CheinCopy(zh: "当前身份不能主持这场活动", en: "This role can't host this activity"),
            detail: CheinCopy(zh: "只有主理人和本场管理员能打开导演台", en: "Only the owner and this session's admins can open the director's console"),
            actionTitle: CheinCopy(zh: "返回俱乐部", en: "Back to club"),
            hugAction: true,
            action: {
                let club = params["clubId"] ?? params["id"] ?? "c1"
                office.open(CheinLink.to("club-detail") + "?id=\(club)&state=normal")
            }
        )
    }

    @ViewBuilder private var banner: some View {
        if offline {
            OfficeBanner(copy: CheinCopy(
                zh: "网络未连接。现场操作先记在纸上，恢复网络后再导入。",
                en: "You're offline. Write on-site actions on paper and import them when you're back online."
            ))
            .padding(.top, CheinRadius.s)
        } else if state == "paused" {
            OfficeBanner(
                copy: CheinCopy(zh: "本局已暂停。玩家不能继续提交。", en: "This session is paused. Players can't submit."),
                symbol: "info.circle",
                tint: CheinColor.textSecondary
            )
            .padding(.top, CheinRadius.s)
            .transition(.opacity)
        }
    }

    /// not-started: 准备总览 — stations, signed-in teams, the merchant warn line.
    private var prepBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "准备总览", en: "Prep overview"))
            L09DirGroupTitle(copy: CheinCopy(zh: "节点状态 · 6/7 站就绪", en: "Stations · 6/7 ready"))
            OfficeCard {
                ForEach(L09DirFixture.stations) { item in
                    L09DirRow(title: item.name, value: item.status, tone: item.tone)
                }
            }
            L09DirGroupTitle(copy: CheinCopy(zh: "队伍进度 · 3 支队伍已签到", en: "Team progress · 3 teams checked in"))
            OfficeCard {
                ForEach(L09DirFixture.ready) { team in
                    teamRow(team)
                }
            }
            L09DirNote(
                copy: CheinCopy(zh: "外白渡桥的商家还没确认承接，开始前请联系商家", en: "The Waibaidu Bridge merchant hasn't confirmed yet. Contact the merchant before starting"),
                warn: true
            )
        }
    }

    /// live / paused / offline: teams, the six pills, the leaderboard with 隐藏榜单 / 显示榜单.
    private var liveBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "队伍", en: "Team")) {
                // 队伍状态 (club-live-board): every team's card, stop seals and elapsed time.
                Button { office.open("club-live-board") } label: {
                    OfficeText(copy: CheinCopy(zh: "队伍状态", en: "Team status"), style: .subhead, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(offline)
            }
            OfficeCard {
                ForEach(L09DirFixture.live) { team in
                    teamRow(team)
                }
            }
            OfficeWrap(spacing: CheinRadius.xs) {
                ForEach(L09DirPill.allCases) { pill in
                    OfficeMiniButton(title: pill.title.text(lang), prominent: false, enabled: !offline) {
                        open(pill)
                    }
                    .opacity(offline ? 0.4 : 1)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            OfficeSection(CheinCopy(zh: "排行榜", en: "Leaderboard")) {
                OfficeMiniButton(
                    title: (boardOn ? CheinCopy(zh: "隐藏榜单", en: "Hide leaderboard") : CheinCopy(zh: "显示榜单", en: "Show leaderboard")).text(lang),
                    prominent: false,
                    enabled: !offline
                ) {
                    present(boardOn ? .hideBoard : .showBoard)
                }
                .opacity(offline ? 0.4 : 1)
            }
            OfficeCard {
                ForEach(L09DirFixture.board) { item in
                    L09DirRankRow(item: item)
                }
            }
            .opacity(boardOn ? 1 : 0.4)
            .animation(CheinMotion.glass, value: boardOn)
            if !boardOn {
                L09DirNote(copy: CheinCopy(zh: "榜单已对玩家隐藏", en: "Leaderboard hidden from players"))
            }
        }
    }

    /// The CTA row sits in the flow, not sticky: a stuck bar covers the leaderboard on the first screen.
    @ViewBuilder private var actions: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            switch state {
            case "not-started":
                CheinButton(CheinCopy(zh: "开始准备", en: "Start preparing").text(lang), kind: .secondary) { present(.prepare) }
                CheinButton(CheinCopy(zh: "确认开局", en: "Confirm start").text(lang)) { tryStart() }
            case "offline":
                CheinButton(CheinCopy(zh: "开始离线记录", en: "Start offline notes").text(lang)) { present(.offline) }
            case "paused":
                CheinButton(CheinCopy(zh: "恢复本局", en: "Resume this session").text(lang)) { present(.resume) }
                OfficeDangerButton(title: CheinCopy(zh: "结束活动", en: "End event").text(lang)) { present(.end) }
            default:
                CheinButton(CheinCopy(zh: "暂停本局", en: "Pause this session").text(lang), kind: .secondary) { present(.pauseRun) }
                OfficeDangerButton(title: CheinCopy(zh: "结束活动", en: "End event").text(lang)) { present(.end) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func teamRow(_ team: L09DirTeam) -> some View {
        L09DirRow(
            title: team.name,
            subtitle: CheinCopy(zh: "\(team.progress.zh) · \(team.node.zh)", en: "\(team.progress.en) · \(team.node.en)"),
            value: team.status,
            tone: team.tone,
            action: offline ? nil : { open(.teams) }
        )
    }

    // MARK: - Sheets

    @ViewBuilder private func halfSheet(_ item: L09DirPill) -> some View {
        switch item {
        case .teams:
            OfficeSheet(title: L09DirPill.teams.title, onClose: { sheet = nil }) {
                VStack(spacing: 0) {
                    ForEach(L09DirFixture.teamDetail) { row in
                        L09DirRow(title: row.title, subtitle: row.detail) {
                            office.report(CheinCopy(zh: "\(row.title.zh) · \(row.detail.zh)", en: "\(row.title.en) · \(row.detail.en)"), .selection)
                        }
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L09DirGroupTitle(copy: CheinCopy(zh: "队伍协作", en: "Team collaboration"), inset: false)
                VStack(spacing: 0) {
                    L09DirRow(
                        title: CheinCopy(zh: "霓虹一队 → 全场：「第二站门口排队较长」", en: "Neon Team 1 → Everyone: \"Long line at stop 2's entrance\""),
                        subtitle: CheinCopy(zh: "19:52", en: "19:52")
                    )
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        case .roles:
            OfficeTallSheet(title: L09DirPill.roles.title) {
                L09DirGroupTitle(copy: CheinCopy(zh: "选择成员", en: "Choose members"), inset: false)
                ForEach(Array(L09DirFixture.members.enumerated()), id: \.offset) { index, name in
                    L09DirChoice(title: name, selected: member == index) {
                        member = index
                        office.report(CheinCopy(zh: "已选择 \(name.zh)", en: "Selected \(name.en)"), .selection)
                    }
                }
                L09DirGroupTitle(copy: CheinCopy(zh: "分配角色", en: "Assign role"), inset: false)
                OfficeWrap(spacing: OfficeFilterChip.spacing) {
                    ForEach(Array(L09DirFixture.roles.enumerated()), id: \.offset) { index, item in
                        OfficeFilterChip(item.text(lang), isOn: role == index) { role = index }
                    }
                }
            } dock: {
                CheinButton(CheinCopy(zh: "确认分配", en: "Confirm assignment").text(lang), haptic: .light) {
                    sheet = nil
                    // Release carries no sample members: never index past an empty list.
                    guard L09DirFixture.members.indices.contains(member), L09DirFixture.roles.indices.contains(role) else { return }
                    let name = L09DirFixture.members[member]
                    let job = L09DirFixture.roles[role]
                    office.report(CheinCopy(zh: "已分配：\(name.zh) · \(job.zh)", en: "Assigned: \(name.en) · \(job.en)"), .success)
                }
            }
        case .incidents:
            OfficeSheet(title: L09DirPill.incidents.title, onClose: { sheet = nil }) {
                ForEach(L09DirFixture.incidents) { row in
                    L09DirChoice(title: row.title, detail: row.detail) {
                        office.report(CheinCopy(zh: "已选择 \(row.title.zh)", en: "Selected \(row.title.en)"), .selection)
                    }
                }
                L09DirGroupTitle(copy: CheinCopy(zh: "处理方式", en: "Resolution"), inset: false)
                ForEach(Array(L09DirFixture.modes.enumerated()), id: \.offset) { index, mode in
                    L09DirChoice(title: mode) {
                        if index == L09DirFixture.modes.count - 1 {
                            sheet = nil
                            pauseReason = ""
                            full = .pauseStation
                        } else {
                            office.report(CheinCopy(zh: "已选择 \(mode.zh)", en: "Selected \(mode.en)"), .selection)
                        }
                    }
                }
                // The prototype keeps 确认处理 disabled: picking an incident and a mode only toasts.
                CheinButton(CheinCopy(zh: "确认处理", en: "Confirm handling").text(lang), enabled: false) {}
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder private func fullSheet(_ item: L09DirPill) -> some View {
        switch item {
        case .unlock:
            OfficeTallSheet(title: CheinCopy(zh: "手动放行章节", en: "Manually release chapter")) {
                ForEach(L09DirFixture.chapters) { row in
                    L09DirChoice(title: row.title, detail: row.detail, selected: chapter == row.id) {
                        withAnimation(CheinMotion.glass) { chapter = row.id }
                    }
                }
                OfficeFieldLabel(title: CheinCopy(zh: "现场原因（选填）", en: "On-site reason (optional)"))
                L09DirTextArea(placeholder: CheinCopy(zh: "写明放行原因", en: "State the reason for approval"), text: $unlockReason, limit: 200)
                OfficeText(copy: CheinCopy(zh: "玩家进度与发放状态保持不变", en: "Player progress and reward status stay unchanged"), style: .footnote, color: CheinColor.textTertiary)
            } dock: {
                CheinButton(CheinCopy(zh: "放行", en: "Allow").text(lang), haptic: .light) {
                    full = nil
                    office.report(CheinCopy(zh: "已放行 · 全部队伍可进入下一章", en: "Released · All teams can move on to the next chapter"), .success)
                }
            }
        case .broadcast:
            OfficeTallSheet(title: L09DirPill.broadcast.title) {
                OfficeText(copy: CheinCopy(zh: "发给 24 人", en: "Sending to 24 people"), style: .footnote, color: CheinColor.textSecondary)
                Picker(CheinCopy(zh: "范围", en: "Radius").text(lang), selection: $scope) {
                    ForEach(Array(L09DirFixture.scopes.enumerated()), id: \.offset) { index, item in
                        Text(item.text(lang)).tag(index)
                    }
                }
                .pickerStyle(.segmented)
                OfficeFieldLabel(title: CheinCopy(zh: "内容", en: "Content"), required: true)
                L09DirTextArea(
                    placeholder: CheinCopy(zh: "写点什么，比如：第 3 站临时排队，先去第 4 站", en: "Write something, for example: station 3 has a queue, go to station 4 first"),
                    text: $broadcast,
                    limit: 50,
                    counts: true
                )
            } dock: {
                CheinButton(CheinCopy(zh: "发送", en: "Send").text(lang)) { sendBroadcast() }
            }
        case .pauseStation:
            OfficeTallSheet(title: L09DirPill.pauseStation.title) {
                OfficeText(
                    copy: CheinCopy(
                        zh: "这一站没有已批准的备用方案：玩家会看到本站暂停和预计恢复时间，不会被引导到其他节点。",
                        en: "This station has no approved backup: players see the pause and the expected resume time, and are not sent to another station."
                    ),
                    style: .subhead,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
                .frame(maxWidth: .infinity)
                OfficeFieldLabel(title: CheinCopy(zh: "暂停原因", en: "Pause reason"), required: true)
                L09DirTextArea(
                    placeholder: CheinCopy(zh: "暂停原因（至少 2 个字，会同步给商家与玩家）", en: "Pause reason (at least 2 characters; merchants and players will see it)"),
                    text: $pauseReason,
                    limit: 200
                )
            } dock: {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "再想想", en: "Not now").text(lang), kind: .secondary) { full = nil }
                    OfficeDangerButton(title: CheinCopy(zh: "确认暂停", en: "Pause station").text(lang)) { pauseStation() }
                }
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Actions

    private func open(_ pill: L09DirPill) {
        guard !offline else { return }
        if pill.full {
            if pill == .broadcast { broadcast = "" }
            if pill == .pauseStation { pauseReason = "" }
            if pill == .unlock { unlockReason = "" }
            full = pill
        } else {
            sheet = pill
        }
    }

    private func present(_ item: L09DirAsk) {
        ask = item
        asking = true
    }

    private func tryStart() {
        guard prepared else {
            blocked += 1
            office.report(CheinCopy(zh: "还不能开始：外白渡桥的商家还没确认", en: "Can't start yet: the Waibaidu Bridge merchant hasn't confirmed"), .warning)
            return
        }
        present(.start)
    }

    private func confirm(_ item: L09DirAsk) {
        switch item {
        case .prepare:
            prepared = true
            office.report(CheinCopy(zh: "已进入准备", en: "Preparing"), .success)
        case .start:
            prepared = false
            withAnimation(CheinMotion.push) { state = "live" }
            office.report(CheinCopy(zh: "活动已开始", en: "Event started"), .success)
        case .pauseRun:
            withAnimation(CheinMotion.push) { state = "paused" }
            office.report(CheinCopy(zh: "本局已暂停", en: "This session is paused"), .warning)
        case .resume:
            withAnimation(CheinMotion.push) { state = "live" }
            office.report(CheinCopy(zh: "本局已继续", en: "This session has resumed"), .success)
        case .end:
            withAnimation(CheinMotion.push) { state = "ended" }
            office.report(CheinCopy(zh: "活动已结束", en: "Event ended"), .success)
        case .hideBoard, .showBoard:
            boardOn.toggle()
            office.report(
                boardOn
                    ? CheinCopy(zh: "榜单已对玩家显示", en: "Leaderboard shown to players")
                    : CheinCopy(zh: "榜单已对玩家隐藏", en: "Leaderboard hidden from players"),
                .success
            )
        case .offline:
            office.report(CheinCopy(zh: "已开始离线记录", en: "Offline notes started"), .success)
        }
    }

    private func sendBroadcast() {
        let text = broadcast.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            office.report(CheinCopy(zh: "先写广播内容", en: "Write the broadcast first"), .warning)
            return
        }
        if text.count > 50 {
            office.report(CheinCopy(zh: "最多 50 字", en: "50 characters max"), .warning)
            return
        }
        full = nil
        office.report(CheinCopy(zh: "已发送给 24 人", en: "Sent to 24 people"), .success)
    }

    private func pauseStation() {
        let text = pauseReason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            office.report(CheinCopy(zh: "请填写暂停原因（至少 2 个字）", en: "Enter a pause reason (at least 2 characters)"), .warning)
            return
        }
        full = nil
        office.report(CheinCopy(zh: "外白渡桥已暂停", en: "Waibaidu Bridge is paused"), .warning)
    }

    private func copyRecap() {
        OfficePasteboard.copy("参与玩家 24\n完赛队伍 6\n平均用时 1:14")
        office.report(CheinCopy(zh: "复盘数据已复制", en: "Recap data copied"), .success)
    }
}

/// Title block under the page title: 寻宝猎人 · 豫园篇 and `今天 14:00 · <status>`.
struct L09DirHead: View {
    let state: String

    private var status: CheinCopy {
        switch state {
        case "ended": CheinCopy(zh: "已结束", en: "Ended")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        case "not-started": CheinCopy(zh: "待开局", en: "Ready to start")
        case "offline": CheinCopy(zh: "网络未连接", en: "You're offline")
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

/// ended: 活动复盘 with 复制复盘数据, the three numbers, node completion and the final board.
struct L09DirRecap: View {
    let onCopy: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeSection(CheinCopy(zh: "活动复盘", en: "Event recap")) {
                OfficeMiniButton(title: CheinCopy(zh: "复制复盘数据", en: "Copy recap data").text(lang), prominent: false, action: onCopy)
            }
            L09DirStat3()
            L09DirGroupTitle(copy: CheinCopy(zh: "节点完成", en: "Stop complete"))
            OfficeCard {
                ForEach(L09DirFixture.recapNodes) { item in
                    L09DirRankRow(item: item)
                }
            }
            L09DirGroupTitle(copy: CheinCopy(zh: "榜单", en: "Leaderboard"))
            OfficeCard {
                ForEach(L09DirFixture.recapBoard) { item in
                    L09DirRankRow(item: item)
                }
            }
        }
        .transition(.opacity)
    }
}

#Preview("club-director") {
    OfficeStateGallery(states: DirectorScreen.states) { DirectorScreen(state: $0) }
}
