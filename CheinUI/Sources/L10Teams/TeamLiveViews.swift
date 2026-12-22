import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(Photos)
import Photos
#endif

/// Hosted live 发起组队: the viewer's own team-open registrations, sizes from the server (at most
/// `L10TeamLimits.maxMembers`), then /api/team/create. Same form-kit layout as the `team-create` preview.
struct TeamCreateLiveView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    private enum Phase: Equatable {
        case loading, signedOut, empty, failed, ineligible
        case ready(sizes: [Int])
        case submitting(sizes: [Int])
        case created(teamID: Int, inviteCode: String?)
    }

    let live: L10TeamsData
    @State private var phase: Phase = .loading
    @State private var registrations: [L10TeamRegistrationData] = []
    @State private var picked: L10TeamRegistrationData?
    @State private var size = 2
    @State private var inviteOnly = false
    @State private var message: String?
    @State private var picking = false
    @State private var showsHelp = false

    var body: some View {
        L10Scaffold(
            title: CheinCopy(zh: "发起组队", en: "Start a team"),
            collapsesTitle: true,
            teamPage: true,
            trailing: showsForm ? AnyView(helpButton) : nil
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if phase == .signedOut {
                    // Same as the `team-create` signed-out preview: the large title alone above the state box.
                    L10Text(copy: CheinCopy(zh: "发起组队", en: "Start a team"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side + CheinRadius.xs)
                } else if !showsForm {
                    CheinFormHeader(
                        CheinCopy(zh: "发起组队", en: "Start a team").text(lang),
                        subtitle: CheinCopy(zh: "和队友一起出发 · 不影响订单与退款", en: "Set out together · orders and refunds unchanged").text(lang)
                    )
                    .padding(.horizontal, CheinSpace.side)
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l10CreateDock(showsForm) { createBar }
        .cheinInfoSheet(
            isPresented: $showsHelp,
            title: CheinCopy(zh: "发起组队", en: "Start a team").text(lang),
            message: L10TeamCreateFields.helpCopy.text(lang),
            button: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
        .sheet(isPresented: $picking) {
            CheinSearchSheet(
                title: CheinCopy(zh: "为哪一场组队", en: "Which session to team up for").text(lang),
                options: registrations.map { row in
                    CheinPickerOption(id: String(row.id), title: row.title, code: row.subtitle.isEmpty ? nil : row.subtitle)
                },
                selectedID: picked.map { String($0.id) },
                searchable: false
            ) { option in
                guard let row = registrations.first(where: { String($0.id) == option.id }) else { return }
                Task { @MainActor in await pick(row) }
            }
        }
        .task { await load() }
    }

    /// The form (and its docked primary) shows once the server has sizes for the picked registration.
    private var showsForm: Bool {
        switch phase {
        case .ready, .submitting: true
        default: false
        }
    }

    private var helpButton: some View {
        Button { showsHelp = true } label: { Image(systemName: "questionmark") }
            .buttonStyle(CheinPaperCircleStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "组队说明", en: "About teams").text(lang)))
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            L10Skeleton(detail: true)
        case .signedOut:
            L10TeamCreateSignedOut { router.to(CheinLink.to("login")) }
        case .empty:
            L10Status(
                title: CheinCopy(zh: "暂无可以组队的报名", en: "No registrations open for teams"),
                detail: CheinCopy(zh: "报名支持组队的活动后，可以在这里发起组队", en: "Register for an activity that allows teams, then start one here"),
                systemImage: "person.3.fill",
                primary: L10Word.backPrevious,
                primaryKind: .secondary,
                onPrimary: { router.back() }
            )
        case .failed:
            L10Status(
                title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                systemImage: "exclamationmark.triangle.fill",
                primary: L10Word.reload,
                onPrimary: { Task { @MainActor in await load() } }
            )
        case .ineligible:
            CheinPickerField(
                CheinCopy(zh: "场次", en: "Session").text(lang),
                value: picked?.title
            ) {
                picking = true
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.titleToFirstField)
            L10Status(
                title: CheinCopy(zh: "这个报名暂时不能发起组队", en: "This registration can't start a team right now"),
                detail: CheinCopy(zh: "活动可能未开启组队，或报名状态已变化", en: "Teams may be off for this activity, or the registration changed"),
                systemImage: "person.3.fill"
            )
        case .ready(let sizes), .submitting(let sizes):
            L10TeamCreateFields(
                session: picked?.title,
                sizes: sizes,
                size: $size,
                inviteOnly: $inviteOnly,
                started: picked?.started == true,
                busy: isSubmitting
            ) {
                picking = true
            }
            if let message {
                L10InlineError(title: CheinCopy(zh: message, en: message))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap)
            }
        case .created(let teamID, let code):
            created(teamID: teamID, code: code)
        }
    }

    private var createBar: some View {
        CheinCapsuleButton(
            L10TeamCreateFields.createCopy.text(lang),
            isLoading: isSubmitting
        ) {
            Task { @MainActor in await create() }
        }
        .disabled(picked == nil)
        .accessibilityIdentifier("l10.team-create.submit")
    }

    private func created(teamID: Int, code: String?) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L10Status(
                title: CheinCopy(zh: "队伍已创建", en: "Team created"),
                detail: code == nil
                    ? CheinCopy(zh: "邀请码稍后可在队伍详情里查看", en: "The invite code will show in the team details")
                    : CheinCopy(zh: "把邀请码发给队友，就能一起出发", en: "Send the invite code to your teammates"),
                systemImage: "checkmark.circle.fill",
                primary: CheinCopy(zh: "查看队伍", en: "View team"),
                secondary: L10Word.back,
                onPrimary: { router.to(CheinLink.to("team-detail"), params: ["teamId": String(teamID)]) },
                onSecondary: { router.back() }
            )
            if let code {
                L10Card {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinPaper.ink2)
                            L10Text(copy: CheinCopy(zh: code, en: code), style: .title2, weight: .bold)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                        L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                            L10Pasteboard.copy(code)
                            session.say(L10Word.codeCopied, lang)
                        }
                    }
                    .padding(CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var isSubmitting: Bool {
        if case .submitting = phase { return true }
        return false
    }

    private func load() async {
        phase = .loading
        message = nil
        guard live.isSignedIn else { phase = .signedOut; return }
        switch await live.teamRegistrations() {
        case .loaded(let rows):
            registrations = rows
            if let first = rows.first { await pick(first) } else { phase = .empty }
        case .empty, .loading:
            registrations = []
            phase = .empty
        case .failed(let key):
            phase = key == "team.signIn" ? .signedOut : .failed
        }
    }

    private func pick(_ row: L10TeamRegistrationData) async {
        guard !isSubmitting else { return }
        picked = row
        inviteOnly = row.started
        message = nil
        switch await live.teamCreation(row) {
        case .ready(let sizes):
            guard picked?.id == row.id else { return }
            if !sizes.contains(size) { size = sizes.first ?? 2 }
            phase = .ready(sizes: sizes)
        case .ineligible:
            phase = .ineligible
        case .signedOut:
            phase = .signedOut
        case .failed:
            phase = .failed
        }
    }

    private func create() async {
        guard let picked, case .ready(let sizes) = phase else { return }
        phase = .submitting(sizes: sizes)
        message = nil
        let result: L10TeamCreateResult = await live.createTeam(picked, size: size, inviteOnly: inviteOnly)
        switch result {
        case .created(let teamID, let code):
            withAnimation(CheinMotion.pop) { phase = .created(teamID: teamID, inviteCode: code) }
            session.feel(.success)
        case .rejected(let text):
            phase = .ready(sizes: sizes)
            message = text ?? CheinCopy(zh: "没有创建成功，稍后再试", en: "Couldn't create the team. Try again later.").text(lang)
            session.feel(.error)
        case .notSent:
            phase = .ready(sizes: sizes)
            message = CheinCopy(zh: "暂时不能创建，请稍后再试", en: "Can't create right now. Try again later.").text(lang)
            session.feel(.error)
        case .unknown:
            phase = .ready(sizes: sizes)
            message = CheinCopy(zh: "结果还没确认，稍后在我的队伍里看看", en: "Result not confirmed yet. Check My teams later.").text(lang)
            session.feel(.warning)
        case .signedOut:
            phase = .signedOut
        }
    }
}

/// Hosted live 队伍详情 for one of the viewer's teams: /api/team/info with membership required,
/// members and invite code, and 退出队伍 through /api/team/quit. No ready control: there is no endpoint for it.
struct TeamDetailLiveView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    let teamID: Int
    let live: L10TeamsData
    @State private var load: CheinLoad<L10TeamDetailData> = .loading
    @State private var confirmLeave = false
    @State private var leaving = false
    @State private var message: String?
    @State private var inviteOpen = false
    @State private var confirmDisband = false
    @State private var kickTarget: L10TeamMemberData?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        // Team page phase 1: back only (no title), the route cover behind the page when the server sent one.
        // Reduce Transparency: no photo, the plain ground.
        L10Scaffold(title: isLoaded ? nil : title, collapsesTitle: true, teamPage: true,
                    backdrop: reduceTransparency ? nil : loadedTeam?.cover.map { AnyView(L10TeamCoverBackdrop(url: $0)) }) {
            VStack(alignment: .leading, spacing: 0) {
                if isLoaded {
                    content
                } else {
                    L10Text(copy: title, style: .largeTitle, weight: .heavy)
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityAddTraits(.isHeader)
                    content
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Prototype team.js:133 and brief §5: 进行中 keeps 回到游戏, into this team's activity run.
            if let team = loadedTeam, team.status == .inProgress, let activityID = team.activityID {
                CheinButton(CheinCopy(zh: "回到游戏", en: "Back to game").text(lang)) {
                    router.to(CheinLink.to("play-session"), params: ["activityId": String(activityID)])
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("l10.team-detail.backToGame")
            }
        }
        .overlay {
            // Copy from the mini program's danger actions (utils/danger-actions.js team.quit / quit-leader / disband / kick).
            if confirmLeave, let team = loadedTeam {
                L10Dialog(
                    title: team.leader ? CheinCopy(zh: "退出并移交队长？", en: "Leave and hand over the lead?")
                                       : CheinCopy(zh: "退出这支队伍？", en: "Leave this team?"),
                    message: team.leader
                        ? CheinCopy(zh: "退队不会同步退票，你的票仍然有效。\n你会失去队伍群聊入口\n队长会移交给最早加入的队员；只剩你一人时队伍直接解散\n此操作不可撤销",
                                    en: "Leaving doesn't refund your ticket; it stays valid.\nYou lose the team chat\nThe lead passes to the earliest member; if you're alone, the team is disbanded\nThis can't be undone")
                        : CheinCopy(zh: "退队不会同步退票，你的票仍然有效。\n你会失去队伍群聊入口",
                                    en: "Leaving doesn't refund your ticket; it stays valid.\nYou lose the team chat"),
                    confirm: CheinCopy(zh: "退出队伍", en: "Leave team"),
                    danger: true,
                    onConfirm: {
                        confirmLeave = false
                        Task { @MainActor in await leave() }
                    },
                    onCancel: { confirmLeave = false }
                )
            }
            if confirmDisband {
                CheinAlertHost(
                    CheinCopy(zh: "解散这支队伍？", en: "Disband this team?").text(lang),
                    message: CheinCopy(zh: "全部队员会被移出队伍，队伍群聊同时关闭\n不会触发任何退款；队员各自的票仍然有效，需要自己去核销\n此操作不可撤销，队伍与聊天记录无法恢复\n改为退出队伍：队长会移交给最早加入的队员，队伍留着",
                                       en: "Every member is removed and the team chat closes\nNo refund happens; each member's ticket stays valid\nThis can't be undone\nLeave instead: the lead passes to the earliest member and the team stays").text(lang),
                    actions: [
                        CheinPopupAction(CheinCopy(zh: "解散队伍", en: "Disband").text(lang), role: .destructive) {
                            confirmDisband = false
                            Task { @MainActor in await disband() }
                        },
                        CheinPopupAction(CheinCopy(zh: "改为退出队伍", en: "Leave instead").text(lang), role: .standard) {
                            confirmDisband = false
                            confirmLeave = true
                        }
                    ],
                    cancel: L10Word.cancel.text(lang),
                    onClose: { confirmDisband = false }
                )
            }
            if let member = kickTarget {
                let name = member.name.isEmpty ? CheinCopy(zh: "这名队员", en: "this member").text(lang) : member.name
                L10Dialog(
                    title: CheinCopy(zh: "把「\(name)」移出队伍？", en: "Remove \(name) from the team?"),
                    message: CheinCopy(zh: "对方会收到站内通知，并失去队伍群聊入口\n移出不同步退票，对方的票仍然有效\n此操作不可撤销；被移出的人不能用邀请码回来，也不能再次申请加入",
                                       en: "They get a notice and lose the team chat\nRemoving doesn't refund their ticket\nThis can't be undone; they can't rejoin with the code or apply again"),
                    confirm: CheinCopy(zh: "移出队员", en: "Remove member"),
                    danger: true,
                    onConfirm: {
                        kickTarget = nil
                        Task { @MainActor in await remove(member) }
                    },
                    onCancel: { kickTarget = nil }
                )
            }
            if inviteOpen, let team = loadedTeam, let code = team.inviteCode {
                L10SheetChrome(onDismiss: { inviteOpen = false }) {
                    L10TeamInviteSheet(teamID: team.id, title: team.title, code: code, live: live)
                }
            }
        }
        .task(id: teamID) { await reload() }
    }

    private var isLoaded: Bool {
        if case .loaded = load { return true }
        return false
    }

    private var title: CheinCopy {
        if case .loaded(let team) = load, !team.title.isEmpty { return CheinCopy(zh: team.title, en: team.title) }
        return CheinCopy(zh: "队伍详情", en: "Team details")
    }

    @ViewBuilder
    private var content: some View {
        switch load {
        case .loading:
            L10Skeleton(detail: true)
            L10Foot(copy: CheinCopy(zh: "正在加载队伍详情", en: "Loading team details"), align: .center)
        case .empty:
            // The read requires membership: no team back is the `team-detail` no-permission state.
            L10Status(
                title: CheinCopy(zh: "当前队伍无法查看", en: "This team can't be viewed right now"),
                detail: CheinCopy(zh: "这个页面只对成员开放", en: "This page is members only"),
                systemImage: "lock.fill",
                primary: L10Word.backPrevious,
                onPrimary: { router.back() }
            )
        case .failed(let key):
            if key == "team.signIn" {
                L10Status(
                    title: CheinCopy(zh: "登录后查看队伍", en: "Sign in to view the team"),
                    systemImage: "person.fill",
                    primary: L10Word.login,
                    onPrimary: { router.to(CheinLink.to("login")) }
                )
            } else {
                L10Status(
                    title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                    detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                    systemImage: "exclamationmark.triangle.fill",
                    primary: L10Word.reload,
                    onPrimary: { Task { @MainActor in await reload() } }
                )
            }
        case .loaded(let team):
            detail(team)
        }
    }

    private var loadedTeam: L10TeamDetailData? {
        if case .loaded(let team) = load { return team }
        return nil
    }

    /// MP `STATUS_TEXT`; an older server without a status keeps the count-based label.
    private func statusCopy(_ team: L10TeamDetailData) -> CheinCopy {
        switch team.status {
        case .recruiting: return CheinCopy(zh: "招募中", en: "Recruiting")
        case .full: return CheinCopy(zh: "已满员", en: "Full")
        case .inProgress: return CheinCopy(zh: "进行中", en: "In progress")
        case .ended: return CheinCopy(zh: "已结束", en: "Ended")
        case .disbanded: return CheinCopy(zh: "已解散", en: "Disbanded")
        case .unknown:
            if let joined = team.joinedCount, let max = team.maxMembers, max > 0, joined >= max {
                return CheinCopy(zh: "已满员", en: "Full")
            }
            return CheinCopy(zh: "招募中", en: "Recruiting")
        }
    }

    private func recruiting(_ team: L10TeamDetailData) -> Bool {
        team.status == .recruiting || (team.status == .unknown && statusCopy(team).zh == "招募中")
    }

    /// An older server without a status: the count decides recruiting / full, as the label does.
    private func effectiveStatus(_ team: L10TeamDetailData) -> L10TeamStatus {
        guard team.status == .unknown else { return team.status }
        return recruiting(team) ? .recruiting : .full
    }

    /// Brief §3.2 for this viewer (the live page is members only), kept to what the server allows right now.
    private func buttons(_ team: L10TeamDetailData) -> [L10TeamButton] {
        L10TeamButtons.of(status: effectiveStatus(team), role: team.leader ? .leader : .member).filter { button in
            switch button {
            case .invite: return team.inviteCode != nil
            case .leave: return team.canLeave
            case .disband: return team.canDisband
            case .join: return false
            }
        }
    }

    /// Team page phase 1 (brief §3.1): name, status and time; 队伍详情 with the invite entry; 已加入 N/M; one plain row per
    /// member; then the two actions side by side. No seat card, no code chip, no stat columns.
    @ViewBuilder
    private func detail(_ team: L10TeamDetailData) -> some View {
        let joined = team.joinedCount ?? team.members.count
        let actions = buttons(team)
        let canInvite = recruiting(team) && team.inviteCode != nil
        L10TeamTitleBlock(title: title.text(lang), status: statusCopy(team), live: team.status == .recruiting || team.status == .full,
                          policy: team.timeText.map { CheinCopy(zh: $0, en: $0) })
        HStack(spacing: 6) {
            L10TeamSectionTitle(title: CheinCopy(zh: "队伍详情", en: "Team details"))
            if canInvite {
                Button { inviteOpen = true } label: {
                    Image(systemName: "qrcode")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "队伍二维码与加入码", en: "Team QR code and join code").text(lang)))
                .accessibilityIdentifier("l10.team-detail.invite")
            }
            Spacer(minLength: 0)
        }
        if let max = team.maxMembers, max > 0 {
            L10Text(copy: CheinCopy(zh: "已加入 \(joined)/\(max)", en: "\(joined)/\(max) joined"), style: .footnote, color: CheinPaper.ink2)
                .padding(.horizontal, CheinSpace.side)
        }
        VStack(spacing: 0) {
            if team.members.isEmpty {
                L10Text(copy: CheinCopy(zh: "还没有队员", en: "No members yet"), style: .footnote, color: CheinPaper.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            }
            ForEach(team.members) { member in
                // 队长看别人时，右边保留「移出」(brief §3.1 item 6); never on the leader's own row.
                L10TeamMemberLine(member: member,
                                  onRemove: team.leader && !member.captain && team.removableMemberIDs.contains(member.id)
                                      ? { kickTarget = member } : nil)
                if member.id != team.members.last?.id { L10TeamDivider() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
        if let message {
            L10InlineError(title: CheinCopy(zh: message, en: message))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
        }
        if !actions.isEmpty {
            HStack(spacing: 10) {
                ForEach(actions, id: \.self) { action in
                    switch action {
                    case .invite:
                        L10TeamActionButton(title: CheinCopy(zh: "邀请队友", en: "Invite teammates")) { inviteOpen = true }
                            .accessibilityIdentifier("l10.team-detail.inviteButton")
                    case .leave:
                        L10TeamActionButton(title: CheinCopy(zh: "退出队伍", en: "Leave team"), busy: leaving) { confirmLeave = true }
                            .accessibilityIdentifier("l10.team-detail.leave")
                    case .disband:
                        L10TeamActionButton(title: CheinCopy(zh: "解散队伍", en: "Disband team"), busy: leaving, danger: true) { confirmDisband = true }
                            .accessibilityIdentifier("l10.team-detail.disband")
                    case .join:
                        EmptyView()
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
        }
    }

    private func reload() async {
        load = .loading
        load = await live.team(id: teamID)
    }

    private func disband() async {
        guard !leaving else { return }
        leaving = true
        message = nil
        let result: L10TeamWriteResult = await live.disbandTeam(id: teamID)
        leaving = false
        if result == .done {
            session.feel(.success)
            session.say(CheinCopy(zh: "队伍已解散", en: "Team disbanded"), lang)
            router.back()
            return
        }
        if result == .signedOut { router.to(CheinLink.to("login")); return }
        message = L10LiveCopy.writeFailure(result).text(lang)
        session.feel(result == .unknown ? .warning : .error)
    }

    private func remove(_ member: L10TeamMemberData) async {
        guard !leaving else { return }
        leaving = true
        message = nil
        let result: L10TeamWriteResult = await live.removeMember(teamID: teamID, memberID: member.id)
        leaving = false
        if result == .done {
            session.feel(.success)
            session.say(CheinCopy(zh: "队员已移出", en: "Member removed"), lang)
            await reload()
            return
        }
        if result == .signedOut { router.to(CheinLink.to("login")); return }
        message = L10LiveCopy.writeFailure(result).text(lang)
        session.feel(result == .unknown ? .warning : .error)
    }

    private func leave() async {
        guard !leaving else { return }
        leaving = true
        message = nil
        let result: L10TeamWriteResult = await live.leaveTeam(id: teamID)
        leaving = false
        if result == .done {
            session.feel(.success)
            session.say(CheinCopy(zh: "已退出队伍", en: "Left the team"), lang)
            router.back()
            return
        }
        if result == .signedOut {
            router.to(CheinLink.to("login"))
            return
        }
        message = L10LiveCopy.writeFailure(result).text(lang)
        session.feel(result == .unknown ? .warning : .error)
    }
}

/// Team page phase 1 background: the route cover, filled, fixed, blurred 3 pt and scaled 1.03 to hide the blurred edge,
/// under the brief's dark gradient (rgb 4,8,14 at .40 → .76). A failed load leaves the plain ground.
struct L10TeamCoverBackdrop: View {
    let url: URL

    var body: some View {
        GeometryReader { proxy in
            CheinAsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill()
                } else {
                    CheinPaper.ground
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .blur(radius: 3)
            .scaleEffect(1.03)
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: Self.shade.opacity(0.40), location: 0),
                    .init(color: Self.shade.opacity(0.42), location: 0.13),
                    .init(color: Self.shade.opacity(0.60), location: 0.24),
                    .init(color: Self.shade.opacity(0.68), location: 0.39),
                    .init(color: Self.shade.opacity(0.76), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .background(CheinPaper.ground)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private static let shade = Color(red: 4 / 255, green: 8 / 255, blue: 14 / 255)
}

/// One member row (brief §3.1 item 6): avatar, name, 队长 tag; no card behind it.
struct L10TeamMemberLine: View {
    let member: L10TeamMemberData
    var onRemove: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let url = member.avatar {
                    CheinAsyncImage(url: url) { phase in
                        if case .success(let image) = phase { image.resizable().scaledToFill() } else { L10Avatar(name: member.name, diameter: 38) }
                    }
                } else {
                    L10Avatar(name: member.name, diameter: 38)
                }
            }
            .frame(width: 38, height: 38)
            .clipShape(Circle())
            .accessibilityHidden(true)
            Text(member.name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player").text(lang) : member.name)
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(1)
            if member.captain {
                L10TeamTag(title: CheinCopy(zh: "队长", en: "Captain"))
            }
            Spacer(minLength: 0)
            if let onRemove {
                Button(action: onRemove) {
                    Text(CheinCopy(zh: "移出", en: "Remove").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.alert)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "移出队员 \(member.name)", en: "Remove \(member.name)").text(lang)))
                .accessibilityIdentifier("l10.team-detail.remove.\(member.id)")
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
    }
}

/// The team page's capsule action (the leave bar's style), side by side in pairs.
struct L10TeamActionButton: View {
    let title: CheinCopy
    var busy = false
    var danger = false
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy { ProgressView().tint(CheinPaper.ink) } else { Text(title.text(lang)) }
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(danger ? CheinPaper.alert : CheinPaper.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(danger ? CheinColor.swipeDelete.opacity(0.16) : CheinPaper.ink.opacity(0.08), in: Capsule())
            .overlay(Capsule().strokeBorder(CheinPaper.line, lineWidth: 0.5))
        }
        .buttonStyle(L10Press())
        .disabled(busy)
    }
}

/// 邀请队友 / the QR icon (brief §3.3): the server QR (`/api/team/invite-qrcode`) and the join code (tap to copy), then
/// 下载 (only when the QR is ready) and 分享. Without a QR image only the code and 分享 show.
struct L10TeamInviteSheet: View {
    let teamID: Int
    let title: String
    let code: String
    let live: L10TeamsData
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L10Session
    @State private var qr: L10TeamInviteQR?
    @State private var saving = false

    private var shownCode: String {
        switch qr {
        case .ready(_, let c), .code(let c): return c
        default: return code
        }
    }

    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L10SheetTitle(title: CheinCopy(zh: "邀请队友", en: "Invite teammates"))
            if case .ready(let url, _) = qr {
                CheinAsyncImage(url: url) { phase in
                    if case .success(let image) = phase { image.resizable().interpolation(.none).scaledToFit() }
                    else { ProgressView().tint(CheinPaper.ink) }
                }
                .frame(width: 200, height: 200)
                .background(Color.white, in: RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous))
                .accessibilityLabel(Text(CheinCopy(zh: "队伍二维码", en: "Team QR code").text(lang)))
            } else if qr == nil {
                ProgressView().tint(CheinPaper.ink).frame(height: 44)
            }
            Button {
                L10Pasteboard.copy(shownCode)
                session.say(L10Word.codeCopied, lang)
            } label: {
                VStack(spacing: 6) {
                    Text(shownCode)
                        .font(.chein(.title2, weight: .bold))
                        .monospaced()
                        .foregroundStyle(CheinPaper.ink)
                    L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(L10Press())
            .accessibilityIdentifier("l10.team-invite.code")
            HStack(spacing: 10) {
                if case .ready(let url, _) = qr {
                    L10TeamActionButton(title: CheinCopy(zh: "下载", en: "Download"), busy: saving) {
                        Task { @MainActor in await save(url) }
                    }
                    .accessibilityIdentifier("l10.team-invite.download")
                }
                ShareLink(item: CheinCopy(zh: "加入我的队伍「\(title)」，加入码 \(shownCode)", en: "Join my team \(title) — code \(shownCode)").text(lang)) {
                    Text(CheinCopy(zh: "分享", en: "Share").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(CheinPaper.line, lineWidth: 0.5))
                }
                .accessibilityIdentifier("l10.team-invite.share")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.sectionTop)
        .task(id: teamID) { qr = await live.teamInviteQR(id: teamID) }
    }

    /// Downloads the server QR and adds it to Photos (add-only access, asked on this tap).
    private func save(_ url: URL) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        let ok = await Self.saveToPhotos(url)
        session.say(ok ? CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
                       : CheinCopy(zh: "没有保存，请在设置里允许添加到相册", en: "Not saved. Allow adding to Photos in Settings"), lang)
        session.feel(ok ? .success : .error)
    }

    private static func saveToPhotos(_ url: URL) async -> Bool {
        #if canImport(Photos)
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }
}
