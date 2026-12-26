import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

struct MyTeamsView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.l10Router) private var router
    @EnvironmentObject private var session: L10Session
    /// The signed-in account as the host gives it; its change from nil is the sign-in that resumes this page.
    @Environment(\.cheinMe) private var me
    /// Pushed: the system bar carries the back and 加入码 / 地图; the first page of its stack draws them in `bar`.
    @Environment(\.cheinPushedPage) private var pushed
    /// Accessibility sizes stack the stats row, the rows' status word and 进入队伍; the normal size is unchanged.
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var phase: String
    @State private var groups: [TeamGroup]
    @State private var nearby: [NearbyTeam]
    @State private var dialog: MyDialog?
    @State private var createTaps = 0
    @State private var retrying = false
    @State private var tab: Int
    @State private var doneTick = 0
    /// Live mode: the last nearby read failed for a reason other than location.
    @State private var nearbyFailed = false
    @State private var nearbyLoaded = false
    /// Nil in previews, CheinHost and tests: the prototype sample data stays.
    private let live: L10TeamsData?
    /// The invite code of the link the player opened (team-join / push / chat deep links land here, never on a page).
    private let inviteCode: String?
    /// Live: the page read once already; a later appearance (a return from a pushed page) reads again in place.
    @State private var started = false
    /// Live: the page read as signed out (lock on 我的 or 附近招募) and the invite code waiting for the sign-in.
    @State private var gate = L10SignInGate()
    /// 收到的邀请: live = the link's invite (looked up); previews = 林夏's prototype invitation.
    @State private var invites: [L10ReceivedInvite]
    @State private var openInvite: L10ReceivedInvite?
    @State private var joiningInvite = false
    /// 加入码 (toolbar) — a sheet over this page, never the old team-join page (zz-invite-1219d.js `teamJoinCode`).
    @State private var joinCodeShown: Bool
    @State private var joinCode: String
    @State private var joinCodeError: String?
    @State private var joinCodeBusy = false
    /// The team a code found: presented as the RECEIVED sheet once the join-code sheet has gone.
    @State private var foundInvite: L10ReceivedInvite?
    /// 12-19 v4: the four counts are tabs — one shows only that group (rows-ok / -wait / -lead / -bad), again for all.
    @State private var statusFilter: String?
    /// 本场招募 (MP T-31 lobby, topic-detail「查看本场全部队伍」 pushes tab=recruit): the second tab lists this
    /// session's recruiting teams instead of nearby ones.
    private let lobby: Bool
    @State private var lobbyRows: [LobbyTeam]
    /// Preview `recruit-guest`; live pages read the account (`L10TeamsData.isSignedIn`).
    private let guestPreview: Bool

    init(state requested: String, live: L10TeamsData? = nil, inviteCode: String? = nil, joinCode: Bool = false, lobby: Bool = false) {
        // Prototype state names: `rows` is the filled list, `open` the nearby tab; rows-ok … rows-bad the list
        // filtered by one of the four counts.
        let filter: String? = ["rows-ok": "ok", "rows-wait": "wait", "rows-lead": "lead", "rows-bad": "bad"][requested]
        let state = filter != nil ? "teams" : (["rows": "teams", "open": "nearby", "nearby-rows": "nearby"][requested] ?? requested)
        self.lobby = lobby || state.hasPrefix("recruit")
        self.guestPreview = live == nil && state == "recruit-guest"
        _statusFilter = State(initialValue: filter)
        _lobbyRows = State(initialValue: live == nil ? LobbyTeam.sample : [])
        self.live = live
        self.inviteCode = inviteCode.flatMap { $0.isEmpty ? nil : $0 }
        // Prototype `my-teams` normal: one received invite and no team yet; `teams` is the filled list.
        // invite-open / -joined / -expired / -full / -ticket: the RECEIVED sheet in that status over the list.
        let previewStatus: L10ReceivedInvite.Status? = live == nil ? Self.previewInviteStatus(state) : nil
        let previewInvites = live == nil && (["invite-open", "normal", "empty", "invites", "join-code", "join-code-error"].contains(state) || previewStatus != nil)
        var sample = L10ReceivedInvite.sample
        if let previewStatus { sample.status = previewStatus }
        _invites = State(initialValue: previewInvites ? [sample] : [])
        _openInvite = State(initialValue: previewStatus != nil ? sample : nil)
        let codeState = live == nil && (state == "join-code" || state == "join-code-error")
        _joinCodeShown = State(initialValue: joinCode || codeState)
        _joinCode = State(initialValue: live == nil && state == "join-code-error" ? "TEAM-0000" : "")
        _joinCodeError = State(initialValue: live == nil && state == "join-code-error" ? Self.wrongCode.zh : nil)
        let sheetState = previewStatus != nil || codeState || state == "invites"
        let previewTeams = live == nil && state != "normal" && !sheetState
        _phase = State(initialValue: sheetState || state == "teams" ? "normal" : (state == "recruit-guest" ? "recruit" : state))
        _groups = State(initialValue: previewTeams ? TeamGroup.sample : TeamGroup.emptyGroups)
        _nearby = State(initialValue: live == nil ? NearbyTeam.sample : [])
        _tab = State(initialValue: Self.secondTab(state) ? 1 : 0)
    }

    private static func secondTab(_ state: String) -> Bool {
        state.hasPrefix("nearby") || state.hasPrefix("recruit") || state == "session-empty"
    }

    private var nearbyTab: Bool { Self.secondTab(phase) }

    /// Signed out: the lobby still lists the teams, and joining one routes to login.
    private var guest: Bool {
        if let live { return !live.isSignedIn }
        return guestPreview
    }

    var body: some View {
        L10Scaffold(title: nil, chrome: false, teamPage: true, trailing: pushed ? AnyView(barButtons) : nil) {
            VStack(alignment: .leading, spacing: 0) {
                if !pushed { bar }
                L10Text(copy: CheinCopy(zh: "我的队伍", en: "My teams"), style: .largeTitle, weight: .heavy)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                    // Prototype .clubs-b-pt: margin 4px 16px 14px.
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                if showStats {
                    stats
                }
                L10Segment(
                    titles: [
                        CheinCopy(zh: "我的", en: "Mine"),
                        nearbyTitle
                    ],
                    index: Binding(
                        get: { tab },
                        set: { index in switchTab(index) }
                    ),
                    teamStyle: true
                )
                .padding(.bottom, 6)
                if !nearbyTab && !invites.isEmpty && !["signed-out", "loading", "error"].contains(phase) {
                    receivedInvites
                }
                pane
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        // Pull to refresh on the page's own scroll view for the whole life of the page; it sits inside the sheet
        // modifiers, so the code sheet and the invitation do not inherit it. The rows stay while the server is read.
        .refreshable { await pulled() }
        .sheet(isPresented: $joinCodeShown, onDismiss: {
            // A found team opens its invitation only after the code sheet has gone (one sheet at a time).
            if let found = foundInvite {
                foundInvite = nil
                openInvite = found
            }
        }) {
            L10JoinCodeSheet(
                code: $joinCode,
                error: joinCodeError == Self.wrongCode.zh ? Self.wrongCode.text(lang) : joinCodeError,
                busy: joinCodeBusy,
                onPaste: pasteJoinCode,
                onFind: findJoinCode
            )
            .onChange(of: joinCode) { _, _ in joinCodeError = nil }
        }
        .sheet(item: $openInvite) { invite in
            L10ReceivedInviteSheet(
                invite: invite,
                joining: joiningInvite,
                onDecline: { decline(invite) },
                onJoin: { join(invite) },
                // Live: the invitation read (/api/team/info by code) names no inviter, so there is no member id to open
                // (user-profile without an id is the viewer's own page): no profile button. Samples keep it.
                onProfile: live != nil || invite.inviterName == nil ? nil : {
                    openInvite = nil
                    router.to(CheinLink.to("user-profile"))
                },
                onReport: live == nil ? {
                    openInvite = nil
                    router.to(CheinLink.to("report"))
                } : nil,
                onTeam: { openTeam(of: invite) },
                onTicket: invite.activityID.map { (id: Int) -> () -> Void in
                    { openInvite = nil; router.to(CheinLink.to("activity-detail"), params: ["id": String(id)]) }
                }
            )
        }
        .overlay {
            if let dialog {
                dialogView(dialog)
            }
        }
        .cheinHaptic(.success, trigger: doneTick)
        .task { await liveAppear() }
        .onChange(of: me != nil) { _, signedIn in
            guard signedIn else { return }
            Task { @MainActor in await liveResumeAfterSignIn() }
        }
    }

    // MARK: Live data

    /// `.task`: the first appearance reads the page; a return (from a pushed page or the sign-in) resumes after a sign-in,
    /// else reads again with the rows kept, so a return never blanks the list or reopens the invitation.
    private func liveAppear() async {
        guard let live else { return }
        guard started else {
            started = true
            await liveStart()
            return
        }
        if gate.waits || gate.code != nil {
            await liveResumeAfterSignIn()
            return
        }
        await liveRefresh(quiet: true)
    }

    private func liveStart() async {
        guard let live else { return }
        // A guest's code stays in the gate until the sign-in.
        let code: String? = gate.open(code: inviteCode, signedIn: live.isSignedIn)
        guard live.isSignedIn else {
            withAnimation(CheinMotion.push) { phase = tab == 1 ? phase : "signed-out" }
            if tab == 1 { await liveLoadNearby() }
            return
        }
        if let code { await liveLookUpInvite(code, live: live, resumed: false) }
        await liveLoadMine()
        if tab == 1 { await liveLoadNearby() }
    }

    /// The account signed in while the page showed the lock (or held a code): both tabs read again, the code once.
    private func liveResumeAfterSignIn() async {
        guard let live, started else { return }
        // The gate answers once, before any await: the appearance and the account change both arrive here.
        guard let resume: L10SignInGate.Resume = gate.resume(signedIn: live.isSignedIn) else { return }
        nearbyLoaded = false
        if let code = resume.code { await liveLookUpInvite(code, live: live, resumed: true) }
        await liveLoadMine()
        if tab == 1 { await liveLoadNearby() }
    }

    /// The opened link's invite: shown in 收到的邀请 and presented as the RECEIVED sheet at once (zz-invite-1219d.js).
    /// `resumed`: the look-up after a sign-in; a second refusal shows the lock instead of opening the sign-in again.
    private func liveLookUpInvite(_ code: String, live: L10TeamsData, resumed: Bool) async {
        let result: L10InviteLookupResult = await live.lookUpInvite(code: code)
        switch result {
        case .found(let found):
            let invite = L10ReceivedInvite.live(found)
            withAnimation(CheinMotion.push) {
                invites.removeAll { $0.id == invite.id }
                invites.insert(invite, at: 0)
            }
            openInvite = invite
        case .wrongCode:
            // Our own words, never the server's sentence.
            session.say(CheinCopy(zh: "邀请已失效", en: "Invitation expired"), lang)
        case .signedOut:
            // After a sign-in the code is used once: a second refusal shows the lock, the sign-in is not opened again.
            gate.refused(code: resumed ? nil : code)
            if resumed {
                withAnimation(CheinMotion.push) { if tab == 0 { phase = "signed-out" } }
            } else {
                router.to(CheinLink.to("login"))
            }
        case .failed:
            session.say(CheinCopy(zh: "邀请打开失败，请稍后重试", en: "Couldn't open the invite. Try again later"), lang)
        }
    }

    /// zz-invite-1219d.js `teamJoinCode` error line.
    private static let wrongCode = CheinCopy(zh: "加入码不对，检查一下再试", en: "That code didn’t match — check it and try again")

    private static func previewInviteStatus(_ state: String) -> L10ReceivedInvite.Status? {
        switch state {
        case "invite-open": .open
        case "invite-joined": .member
        case "invite-expired": .expired
        case "invite-full": .full
        case "invite-ticket": .ticket
        default: nil
        }
    }

    private func pasteJoinCode() {
        guard live != nil else {
            joinCode = L10ReceivedInvite.sample.code
            return
        }
        #if canImport(UIKit)
        let pasted: String = UIPasteboard.general.string ?? ""
        #else
        let pasted: String = ""
        #endif
        let trimmed = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            joinCodeError = CheinCopy(zh: "剪贴板里没有加入码", en: "No join code on the clipboard").text(lang)
        } else {
            joinCode = String(trimmed.prefix(40))
        }
    }

    /// 查找队伍: the code's team becomes a 收到的邀请 row and opens as the RECEIVED sheet; a refusal stays under the field.
    private func findJoinCode() {
        let typed = joinCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty, !joinCodeBusy else { return }
        guard let live else {
            if typed.uppercased() == L10ReceivedInvite.sample.code {
                let invite = L10ReceivedInvite.sample
                withAnimation(CheinMotion.push) { invites = [invite] }
                foundInvite = invite
                joinCodeShown = false
            } else {
                joinCodeError = Self.wrongCode.text(lang)
                session.feel(.error)
            }
            return
        }
        joinCodeBusy = true
        Task { @MainActor in
            let result: L10InviteLookupResult = await live.lookUpInvite(code: typed)
            joinCodeBusy = false
            switch result {
            case .found(let found):
                let invite = L10ReceivedInvite.live(found)
                withAnimation(CheinMotion.push) {
                    invites.removeAll { $0.id == invite.id }
                    invites.insert(invite, at: 0)
                }
                foundInvite = invite
                joinCodeShown = false
            case .wrongCode:
                joinCodeError = Self.wrongCode.text(lang)
                session.feel(.error)
            case .signedOut:
                // The typed code waits for the sign-in and is looked up once after it.
                gate.refused(code: typed)
                joinCodeShown = false
                router.to(CheinLink.to("login"))
            case .failed:
                joinCodeError = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.").text(lang)
                session.feel(.error)
            }
        }
    }

    /// `.ivA-mt`: 收到的邀请 title (21 bold) and one card per invitation.
    private var receivedInvites: some View {
        VStack(alignment: .leading, spacing: 10) {
            L10Text(copy: CheinCopy(zh: "收到的邀请", en: "Invitations"), style: .title2, weight: .bold)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(invites) { invite in
                L10ReceivedInviteRow(invite: invite) { openInvite = invite }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
    }

    /// 查看队伍 from the invitation of a team the player is already on.
    private func openTeam(of invite: L10ReceivedInvite) {
        openInvite = nil
        if live != nil {
            router.to(CheinLink.to("team-detail"), state: "member", params: ["teamId": String(invite.teamID)])
        } else {
            router.to(CheinLink.to("team-detail"), state: "member")
        }
    }

    private func decline(_ invite: L10ReceivedInvite) {
        openInvite = nil
        session.feel(.light)
        withAnimation(CheinMotion.push) { invites.removeAll { $0.id == invite.id } }
        // Live: an invitation is a link; nothing is sent to the inviter, so no 已婉拒 message.
        if live == nil { session.say(CheinCopy(zh: "已婉拒", en: "Declined"), lang) }
    }

    private func join(_ invite: L10ReceivedInvite) {
        guard !joiningInvite else { return }
        guard let live else {
            joiningInvite = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                joiningInvite = false
                openInvite = nil
                session.feel(.success)
                withAnimation(CheinMotion.push) { invites.removeAll { $0.id == invite.id } }
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
                router.to(CheinLink.to("team-detail"), state: "member")
            }
            return
        }
        joiningInvite = true
        Task { @MainActor in
            let result: L10TeamJoinResult = await live.joinTeam(teamID: invite.teamID, code: invite.code)
            joiningInvite = false
            if let status = L10ReceivedInvite.status(after: result) {
                // The sheet and its row follow the server's answer instead of offering 加入 again.
                var changed: L10ReceivedInvite = invite
                changed.status = status
                if let index = invites.firstIndex(where: { $0.id == invite.id }) { invites[index] = changed }
                if openInvite?.id == invite.id { openInvite = changed }
            }
            switch result {
            case .joined(let teamID):
                openInvite = nil
                session.feel(.success)
                withAnimation(CheinMotion.push) { invites.removeAll { $0.id == invite.id } }
                session.say(CheinCopy(zh: "已加入队伍", en: "Joined the team"), lang)
                router.to(CheinLink.to("team-detail"), state: "member", params: ["teamId": String(teamID)])
            case .ticketRequired:
                session.feel(.warning)
                session.say(CheinCopy(zh: "需持本场票才能加入", en: "A ticket for this session is needed to join"), lang)
            case .full:
                session.feel(.warning)
                session.say(CheinCopy(zh: "队伍已满", en: "Team is full"), lang)
            case .ended:
                session.feel(.warning)
                session.say(CheinCopy(zh: "队伍已结束", en: "Team has ended"), lang)
            case .rejected(let message, let code):
                session.feel(.error)
                session.say(L10Refusal.words(code: code, message: message, else:
                    CheinCopy(zh: "暂时不能加入，请稍后再试", en: "Can't join right now. Try again later")), lang)
            case .notSent:
                session.feel(.error)
                session.say(CheinCopy(zh: "暂时不能加入，请稍后再试", en: "Can't join right now. Try again later"), lang)
            case .unknown:
                session.feel(.warning)
                session.say(CheinCopy(zh: "结果未确认，请稍后在“我的队伍”查看", en: "Result not confirmed. Check My teams later"), lang)
            case .signedOut:
                openInvite = nil
                router.to(CheinLink.to("login"))
            }
        }
    }

    /// 我的: the first read shows the skeleton; `refresh` (a pull, a return) keeps the rows on screen while it reads.
    /// A connection or server failure of a refresh keeps them (a pull says 刷新失败); a refusal changes the page.
    private func liveLoadMine(refresh: Bool = false, quiet: Bool = false) async {
        guard let live else { return }
        guard live.isSignedIn else {
            gate.refused()
            if tab == 0 { withAnimation(CheinMotion.push) { phase = "signed-out" } }
            return
        }
        if tab == 0 && !refresh { phase = "loading" }
        let result: CheinLoad<[L10TeamRowData]> = await live.myTeams()
        let outcome: L10RefreshOutcome<L10TeamRowData> = .of(result, refresh: refresh)
        switch outcome {
        case .wait:
            return
        case .rows(let rows):
            withAnimation(CheinMotion.push) {
                groups = TeamGroup.live(rows)
                if tab == 0 { phase = "normal" }
            }
        case .empty:
            withAnimation(CheinMotion.push) {
                groups = TeamGroup.emptyGroups
                if tab == 0 { phase = "empty" }
            }
        case .signedOut:
            gate.refused()
            withAnimation(CheinMotion.push) { if tab == 0 { phase = "signed-out" } }
        case .keep:
            if tab == 0 && !quiet { refreshFailed() }
        case .failed:
            withAnimation(CheinMotion.push) {
                if tab == 0 { phase = "error" }
            }
        }
    }

    /// 附近招募, as 我的: a guest sees the lock with 登录, never a retry that cannot work.
    private func liveLoadNearby(refresh: Bool = false, quiet: Bool = false) async {
        guard let live else { return }
        let keepRows: Bool = refresh && nearbyLoaded
        if !keepRows {
            nearbyFailed = false
            if tab == 1 { phase = "nearby-loading" }
        }
        let result: CheinLoad<[L10NearbyTeamData]> = await live.nearbyTeams()
        guard tab == 1 else { return }
        let outcome: L10RefreshOutcome<L10NearbyTeamData> = .of(result, refresh: keepRows)
        switch outcome {
        case .wait:
            return
        case .rows(let rows):
            nearbyLoaded = true
            nearbyFailed = false
            withAnimation(CheinMotion.push) {
                nearby = rows.map(NearbyTeam.init(live:))
                phase = "nearby"
            }
        case .empty:
            nearbyLoaded = true
            nearbyFailed = false
            withAnimation(CheinMotion.push) {
                nearby = []
                phase = "nearby-empty"
            }
        case .signedOut:
            nearbyLoaded = false
            gate.refused()
            withAnimation(CheinMotion.push) { phase = "nearby-signed-out" }
        case .keep:
            if !quiet { refreshFailed() }
        case .failed(let message):
            nearbyLoaded = false
            nearbyFailed = message != L10TeamsDataMessage.locationNeeded
            withAnimation(CheinMotion.push) { phase = "nearby-error" }
        }
    }

    /// A return to the page (`quiet`) or a pull: the shown tab is read again in place.
    private func liveRefresh(quiet: Bool) async {
        guard live != nil else { return }
        if tab == 1 {
            await liveLoadNearby(refresh: true, quiet: quiet)
        } else {
            await liveLoadMine(refresh: true, quiet: quiet)
        }
    }

    /// Pull to refresh: live reads the shown tab with its rows kept; the samples only end the pull.
    private func pulled() async {
        guard live != nil else {
            try? await Task.sleep(nanoseconds: 600_000_000)
            return
        }
        if gate.waits, live?.isSignedIn == true {
            await liveResumeAfterSignIn()
            return
        }
        await liveRefresh(quiet: false)
    }

    private func refreshFailed() {
        session.feel(.error)
        session.say(L10Refresh.failed, lang)
    }

    private func liveWithdraw(_ id: Int) async {
        guard let live else { return }
        let result: L10TeamWriteResult = await live.withdrawApplication(teamID: id)
        switch result {
        case .done:
            session.feel(.success)
            session.say(CheinCopy(zh: "已撤回申请", en: "Application withdrawn"), lang)
            withAnimation(CheinMotion.push) {
                if let index = groups.firstIndex(where: { $0.id == "wait" }) {
                    groups[index].rows.removeAll { $0.id == id }
                }
            }
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            session.feel(.error)
            session.say(L10LiveCopy.writeFailure(result).text(lang))
        }
    }

    private func liveApply(_ id: Int) async {
        guard let live else { return }
        let result: L10TeamWriteResult = await live.applyToNearbyTeam(id: id)
        switch result {
        case .done:
            withAnimation(CheinMotion.pop) {
                if let index = nearby.firstIndex(where: { $0.id == id }) {
                    nearby[index].applied = true
                }
            }
            session.feel(.success)
            session.say(CheinCopy(zh: "已申请 · 队长同意后会通知你", en: "Requested · We'll notify you once the captain approves"), lang)
        case .signedOut:
            router.to(CheinLink.to("login"))
        default:
            session.feel(.error)
            session.say(L10LiveCopy.writeFailure(result).text(lang))
        }
    }

    /// Prototype `mtTab`: the thumb slides first, the pane re-renders 260 ms later.
    private func switchTab(_ index: Int) {
        guard tab != index else { return }
        tab = index
        let next = index == 1 ? (lobby ? "recruit" : "nearby") : "normal"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard tab == index else { return }
            if live != nil {
                if index == 1 {
                    if nearbyLoaded {
                        withAnimation(CheinMotion.push) { phase = nearby.isEmpty ? "nearby-empty" : "nearby" }
                    } else {
                        await liveLoadNearby()
                    }
                } else {
                    await liveLoadMine()
                }
                return
            }
            withAnimation(CheinMotion.push) { phase = next }
        }
    }

    /// The first page of its stack: `CheinBackButton` and the two trailing buttons in the page's own row.
    private var bar: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinBackButton { router.back() }
            Spacer(minLength: CheinRadius.xs)
            barButtons
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    /// 加入码 and 地图 (team.js nav right).
    private var barButtons: some View {
        HStack(spacing: CheinRadius.xs) {
            Button {
                joinCodeError = nil
                joinCodeShown = true
            } label: {
                Text(CheinCopy(zh: "加入码", en: "Join code").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .background(CheinPaper.glass, in: Capsule())
            }
            .buttonStyle(L10Press())
            .l10GlassIn()
            .accessibilityLabel(Text(CheinCopy(zh: "输入加入码", en: "Enter a join code").text(lang)))
            Button {
                router.to(CheinLink.to("roam-map"))
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "map")
                        .font(.chein(.body, weight: .semibold))
                    Text(CheinCopy(zh: "地图", en: "Map").text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinPaper.ink)
                .padding(.horizontal, 10)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(CheinPaper.glass, in: Capsule())
            }
            .buttonStyle(L10Press())
            .l10GlassIn()
            .accessibilityLabel(Text(CheinCopy(zh: "打开地图找队伍", en: "Open map to find teams").text(lang)))
        }
    }

    private var showStats: Bool {
        !nearbyTab && !["signed-out", "loading", "empty", "error"].contains(phase) && groups.contains { !$0.rows.isEmpty }
    }

    private var stats: some View {
        let order = ["ok", "wait", "lead", "bad"]
        let labels = [
            "ok": CheinCopy(zh: "已通过", en: "Approved"),
            "wait": CheinCopy(zh: "审核中", en: "Under review"),
            "lead": CheinCopy(zh: "带队", en: "Leading"),
            "bad": CheinCopy(zh: "未通过", en: "Not approved")
        ]
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        return layout {
            ForEach(order, id: \.self) { key in
                statTab(key, count: groups.first(where: { $0.id == key })?.rows.count ?? 0, label: labels[key])
            }
        }
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.bottom, CheinSpace.side)
    }

    /// `.mt-stats button`: tap a count to show only that group, tap it again for all (selected = filled tile).
    private func statTab(_ key: String, count: Int, label: CheinCopy?) -> some View {
        let on = statusFilter == key
        return Button {
            session.feel(.selection)
            withAnimation(CheinMotion.push) { statusFilter = on ? nil : key }
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text("\(count)")
                    .font(.chein(.title1, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink)
                if let label {
                    L10Text(copy: label, style: .footnote, color: on ? CheinPaper.ink : CheinPaper.ink3)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if on { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(CheinColor.secondaryFill) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private var nearbyTitle: CheinCopy {
        if lobby {
            // The lobby count shows while its list is on screen (recruit / recruit-guest).
            let count = tab == 1 && phase == "recruit" ? lobbyRows.count : 0
            return count == 0
                ? CheinCopy(zh: "本场招募", en: "This session")
                : CheinCopy(zh: "本场招募 · \(count)", en: "This session · \(count)")
        }
        // Prototype: the count only shows while the nearby list itself is on screen (`nearby-rows`).
        let count = phase == "nearby-empty" || phase == "session-empty" || tab != 1 ? 0 : nearby.count
        if count == 0 {
            return CheinCopy(zh: "附近招募", en: "Nearby recruiting")
        }
        return CheinCopy(zh: "附近招募 · \(count)", en: "Nearby recruiting · \(count)")
    }

    @ViewBuilder
    private var pane: some View {
        if nearbyTab {
            nearbyPane
        } else if phase == "signed-out" {
            signedOutLock
        } else if phase == "loading" {
            L10Skeleton()
        } else if phase == "error" {
            Button {
                guard !retrying else { return }
                retrying = true
                Task { @MainActor in
                    if live != nil {
                        await liveLoadMine()
                        retrying = false
                        if phase != "error" { doneTick += 1 }
                        return
                    }
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    retrying = false
                    doneTick += 1
                    withAnimation(CheinMotion.push) { phase = "normal" }
                }
            } label: {
                // `.mt-err`: one red-tinted bar, the line centred; a spinner joins it while it retries.
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    if retrying {
                        ProgressView()
                            .tint(CheinColor.destructive)
                    }
                    L10Text(
                        copy: CheinCopy(zh: "队伍获取失败 · 轻点重试", en: "Couldn't get teams · Tap to retry"),
                        style: .footnote,
                        color: CheinColor.destructive,
                        alignment: .center
                    )
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .center)
                .background(CheinColor.destructive.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            .disabled(retrying)
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "队伍获取失败，轻点重试", en: "Couldn't get teams, tap to retry").text(lang)))
        } else if groups.allSatisfy({ $0.rows.isEmpty }) || phase == "empty" {
            // `.mt-empty`: 还没有队伍 (19 bold) and one cream 去地图找队伍 capsule, centred — no icon, no card.
            VStack(spacing: 18) {
                L10Text(copy: CheinCopy(zh: "还没有队伍", en: "No teams yet"), style: .title3, weight: .bold, alignment: .center)
                L10StateButton(title: CheinCopy(zh: "去地图找队伍", en: "Find teams on the map"), height: CheinSpace.cta) {
                    router.to(CheinLink.to("roam-map"))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
            .padding(.bottom, 24)
        } else {
            mineList
        }
    }

    /// team.js guest: `.mt-empty` with a bare lock (22), 登录后查看 and one cream 登录 capsule — no tile, no detail.
    /// The same lock on 我的 and on 附近招募.
    private var signedOutLock: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "lock.fill")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityHidden(true)
            L10Text(copy: CheinCopy(zh: "登录后查看", en: "Sign in to view"), style: .title3, weight: .bold, alignment: .center)
            L10StateButton(title: L10Word.login, height: CheinSpace.cta) {
                router.to(CheinLink.to("login"))
            }
            .padding(.top, 18)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, 48)
        .padding(.bottom, 24)
    }

    private var mineList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                if !group.rows.isEmpty && (statusFilter == nil || statusFilter == group.id) {
                    // `.clubs-b-sec`: 22 pt bold group title.
                    L10Text(copy: group.title, style: .title2, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 22)
                        .padding(.bottom, 9)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: CheinRadius.s) {
                        ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                            teamCard(row, group: group.id).l10Settle(index: index)
                        }
                    }
                }
            }
            // A status filter (rows-ok … rows-bad) shows only that group, without the create action.
            if statusFilter == nil {
                Button {
                    createTaps += 1
                    router.to(CheinLink.to("team-create"))
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "plus")
                            .font(.chein(.body, weight: .semibold))
                        Text(CheinCopy(zh: "发起组队", en: "Start a team").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L10Press())
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .cheinHaptic(.light, trigger: createTaps)
            }
        }
    }

    @ViewBuilder
    private var nearbyPane: some View {
        switch phase {
        case "recruit", "recruit-loading", "recruit-error", "recruit-empty":
            lobbyPane
        case "session-empty":
            stateLine(CheinCopy(zh: "本场暂无招募中的队伍", en: "No teams recruiting for this session"))
        case "nearby-loading":
            // `.mt-state`: one line, no skeleton under it.
            L10Foot(copy: CheinCopy(zh: "正在找附近的队伍…", en: "Finding nearby teams…"), align: .center)
                .padding(.top, CheinSpace.sectionTop)
        case "nearby-signed-out":
            signedOutLock
        case "nearby-error":
            Button {
                if nearbyFailed || live != nil {
                    // Live: 轻点重试 reads again (the area comes from the session's location); no in-app 允许 dialog
                    // that looks like the system's and changes nothing.
                    Task { @MainActor in await liveLoadNearby() }
                } else {
                    dialog = .location
                }
            } label: {
                // `.mt-err` (team.js:297): one red-tinted bar, the line centred, no icon — the same bar as 队伍获取失败.
                L10Text(
                    copy: nearbyFailed
                        ? CheinCopy(zh: "附近队伍获取失败 · 轻点重试", en: "Couldn't get nearby teams · Tap to retry")
                        : CheinCopy(zh: "需要定位才能看附近的队伍 · 轻点重试", en: "Location needed to see nearby teams · Tap to retry"),
                    style: .footnote,
                    color: CheinColor.destructive,
                    alignment: .center
                )
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .center)
                .background(CheinColor.destructive.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            .buttonStyle(L10Press())
            // Live read failures (not location) say what the banner shows.
            .accessibilityLabel(Text((nearbyFailed
                ? CheinCopy(zh: "附近队伍获取失败，轻点重试", en: "Couldn't get nearby teams, tap to retry")
                : CheinCopy(zh: "需要定位才能看附近的队伍，轻点重试", en: "Location needed to see nearby teams, tap to retry")).text(lang)))
        case "nearby-empty":
            L10Foot(copy: CheinCopy(zh: "附近暂时没有在招募的队伍", en: "No teams recruiting nearby right now"), align: .center)
                .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
        default:
            VStack(spacing: CheinRadius.s) {
                ForEach(Array(nearby.enumerated()), id: \.element.id) { index, team in
                    nearbyCard(team).l10Settle(index: index)
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    /// `.mt-state`: one centred grey line (loading / empty).
    private func stateLine(_ copy: CheinCopy) -> some View {
        L10Text(copy: copy, style: .subhead, color: CheinPaper.ink3, alignment: .center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.top, 32)
    }

    /// 本场招募: the session as a section title, then its recruiting teams (full teams are not listed).
    @ViewBuilder
    private var lobbyPane: some View {
        L10Text(copy: LobbyTeam.scope, style: .title2, weight: .bold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 22)
            .padding(.bottom, 9)
            .accessibilityAddTraits(.isHeader)
        switch phase {
        case "recruit-loading":
            stateLine(CheinCopy(zh: "正在加载…", en: "Loading…"))
        case "recruit-error":
            Button {
                guard !retrying else { return }
                retrying = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    retrying = false
                    withAnimation(CheinMotion.push) { phase = lobbyRows.isEmpty ? "recruit-empty" : "recruit" }
                }
            } label: {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    if retrying {
                        ProgressView()
                            .tint(CheinColor.destructive)
                    }
                    L10Text(
                        copy: CheinCopy(zh: "加载失败 · 轻点重试", en: "Couldn't load · Tap to retry"),
                        style: .footnote,
                        color: CheinColor.destructive,
                        alignment: .center
                    )
                }
                .padding(CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .center)
                .background(CheinColor.destructive.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
            }
            .disabled(retrying)
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(CheinCopy(zh: "加载失败，轻点重试", en: "Couldn't load, tap to retry").text(lang)))
        case "recruit-empty":
            stateLine(CheinCopy(zh: "本场暂无招募中的队伍", en: "No teams recruiting for this session"))
        default:
            if lobbyRows.isEmpty {
                stateLine(CheinCopy(zh: "本场暂无招募中的队伍", en: "No teams recruiting for this session"))
            } else {
                VStack(spacing: CheinRadius.s) {
                    ForEach(Array(lobbyRows.enumerated()), id: \.element.id) { index, row in
                        lobbyCard(row).l10Settle(index: index)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    /// Lobby row: 已加入 · 进入队伍 / 已申请 · 申请审核中 / 可申请 · 申请加入. A guest sees every team as 可申请.
    private func lobbyCard(_ row: LobbyTeam) -> some View {
        let joined = row.joined && !guest
        let badge: CheinCopy = joined
            ? CheinCopy(zh: "已加入", en: "Joined")
            : (row.applied ? CheinCopy(zh: "已申请", en: "Requested") : CheinCopy(zh: "可申请", en: "Can apply"))
        let badgeColor: Color = joined ? CheinPaper.ok : (row.applied ? CheinPaper.warn : CheinPaper.ink3)
        let action: CheinCopy = joined
            ? CheinCopy(zh: "进入队伍", en: "Open team")
            : (row.applied ? CheinCopy(zh: "申请审核中", en: "Under review") : CheinCopy(zh: "申请加入", en: "Request to join"))
        return Button {
            lobbyTapped(row)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                rowHead {
                    faceStack(row.faces)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: row.name, style: .subhead, weight: .bold)
                        L10Text(copy: row.subtitle, style: .footnote, color: CheinPaper.ink2)
                    }
                    Spacer(minLength: 0)
                    L10DotWord(text: badge.text(lang), color: badgeColor, style: .subhead)
                }
                HStack {
                    L10Text(copy: row.members, style: .footnote, color: CheinPaper.ink2)
                    Spacer(minLength: 0)
                    L10Text(copy: action, style: .footnote, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(action.text(lang)))
    }

    /// MP `ensureLoginFor('team')`: a guest goes to login before applying; my own team opens; an applied one says so.
    private func lobbyTapped(_ row: LobbyTeam) {
        if guest {
            router.to(CheinLink.to("login"))
        } else if row.joined {
            router.to(CheinLink.to("team-detail"), state: "normal")
        } else if row.applied {
            session.feel(.light)
            session.say(CheinCopy(zh: "申请审核中", en: "Application under review"), lang)
        } else {
            session.feel(.light)
            dialog = .lobbyApply(row.id)
        }
    }

    private func dotColor(_ tone: L10Badge.Tone) -> Color {
        switch tone {
        case .ok: CheinPaper.ok
        case .warn: CheinPaper.warn
        case .danger: CheinColor.destructive
        case .lead: CheinPaper.accent
        case .neutral: CheinPaper.ink3
        }
    }

    private func teamCard(_ row: MyTeam, group: String) -> some View {
        Button {
            open(row, group: group)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                rowHead {
                    faceStack(row.faces)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: row.name, style: .subhead, weight: .bold)
                        if !row.subtitle.text(lang).isEmpty {
                            L10Text(copy: row.subtitle, style: .footnote, color: CheinPaper.ink2)
                        }
                    }
                    Spacer(minLength: 0)
                    L10DotWord(text: row.badge.text(lang), color: dotColor(row.tone), style: .subhead)
                }
                memberLine {
                    HStack(spacing: 4) {
                        L10Text(copy: row.members, style: .footnote, color: CheinPaper.ink2)
                        if let pending = row.pending {
                            L10Text(copy: CheinCopy(zh: "·", en: "·"), style: .footnote, color: CheinPaper.ink2)
                            L10Text(copy: pending, style: .footnote, color: CheinColor.warning)
                        }
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    if row.action != nil {
                        // The room 进入队伍 (the overlay) takes: beside the line, or its own row at accessibility sizes.
                        Color.clear.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .overlay(alignment: .bottomTrailing) {
            if let action = row.action {
                L10MiniButton(title: action.text(lang), kind: row.actionPrimary ? .primary : .plain, teamMini: true) {
                    act(row, group: group)
                }
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity.combined(with: .move(edge: .trailing)))
        .accessibilityElement(children: .contain)
    }

    /// A row's face, title block and status word: one line, or stacked at accessibility sizes.
    private var rowHead: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))
    }

    /// The member line and the room for 进入队伍 under it at accessibility sizes, so the button never covers the line.
    private var memberLine: AnyLayout { memberLineLayout(spacing: CheinRadius.s) }

    /// The nearby row: the system spacing of a plain `HStack`.
    private var nearbyLine: AnyLayout { memberLineLayout(spacing: nil) }

    private func memberLineLayout(spacing: CGFloat?) -> AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: spacing))
    }

    /// Prototype `mtApply`: the whole card asks to apply (or says 申请审核中); only 在地图上看 pushes the map.
    private func applyTapped(_ team: NearbyTeam) {
        if team.applied {
            session.feel(.light)
            session.say(CheinCopy(zh: "申请审核中", en: "Application under review"), lang)
        } else if !team.canApply {
            session.feel(.warning)
            // Live: only a missing ticket is told as such; any other status (joined, refused) can't apply again.
            session.say(team.needsTicket
                ? CheinCopy(zh: "需要先买这一场的票", en: "Buy a ticket for this session first")
                : CheinCopy(zh: "无法申请这支队伍", en: "You can't apply to this team"), lang)
        } else {
            session.feel(.light)
            dialog = .apply(team.id)
        }
    }

    private func nearbyCard(_ team: NearbyTeam) -> some View {
        Button {
            applyTapped(team)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                rowHead {
                    faceStack(team.faces)
                    VStack(alignment: .leading, spacing: 2) {
                        L10Text(copy: team.name, style: .subhead, weight: .bold)
                        L10Text(copy: team.subtitle, style: .footnote, color: CheinPaper.ink2)
                    }
                    Spacer(minLength: 0)
                    L10DotWord(
                        text: (team.applied
                            ? CheinCopy(zh: "已申请", en: "Requested")
                            : CheinCopy(zh: "可申请", en: "Can apply")).text(lang),
                        color: team.applied ? CheinPaper.warn : CheinPaper.ink3,
                        style: .subhead
                    )
                }
                nearbyLine {
                    L10Text(copy: team.members, style: .footnote, color: CheinPaper.ink2)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    // The room 在地图上看 (the overlay) takes: beside the line, or its own row at accessibility sizes.
                    Color.clear.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 14)
            .padding(.bottom, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L10Press())
        .overlay(alignment: .bottomTrailing) {
            Button {
                router.to(CheinLink.to("roam-map"))
            } label: {
                L10Text(copy: CheinCopy(zh: "在地图上看", en: "View on map"), style: .footnote, color: CheinColor.accent)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L10Press())
            .padding(.trailing, CheinSpace.side)
            .padding(.bottom, 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    /// Prototype `faces(n)`: up to three faces in a 46 pt box — one 46 pt face, or 30 pt faces at (0,0) (16,8) (6,16)
    /// with a 2 pt card-coloured ring. Live rows draw letter circles or a neutral person (`L10FaceMark.live`); the
    /// prototype's portraits are the samples' only.
    private func faceStack(_ faces: [L10FaceMark]) -> some View {
        let marks: [L10FaceMark] = Array((faces.isEmpty ? [L10FaceMark.person] : faces).prefix(L10FaceMark.most))
        let box: CGFloat = CheinSpace.hit + CheinRadius.xs / 4
        let small: CGFloat = CheinSpace.titleToContent + CheinRadius.xs * 0.75
        let size: CGFloat = marks.count > 1 ? small : box
        let xs: [CGFloat] = [0, CheinRadius.m, CheinRadius.xs * 0.75]
        let ys: [CGFloat] = [0, CheinRadius.xs, CheinRadius.m]
        return ZStack(alignment: .topLeading) {
            ForEach(Array(marks.enumerated()), id: \.offset) { (index: Int, mark: L10FaceMark) in
                face(mark, size: size)
                    .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: CheinRadius.xs / 4))
                    .offset(x: xs[index], y: ys[index])
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func face(_ mark: L10FaceMark, size: CGFloat) -> some View {
        switch mark {
        case .portrait(let path):
            L10Avatar(name: "", diameter: size, picture: path)
        case .picture(let address, let name):
            // The member's own picture; the letter stands in while it loads and when it fails.
            CheinRemotePicture(url: URL(string: address)) { (_: CheinPictureState) in
                L10Avatar(name: name, diameter: size)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
        case .letter(let name):
            L10Avatar(name: name, diameter: size)
        case .person:
            Image(systemName: "person.fill")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink3)
                .frame(width: size, height: size)
                .background(CheinColor.secondaryFill, in: Circle())
        }
    }

    private func open(_ row: MyTeam, group: String) {
        switch row.kind {
        case .nearby:
            router.to(CheinLink.to("roam-map"))
        case .withdraw:
            // Live: the team page needs membership, so a pending application offers 撤回申请 here instead.
            if live != nil { dialog = .withdraw(row.id) } else { router.to(CheinLink.to("team-detail"), state: "visitor") }
        case .enter:
            enter(row, state: group == "lead" ? "normal" : "member")
        }
    }

    private func enter(_ row: MyTeam, state: String) {
        if live != nil {
            router.to(CheinLink.to("team-detail"), state: state, params: ["teamId": String(row.id)])
        } else {
            router.to(CheinLink.to("team-detail"), state: state)
        }
    }

    private func act(_ row: MyTeam, group: String) {
        switch row.kind {
        case .enter:
            enter(row, state: group == "lead" || (live == nil && row.id == 31) ? "normal" : "member")
        case .nearby:
            switchTab(1)
        case .withdraw:
            dialog = .withdraw(row.id)
        }
    }

    @ViewBuilder
    private func dialogView(_ kind: MyDialog) -> some View {
        switch kind {
        case .withdraw(let id):
            L10Dialog(
                title: CheinCopy(zh: "撤回申请？", en: "Withdraw request?"),
                message: CheinCopy(zh: "撤回后可以重新申请。", en: "You can apply again after withdrawing."),
                confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                cancel: CheinCopy(zh: "不撤回", en: "Don't withdraw"),
                danger: true,
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveWithdraw(id) }
                        return
                    }
                    session.say(CheinCopy(zh: "已撤回申请", en: "Application withdrawn"), lang)
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        withAnimation(CheinMotion.push) {
                            if let index = groups.firstIndex(where: { $0.id == "wait" }) {
                                groups[index].rows.removeAll { $0.id == id }
                            }
                        }
                    }
                },
                onCancel: { dialog = nil }
            )
        case .apply(let id):
            L10Dialog(
                title: CheinCopy(zh: "申请加入这支队伍？", en: "Request to join this team?"),
                message: CheinCopy(zh: "队长同意后会通知你。", en: "We'll notify you once the captain agrees."),
                confirm: CheinCopy(zh: "申请", en: "Apply"),
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveApply(id) }
                        return
                    }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        withAnimation(CheinMotion.pop) {
                            if let index = nearby.firstIndex(where: { $0.id == id }) {
                                nearby[index].applied = true
                            }
                        }
                    }
                    session.feel(.success)
                    session.say(CheinCopy(zh: "已申请 · 队长同意后会通知你", en: "Requested · We'll notify you once the captain approves"), lang)
                },
                onCancel: { dialog = nil }
            )
        case .lobbyApply(let id):
            L10Dialog(
                title: CheinCopy(zh: "申请加入这支队伍？", en: "Request to join this team?"),
                message: CheinCopy(zh: "队长同意后会通知你。", en: "We'll notify you once the captain agrees."),
                confirm: CheinCopy(zh: "申请", en: "Apply"),
                onConfirm: {
                    dialog = nil
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        withAnimation(CheinMotion.pop) {
                            if let index = lobbyRows.firstIndex(where: { $0.id == id }) {
                                lobbyRows[index].applied = true
                            }
                        }
                    }
                    session.feel(.success)
                    session.say(CheinCopy(zh: "已申请 · 队长同意后会通知你", en: "Requested · We'll notify you once the captain approves"), lang)
                },
                onCancel: { dialog = nil }
            )
        case .location:
            L10Dialog(
                title: CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?"),
                message: CheinCopy(zh: "用于查找附近招募中的队伍", en: "Used to find nearby teams that are recruiting"),
                confirm: CheinCopy(zh: "允许", en: "Allow"),
                onConfirm: {
                    dialog = nil
                    if live != nil {
                        Task { @MainActor in await liveLoadNearby() }
                        return
                    }
                    session.feel(.success)
                    withAnimation(CheinMotion.push) { phase = "nearby" }
                },
                onCancel: { dialog = nil }
            )
        }
    }
}

private struct MyTeam: Identifiable, Equatable {
    enum Kind { case enter, withdraw, nearby }
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let badge: CheinCopy
    let tone: L10Badge.Tone
    let members: CheinCopy
    var pending: CheinCopy?
    var action: CheinCopy?
    var actionPrimary = false
    var kind: Kind
    var faceCount: Int
    /// Nil: the sample rows (the prototype's portraits). Live rows set the faces they can name.
    var liveFaces: [L10FaceMark]? = nil

    var faces: [L10FaceMark] { liveFaces ?? L10FaceMark.sample(count: faceCount, portraits: L10Faces.all) }

    static func live(_ row: L10TeamRowData) -> MyTeam {
        var team: MyTeam = liveRow(row)
        // The leader's letter when the row names the leader (an application); every other member a neutral face.
        team.liveFaces = L10FaceMark.live(count: row.joinedCount, names: row.leaderName.map { [$0] } ?? [],
                                          pictures: [row.leaderAvatar?.absoluteString])
        return team
    }

    private static func liveRow(_ row: L10TeamRowData) -> MyTeam {
        let name = CheinCopy(zh: row.title, en: row.title)
        let subtitle: CheinCopy = L10LiveCopy.myTeamsLine(row)
        let members: CheinCopy = L10LiveCopy.teamed(joined: row.joinedCount, max: row.maxMembers)
        let faces: Int = max(1, row.joinedCount ?? 1)
        switch row.group {
        case .lead:
            var pending: CheinCopy? = nil
            if row.applicantsUnread {
                pending = CheinCopy(zh: "申请数加载失败", en: "Requests not loaded")
            } else if let count = row.pendingApplicants, count > 0 {
                pending = CheinCopy(zh: "\(count) 条入队申请", en: "\(count) join requests")
            }
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "队长", en: "Captain"), tone: .lead,
                          members: members, pending: pending, action: CheinCopy(zh: "进入队伍", en: "Open team"),
                          actionPrimary: true, kind: .enter, faceCount: faces)
        case .ok:
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "已通过", en: "Approved"), tone: .ok,
                          members: members, action: CheinCopy(zh: "进入队伍", en: "Open team"),
                          actionPrimary: true, kind: .enter, faceCount: faces)
        case .wait:
            return MyTeam(id: row.id, name: name, subtitle: subtitle, badge: CheinCopy(zh: "审核中", en: "Under review"), tone: .warn,
                          members: members, action: CheinCopy(zh: "撤回申请", en: "Withdraw request"),
                          kind: .withdraw, faceCount: faces)
        case .bad:
            return MyTeam(id: row.id, name: name, subtitle: subtitle,
                          badge: CheinCopy(zh: "未通过", en: "Not approved"), tone: .danger,
                          members: members, action: CheinCopy(zh: "看附近队伍", en: "See nearby teams"),
                          kind: .nearby, faceCount: faces)
        }
    }
}

private struct TeamGroup: Identifiable {
    let id: String
    let title: CheinCopy
    var rows: [MyTeam]

    static var emptyGroups: [TeamGroup] { live([]) }

    /// Live rows in the mini-program grouping; every group is kept (empty ones draw nothing).
    static func live(_ rows: [L10TeamRowData]) -> [TeamGroup] {
        let kinds: [L10TeamGroupKind] = [.lead, .ok, .wait, .bad]
        return kinds.map { kind in
            let picked: [L10TeamRowData] = rows.filter { $0.group == kind }
            return TeamGroup(id: kind.rawValue, title: groupTitle(kind), rows: picked.map { MyTeam.live($0) })
        }
    }

    static func groupTitle(_ kind: L10TeamGroupKind) -> CheinCopy {
        switch kind {
        case .lead: return CheinCopy(zh: "我带的队", en: "Teams I lead")
        case .ok: return CheinCopy(zh: "已通过", en: "Approved")
        case .wait: return CheinCopy(zh: "审核中", en: "Under review")
        case .bad: return CheinCopy(zh: "未通过", en: "Not approved")
        }
    }

    static let sample: [TeamGroup] = [
        TeamGroup(id: "lead", title: CheinCopy(zh: "我带的队", en: "Teams I lead"), rows: [
            MyTeam(
                id: 31,
                name: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"),
                subtitle: CheinCopy(zh: "12月13日 19:30 开始", en: "Starts Dec 13 19:30"),
                badge: CheinCopy(zh: "队长", en: "Captain"),
                tone: .lead,
                members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"),
                pending: CheinCopy(zh: "2 条入队申请", en: "2 join requests"),
                action: CheinCopy(zh: "进入队伍", en: "Open team"),
                actionPrimary: true,
                kind: .enter,
                faceCount: 2
            )
        ]),
        TeamGroup(id: "ok", title: CheinCopy(zh: "已通过", en: "Approved"), rows: [
            MyTeam(
                id: 32,
                name: CheinCopy(zh: "一起出发的玩家队伍", en: "The team of players setting out together"),
                subtitle: CheinCopy(zh: "10/20 10:00 开始", en: "Starts Oct 20 10:00"),
                badge: CheinCopy(zh: "已通过", en: "Approved"),
                tone: .ok,
                members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"),
                action: CheinCopy(zh: "进入队伍", en: "Open team"),
                actionPrimary: true,
                kind: .enter,
                faceCount: 2
            )
        ]),
        TeamGroup(id: "wait", title: CheinCopy(zh: "审核中", en: "Under review"), rows: [
            MyTeam(
                id: 33,
                name: CheinCopy(zh: "夜航小分队", en: "Night Flight Squad"),
                subtitle: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"),
                badge: CheinCopy(zh: "审核中", en: "Under review"),
                tone: .warn,
                members: CheinCopy(zh: "已组 3/4", en: "Teamed 3/4"),
                action: CheinCopy(zh: "撤回申请", en: "Withdraw request"),
                kind: .withdraw,
                faceCount: 3
            )
        ]),
        TeamGroup(id: "bad", title: CheinCopy(zh: "未通过", en: "Not approved"), rows: [
            MyTeam(
                id: 34,
                name: CheinCopy(zh: "江边慢慢走", en: "Walk slowly by the river"),
                subtitle: CheinCopy(zh: "不能再申请这支队伍", en: "You can't apply to this team again"),
                badge: CheinCopy(zh: "未通过", en: "Not approved"),
                tone: .danger,
                members: CheinCopy(zh: "已组 4/4", en: "Teamed 4/4"),
                action: CheinCopy(zh: "看附近队伍", en: "See nearby teams"),
                kind: .nearby,
                faceCount: 4
            )
        ])
    ]
}

private struct NearbyTeam: Identifiable {
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let members: CheinCopy
    var applied = false
    var canApply = true
    /// Why the viewer can't apply: no ticket for the session (else: already in a relationship with the team).
    var needsTicket = true
    var faceCount = 2
    /// Nil: the samples (the prototype's portraits). Live: the leader's letter first, then neutral faces.
    var liveFaces: [L10FaceMark]? = nil

    var faces: [L10FaceMark] { liveFaces ?? L10FaceMark.sample(count: faceCount, portraits: L10Faces.all) }

    init(id: Int, name: CheinCopy, subtitle: CheinCopy, members: CheinCopy, applied: Bool = false) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.members = members
        self.applied = applied
    }

    init(live row: L10NearbyTeamData) {
        id = row.id
        name = CheinCopy(zh: row.title, en: row.title)
        // team.js `队长 小鹿`; a leader without a name is 城瘾玩家.
        let leader: CheinCopy = L10LiveCopy.person(row.leaderName)
        subtitle = CheinCopy(zh: "队长 \(leader.zh)", en: "Captain \(leader.en)")
        // team.js `已组 2/4 · 1.2 km`: the distance in m / km in both languages.
        members = L10LiveCopy.teamedNear(joined: row.joinedCount, max: row.maxMembers, meters: row.distanceMeters)
        applied = row.applied
        canApply = row.canApply
        needsTicket = row.needsTicket
        faceCount = max(1, row.joinedCount ?? 1)
        liveFaces = L10FaceMark.live(count: row.joinedCount, names: row.leaderName.isEmpty ? [] : [row.leaderName],
                                     pictures: [row.leaderAvatar?.absoluteString])
    }

    static let sample: [NearbyTeam] = [
        NearbyTeam(
            id: 41,
            name: CheinCopy(zh: "霓虹一队", en: "Neon Team 1"),
            subtitle: CheinCopy(zh: "队长 小鹿", en: "Captain Xiao Lu"),
            members: CheinCopy(zh: "已组 2/4 · 1.2 km", en: "Teamed 2/4 · 1.2 km")
        ),
        NearbyTeam(
            id: 42,
            name: CheinCopy(zh: "老码头寻宝团", en: "Old Dock treasure hunt group"),
            subtitle: CheinCopy(zh: "队长 Momo", en: "Captain Momo"),
            members: CheinCopy(zh: "已组 3/5 · 2.6 km", en: "Teamed 3/5 · 2.6 km")
        )
    ]
}

private enum MyDialog: Identifiable {
    case withdraw(Int)
    case apply(Int)
    case lobbyApply(Int)
    case location
    var id: String {
        switch self {
        case .withdraw(let value): "withdraw-\(value)"
        case .apply(let value): "apply-\(value)"
        case .lobbyApply(let value): "lobby-\(value)"
        case .location: "location"
        }
    }
}

/// One team of 本场招募 (MP lobby `/api/orient/team/lobby`; full teams are not listed).
private struct LobbyTeam: Identifiable {
    let id: Int
    let name: CheinCopy
    let subtitle: CheinCopy
    let members: CheinCopy
    var joined = false
    var applied = false
    var faceCount = 2

    /// The lobby is sample-only: the prototype's portraits.
    var faces: [L10FaceMark] { L10FaceMark.sample(count: faceCount, portraits: L10Faces.all) }

    /// The session the lobby lists (`MT.scope`).
    static let scope = CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 12月13日 19:30", en: "Bund Night Walk · Neon · Dec 13 19:30")

    /// Preview only: `MT.lobby` in clubs-b/team.js.
    static let sample: [LobbyTeam] = [
        LobbyTeam(
            id: 31,
            name: CheinCopy(zh: "探索者的队伍", en: "Explorer's team"),
            subtitle: CheinCopy(zh: "队长 探索者 · 19:30 出发", en: "Captain Explorer · starts 19:30"),
            members: CheinCopy(zh: "已组 2/4", en: "Teamed 2/4"),
            joined: true,
            faceCount: 2
        ),
        LobbyTeam(
            id: 41,
            name: CheinCopy(zh: "霓虹一队", en: "Neon Team 1"),
            subtitle: CheinCopy(zh: "队长 小鹿 · 19:30 出发", en: "Captain Xiao Lu · starts 19:30"),
            members: CheinCopy(zh: "已组 3/4", en: "Teamed 3/4"),
            faceCount: 3
        ),
        LobbyTeam(
            id: 42,
            name: CheinCopy(zh: "老码头寻宝团", en: "Old Dock treasure hunt group"),
            subtitle: CheinCopy(zh: "队长 Momo · 19:40 出发", en: "Captain Momo · starts 19:40"),
            members: CheinCopy(zh: "已组 1/4", en: "Teamed 1/4"),
            faceCount: 1
        )
    ]
}
