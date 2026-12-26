import SwiftUI
import CheinAssets
import CheinDesign
import CheinRoute
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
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
        /// `size` and `inviteOnly` as sent and accepted; `title` from the follow-up read ("" when none).
        case created(teamID: Int, inviteCode: String?, title: String, size: Int, inviteOnly: Bool)
    }

    let live: L10TeamsData
    /// What the player already chose on 找队友 (创建队伍 sheet): kept when the server offers it.
    private let chosenInviteOnly: Bool
    @State private var phase: Phase = .loading
    @State private var registrations: [L10TeamRegistrationData] = []
    @State private var picked: L10TeamRegistrationData?
    /// The session the shown sizes were read for: 创建 waits until they are the picked session's.
    @State private var readFor: Int?
    @State private var size: Int
    @State private var inviteOnly: Bool

    init(live: L10TeamsData, size: Int? = nil, inviteOnly: Bool? = nil) {
        self.live = live
        chosenInviteOnly = inviteOnly ?? false
        _size = State(initialValue: size ?? 2)
        _inviteOnly = State(initialValue: inviteOnly ?? false)
    }
    @State private var message: String?
    @State private var picking = false
    @State private var showsHelp = false

    var body: some View {
        L10Scaffold(
            title: CheinCopy(zh: "发起组队", en: "Start a team"),
            collapsesTitle: true,
            teamPage: true,
            teamFooter: createdFooter,
            trailing: trailing
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if phase == .signedOut || phase == .empty || isCreated {
                    // Same as the `team-create` signed-out, no-ticket and success previews: the large title alone.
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
            title: L10TeamCreateFields.helpTitle.text(lang),
            message: L10TeamCreateFields.help(sizes: formSizes).text(lang),
            button: CheinCopy(zh: "知道了", en: "Got it").text(lang)
        )
        .sheet(isPresented: $picking) {
            CheinSearchSheet(
                title: L10TeamCreateFields.sessionSheetTitle.text(lang),
                options: registrations.map { row in
                    L10TeamCreateFields.sessionOption(id: String(row.id), title: row.title,
                                                      start: L10LiveCopy.registrationStart(row, lang: lang))
                },
                selectedID: picked.map { String($0.id) },
                searchable: false
            ) { option in
                guard let row = registrations.first(where: { String($0.id) == option.id }) else { return }
                Task { @MainActor in await pick(row) }
            }
        }
        // The task runs again when a pushed page (进入队伍) is popped: a created team keeps its page, never a new form.
        .task {
            if isCreated { return }
            await load()
        }
    }

    private var isCreated: Bool {
        if case .created = phase { return true }
        return false
    }

    private var trailing: AnyView? {
        if showsForm { return AnyView(helpButton) }
        if case .created(_, let inviteCode, let title, _, _) = phase, let shown = L10TeamCreated.shownCode(inviteCode) {
            return AnyView(L10TeamShareButton(title: title, code: shown))
        }
        return nil
    }

    private var createdFooter: AnyView? {
        guard case .created(let teamID, _, _, _, _) = phase else { return nil }
        return AnyView(L10TeamCreatedFooter {
            router.to(CheinLink.to("team-detail"), params: ["teamId": String(teamID)])
        })
    }

    /// The server's sizes for the picked registration, for the help text.
    private var formSizes: [Int] {
        switch phase {
        case .ready(let sizes), .submitting(let sizes): sizes
        default: []
        }
    }

    /// The start time of the picked session; nil when the server sent none.
    private var pickedStart: String? {
        guard let picked else { return nil }
        return L10LiveCopy.registrationStart(picked, lang: lang)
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
            L10TeamCreateNoTicket { router.to(CheinLink.to("activity-list")) }
        case .failed:
            L10Status(
                title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                systemImage: "exclamationmark.triangle.fill",
                primary: L10Word.retry,
                onPrimary: { Task { @MainActor in await load() } }
            )
        case .ineligible:
            CheinPickerField(
                CheinCopy(zh: "场次", en: "Session").text(lang),
                value: picked?.title,
                code: pickedStart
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
                when: pickedStart,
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
        case .created(_, let inviteCode, _, let createdSize, let createdInviteOnly):
            L10TeamCreated(size: createdSize, inviteOnly: createdInviteOnly, code: inviteCode)
        }
    }

    private var createBar: some View {
        CheinCapsuleButton(
            L10TeamCreateFields.createCopy.text(lang),
            isLoading: isSubmitting
        ) {
            Task { @MainActor in await create() }
        }
        .disabled(picked == nil || readFor != picked?.id)
        .accessibilityIdentifier("l10.team-create.submit")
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
            if let row = Self.restoredPick(rows, previous: picked) { await pick(row) } else { phase = .empty }
        case .empty, .loading:
            registrations = []
            phase = .empty
        case .failed(let key):
            phase = key == "team.signIn" ? .signedOut : .failed
        }
    }

    /// 重试 (or a return) reads the registrations again: the session the player picked stays while it is still offered.
    static func restoredPick(_ rows: [L10TeamRegistrationData], previous: L10TeamRegistrationData?) -> L10TeamRegistrationData? {
        if let previous, let same = rows.first(where: { (row: L10TeamRegistrationData) -> Bool in row.id == previous.id }) {
            return same
        }
        return rows.first
    }

    private func pick(_ row: L10TeamRegistrationData) async {
        guard !isSubmitting else { return }
        picked = row
        inviteOnly = row.started || chosenInviteOnly
        message = nil
        let answer: L10TeamCreationLoad = await live.teamCreation(row)
        // Another session was picked meanwhile: this answer is not about it.
        guard picked?.id == row.id else { return }
        readFor = row.id
        switch answer {
        case .ready(let sizes):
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
        guard readFor == picked.id else { return }
        phase = .submitting(sizes: sizes)
        message = nil
        let result: L10TeamCreateResult = await live.createTeam(picked, size: size, inviteOnly: inviteOnly)
        switch result {
        case .created(let teamID, let code, let title):
            let sentInviteOnly: Bool = inviteOnly || picked.started
            withAnimation(CheinMotion.pop) {
                phase = .created(teamID: teamID, inviteCode: code, title: title, size: size, inviteOnly: sentInviteOnly)
            }
            session.feel(.success)
        case .rejected(let text, let code):
            // The reason, else team.js `error`.
            phase = .ready(sizes: sizes)
            message = L10Refusal.words(code: code, message: text, else:
                CheinCopy(zh: "创建队伍失败，请稍后重试", en: "Couldn't create the team. Try again later")).text(lang)
            session.feel(.error)
        case .notSent:
            phase = .ready(sizes: sizes)
            message = CheinCopy(zh: "暂时不能创建，请稍后再试", en: "Can't create right now. Try again later").text(lang)
            session.feel(.error)
        case .unknown:
            phase = .ready(sizes: sizes)
            message = CheinCopy(zh: "结果未确认，请稍后在“我的队伍”查看", en: "Result not confirmed. Check My teams later").text(lang)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session

    let teamID: Int
    let live: L10TeamsData
    @State private var load: CheinLoad<L10TeamDetailData> = .loading
    @State private var confirmLeave = false
    @State private var leaving = false
    /// False while another page is over this one, or after it was left: `router.back()` would then close the wrong page.
    @State private var onTop = true
    @State private var message: String?
    /// 队伍二维码与加入码 (zz-invite-1219d.js: the code lives in the ⋯ menu's sheet, not in the page).
    @State private var codeSheet: [L10LiveCodeItem] = []
    @State private var confirmDisband = false
    /// A leader write (公开招募, 解散) is on its way: the controls take no second tap.
    @State private var writing = false
    /// 入队申请 (leader of a recruiting team only): nil until read, or when the block is not offered.
    @State private var applicants: CheinLoad<[L10TeamApplicantData]>?
    /// Applicants being answered, and those whose answer was lost (结果未确认).
    @State private var handling: Set<Int> = []
    @State private var unconfirmed: Set<Int> = []
    @State private var confirmReject: L10TeamApplicantData?
    /// 举报队伍: the reason picker is up, or the report is on its way.
    @State private var reportAsked = false
    @State private var reporting = false

    var body: some View {
        L10Scaffold(title: title, collapsesTitle: true, teamPage: true, teamFooter: playFooter, trailing: AnyView(toolbarCircles)) {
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
        // Pull to refresh on the page's own frame, inside the dialog and code-sheet overlays so they do not inherit it:
        // the team and its applicants are read again while the page stays as it is.
        .refreshable {
            await refreshPulled()
            await loadApplicants()
        }
        .overlay {
            if confirmLeave {
                L10Dialog(
                    title: loadedTeam?.leader == true ? CheinCopy(zh: "退出并移交队长？", en: "Leave and hand off captain?") : CheinCopy(zh: "退出这支队伍？", en: "Leave this team?"),
                    message: CheinCopy(zh: "退队不会同步退票，你的票仍然有效。", en: "Leaving doesn’t refund your ticket. It stays valid."),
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
            if let person = confirmReject {
                // team.js:132 — 拒绝「name」的申请？
                L10Dialog(
                    title: CheinCopy(zh: "拒绝「\(L10LiveCopy.person(person.name).zh)」的申请？", en: "Decline \(L10LiveCopy.person(person.name).en)’s request?"),
                    message: CheinCopy(zh: "对方会在「我的队伍」里看到「未通过」", en: "They’ll see “Not approved” in My teams"),
                    confirm: CheinCopy(zh: "拒绝申请", en: "Decline request"),
                    cancel: CheinCopy(zh: "不拒绝", en: "Keep"),
                    danger: true,
                    onConfirm: {
                        confirmReject = nil
                        Task { @MainActor in await answer(person, approve: false) }
                    },
                    onCancel: { confirmReject = nil }
                )
            }
            if confirmDisband {
                L10Dialog(
                    title: CheinCopy(zh: "解散这支队伍？", en: "Disband this team?"),
                    message: CheinCopy(zh: "全部队员会被移出队伍，队伍群聊同时关闭", en: "All members will be removed from the team and the team group chat will close"),
                    confirm: CheinCopy(zh: "解散队伍", en: "Disband team"),
                    cancel: CheinCopy(zh: "不解散", en: "Keep team"),
                    danger: true,
                    onConfirm: {
                        confirmDisband = false
                        Task { @MainActor in await disband() }
                    },
                    onCancel: { confirmDisband = false }
                )
            }
        }
        .overlay {
            L10SheetStack(items: codeSheet, kind: { (_: L10LiveCodeItem) -> L10SheetKind in .sheet },
                          onDismiss: { (_: L10LiveCodeItem) in codeSheet = [] }) { item in
                codeSheetBody(item.code)
            } above: {
                EmptyView()
            }
        }
        .onAppear { onTop = true }
        .onDisappear { onTop = false }
        .task(id: teamID) { await reload() }
        .task(id: applicantsKey) { await loadApplicants() }
        .confirmationDialog(CheinCopy(zh: "举报队伍", en: "Report team").text(lang), isPresented: $reportAsked, titleVisibility: .visible) {
            ForEach(L10TeamReportReason.allCases) { (reason: L10TeamReportReason) in
                Button(reason.copy.text(lang)) {
                    Task { @MainActor in await report(reason) }
                }
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        }
    }

    /// The applicants are read for the leader of a recruiting team only; a member asks nothing.
    private var applicantsKey: Int? {
        guard let team = loadedTeam, team.leader, team.phase == .recruiting else { return nil }
        return team.id
    }

    private var applicantCount: Int? {
        if case .loaded(let rows)? = applicants { return rows.count }
        if case .empty? = applicants { return 0 }
        return nil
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
            // team.js `no-permission`: the title alone, no explanation.
            L10Status(
                title: CheinCopy(zh: "当前队伍无法查看", en: "This team can't be viewed right now"),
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
                    title: CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                    systemImage: "exclamationmark.triangle.fill",
                    primary: L10Word.retry,
                    onPrimary: { Task { @MainActor in await reload() } }
                )
            }
        case .loaded(let team):
            detail(team)
        }
    }

    /// 举报队伍 is for the others in it: a leader has no report on the own team.
    private func reports(_ team: L10TeamDetailData) -> Bool { live.reportsTeam && !team.leader }

    /// Shares the team's join code through the system share sheet (R13): ＋ while seats are left, the share icon once
    /// full (the read has no started / ended status); nothing when the read has no code.
    @ViewBuilder private var toolbarCircles: some View {
        if let team = loadedTeam, team.inviteCode != nil || reports(team) {
            HStack(spacing: 8) {
                if let code = team.inviteCode {
                    L10TeamShareButton(title: team.title, code: code, recruiting: !Self.isFull(team))
                }
                // ⋯ (zz-invite-1219d.js): 队伍二维码与加入码. 已发出的邀请 needs a sent-invites read the server does not have.
                Menu {
                    if let code = team.inviteCode {
                        Button { codeSheet = [L10LiveCodeItem(code: code)] } label: {
                            Label(CheinCopy(zh: "队伍二维码与加入码", en: "Team QR and join code").text(lang), systemImage: "qrcode")
                        }
                    }
                    if reports(team) {
                        Button(role: .destructive) { reportAsked = true } label: {
                            Label(CheinCopy(zh: "举报队伍", en: "Report team").text(lang), systemImage: "exclamationmark.bubble")
                        }
                        .disabled(reporting)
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
        } else {
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    private func codeSheetBody(_ code: String) -> some View {
        // Scrolls only when large text makes it taller than the sheet.
        ScrollView {
        VStack(spacing: CheinSpace.side) {
            L10SheetTitle(title: CheinCopy(zh: "队伍二维码与加入码", en: "Team QR and join code"))
            if let qr = Self.qr(code) {
                qr.resizable()
                    .interpolation(.none)
                    .frame(width: 200, height: 200)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .accessibilityLabel(Text(CheinCopy(zh: "加入码二维码", en: "Join code QR").text(lang)))
            }
            HStack {
                Text(code)
                    .font(.chein(.title2, weight: .bold))
                    .monospaced()
                    .foregroundStyle(CheinPaper.ink)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                L10CopyChip(title: L10Word.copy, done: L10Word.copied) {
                    L10Pasteboard.copy(code)
                    session.say(L10Word.codeCopied, lang)
                }
            }
            .padding(16)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// The join code as a QR with a four-module quiet zone; nil where CoreImage is missing.
    static func qr(_ code: String) -> Image? {
        #if canImport(CoreImage)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(code.utf8)
        guard let output = filter.outputImage else { return nil }
        let padded = output.composited(over: CIImage(color: .white))
            .cropped(to: output.extent.insetBy(dx: -4, dy: -4))
            .transformed(by: CGAffineTransform(scaleX: 24, y: 24))
        guard let image = CIContext().createCGImage(padded, from: padded.extent) else { return nil }
        return Image(decorative: image, scale: 1)
        #else
        return nil
        #endif
    }

    /// 回到游戏 (team.js:133) while the team plays: play-session with `session.activityId`, else the team's own activity
    /// id (an older server sends no session); none without either.
    private var playFooter: AnyView? {
        guard let team = loadedTeam, team.phase == .playing, let activityID = team.playActivityID else { return nil }
        return AnyView(
            CheinButton(CheinCopy(zh: "回到游戏", en: "Back to game").text(lang)) {
                router.to(CheinLink.to("play-session"), params: ["activityId": String(activityID)])
            }
            .padding(.horizontal, CheinSpace.side)
        )
    }

    private var loadedTeam: L10TeamDetailData? {
        if case .loaded(let team) = load { return team }
        return nil
    }

    /// The one "can still join" the read gives: every seat taken. Unknown counts are not full.
    static func isFull(_ team: L10TeamDetailData) -> Bool {
        guard let joined = team.joinedCount, let max = team.maxMembers, max > 0 else { return false }
        return joined >= max
    }

    /// The server's status only: 招募中 only when the team really takes people; unknown status, no label.
    private func statusCopy(_ team: L10TeamDetailData) -> CheinCopy? {
        switch team.phase {
        case .recruiting?: return Self.isFull(team) ? CheinCopy(zh: "已满员", en: "Full") : CheinCopy(zh: "招募中", en: "Recruiting")
        case .full?: return CheinCopy(zh: "已满员", en: "Full")
        case .playing?: return CheinCopy(zh: "进行中", en: "In progress")
        case .ended?: return CheinCopy(zh: "已结束", en: "Ended")
        case .disbanded?: return CheinCopy(zh: "已解散", en: "Disbanded")
        case nil: return nil
        }
    }

    /// zz-invite-1219d.js: 持有效票 · 待审申请 · 还可加入. A fact the read does not carry is left out, never drawn as 0;
    /// without the ticket count the first column is 已加入.
    static func stats(_ team: L10TeamDetailData, joined: Int, capacity: Int, open: Int, applicantCount: Int? = nil) -> [L10TeamStat] {
        var rows: [L10TeamStat] = []
        if let valid = team.validTickets {
            rows.append(L10TeamStat(id: "tickets", value: "\(valid)", label: CheinCopy(zh: "持有效票", en: "Valid tickets")))
        } else {
            rows.append(L10TeamStat(id: "joined", value: team.maxMembers == nil ? "\(joined)" : "\(joined)/\(capacity)", label: CheinCopy(zh: "已加入", en: "Joined")))
        }
        if team.leader, let pending = applicantCount ?? team.pendingApplications {
            rows.append(L10TeamStat(id: "pending", value: "\(pending)", label: CheinCopy(zh: "待审申请", en: "Pending requests")))
        }
        // 还可加入 only with a capacity the server sent: an unknown number is never a 0.
        if team.maxMembers != nil {
            rows.append(L10TeamStat(id: "open", value: "\(open)", label: CheinCopy(zh: "还可加入", en: "Seats left"),
                                    meter: capacity > 0 ? Double(joined) / Double(capacity) : nil))
        }
        return rows
    }

    private func policyCopy(_ team: L10TeamDetailData) -> CheinCopy? {
        switch team.publicRecruitment {
        case true?: return CheinCopy(zh: "公开招募", en: "Open recruiting")
        case false?: return CheinCopy(zh: "仅邀请", en: "Invite only")
        case nil: return nil
        }
    }

    @ViewBuilder
    private func detail(_ team: L10TeamDetailData) -> some View {
        let capacity = team.maxMembers ?? max(team.members.count, team.joinedCount ?? 0)
        let joined = team.joinedCount ?? team.members.count
        // An unknown capacity has no open seats and no 还可加入: never a 0 the server did not say.
        let open = team.maxMembers == nil ? 0 : max(0, capacity - joined)
        L10TeamTitleBlock(title: title.text(lang), status: statusCopy(team),
                          live: team.phase == .recruiting && open > 0, policy: policyCopy(team))
        if let event = L10EventLine.parts(team.session, joined: joined, capacity: team.maxMembers, lang: lang) {
            // team.js `.td-topic`: the session's name, its time and the team's count; it opens the event when the id is
            // known. The read has no cover: the page's default cover stands in.
            L10TeamTopicCard(
                cover: "clubs-a/club_cover_default.jpg",
                title: event.title,
                subtitle: event.subtitle,
                action: team.session?.activityID.map { (id: Int) -> () -> Void in
                    { router.to(CheinLink.to("activity-detail"), params: ["id": String(id)]) }
                }
            )
            .padding(.top, 20)
        }
        L10TeamSeatsCard(
            seats: team.members.map { (member: L10TeamMemberData) -> L10TeamSeat in
                L10TeamSeat(
                    id: "m\(member.id)",
                    name: L10LiveCopy.person(member.name).text(lang),
                    role: member.captain ? CheinCopy(zh: "队长", en: "Captain") : CheinCopy(zh: "队员", en: "Member"),
                    captain: member.captain,
                    remote: member.avatar
                )
            } + (0..<min(open, L10TeamLimits.maxMembers)).map { L10TeamSeat(id: "open\($0)", name: "") },
            stats: Self.stats(team, joined: joined, capacity: capacity, open: open, applicantCount: applicantCount),
            caption: L10TeamTimes.inviteCaption(expires: team.inviteExpires, expired: team.inviteExpired),
            onSeat: { (seat: L10TeamSeat) in
                // team.js: a seat opens the member's profile, by the member's id.
                guard seat.id.hasPrefix("m"), let id = Int(seat.id.dropFirst()) else { return }
                openProfile(id)
            }
        )
        .padding(.top, 20)
        if team.canChangeJoinMode {
            // team.js: the leader's 公开招募 switch. It shows the server's mode and moves only on its acknowledgement.
            L10TeamCard {
                L10ToggleRow(
                    title: CheinCopy(zh: "公开招募", en: "Open recruitment"),
                    subtitle: team.publicRecruitment == true
                        ? CheinCopy(zh: "附近持本场票的玩家可以申请加入", en: "Nearby players with a ticket for this session can request to join")
                        : CheinCopy(zh: "只有拿到邀请码的人能加入", en: "Only people with the invite code can join"),
                    isOn: Binding<Bool>(get: { team.publicRecruitment == true }, set: { (_: Bool) in }),
                    locked: writing,
                    teamStyle: true
                ) { (on: Bool) in
                    Task { @MainActor in await setRecruiting(on) }
                }
            }
            .padding(.top, 14)
        }
        if team.leader, team.phase == .recruiting, applicants != nil {
            applicantsBlock(team, openSeats: open)
        }
        L10TeamSectionTitle(title: CheinCopy(zh: "队伍成员", en: "Team members"))
        L10TeamCard {
            if team.members.isEmpty {
                // The read came back without members: say so and offer the read again.
                L10InlineError(title: CheinCopy(zh: "队员名单加载失败", en: "Couldn’t load members"), action: L10Word.retry,
                               onAction: { Task { @MainActor in await reload() } })
                .padding(16)
            }
            ForEach(team.members) { (member: L10TeamMemberData) in
                L10TeamPersonRow(name: L10LiveCopy.person(member.name).text(lang), remote: member.avatar, under: {
                    // team.js: 队长 / 队员, then 我 on the viewer's own row.
                    HStack(spacing: 4) {
                        L10TeamTag(title: member.captain ? CheinCopy(zh: "队长", en: "Captain") : CheinCopy(zh: "队员", en: "Member"))
                        if member.isMe { L10TeamTag(title: CheinCopy(zh: "我", en: "Me")) }
                    }
                }, trailing: { EmptyView() }, onOpen: { openProfile(member.id) })
                if member.id != team.members.last?.id { L10TeamDivider() }
            }
        }
        if let message {
            L10InlineError(title: CheinCopy(zh: message, en: message))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
        }
        // team.js: the leave pair while the team may be left; the 退队不退款 note for every member.
        L10TeamLeaveBar(
            leaveTitle: team.leader ? CheinCopy(zh: "退出并移交队长", en: "Leave and hand off captain") : CheinCopy(zh: "退出队伍", en: "Leave team"),
            leaving: leaving || writing,
            disbandTitle: team.canDisband ? CheinCopy(zh: "解散队伍", en: "Disband team") : nil,
            showsButtons: team.canLeave,
            onLeave: { confirmLeave = true },
            onDisband: team.canDisband ? { confirmDisband = true } : nil,
            onOrders: { router.to(CheinLink.to("order-list")) }
        )
        .accessibilityIdentifier("l10.team-detail.leave")
    }

    /// A member's or applicant's profile (`user-profile` reads the member id as `id`).
    fileprivate func openProfile(_ memberID: Int) {
        guard memberID > 0 else { return }
        router.to(CheinLink.to("user-profile"), params: ["id": String(memberID)])
    }

    private func reload() async {
        // Coming back to the page (回到游戏, 去订单) keeps the team on screen while it is read again.
        let shown: Bool = loadedTeam?.id == teamID
        if !shown { load = .loading }
        let next: CheinLoad<L10TeamDetailData> = await live.team(id: teamID)
        if shown, case .failed = next { return }
        load = next
    }

    /// After a leader action: read the team again without emptying the page. The loaded page stays until the answer
    /// comes, and stays when the re-read fails.
    fileprivate func refreshQuietly() async {
        let next: CheinLoad<L10TeamDetailData> = await live.team(id: teamID)
        if case .loaded = next { load = next }
    }

    /// Pull to refresh: a connection or server failure keeps the team and says so; a refusal (signed out, members
    /// only) changes the page as the first read does (`.failed(team.signIn)`, `.empty`).
    fileprivate func refreshPulled() async {
        let next: CheinLoad<L10TeamDetailData> = await live.team(id: teamID)
        switch next {
        case .failed(let key) where key != L10TeamsDataMessage.signedOut && loadedTeam != nil:
            session.say(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"), lang)
        case .loading:
            break
        default:
            load = next
        }
    }

    /// The team is over for this player: back to where they came from, or, with another page over this one, this page
    /// shows 当前队伍无法查看 when they return.
    fileprivate func closeAfterEnd() {
        if onTop { router.back() } else { load = .empty }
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
            closeAfterEnd()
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

extension TeamDetailLiveView {
    /// team.js:165–167: 入队申请 · n, rows with picture, name, message, 拒绝 / 同意; 暂无申请; a failed read says so with 重试.
    @ViewBuilder
    fileprivate func applicantsBlock(_ team: L10TeamDetailData, openSeats: Int) -> some View {
        let count: Int = applicantCount ?? 0
        L10TeamSectionTitle(title: CheinCopy(zh: count > 0 ? "入队申请 · \(count)" : "入队申请",
                                             en: count > 0 ? "Join requests · \(count)" : "Join requests"))
        switch applicants {
        case .failed?:
            L10InlineError(title: CheinCopy(zh: "加载失败", en: "Couldn’t load"), action: L10Word.retry,
                           onAction: { Task { @MainActor in await loadApplicants() } })
                .padding(.horizontal, CheinSpace.side)
        case .loading?, nil:
            L10TeamCard {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .padding(16)
            }
        case .empty?:
            L10TeamCard {
                L10Text(copy: CheinCopy(zh: "暂无申请", en: "No requests"), style: .subhead, color: CheinPaper.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        case .loaded(let rows)?:
            L10TeamCard {
                ForEach(rows) { person in
                    applicantRow(person, openSeats: openSeats)
                    if person.id != rows.last?.id { L10TeamDivider() }
                }
            }
        }
    }

    fileprivate func applicantRow(_ person: L10TeamApplicantData, openSeats: Int) -> some View {
        let busy: Bool = handling.contains(person.id)
        // At accessibility sizes 拒绝 / 同意 go under the name instead of squeezing it.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            L10TeamFace(name: L10LiveCopy.person(person.name).text(lang), diameter: 38, remote: person.avatar)
            VStack(alignment: .leading, spacing: 4) {
                L10Text(copy: L10LiveCopy.person(person.name), style: .subhead, weight: .semibold)
                // team.js `12 分钟前申请`.
                if let applied = L10TeamTimes.applied(person.appliedAt) {
                    L10Text(copy: applied, style: .footnote, color: CheinPaper.ink3)
                }
                if unconfirmed.contains(person.id) {
                    L10Text(copy: CheinCopy(zh: "结果未确认", en: "Result not confirmed"), style: .footnote, color: CheinPaper.ink3)
                }
                if let message = person.message, !message.isEmpty {
                    L10Text(copy: CheinCopy(zh: "“\(message)”", en: "“\(message)”"), style: .footnote, color: CheinPaper.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                L10TeamPill(title: CheinCopy(zh: "拒绝", en: "Decline"), kind: .danger, enabled: !busy && !writing,
                            accessibility: CheinCopy(zh: "拒绝 \(L10LiveCopy.person(person.name).zh)", en: "Decline \(L10LiveCopy.person(person.name).en)")) {
                    confirmReject = person
                }
                L10TeamPill(title: CheinCopy(zh: "同意", en: "Approve"), enabled: openSeats > 0 && !busy && !writing, busy: busy,
                            accessibility: CheinCopy(zh: "同意 \(L10LiveCopy.person(person.name).zh)", en: "Approve \(L10LiveCopy.person(person.name).en)")) {
                    Task { @MainActor in await answer(person, approve: true) }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    fileprivate func loadApplicants() async {
        guard let team = loadedTeam, team.leader, team.phase == .recruiting else {
            applicants = nil
            return
        }
        if applicants == nil { applicants = .loading }
        let read: CheinLoad<[L10TeamApplicantData]>? = await live.teamApplicants(teamID: team.id)
        switch read {
        case .loaded(let rows)?:
            // A person no longer in the list was answered: 结果未确认 goes.
            let ids: Set<Int> = Set(rows.map(\.id))
            unconfirmed = unconfirmed.filter { ids.contains($0) }
            applicants = read
        case .empty?:
            unconfirmed = []
            applicants = read
        case .failed?, .loading?:
            // A quiet re-read that fails keeps the rows already shown; the first read shows 加载失败 + 重试.
            if case .loaded? = applicants { return }
            applicants = read
        case nil:
            applicants = nil
        }
    }

    /// 同意 / 拒绝: the row goes only on the server's answer, then the team and the list are read again; a lost answer
    /// keeps the row with 结果未确认.
    fileprivate func answer(_ person: L10TeamApplicantData, approve: Bool) async {
        guard !handling.contains(person.id) else { return }
        handling.insert(person.id)
        message = nil
        let result: L10TeamWriteResult = await live.handleApplicant(teamID: teamID, memberID: person.id, approve: approve)
        handling.remove(person.id)
        switch result {
        case .done:
            unconfirmed.remove(person.id)
            session.feel(.success)
            session.say(approve ? CheinCopy(zh: "已同意 \(L10LiveCopy.person(person.name).zh) 入队", en: "Approved \(L10LiveCopy.person(person.name).en)")
                                : CheinCopy(zh: "已拒绝 · 这条申请已处理", en: "Declined · Request handled"), lang)
            await refreshQuietly()
            await loadApplicants()
        case .unknown:
            unconfirmed.insert(person.id)
            session.feel(.warning)
            // The server may have answered: the team (队伍成员) and the list are read again, quietly.
            await refreshQuietly()
            await loadApplicants()
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            message = L10LiveCopy.writeFailure(result).text(lang)
            session.feel(.error)
        }
    }

    /// 公开招募 on / off: the switch follows the server, so the page reads again after an acknowledged change.
    fileprivate func setRecruiting(_ on: Bool) async {
        guard !writing else { return }
        writing = true
        message = nil
        let result: L10TeamWriteResult = await live.setPublicRecruitment(teamID: teamID, on: on)
        writing = false
        switch result {
        case .done:
            session.feel(.selection)
            session.say(on ? CheinCopy(zh: "已开启公开招募", en: "Open recruiting on") : CheinCopy(zh: "已改为仅邀请", en: "Changed to invite-only"), lang)
            await refreshQuietly()
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            message = L10LiveCopy.writeFailure(result).text(lang)
            session.feel(result == .unknown ? .warning : .error)
        }
    }

    /// 举报队伍 with one fixed reason: 已提交举报 only when the server accepted it.
    fileprivate func report(_ reason: L10TeamReportReason) async {
        guard !reporting else { return }
        reporting = true
        message = nil
        let result: L10TeamWriteResult = await live.reportTeam(id: teamID, reason: reason.sent)
        reporting = false
        switch result {
        case .done:
            session.feel(.success)
            session.say(CheinCopy(zh: "已提交举报", en: "Report submitted"), lang)
        case .signedOut:
            router.to(CheinLink.to("login"))
        case .unknown:
            message = CheinCopy(zh: "举报结果未确认，请稍后再试", en: "Report not confirmed. Try again later").text(lang)
            session.feel(.warning)
        default:
            message = L10LiveCopy.writeFailure(result).text(lang)
            session.feel(.error)
        }
    }

    /// 解散队伍: only the server's acknowledgement says it happened.
    fileprivate func disband() async {
        guard !writing else { return }
        writing = true
        message = nil
        let result: L10TeamWriteResult = await live.disbandTeam(id: teamID)
        writing = false
        switch result {
        case .done:
            session.feel(.success)
            session.say(CheinCopy(zh: "队伍已解散", en: "Team disbanded"), lang)
            closeAfterEnd()
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            message = L10LiveCopy.writeFailure(result).text(lang)
            session.feel(result == .unknown ? .warning : .error)
        }
    }
}

/// The one sheet of the live team page: 队伍二维码与加入码.
struct L10LiveCodeItem: Identifiable, Equatable {
    var id: String { code }
    let code: String
}
