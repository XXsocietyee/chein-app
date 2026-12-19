import SwiftUI
import CheinDesign
import CheinRoute

/// Hosted live 发起组队: the viewer's own team-open registrations, sizes from the server (at most
/// `L10TeamLimits.maxMembers`), then /api/team/create. Same layout as the `team-create` prototype.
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

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "发起组队", en: "Start a team"), collapsesTitle: true) {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: CheinCopy(zh: "发起组队", en: "Start a team"), style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            switch phase {
            case .ready, .submitting: createBar
            default: EmptyView()
            }
        }
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            L10Skeleton(detail: true)
        case .signedOut:
            L10Status(
                title: CheinCopy(zh: "登录后发起组队", en: "Sign in to start a team"),
                systemImage: "person.crop.circle",
                primary: L10Word.login,
                boxed: true,
                onPrimary: { router.to(CheinLink.to("login")) }
            )
        case .empty:
            L10Status(
                title: CheinCopy(zh: "暂无可以组队的报名", en: "No registrations open for teams"),
                detail: CheinCopy(zh: "报名支持组队的活动后，可以在这里发起组队", en: "Register for an activity that allows teams, then start one here"),
                systemImage: "person.3",
                primary: L10Word.backPrevious,
                primaryKind: .secondary,
                boxed: true,
                onPrimary: { router.back() }
            )
        case .failed:
            L10Status(
                title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                systemImage: "exclamationmark.triangle",
                primary: L10Word.reload,
                boxed: true,
                onPrimary: { Task { @MainActor in await load() } }
            )
        case .ineligible:
            registrationList
            L10Status(
                title: CheinCopy(zh: "这个报名暂时不能发起组队", en: "This registration can't start a team right now"),
                detail: CheinCopy(zh: "活动可能未开启组队，或报名状态已变化", en: "Teams may be off for this activity, or the registration changed"),
                systemImage: "person.3",
                boxed: true
            )
        case .ready(let sizes), .submitting(let sizes):
            registrationList
            sizePicker(sizes)
            L10SectionTitle(title: CheinCopy(zh: "加入方式", en: "Joining"), compact: true)
            L10ToggleRow(
                title: CheinCopy(zh: "仅邀请加入", en: "Invite only"),
                subtitle: picked?.started == true
                    ? CheinCopy(zh: "活动已开始，只能邀请队友加入", en: "The activity has started; teammates join by invite only")
                    : CheinCopy(zh: "关闭后附近的人也可以申请", en: "When off, people nearby can also apply"),
                isOn: $inviteOnly,
                locked: picked?.started == true
            )
            .padding(.horizontal, CheinSpace.side)
            if let message {
                L10InlineError(title: CheinCopy(zh: message, en: message))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap)
            }
        case .created(let teamID, let code):
            created(teamID: teamID, code: code)
        }
    }

    @ViewBuilder
    private var registrationList: some View {
        L10SectionTitle(title: CheinCopy(zh: "选择报名", en: "Choose a registration"), compact: true)
        VStack(spacing: CheinSpace.cardGap / 2) {
            ForEach(registrations) { row in
                Button { Task { @MainActor in await pick(row) } } label: {
                    L10Card {
                        HStack(spacing: CheinSpace.cardGap / 2) {
                            VStack(alignment: .leading, spacing: 4) {
                                L10Text(copy: CheinCopy(zh: row.title, en: row.title), style: .body, weight: .semibold)
                                if !row.subtitle.isEmpty {
                                    L10Text(copy: CheinCopy(zh: row.subtitle, en: row.subtitle), style: .footnote,
                                            color: CheinColor.textSecondary)
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: picked?.id == row.id ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(picked?.id == row.id ? CheinColor.accent : CheinColor.textTertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(CheinSpace.side)
                    }
                }
                .buttonStyle(.plain)
                .disabled(isSubmitting)
                .accessibilityAddTraits(picked?.id == row.id ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func sizePicker(_ sizes: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(title: CheinCopy(zh: "队伍人数", en: "Team size"), compact: true)
            Picker(CheinCopy(zh: "队伍人数", en: "Team size").text(lang), selection: $size) {
                ForEach(sizes, id: \.self) { count in
                    Text(CheinCopy(zh: "\(count) 人", en: "\(count) people").text(lang)).tag(count)
                }
            }
            .pickerStyle(.segmented)
            .disabled(isSubmitting)
            .padding(.horizontal, CheinSpace.side)
            .onChange(of: size) { _, _ in session.feel(.selection) }
        }
    }

    private var createBar: some View {
        CheinButton(
            isSubmitting ? CheinCopy(zh: "正在创建…", en: "Creating…").text(lang) : CheinCopy(zh: "创建队伍", en: "Create team").text(lang),
            enabled: picked != nil && !isSubmitting,
            identifier: "l10.team-create.submit"
        ) {
            Task { @MainActor in await create() }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.cardGap / 2)
        .background(CheinColor.ground)
    }

    private func created(teamID: Int, code: String?) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L10Status(
                title: CheinCopy(zh: "队伍已创建", en: "Team created"),
                detail: code == nil
                    ? CheinCopy(zh: "邀请码稍后可在队伍详情里查看", en: "The invite code will show in the team details")
                    : CheinCopy(zh: "把邀请码发给队友，就能一起出发", en: "Send the invite code to your teammates"),
                systemImage: "checkmark.circle",
                primary: CheinCopy(zh: "查看队伍", en: "View team"),
                secondary: L10Word.back,
                boxed: true,
                onPrimary: { router.to(CheinLink.to("team-detail"), params: ["teamId": String(teamID)]) },
                onSecondary: { router.back() }
            )
            if let code {
                L10Card {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            L10Text(copy: L10Word.joinCodeLabel, style: .footnote, color: CheinColor.textSecondary)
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
    /// v4: member ids /api/orient/team/detail marks as the viewer (「我」 tag).
    @State private var mineIDs: Set<Int> = []
    @State private var reportAsk = false
    @State private var reporting = false

    /// v4 (owner review 12-19): 队伍进度 / 本场队伍排名 / 举报 from /api/orient/team/* and /api/team/report.
    private var progressData: L10TeamProgressData? {
        CheinFeature.v4Review1219 ? CheinData.resolve(L10TeamProgressData.self) : nil
    }

    var body: some View {
        L10Scaffold(title: title, collapsesTitle: true) {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: title, style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .overlay {
            if confirmLeave {
                L10Dialog(
                    title: CheinCopy(zh: "退出这支队伍？", en: "Leave this team?"),
                    message: CheinCopy(zh: "退出后需要队长重新邀请才能加入。", en: "You'll need a new invite to rejoin."),
                    confirm: CheinCopy(zh: "退出", en: "Leave"),
                    cancel: CheinCopy(zh: "不退出", en: "Stay"),
                    danger: true,
                    onConfirm: {
                        confirmLeave = false
                        Task { @MainActor in await leave() }
                    },
                    onCancel: { confirmLeave = false }
                )
            }
        }
        .confirmationDialog(
            CheinCopy(zh: "举报这支队伍", en: "Report this team").text(lang),
            isPresented: $reportAsk,
            titleVisibility: .visible
        ) {
            ForEach(L10TeamReport.reasons, id: \.zh) { reason in
                Button(reason.text(lang)) { Task { @MainActor in await report(reason.zh) } }
            }
            Button(L10Word.cancel.text(lang), role: .cancel) {}
        }
        .task(id: teamID) { await reload() }
    }

    private var title: CheinCopy {
        if case .loaded(let team) = load, !team.title.isEmpty { return CheinCopy(zh: team.title, en: team.title) }
        return CheinCopy(zh: "队伍", en: "Team")
    }

    @ViewBuilder
    private var content: some View {
        switch load {
        case .loading:
            L10Skeleton(detail: true)
        case .empty:
            L10Status(
                title: CheinCopy(zh: "看不到这支队伍", en: "This team isn't available"),
                detail: CheinCopy(zh: "你可能已不在队伍里，或队伍已解散", en: "You may have left, or the team was disbanded"),
                systemImage: "person.3",
                primary: L10Word.backPrevious,
                primaryKind: .secondary,
                boxed: true,
                onPrimary: { router.back() }
            )
        case .failed(let key):
            if key == "team.signIn" {
                L10Status(
                    title: CheinCopy(zh: "登录后查看队伍", en: "Sign in to view the team"),
                    systemImage: "person.crop.circle",
                    primary: L10Word.login,
                    boxed: true,
                    onPrimary: { router.to(CheinLink.to("login")) }
                )
            } else {
                L10Status(
                    title: CheinCopy(zh: "网络没连上", en: "Not connected to the network"),
                    detail: CheinCopy(zh: "检查网络连接后重试", en: "Check your network connection and retry"),
                    systemImage: "exclamationmark.triangle",
                    primary: L10Word.reload,
                    boxed: true,
                    onPrimary: { Task { @MainActor in await reload() } }
                )
            }
        case .loaded(let team):
            detail(team)
        }
    }

    @ViewBuilder
    private func detail(_ team: L10TeamDetailData) -> some View {
        L10Foot(copy: L10LiveCopy.teamed(joined: team.joinedCount, max: team.maxMembers))
            .padding(.horizontal, CheinSpace.side)
        if let code = team.inviteCode {
            L10SectionTitle(title: L10Word.joinCodeLabel, compact: true)
            L10Card {
                HStack {
                    L10Text(copy: CheinCopy(zh: code, en: code), style: .title2, weight: .bold)
                        .textSelection(.enabled)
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
        L10SectionTitle(title: CheinCopy(zh: "队员", en: "Members"), compact: true)
        L10Card {
            VStack(alignment: .leading, spacing: 0) {
                if team.members.isEmpty {
                    L10Text(copy: CheinCopy(zh: "队员名单没读到", en: "Member list unavailable"), style: .footnote,
                            color: CheinColor.textSecondary)
                        .padding(CheinSpace.side)
                }
                ForEach(team.members) { member in
                    HStack {
                        if CheinFeature.v4Review1219 {
                            VStack(alignment: .leading, spacing: 2) {
                                L10Text(copy: CheinCopy(zh: member.name, en: member.name))
                                L10MemberTags(captain: member.captain, me: mineIDs.contains(member.id))
                            }
                            .padding(.vertical, CheinRadius.xs)
                        } else {
                            L10Text(copy: CheinCopy(zh: member.name, en: member.name))
                        }
                        Spacer(minLength: 0)
                        if member.captain && !CheinFeature.v4Review1219 {
                            L10Badge(text: CheinCopy(zh: "队长", en: "Captain").text(lang), tone: .lead)
                        }
                    }
                    .frame(minHeight: CheinSpace.hit)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        progressSection(team)
        if let message {
            L10InlineError(title: CheinCopy(zh: message, en: message))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
        }
        if team.canLeave {
            CheinButton(
                leaving ? CheinCopy(zh: "正在退出…", en: "Leaving…").text(lang) : CheinCopy(zh: "退出队伍", en: "Leave team").text(lang),
                kind: .secondary,
                enabled: !leaving,
                identifier: "l10.team-detail.leave"
            ) { confirmLeave = true }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
        }
        if progressData != nil {
            if !team.leader {
                Button { reportAsk = true } label: {
                    L10Text(copy: reporting ? CheinCopy(zh: "正在提交举报", en: "Sending report") : CheinCopy(zh: "举报队伍", en: "Report team"),
                            style: .subhead, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L10Press())
                .disabled(reporting)
                .padding(.top, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "举报这支队伍", en: "Report this team").text(lang)))
            }
            L10LeaveRefundNote { router.to(CheinLink.to("order-list")) }
        }
    }

    @ViewBuilder
    private func progressSection(_ team: L10TeamDetailData) -> some View {
        if let progressData {
            L10TeamProgressSection(teamID: team.id, live: progressData) { mineIDs = $0 }
        }
    }

    private func report(_ reason: String) async {
        guard let progressData, !reporting else { return }
        reporting = true
        let result = await progressData.reportTeam(teamID: teamID, reason: reason)
        reporting = false
        switch result {
        case .done:
            session.feel(.success)
            session.say(CheinCopy(zh: "举报已提交 · 平台审核期间，该队伍不会出现在地图上。", en: "Report sent · While we review it, this team won't show on the map."), lang)
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            session.feel(.error)
            session.say(L10LiveCopy.writeFailure(result).text(lang))
        }
    }

    private func reload() async {
        load = .loading
        load = await live.team(id: teamID)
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
