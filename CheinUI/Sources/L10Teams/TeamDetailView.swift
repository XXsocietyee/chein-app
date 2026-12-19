import CoreImage.CIFilterBuiltins
import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct TeamDetailView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L10Session

    @State private var phase: String
    @State private var team: TeamBoard
    @State private var sheets: [DetailSheet] = []
    @State private var showsPoster = false
    @State private var showsPosterShare = false
    @State private var approvingIDs: Set<Int> = []
    @State private var rejectingIDs: Set<Int> = []
    @State private var reloading = false
    @State private var qrCopied = false
    @State private var leaving: Set<Int> = []
    /// v4 sample: the prototype demo (林夏 scans in at node 4) and the dot that just turned green.
    @State private var linXiaArrived = false
    @State private var freshDot: (member: Int, task: Int)? = nil

    init(state: String) {
        _phase = State(initialValue: state)
        // v4 (team.js): a full team or a running / ended one shows all four members.
        let fourMembers = state == "full" || (CheinFeature.v4Review1219 && Self.status(for: state) >= 2)
        _team = State(initialValue: TeamBoard.make(full: fourMembers))
    }

    var body: some View {
        L10Scaffold(
            share: showsShare,
            onShare: { present(.invite) },
            teamPage: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: CheinCopy(zh: "队伍详情", en: "Team details"), style: .title1, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Prototype team.js:133 — status 2 shows a sticky `.clubs-b-cta` 回到游戏.
            if status == 2 {
                CheinButton(CheinCopy(zh: "回到游戏", en: "Back to game").text(lang)) {
                    router.to(CheinLink.to("play-session"))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
                .frame(maxWidth: .infinity)
                .background {
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.ground.opacity(0), location: 0),
                            .init(color: CheinColor.ground, location: 0.4)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea(edges: .bottom)
                }
            }
        }
        .overlay {
            L10SheetStack(items: sheets, kind: { $0.opensFull ? .cover : .sheet }, onDismiss: dismissSheet) { item in
                sheetBody(item)
            } above: {
                posterLayers
            }
        }
        .task(id: phase) { await refreshIfNeeded() }
    }

    @ViewBuilder
    private var posterLayers: some View {
        if showsPoster {
            L10SheetChrome(kind: .cover, onDismiss: {
                showsPoster = false
                showsPosterShare = false
            }) {
                L10PosterSheet(onLeave: {
                    sheets = []
                    showsPoster = false
                    showsPosterShare = false
                }, showsShare: $showsPosterShare)
            } above: {
                if showsPosterShare {
                    L10SheetChrome(onDismiss: { showsPosterShare = false }) {
                        L10PosterShareSheet()
                    }
                }
            }
        }
    }

    private var showsShare: Bool {
        !["loading", "error", "missing-param", "no-permission", "removed", "disbanded"].contains(phase)
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch phase {
        case "loading":
            L10Skeleton(detail: true)
            L10Foot(copy: CheinCopy(zh: "正在加载队伍详情", en: "Loading team details"), align: .center)
        case "missing-param":
            L10Status(
                title: CheinCopy(zh: "队伍链接不完整", en: "Team link is incomplete"),
                detail: CheinCopy(zh: "请从邀请或我的队伍重新进入", en: "Re-enter from an invite or My teams"),
                systemImage: "exclamationmark.triangle",
                primary: L10Word.backPrevious,
                primaryKind: .secondary,
                boxed: true,
                onPrimary: { router.back() }
            )
        case "no-permission":
            L10Status(
                title: CheinCopy(zh: "当前队伍无法查看", en: "This team can't be viewed right now"),
                detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is members only"),
                systemImage: "lock",
                primary: L10Word.backPrevious,
                boxed: true,
                onPrimary: { router.back() }
            )
        case "error":
            L10Status(
                title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                systemImage: "exclamationmark.triangle",
                primary: L10Word.reload,
                boxed: true,
                busy: reloading,
                onPrimary: reload
            )
        case "removed":
            // State gap: the captain removed this player; one forward action back to 我的队伍.
            L10Status(
                title: CheinCopy(zh: "你已被移出这支队伍", en: "You were removed from this team"),
                detail: CheinCopy(zh: "队长把你移出了队伍。你的票仍然有效，可以加入别的队伍或自己发起组队。", en: "The captain removed you from the team. Your ticket is still valid, so you can join another team or start your own."),
                systemImage: "person",
                primary: CheinCopy(zh: "回到我的队伍", en: "Back to My teams"),
                boxed: true,
                onPrimary: { router.to(CheinLink.to("my-teams")) }
            )
        case "disbanded":
            // State gap: the captain disbanded the team while this player still had it open or linked.
            L10Status(
                title: CheinCopy(zh: "队伍已解散", en: "This team was disbanded"),
                detail: CheinCopy(zh: "队长解散了这支队伍，队伍群聊已关闭。你的票仍然有效，需要自己去核销。", en: "The captain disbanded this team and closed its chat. Your ticket is still valid; redeem it yourself."),
                systemImage: "person.2",
                primary: CheinCopy(zh: "回到我的队伍", en: "Back to My teams"),
                boxed: true,
                onPrimary: { router.to(CheinLink.to("my-teams")) }
            )
        case "member":
            live
        default:
            live
        }
    }

    private var isLeader: Bool {
        ["normal", "full", "running", "refreshing", "applicants-error", "board-error", "ended", "stale", "board-empty"].contains(phase)
    }

    private var joined: Bool { phase != "visitor" }

    private var status: Int { Self.status(for: phase) }

    private static func status(for phase: String) -> Int {
        switch phase {
        case "full": return 1
        case "running", "running-member", "board-error", "board-empty": return 2
        case "ended": return 3
        default: return 0
        }
    }

    /// v4 sample: 探索者 (id 1) in the leader views, 林夏 (id 2) in the member views.
    private var meID: Int { isLeader ? 1 : 2 }

    private var statusCopy: CheinCopy {
        switch status {
        case 1: CheinCopy(zh: "已满员", en: "Full")
        case 2: CheinCopy(zh: "进行中", en: "In progress")
        case 3: CheinCopy(zh: "已结束", en: "Ended")
        default: CheinCopy(zh: "招募中", en: "Recruiting")
        }
    }

    private var openSeats: Int { max(0, 4 - team.members.count) }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            if phase == "stale" {
                L10InlineError(
                    title: CheinCopy(zh: "队伍状态暂未更新", en: "Team status not updated"),
                    detail: CheinCopy(zh: "已保留上次确认的队伍信息", en: "Showing the last confirmed team info"),
                    action: L10Word.retry
                ) { phase = "normal" }
                .padding(.top, CheinRadius.s)
            }
            if phase == "refreshing" {
                L10Foot(copy: CheinCopy(zh: "正在确认队伍状态…", en: "Confirming team status…"))
            }
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L10Badge(text: statusCopy.text(lang), tone: status < 2 ? .ok : .neutral)
                L10Text(copy: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"), style: .title3, weight: .bold)
                if !(isLeader && status == 0) {
                    L10Text(
                        copy: team.publicJoin
                            ? CheinCopy(zh: "公开招募", en: "Open recruitment")
                            : CheinCopy(zh: "仅邀请", en: "Invite only"),
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                }
                HStack(alignment: .top, spacing: CheinSpace.sectionTop) {
                    stat(CheinCopy(zh: "\(team.members.count)/4", en: "\(team.members.count)/4"), CheinCopy(zh: "当前成员", en: "Current members"))
                    stat(CheinCopy(zh: "12月13日 19:30", en: "Dec 13 19:30"), CheinCopy(zh: "场次开始", en: "Session starts"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)

            seats
            if joined && status == 0 { codeBlock }
            if status == 0 { inviteRow }
            if isLeader && status == 0 { recruitToggle }
            if isLeader && status == 0 { applicants }
            members
            if status >= 2 {
                if CheinFeature.v4Review1219 { v4Board } else { board }
            }
            if joined && status < 2 { leaveRow }
            if !isLeader { reportLink }
            if CheinFeature.v4Review1219 && joined {
                L10LeaveRefundNote { router.to(CheinLink.to("order-list")) }
            }
        }
    }

    private var seats: some View {
        L10Card(radius: CheinRadius.m) {
            VStack(alignment: .leading, spacing: 14) {
                L10Wrap(spacing: CheinRadius.s) {
                    ForEach(Array(team.members.enumerated()), id: \.element.id) { index, member in
                        VStack(spacing: CheinRadius.xs) {
                            L10Avatar(name: member.name.text(lang), picture: member.avatar)
                                .overlay(alignment: .bottom) {
                                    if member.leader {
                                        L10Badge(text: CheinCopy(zh: "队长", en: "Captain").text(lang), tone: .lead, compact: true)
                                            .offset(y: 6)
                                    }
                                }
                        }
                        .accessibilityLabel(Text(member.leader
                            ? "\(member.name.text(lang)), \(CheinCopy(zh: "队长", en: "Captain").text(lang))"
                            : member.name.text(lang)))
                        .l10Settle(index: index)
                    }
                    ForEach(0..<openSeats, id: \.self) { seat in
                        Button { present(.invite) } label: {
                            Image(systemName: "plus")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                .overlay(
                                    Circle().strokeBorder(
                                        CheinColor.textTertiary,
                                        style: StrokeStyle(dash: [CheinRadius.xs, CheinRadius.xs])
                                    )
                                )
                        }
                        .buttonStyle(L10Press())
                        .l10Settle(index: team.members.count + seat)
                        .accessibilityLabel(Text(CheinCopy(zh: "邀请队友补位", en: "Invite a teammate to fill in").text(lang)))
                    }
                }
                L10Wrap(spacing: 6) {
                    chip(CheinCopy(zh: "持有效票", en: "With a valid ticket"), count: team.members.count)
                    chip(CheinCopy(zh: "待审申请", en: "Pending requests"), count: team.applicants.count)
                    chip(CheinCopy(zh: "还可加入", en: "Can still join"), count: openSeats)
                    chip(CheinCopy(zh: "邀请 3 天后失效", en: "Invite expires in 3 days"), system: "clock")
                }
            }
            .padding(CheinSpace.side)
        }
        .padding(.top, CheinSpace.side)
    }

    @ViewBuilder
    private var codeBlock: some View {
        if team.codeOpen {
            L10Card(radius: CheinRadius.m) {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Button { withAnimation(CheinMotion.pop) { team.codeOpen = false } } label: {
                        L10Text(copy: CheinCopy(zh: "你的队伍邀请码", en: "Your team invite code"), style: .footnote, color: CheinColor.textSecondary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                    .accessibilityLabel(Text(CheinCopy(zh: "收起邀请码", en: "Collapse invite code").text(lang)))
                    HStack {
                        Text(L10Word.teamCode)
                            .font(.chein(.title3, weight: .bold))
                            .monospaced()
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinRadius.xs)
                        L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                            L10Pasteboard.copy(L10Word.teamCode)
                            session.say(L10Word.codeCopied, lang)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "复制邀请码", en: "Copy invite code").text(lang)))
                    }
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)
        } else {
            Button { withAnimation(CheinMotion.pop) { team.codeOpen = true } } label: {
                HStack {
                    L10Text(copy: CheinCopy(zh: "队伍邀请码已生成", en: "Team invite code generated"), style: .body)
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L10Press())
            .padding(.top, CheinRadius.s)
            .accessibilityLabel(Text(CheinCopy(zh: "展开队伍邀请码", en: "Expand team invite code").text(lang)))
        }
    }

    private var inviteRow: some View {
        GeometryReader { geo in
            let gap = CheinRadius.s
            let total = max(geo.size.width - gap, 0)
            HStack(spacing: gap) {
                CheinButton(L10Word.invite.text(lang)) { present(.invite) }
                    .frame(width: total * 1.4 / 2.4)
                if joined {
                    CheinButton(CheinCopy(zh: "二维码", en: "QR code").text(lang), kind: .secondary) { present(.qr) }
                        .frame(width: total / 2.4)
                        .accessibilityLabel(Text(CheinCopy(zh: "队伍二维码与加入码", en: "Team QR code and join code").text(lang)))
                } else {
                    CheinButton(CheinCopy(zh: "加入队伍", en: "Join team").text(lang), kind: .secondary) {
                        router.to(CheinLink.to("team-join"))
                    }
                    .frame(width: total / 2.4)
                }
            }
        }
        .frame(height: CheinSpace.cta)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
    }

    private var recruitToggle: some View {
        L10Card(radius: CheinRadius.m) {
            L10ToggleRow(
                title: CheinCopy(zh: "公开招募", en: "Open recruitment"),
                subtitle: team.publicJoin
                    ? CheinCopy(zh: "附近持本场票的玩家可以申请加入", en: "Nearby players with a ticket for this session can request to join")
                    : CheinCopy(zh: "只有拿到邀请码的人能加入", en: "Only people with the invite code can join"),
                isOn: $team.publicJoin,
                teamStyle: true
            ) { on in
                session.feel(.selection)
                session.say(
                    on
                        ? CheinCopy(zh: "已开启公开招募", en: "Open recruiting on")
                        : CheinCopy(zh: "已改为仅邀请", en: "Changed to invite-only"),
                    lang
                )
            }
        }
        .padding(.top, 14)
    }

    private var applicants: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(
                title: CheinCopy(
                    zh: team.applicants.isEmpty ? "入队申请" : "入队申请 · \(team.applicants.count)",
                    en: team.applicants.isEmpty ? "Join requests" : "Join requests · \(team.applicants.count)"
                ),
                compact: true
            )
            if phase == "applicants-error" {
                L10InlineError(
                    title: CheinCopy(zh: "入队申请没读到", en: "Couldn't read join requests"),
                    action: L10Word.retry
                ) { phase = "normal" }
            } else if team.applicants.isEmpty {
                L10Card(radius: CheinRadius.m) {
                    L10Text(copy: CheinCopy(zh: "暂无申请", en: "No requests"), style: .subhead, color: CheinColor.textSecondary)
                        .padding(CheinSpace.side)
                }
            } else {
                L10Card(radius: CheinRadius.m) {
                    VStack(spacing: 0) {
                        ForEach(Array(team.applicants.enumerated()), id: \.element.id) { index, person in
                            applicantRow(person)
                                .l10Settle(index: index)
                                .modifier(L10TeamsLeave(gone: leaving.contains(person.id)))
                                .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .trailing))))
                            if person.id != team.applicants.last?.id {
                                Divider().padding(.leading, CheinSpace.side).overlay(CheinColor.textTertiary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func applicantRow(_ person: Applicant) -> some View {
        let busy = approvingIDs.contains(person.id) || rejectingIDs.contains(person.id)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        return layout {
            L10Avatar(name: person.name.text(lang), diameter: 38, picture: person.avatar)
            VStack(alignment: .leading, spacing: 2) {
                L10Text(copy: person.name, style: .subhead, weight: .medium)
                L10Text(copy: person.subtitle, style: .caption, color: CheinColor.textSecondary)
                if let message = person.message {
                    L10Text(copy: message, style: .caption, color: CheinColor.textSecondary)
                }
            }
            L10MiniButton(
                title: CheinCopy(zh: "拒绝", en: "Decline").text(lang),
                kind: .danger,
                enabled: !busy,
                teamMini: true
            ) { present(.reject(person)) }
            .accessibilityLabel(Text(CheinCopy(zh: "拒绝 \(person.name.text(lang))", en: "Decline \(person.name.text(lang))").text(lang)))
            L10MiniButton(
                title: approvingIDs.contains(person.id) ? "" : CheinCopy(zh: "同意", en: "Approve").text(lang),
                kind: .primary,
                enabled: openSeats > 0 && !busy,
                teamMini: true
            ) { approve(person) }
            .accessibilityLabel(Text(CheinCopy(zh: "同意 \(person.name.text(lang))", en: "Approve \(person.name.text(lang))").text(lang)))
            .overlay {
                if approvingIDs.contains(person.id) {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 10)
    }

    private var members: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(title: CheinCopy(zh: "队伍成员", en: "Team members"), compact: true)
            L10Card(radius: CheinRadius.m) {
                VStack(spacing: 0) {
                    ForEach(team.members) { member in
                        HStack(spacing: CheinRadius.s) {
                            L10Avatar(name: member.name.text(lang), diameter: 38, picture: member.avatar)
                            Button {
                                router.to(CheinLink.to("friend-profile"), params: ["name": member.name.zh])
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    L10Text(copy: member.name, style: .subhead, weight: .medium)
                                    if CheinFeature.v4Review1219 {
                                        L10MemberTags(captain: member.leader, me: member.id == meID,
                                                      away: status == 2 && member.id == 4)
                                    } else {
                                        L10Text(
                                            copy: member.leader
                                                ? CheinCopy(zh: "队长", en: "Captain")
                                                : CheinCopy(zh: "队员", en: "Member"),
                                            style: .footnote,
                                            color: CheinColor.textSecondary
                                        )
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            }
                            .buttonStyle(L10Press())
                            if isLeader && !member.leader && status < 2 {
                                L10MiniButton(
                                    title: CheinCopy(zh: "移出", en: "Remove").text(lang),
                                    kind: .danger,
                                    teamMini: true
                                ) { present(.kick(member)) }
                                .accessibilityLabel(Text(CheinCopy(zh: "移出队员 \(member.name.text(lang))", en: "Remove team member \(member.name.text(lang))").text(lang)))
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.xs)
                        .modifier(L10TeamsLeave(gone: leaving.contains(member.id)))
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.98)),
                            removal: .opacity.combined(with: .move(edge: .trailing))
                        ))
                        if member.id != team.members.last?.id {
                            Divider().padding(.leading, CheinSpace.side).overlay(CheinColor.textTertiary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var board: some View {
        L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
        if phase == "board-empty" {
            L10Card(radius: CheinRadius.m) {
                L10Text(copy: CheinCopy(zh: "暂无节点", en: "No checkpoints"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
            }
            L10SectionTitle(title: CheinCopy(zh: "本场队伍排名", en: "This session's team rankings"), compact: true)
            L10Card(radius: CheinRadius.m) {
                L10Text(copy: CheinCopy(zh: "暂无队伍排名", en: "No team ranking yet"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
            }
        } else if phase == "board-error" {
            L10InlineError(
                title: CheinCopy(zh: "队伍进度加载失败", en: "Couldn't load team progress"),
                action: L10Word.retry
            ) { phase = "running" }
        } else {
            let doneCount = phase == "ended" ? 5 : 2
            L10Card(radius: CheinRadius.m) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L10Text(
                        copy: doneCount == 5
                            ? CheinCopy(zh: "全队已完成 5 / 5 个节点", en: "Whole team finished 5/5 stops")
                            : CheinCopy(zh: "全队已完成 2 / 5 个节点", en: "Whole team finished 2/5 stops"),
                        style: .subhead,
                        weight: .semibold
                    )
                    progressGrid(doneCount: doneCount)
                }
                .padding(CheinSpace.side)
            }
            L10SectionTitle(title: CheinCopy(zh: "本场队伍排名", en: "This session's team rankings"), compact: true)
            L10Card(radius: CheinRadius.m) {
                VStack(spacing: 0) {
                    rank("1", CheinCopy(zh: "霓虹一队", en: "Neon Team 1"), "4 / 5")
                    Divider().overlay(CheinColor.textTertiary)
                    rank(
                        "2",
                        CheinCopy(zh: "探索者的队伍 · 我的队伍", en: "Explorer's team · My team"),
                        phase == "ended" ? "5 / 5" : "2 / 5"
                    )
                    Divider().overlay(CheinColor.textTertiary)
                    rank("3", CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"), "1 / 5")
                }
            }
        }
    }

    /// v4 队伍进度 (team.js `P.teamMatrix`): 8 nodes × members, 全队 row, rule and ranking out of 8.
    @ViewBuilder
    private var v4Board: some View {
        if phase == "board-empty" || phase == "board-error" {
            board
        } else {
            let progress = L10BoardSample.progress(lang: lang, leaderView: isLeader, ended: status == 3, linXiaArrived: linXiaArrived)
            L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
            L10TeamMatrixCard(
                progress: progress,
                fresh: freshDot,
                demo: status == 2 && !linXiaArrived
                    ? CheinCopy(zh: "原型演示：林夏扫码到达第 4 个节点「上海大厦」", en: "Prototype demo: Lin Xia scans in at node 4 “Broadway Mansions”")
                    : nil
            ) {
                withAnimation(CheinMotion.push) {
                    linXiaArrived = true
                    freshDot = (member: 2, task: 4)
                }
                session.feel(.success)
                session.say(CheinCopy(zh: "林夏到达上海大厦 · 全队完成这个节点", en: "Lin Xia arrived at Broadway Mansions · the team finished this node"), lang)
            }
            L10SectionTitle(title: CheinCopy(zh: "本场队伍排名", en: "This session's team ranking"), compact: true)
            L10TeamRankingCard(ranking: progress.ranking ?? [])
        }
    }

    private func progressGrid(doneCount: Int) -> some View {
        let stops = [
            CheinCopy(zh: "门廊", en: "Porch"),
            CheinCopy(zh: "观景台", en: "Viewpoint"),
            CheinCopy(zh: "外白渡桥", en: "Garden Bridge"),
            CheinCopy(zh: "大厦", en: "Building"),
            CheinCopy(zh: "江边", en: "Riverside")
        ]
        let pattern = [[true, true, true, false, false], [true, true, false, false, false]]
        return ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                HStack(spacing: CheinRadius.s) {
                    Color.clear.frame(width: CheinSpace.rowHeight, height: CheinHit.minimum)
                    ForEach(stops.indices, id: \.self) { index in
                        L10Text(copy: stops[index], style: .caption, color: CheinColor.textSecondary, alignment: .center)
                            .frame(width: CheinHit.minimum)
                    }
                }
                ForEach(Array(team.members.prefix(2).enumerated()), id: \.element.id) { row, member in
                    HStack(spacing: CheinRadius.s) {
                        L10Text(copy: member.name, style: .caption)
                            .frame(width: CheinSpace.rowHeight, alignment: .leading)
                        ForEach(stops.indices, id: \.self) { column in
                            let done = phase == "ended" || pattern[row][column]
                            Circle()
                                .fill(done ? CheinColor.success : CheinColor.secondaryFill)
                                .frame(width: CheinRadius.s, height: CheinRadius.s)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .accessibilityLabel(Text(done
                                    ? CheinCopy(zh: "已完成", en: "Completed").text(lang)
                                    : CheinCopy(zh: "未完成", en: "Incomplete").text(lang)))
                        }
                    }
                }
                HStack(spacing: CheinRadius.s) {
                    L10Text(copy: CheinCopy(zh: "全队", en: "Whole team"), style: .caption, color: CheinColor.textSecondary)
                        .frame(width: CheinSpace.rowHeight, alignment: .leading)
                    ForEach(stops.indices, id: \.self) { column in
                        let done = phase == "ended" || column < doneCount
                        Text(done ? "✓" : "—")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(done ? CheinColor.success : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                }
            }
        }
    }

    private func rank(_ place: String, _ name: CheinCopy, _ value: String) -> some View {
        Button {
            session.say(name, lang)
        } label: {
            HStack(spacing: CheinRadius.s) {
                Text(place)
                    .font(.chein(.title3, weight: .bold).italic())
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinRadius.l, alignment: .leading)
                L10Text(copy: name, style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    private var leaveRow: some View {
        HStack(spacing: CheinRadius.s) {
            CheinButton(
                (isLeader
                    ? CheinCopy(zh: "退出并移交队长", en: "Leave and hand off captain")
                    : CheinCopy(zh: "退出队伍", en: "Leave team")
                ).text(lang),
                kind: .secondary
            ) { present(.quit) }
            if isLeader {
                L10DangerButton(title: CheinCopy(zh: "解散队伍", en: "Disband team").text(lang)) {
                    present(.disband)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private var reportLink: some View {
        Button { present(.report) } label: {
            L10Text(copy: CheinCopy(zh: "举报队伍", en: "Report team"), style: .subhead, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L10Press())
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "举报这支队伍", en: "Report this team").text(lang)))
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            L10Text(copy: value, style: .body, weight: .bold)
            L10Text(copy: label, style: .caption, color: CheinColor.textSecondary)
        }
    }

    private func chip(_ copy: CheinCopy, count: Int? = nil, system: String? = nil) -> some View {
        HStack(spacing: 4) {
            if let system {
                Image(systemName: system)
                    .font(.chein(.caption))
            }
            L10Text(copy: copy, style: .caption)
            if let count {
                Text("\(count)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, 9)
        .frame(minHeight: 26)
        .background(CheinColor.secondaryFill, in: Capsule())
    }

    private func kickTitle(_ member: Member) -> CheinCopy {
        switch member.name.zh {
        case "林夏":
            return CheinCopy(zh: "把「林夏」移出队伍？", en: "Remove “Lin Xia” from the team?")
        case "":
            return CheinCopy(zh: "把「这名队员」移出队伍？", en: "Remove this teammate from the team?")
        default:
            return CheinCopy(
                zh: "把「\(member.name.zh)」移出队伍？",
                en: "Remove “\(member.name.en)” from the team?"
            )
        }
    }

    private func rejectTitle(_ person: Applicant) -> CheinCopy {
        switch person.name.zh {
        case "阿柚":
            return CheinCopy(zh: "拒绝「阿柚」的申请？", en: "Decline A-You’s request?")
        case "周一一":
            return CheinCopy(zh: "拒绝「周一一」的申请？", en: "Decline Mon Mon’s request?")
        case "":
            return CheinCopy(zh: "拒绝「这位玩家」的申请？", en: "Decline this player’s request?")
        default:
            return CheinCopy(
                zh: "拒绝「\(person.name.zh)」的申请？",
                en: "Decline \(person.name.en)’s request?"
            )
        }
    }

    private func agreedCopy(_ person: Applicant) -> CheinCopy {
        switch person.name.zh {
        case "阿柚":
            return CheinCopy(zh: "已同意 阿柚 入队", en: "A-You is in the team")
        case "周一一":
            return CheinCopy(zh: "已同意 周一一 入队", en: "Mon Mon is in the team")
        default:
            return CheinCopy(zh: "已同意 \(person.name.zh) 入队", en: "\(person.name.en) is in the team")
        }
    }

    private func present(_ item: DetailSheet) {
        showsPoster = false
        showsPosterShare = false
        sheets = [item]
    }

    private func dismissSheet(_ item: DetailSheet) {
        sheets.removeAll { $0.id == item.id }
        if sheets.isEmpty {
            showsPoster = false
            showsPosterShare = false
        }
    }

    private func reload() {
        guard !reloading else { return }
        reloading = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            reloading = false
            phase = "normal"
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: DetailSheet) -> some View {
        switch item {
        case .invite:
            L10InviteSheet(code: L10Word.teamCode, onCopy: {}, onLeave: {
                sheets = []
                showsPoster = false
                showsPosterShare = false
            }, showsPoster: $showsPoster)
        case .qr:
            qrSheet
        case .quit:
            quitSheet
        case .disband:
            disbandSheet
        case .kick(let member):
            L10DangerSheet(
                title: kickTitle(member),
                rows: [
                    ("bell", CheinCopy(zh: "对方会收到站内通知，并失去队伍群聊入口", en: "They'll get an in-app notice and lose access to the team group chat")),
                    ("ticket", CheinCopy(zh: "移出不同步退票，对方的票仍然有效", en: "Removing doesn’t refund their ticket; their ticket remains valid")),
                    ("exclamationmark.triangle", CheinCopy(zh: "此操作不可撤销；被移出的人不能用邀请码回来，也不能再次申请加入", en: "This can't be undone. Removed people can't return with an invite code or request to join again"))
                ],
                confirm: CheinCopy(zh: "移出队员", en: "Remove team member")
            ) {
                slideOut(member.id) {
                    team.members.removeAll { $0.id == member.id }
                    session.say(CheinCopy(zh: "队员已移出 · 对方已收到站内通知", en: "Member removed · They've been notified in the app"), lang)
                }
            }
        case .reject(let person):
            L10DangerSheet(
                title: rejectTitle(person),
                rows: [
                    ("bell", CheinCopy(zh: "对方会在「我的队伍」里看到「未通过」", en: "They'll see “Not approved” in My Teams")),
                    ("exclamationmark.triangle", CheinCopy(zh: "此操作不可撤销；对方不能再申请加入这支队伍", en: "This can't be undone. They can't request to join this team again"))
                ],
                confirm: CheinCopy(zh: "拒绝申请", en: "Decline request")
            ) {
                guard team.applicants.contains(person), !approvingIDs.contains(person.id),
                      rejectingIDs.insert(person.id).inserted else { return }
                slideOut(person.id) {
                    defer { rejectingIDs.remove(person.id) }
                    guard team.applicants.contains(person) else { return }
                    team.applicants.removeAll { $0.id == person.id }
                    session.say(CheinCopy(zh: "已拒绝 · 这条申请已处理", en: "Declined · This request was handled"), lang)
                }
            }
        case .report:
            reportSheet
        }
    }

    // Include a four-module quiet zone in the exported image, independent of the sheet background.
    private static let joinQR: Image? = {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(L10Word.teamCode.utf8)
        guard let code = filter.outputImage else { return nil }
        let padded = code.composited(over: CIImage(color: .white))
            .cropped(to: code.extent.insetBy(dx: -4, dy: -4))
            .transformed(by: CGAffineTransform(scaleX: 24, y: 24))
        guard let image = CIContext().createCGImage(padded, from: padded.extent) else { return nil }
        return Image(decorative: image, scale: 1)
    }()

    private var qrSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L10SheetTitle(title: CheinCopy(zh: "队伍二维码", en: "Team QR code"))
            if let code = Self.joinQR {
                let title = CheinCopy(zh: "分享或保存加入码图片", en: "Share or save the join code image").text(lang)
                let preview = SharePreview(title, image: code)
                ShareLink(item: code, preview: preview) {
                    code.resizable()
                        .interpolation(.none)
                        .frame(width: 200, height: 200)
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                        .contentShape(Rectangle())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(title))
                .contextMenu {
                    ShareLink(item: code, preview: preview) {
                        Label(title, systemImage: "square.and.arrow.up")
                    }
                }
                .l10Settle()
                L10Text(
                    copy: CheinCopy(zh: "扫码读取加入码，轻点或长按图片可分享或保存", en: "Scan to read the join code. Tap or hold the image to share or save it."),
                    style: .caption,
                    color: CheinColor.textTertiary,
                    alignment: .center
                )
            } else {
                L10Text(
                    copy: CheinCopy(zh: "二维码暂不可用，请复制下方加入码", en: "QR code unavailable. Copy the join code below."),
                    style: .caption,
                    color: CheinColor.textTertiary,
                    alignment: .center
                )
            }
            Button {
                L10Pasteboard.copy(L10Word.teamCode)
                qrCopied = true
                session.say(L10Word.codeCopied, lang)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    qrCopied = false
                }
            } label: {
                HStack {
                    L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinColor.textSecondary)
                    Text(L10Word.teamCode)
                        .font(.chein(.body, weight: .bold))
                        .monospaced()
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinRadius.xs)
                    if qrCopied {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.success)
                    }
                    L10Text(
                        copy: qrCopied ? L10Word.copied : L10Word.copy,
                        style: .footnote,
                        color: qrCopied ? CheinColor.success : CheinColor.textPrimary
                    )
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .frame(maxWidth: .infinity)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "复制加入码 \(L10Word.teamCode)", en: "Copy join code \(L10Word.teamCode)").text(lang)))
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
    }

    private var quitSheet: some View {
        Group {
            if phase == "normal" {
                L10DangerSheet(
                    title: CheinCopy(zh: "退出并移交队长？", en: "Leave and hand off captain?"),
                    message: CheinCopy(zh: "退队不会同步退票，你的票仍然有效。", en: "A team exit doesn't refund your ticket. Your ticket stays valid."),
                    rows: [
                        ("person", CheinCopy(zh: "你会失去队伍群聊入口", en: "You'll lose access to the team group chat")),
                        ("person.2", CheinCopy(zh: "队长会移交给最早加入的队员；只剩你一人时队伍直接解散", en: "Captain goes to the earliest teammate; if you're the only one left, the team disbands")),
                        ("exclamationmark.triangle", CheinCopy(zh: "此操作不可撤销", en: "This can't be undone"))
                    ],
                    confirm: CheinCopy(zh: "退出队伍", en: "Leave team"),
                    onConfirm: leave,
                    busyFirst: true
                )
            } else {
                L10DangerSheet(
                    title: CheinCopy(zh: "退出这支队伍？", en: "Leave this team?"),
                    message: CheinCopy(zh: "退队不会同步退票，你的票仍然有效。", en: "A team exit doesn't refund your ticket. Your ticket stays valid."),
                    rows: [
                        ("person", CheinCopy(zh: "你会失去队伍群聊入口", en: "You'll lose access to the team group chat"))
                    ],
                    confirm: CheinCopy(zh: "退出队伍", en: "Leave team"),
                    onConfirm: leave,
                    busyFirst: true
                )
            }
        }
    }

    private var disbandSheet: some View {
        L10DangerSheet(
            title: CheinCopy(zh: "解散这支队伍？", en: "Disband this team?"),
            rows: [
                ("person.2", CheinCopy(zh: "全部队员会被移出队伍，队伍群聊同时关闭", en: "All members will be removed from the team and the team group chat will close")),
                ("ticket", CheinCopy(zh: "不会触发任何退款；队员各自的票仍然有效，需要自己去核销", en: "No refund will be triggered; each member's ticket remains valid and must be redeemed individually")),
                ("exclamationmark.triangle", CheinCopy(zh: "此操作不可撤销，队伍与聊天记录无法恢复", en: "This can't be undone. The team and chat history can't be recovered"))
            ],
            confirm: CheinCopy(zh: "解散队伍", en: "Disband team"),
            alternate: CheinCopy(zh: "改为退出队伍", en: "Leave the team instead"),
            alternateHint: CheinCopy(zh: "队长会移交给最早加入的队员，队伍留着", en: "Captain goes to the earliest teammate; the team stays"),
            onConfirm: {
                session.say(CheinCopy(zh: "队伍已解散 · 队员已收到通知", en: "Team disbanded · Members have been notified"), lang)
                router.to(CheinLink.to("my-teams"))
            },
            onAlternate: { sheets.append(.quit) },
            busyFirst: true
        )
    }

    private var reportSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L10SheetTitle(title: CheinCopy(zh: "举报队伍", en: "Report team"))
            ViewThatFits(in: .vertical) {
                reportActions.fixedSize(horizontal: false, vertical: true)
                ScrollView { reportActions }
            }
        }
    }

    private var reportActions: some View {
        let reasons = [
            CheinCopy(zh: "队名或头像违规", en: "Team name or avatar violation"),
            CheinCopy(zh: "现场骚扰或辱骂", en: "On-site harassment or abuse"),
            CheinCopy(zh: "冒用他人身份", en: "Impersonating someone"),
            CheinCopy(zh: "其他", en: "Other")
        ]
        return VStack(spacing: 0) {
            ForEach(reasons.indices, id: \.self) { index in
                L10SheetButton {
                    session.say(CheinCopy(zh: "已提交举报 · 平台会尽快处理", en: "Report submitted · The platform will handle it soon"), lang)
                } label: {
                    HStack {
                        L10Text(copy: reasons[index], style: .body)
                        Spacer(minLength: CheinRadius.xs)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
            }
            L10CloseOnRun(title: CheinCopy(zh: "填写详细举报", en: "Enter report details").text(lang), kind: .secondary) {
                router.to(CheinLink.to("report"))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
        .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
    }

    private func leave() {
        session.say(CheinCopy(zh: "已退出队伍", en: "Left the team"), lang)
        router.to(CheinLink.to("my-teams"))
    }

    private func approve(_ person: Applicant) {
        guard openSeats > 0, team.applicants.contains(person), !rejectingIDs.contains(person.id),
              approvingIDs.insert(person.id).inserted else { return }
        Task { @MainActor in
            defer { approvingIDs.remove(person.id) }
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled, team.applicants.contains(person),
                  !team.members.contains(where: { $0.id == person.id }) else { return }
            guard openSeats > 0 else {
                session.say(CheinCopy(zh: "队伍已满", en: "Team is full"), lang)
                return
            }
            withAnimation(CheinMotion.pop) {
                team.applicants.removeAll { $0.id == person.id }
                team.members.append(Member(id: person.id, name: person.name, leader: false, avatar: person.avatar))
            }
            session.feel(.success)
            session.say(agreedCopy(person), lang)
        }
    }

    /// Prototype `clubs-b-out`: the row slides 30 pt right and fades (0.3 s), then the list closes the gap (0.38 s).
    private func slideOut(_ id: Int, then commit: @escaping () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            withAnimation(CheinMotion.sheet) { _ = leaving.insert(id) }
            try? await Task.sleep(nanoseconds: 380_000_000)
            withAnimation(CheinMotion.push) {
                commit()
                leaving.remove(id)
            }
        }
    }

    private func refreshIfNeeded() async {
        guard phase == "refreshing" else { return }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        guard !Task.isCancelled, phase == "refreshing" else { return }
        phase = "normal"
    }
}

private struct Member: Identifiable, Equatable {
    let id: Int
    let name: CheinCopy
    let leader: Bool
    /// Prototype `TM.members[].avatar` (path under `assets/`).
    let avatar: String
}

private struct Applicant: Identifiable, Equatable {
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let message: CheinCopy?
    let avatar: String
}

private struct TeamBoard {
    var members: [Member]
    var applicants: [Applicant]
    var publicJoin = true
    var codeOpen = false

    static func make(full: Bool) -> TeamBoard {
        let base = [
            Member(id: 1, name: CheinCopy(zh: "探索者", en: "Explorer"), leader: true, avatar: L10Faces.me),
            Member(id: 2, name: CheinCopy(zh: "林夏", en: "Lin Xia"), leader: false, avatar: L10Faces.all[0])
        ]
        let extra = [
            Member(id: 3, name: CheinCopy(zh: "阿柚", en: "A-You"), leader: false, avatar: L10Faces.all[1]),
            Member(id: 4, name: CheinCopy(zh: "周一一", en: "Mon Mon"), leader: false, avatar: L10Faces.all[2])
        ]
        return TeamBoard(
            members: full ? base + extra : base,
            applicants: [
                Applicant(
                    id: 7,
                    name: CheinCopy(zh: "阿柚", en: "A-You"),
                    subtitle: CheinCopy(zh: "持本场票 · 12 分钟前申请 · 48 分钟后失效", en: "Holding this session's ticket · Applied 12 min ago · Expires in 48 min"),
                    message: CheinCopy(zh: "“我一个人，想找队伍一起走”", en: "“I'm alone and looking for a team to walk with”"),
                    avatar: L10Faces.all[1]
                ),
                Applicant(
                    id: 8,
                    name: CheinCopy(zh: "周一一", en: "Mon Mon"),
                    subtitle: CheinCopy(zh: "持本场票 · 2 小时前申请 · 22 小时后失效", en: "Holding this session's ticket · Applied 2 hours ago · Expires in 22 hours"),
                    message: nil,
                    avatar: L10Faces.all[2]
                )
            ]
        )
    }
}

private enum DetailSheet: Identifiable, Equatable {
    case invite, qr, quit, disband, report
    case kick(Member)
    case reject(Applicant)

    var id: String {
        switch self {
        case .invite: "invite"
        case .qr: "qr"
        case .quit: "quit"
        case .disband: "disband"
        case .report: "report"
        case .kick(let member): "kick-\(member.id)"
        case .reject(let person): "reject-\(person.id)"
        }
    }

    var opensFull: Bool {
        switch self {
        case .quit, .disband, .kick, .reject: true
        case .invite, .qr, .report: false
        }
    }
}

/// Prototype `.clubs-b-out` keyframe: slide right and fade before the row is removed.
private struct L10TeamsLeave: ViewModifier {
    let gone: Bool

    func body(content: Content) -> some View {
        content
            .offset(x: gone ? CheinSpace.titleToContent + CheinRadius.xs / 2 : 0)
            .opacity(gone ? 0 : 1)
    }
}
