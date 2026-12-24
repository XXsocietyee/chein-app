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
    /// The SENT invitation sheet (zz-invite-1219d.js `teamInviteSend`): opened from the toolbar ＋ / ⋯ only.
    @State private var inviteStart: L10InviteSendStart?
    /// The prototype invite-* state's sheet, presented once on appear without the slide-up animation so the page
    /// is captured settled (an animated presentation with a pre-pushed profile was shot mid-slide).
    private let previewInvite: L10InviteSendStart?
    @State private var openedPreviewInvite = false

    /// The running session's vetted play scope (`activityId` or `topicId`); none here, so no 回到游戏.
    private let playScope: [String: String]?

    init(state: String, playScope: [String: String]? = nil) {
        self.playScope = playScope
        // invite-send / invite-send-2 / invite-profile / invite-sent: the leader's open team with the send sheet up.
        let base = L10InviteSendStart.preview(state) == nil ? state : "normal"
        _phase = State(initialValue: base)
        // Prototype: a full team and every running / ended team show all four members.
        let fourSeats = ["full", "running", "running-member", "board-error", "board-empty", "ended"].contains(base)
        _team = State(initialValue: TeamBoard.make(full: fourSeats))
        previewInvite = L10InviteSendStart.preview(state)
    }

    var body: some View {
        L10Scaffold(
            share: showsShare,
            onShare: { present(.invite) },
            teamPage: true,
            // Prototype: ＋ invite and ⋯ only on an open team I'm in; a visitor or a full / running / ended team
            // shows the single share circle.
            trailing: showsShare && joined && status == 0 ? AnyView(toolbarCircles) : nil
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if !showsShare {
                    L10Text(copy: CheinCopy(zh: "队伍详情", en: "Team details"), style: .largeTitle, weight: .heavy)
                        .padding(.horizontal, CheinSpace.side)
                }
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Prototype team.js:133 — status 2 shows a sticky `.clubs-b-cta` 回到游戏. play-session needs the vetted
            // `activityId` or `topicId` (L19RootParams); this page has neither, so there is no button without one.
            if status == 2, let playScope, !playScope.isEmpty {
                CheinButton(CheinCopy(zh: "回到游戏", en: "Back to game").text(lang)) {
                    router.to(CheinLink.to("play-session"), params: playScope)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
                .frame(maxWidth: .infinity)
                .background {
                    LinearGradient(
                        stops: [
                            .init(color: CheinPaper.ground.opacity(0), location: 0),
                            .init(color: CheinPaper.ground, location: 0.4)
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
        .sheet(item: $inviteStart) { start in
            L10InviteSendSheet(
                start: start,
                data: .sample,
                onShareLink: { presentLater(.invite) },
                onSent: { count in
                    session.feel(.success)
                    session.say(CheinCopy(zh: "已发出 \(count) 份邀请", en: "\(count) invitation\(count > 1 ? "s" : "") sent"), lang)
                },
                onOpenClub: { _ in router.to(CheinLink.to("club-detail")) },
                onFullProfile: { person in router.to(CheinLink.to("user-profile"), params: ["name": person.name.zh]) }
            )
        }
        .task(id: phase) { await refreshIfNeeded() }
        .onAppear {
            guard let previewInvite, !openedPreviewInvite else { return }
            openedPreviewInvite = true
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { inviteStart = previewInvite }
        }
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
                systemImage: "exclamationmark.triangle.fill",
                primary: L10Word.backPrevious,
                primaryKind: .secondary,
                onPrimary: { router.back() }
            )
        case "no-permission":
            L10Status(
                title: CheinCopy(zh: "当前队伍无法查看", en: "This team can't be viewed right now"),
                detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is members only"),
                systemImage: "lock.fill",
                primary: L10Word.backPrevious,
                onPrimary: { router.back() }
            )
        case "error":
            L10Status(
                title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                systemImage: "exclamationmark.triangle.fill",
                primary: L10Word.reload,
                busy: reloading,
                onPrimary: reload
            )
        case "removed":
            // State gap: the captain removed this player; one forward action back to 我的队伍.
            L10Status(
                title: CheinCopy(zh: "你已被移出这支队伍", en: "You were removed from this team"),
                detail: CheinCopy(zh: "队长把你移出了队伍。你的票仍然有效，可以加入别的队伍或自己发起组队。", en: "The captain removed you from the team. Your ticket is still valid, so you can join another team or start your own."),
                systemImage: "person.fill",
                primary: CheinCopy(zh: "回到我的队伍", en: "Back to My teams"),
                onPrimary: { router.to(CheinLink.to("my-teams")) }
            )
        case "disbanded":
            // State gap: the captain disbanded the team while this player still had it open or linked.
            L10Status(
                title: CheinCopy(zh: "队伍已解散", en: "This team was disbanded"),
                detail: CheinCopy(zh: "队长解散了这支队伍，队伍群聊已关闭。你的票仍然有效，需要自己去核销。", en: "The captain disbanded this team and closed its chat. Your ticket is still valid; redeem it yourself."),
                systemImage: "person.2.fill",
                primary: CheinCopy(zh: "回到我的队伍", en: "Back to My teams"),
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

    /// Prototype `meId`: the leader views are 探索者's; the member views (member, running-member) are 林夏's.
    private var meID: Int { isLeader ? 1 : 2 }

    private var status: Int {
        switch phase {
        case "full": return 1
        case "running", "running-member", "board-error", "board-empty": return 2
        case "ended": return 3
        default: return 0
        }
    }

    private var statusCopy: CheinCopy {
        switch status {
        case 1: CheinCopy(zh: "已满员", en: "Full")
        case 2: CheinCopy(zh: "进行中", en: "In progress")
        case 3: CheinCopy(zh: "已结束", en: "Ended")
        default: CheinCopy(zh: "招募中", en: "Recruiting")
        }
    }

    private var openSeats: Int { max(0, 4 - team.members.count) }

    /// `.side.r` glass circles: ＋ opens the send-invite sheet; ⋯ holds 二维码 and 举报队伍.
    private var toolbarCircles: some View {
        HStack(spacing: 8) {
            if status == 0 {
                Button { openInviteSend(.people) } label: { Image(systemName: "plus") }
                    .buttonStyle(CheinPaperCircleStyle())
                    .accessibilityLabel(Text(L10Word.invite.text(lang)))
            }
            Menu {
                if joined && status == 0 {
                    Button { present(.invite) } label: {
                        Label(CheinCopy(zh: "分享队伍", en: "Share team").text(lang), systemImage: "square.and.arrow.up")
                    }
                    Button { present(.qr) } label: {
                        Label(CheinCopy(zh: "二维码与加入码", en: "QR and join code").text(lang), systemImage: "qrcode")
                    }
                }
                if isLeader && status == 0 {
                    Button { openInviteSend(.sentList) } label: {
                        Label(
                            CheinCopy(zh: "已发出的邀请 · \(L10InviteSendData.sample.pendingCount) 待回复", en: "Sent invites · \(L10InviteSendData.sample.pendingCount) pending").text(lang),
                            systemImage: "paperplane"
                        )
                    }
                }
                if !joined {
                    Button { router.to(CheinLink.to("team-join")) } label: {
                        Label(CheinCopy(zh: "加入队伍", en: "Join team").text(lang), systemImage: "person.badge.plus")
                    }
                }
                if !isLeader {
                    Button(role: .destructive) { present(.report) } label: {
                        Label(CheinCopy(zh: "举报队伍", en: "Report team").text(lang), systemImage: "exclamationmark.bubble")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinPaper.glass, in: Circle())
            }
            .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        }
    }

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
            L10TeamTitleBlock(
                title: CheinCopy(zh: "探索者的队伍", en: "Explorer's team").text(lang),
                status: statusCopy,
                live: status < 2,
                policy: team.publicJoin ? CheinCopy(zh: "公开招募", en: "Open recruitment") : CheinCopy(zh: "仅邀请", en: "Invite only"),
                dot: status == 2 ? CheinPaper.accent : nil
            )
            L10TeamTopicCard(
                cover: "fe-night.jpg",
                title: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow").text(lang),
                subtitle: CheinCopy(
                    zh: "12月13日 周六 19:30 · \(team.members.count)/4 人",
                    en: "Sat Dec 13 19:30 · \(team.members.count)/4 people"
                ).text(lang)
            ) { router.to(CheinLink.to("activity-detail"), params: ["id": "a1"]) }
            .padding(.top, 20)
            seats
            if isLeader && status == 0 { recruitToggle }
            if isLeader && status == 0 { applicants }
            members
            if status >= 2 { board }
            if joined && status < 2 { leaveRow }
        }
    }

    /// `.tdx-seats`: four seats (members, then dashed 空位), 持有效票 / 待审申请 / 还可加入 (meter), invite expiry.
    private var seats: some View {
        let filled: [L10TeamSeat] = team.members.map { member in
            L10TeamSeat(
                id: "m\(member.id)",
                name: member.name.text(lang),
                role: member.leader ? CheinCopy(zh: "队长", en: "Captain") : CheinCopy(zh: "队员", en: "Member"),
                captain: member.leader,
                avatar: member.avatar
            )
        }
        let open: [L10TeamSeat] = (0..<openSeats).map { L10TeamSeat(id: "open\($0)", name: "") }
        return L10TeamSeatsCard(
            seats: filled + open,
            stats: [
                L10TeamStat(id: "ticket", value: "\(team.members.count)", label: CheinCopy(zh: "持有效票", en: "Valid tickets")),
                L10TeamStat(id: "pending", value: "\(team.applicants.count)", label: CheinCopy(zh: "待审申请", en: "Pending requests")),
                L10TeamStat(id: "open", value: "\(openSeats)", label: CheinCopy(zh: "还可加入", en: "Seats left"), meter: Double(team.members.count) / 4)
            ],
            // Prototype `.tdx-cap`: the expiry caption sits under the seats in every team state.
            caption: CheinCopy(zh: "邀请 3 天后失效", en: "Invite expires in 3 days"),
            onOpenSeat: status == 0 && isLeader ? { openInviteSend(.people) } : nil,
            onSeat: { seat in router.to(CheinLink.to("friend-profile"), params: ["name": seat.name]) }
        )
        .padding(.top, 16)
    }

    @ViewBuilder
    private var codeBlock: some View {
        if team.codeOpen, CheinData.samplesAllowed {
            L10Card(radius: CheinRadius.m) {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Button { withAnimation(CheinMotion.pop) { team.codeOpen = false } } label: {
                        L10Text(copy: CheinCopy(zh: "你的队伍邀请码", en: "Your team invite code"), style: .footnote, color: CheinPaper.ink2)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L10Press())
                    .accessibilityLabel(Text(CheinCopy(zh: "收起邀请码", en: "Collapse invite code").text(lang)))
                    HStack {
                        Text(L10Word.teamCode)
                            .font(.chein(.title3, weight: .bold))
                            .monospaced()
                            .foregroundStyle(CheinPaper.ink)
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
        } else if CheinData.samplesAllowed {
            Button { withAnimation(CheinMotion.pop) { team.codeOpen = true } } label: {
                HStack {
                    L10Text(copy: CheinCopy(zh: "队伍邀请码已生成", en: "Team invite code generated"), style: .body)
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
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
        L10TeamCard {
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
            L10TeamSectionTitle(title: CheinCopy(
                zh: team.applicants.isEmpty ? "入队申请" : "入队申请 · \(team.applicants.count)",
                en: team.applicants.isEmpty ? "Join requests" : "Join requests · \(team.applicants.count)"
            ))
            if phase == "applicants-error" {
                L10InlineError(
                    title: CheinCopy(zh: "入队申请加载失败", en: "Couldn't load join requests"),
                    action: L10Word.retry
                ) { phase = "normal" }
            } else if team.applicants.isEmpty {
                L10TeamCard {
                    L10Text(copy: CheinCopy(zh: "暂无申请", en: "No requests"), style: .subhead, color: CheinPaper.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                }
            } else {
                L10TeamCard {
                    ForEach(Array(team.applicants.enumerated()), id: \.element.id) { index, person in
                        applicantRow(person)
                            .l10Settle(index: index)
                            .modifier(L10TeamsLeave(gone: leaving.contains(person.id)))
                            .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .trailing))))
                        if person.id != team.applicants.last?.id { L10TeamDivider() }
                    }
                }
            }
        }
    }

    private func applicantRow(_ person: Applicant) -> some View {
        let busy = approvingIDs.contains(person.id) || rejectingIDs.contains(person.id)
        return L10TeamPersonRow(name: person.name.text(lang), avatar: person.avatar, under: {
            L10Text(copy: person.subtitle, style: .footnote, color: CheinPaper.ink3)
            if let message = person.message {
                L10Text(copy: message, style: .footnote, color: CheinPaper.ink3)
            }
        }, trailing: {
            HStack(spacing: 14) {
                L10TeamPill(
                    title: CheinCopy(zh: "拒绝", en: "Decline"),
                    kind: .danger,
                    enabled: !busy,
                    accessibility: CheinCopy(zh: "拒绝 \(person.name.zh)", en: "Decline \(person.name.en)")
                ) { present(.reject(person)) }
                L10TeamPill(
                    title: CheinCopy(zh: "同意", en: "Approve"),
                    enabled: openSeats > 0 && !busy,
                    busy: approvingIDs.contains(person.id),
                    accessibility: CheinCopy(zh: "同意 \(person.name.zh)", en: "Approve \(person.name.en)")
                ) { approve(person) }
            }
        }, onOpen: { router.to(CheinLink.to("friend-profile"), params: ["name": person.name.zh]) })
    }

    private var members: some View {
        VStack(alignment: .leading, spacing: 0) {
            L10TeamSectionTitle(title: CheinCopy(zh: "队伍成员", en: "Team members"))
            L10TeamCard {
                ForEach(team.members) { member in
                    L10TeamPersonRow(name: member.name.text(lang), avatar: member.avatar, under: {
                        HStack(spacing: 8) {
                            L10TeamTag(title: member.leader ? CheinCopy(zh: "队长", en: "Captain") : CheinCopy(zh: "队员", en: "Member"))
                            if joined && member.id == meID { L10TeamTag(title: CheinCopy(zh: "我", en: "Me")) }
                        }
                    }, trailing: {
                        if isLeader && !member.leader && status < 2 {
                            L10TeamPill(
                                title: CheinCopy(zh: "移出", en: "Remove"),
                                kind: .danger,
                                accessibility: CheinCopy(zh: "移出队员 \(member.name.zh)", en: "Remove team member \(member.name.en)")
                            ) { present(.kick(member)) }
                        }
                    }, onOpen: { router.to(CheinLink.to("friend-profile"), params: ["name": member.name.zh]) })
                    .modifier(L10TeamsLeave(gone: leaving.contains(member.id)))
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.98)),
                        removal: .opacity.combined(with: .move(edge: .trailing))
                    ))
                    if member.id != team.members.last?.id { L10TeamDivider() }
                }
            }
        }
    }

    @ViewBuilder
    private var board: some View {
        L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
        if phase == "board-empty" {
            L10Card(radius: CheinRadius.m) {
                L10Text(copy: CheinCopy(zh: "暂无节点", en: "No checkpoints"), style: .footnote, color: CheinPaper.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
            }
            L10SectionTitle(title: CheinCopy(zh: "本场队伍排名", en: "This session's team rankings"), compact: true)
            L10Card(radius: CheinRadius.m) {
                L10Text(copy: CheinCopy(zh: "暂无队伍排名", en: "No team ranking yet"), style: .footnote, color: CheinPaper.ink3)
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
                    Divider().overlay(CheinPaper.ink3)
                    rank(
                        "2",
                        CheinCopy(zh: "探索者的队伍 · 我的队伍", en: "Explorer's team · My team"),
                        phase == "ended" ? "5 / 5" : "2 / 5"
                    )
                    Divider().overlay(CheinPaper.ink3)
                    rank("3", CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"), "1 / 5")
                }
            }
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
                        L10Text(copy: stops[index], style: .caption, color: CheinPaper.ink2, alignment: .center)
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
                    L10Text(copy: CheinCopy(zh: "全队", en: "Whole team"), style: .caption, color: CheinPaper.ink2)
                        .frame(width: CheinSpace.rowHeight, alignment: .leading)
                    ForEach(stops.indices, id: \.self) { column in
                        let done = phase == "ended" || column < doneCount
                        Text(done ? "✓" : "—")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(done ? CheinColor.success : CheinPaper.ink3)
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
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinRadius.l, alignment: .leading)
                L10Text(copy: name, style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
    }

    private var leaveRow: some View {
        L10TeamLeaveBar(
            leaveTitle: isLeader
                ? CheinCopy(zh: "退出并移交队长", en: "Leave and hand off captain")
                : CheinCopy(zh: "退出队伍", en: "Leave team"),
            disbandTitle: isLeader ? CheinCopy(zh: "解散队伍", en: "Disband team") : nil,
            onLeave: { present(.quit) },
            onDisband: isLeader ? { present(.disband) } : nil,
            onOrders: { router.to(CheinLink.to("order-list")) }
        )
    }

    private var reportLink: some View {
        Button { present(.report) } label: {
            L10Text(copy: CheinCopy(zh: "举报队伍", en: "Report team"), style: .subhead, color: CheinPaper.ink3, alignment: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L10Press())
        .padding(.top, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "举报这支队伍", en: "Report this team").text(lang)))
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            L10Text(copy: value, style: .body, weight: .bold)
            L10Text(copy: label, style: .caption, color: CheinPaper.ink2)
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
                    .foregroundStyle(CheinPaper.ink)
            }
        }
        .foregroundStyle(CheinPaper.ink)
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
        inviteStart = nil
        sheets = [item]
    }

    /// One sheet at a time: the send flow replaces whatever sheet is up.
    private func openInviteSend(_ start: L10InviteSendStart) {
        sheets = []
        showsPoster = false
        showsPosterShare = false
        inviteStart = start
    }

    /// Opens a sheet once the send sheet has finished going away.
    private func presentLater(_ item: DetailSheet) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            present(item)
        }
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
            L10InviteSheet(code: CheinData.samplesAllowed ? L10Word.teamCode : "", onCopy: {}, onLeave: {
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
            if !CheinData.samplesAllowed {
                L10Text(
                    copy: CheinCopy(zh: "请使用队伍详情页的邀请码", en: "Use the invite code on the team page"),
                    style: .footnote,
                    color: CheinColor.textSecondary,
                    alignment: .center
                )
            } else if let code = Self.joinQR {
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
                    color: CheinPaper.ink3,
                    alignment: .center
                )
            } else {
                L10Text(
                    copy: CheinCopy(zh: "二维码暂不可用，请复制下方加入码", en: "QR code unavailable. Copy the join code below."),
                    style: .caption,
                    color: CheinPaper.ink3,
                    alignment: .center
                )
            }
            if CheinData.samplesAllowed {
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
                    L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinPaper.ink2)
                    Text(L10Word.teamCode)
                        .font(.chein(.body, weight: .bold))
                        .monospaced()
                        .foregroundStyle(CheinPaper.ink)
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
                        color: qrCopied ? CheinColor.success : CheinPaper.ink
                    )
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .frame(maxWidth: .infinity)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "复制加入码 \(L10Word.teamCode)", en: "Copy join code \(L10Word.teamCode)").text(lang)))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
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
                            .foregroundStyle(CheinPaper.ink3)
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
