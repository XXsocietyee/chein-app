import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// journey-seats on live data (`L05JourneySeatsData`). The layout, order and texts are the approved page's
/// (`JourneySeatsPage`); every value is the server's. A part the server did not send is not drawn.
struct JourneySeatsLivePage: View {
    let provider: any L05JourneySeatsData
    /// The registration id from the link (canonical digits), or nil: 链接已失效.
    let registrationID: String?
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var lobby: (any L05SeatsLobby)?
    @State private var opened = false
    @State private var shown = false
    /// The app went to the background with this page open.
    @State private var left = false
    @State private var gate = L05SeatWriteGate()
    @State private var covers: [L05Cover] = []
    @State private var ask: L05Ask?
    @State private var toast: CheinCopy?
    /// The last lobby drawn: a read (or one that fails) keeps it on screen; a failure says 加载失败 once.
    @State private var kept: L05SeatsContent?
    /// The invitation the player confirmed withdrawing; 已撤回 only once its row is gone after the server's answer.
    @State private var withdrawing: String?
    /// The withdrawal's write has started: only a read after it tells whether it landed.
    @State private var withdrawWrote = false
    /// The seat the hand-over form is open for.
    @State private var transferSeat: Int?
    /// The account the page was opened for: another one closes the form and reads the lobby again.
    @State private var account: String?
    @State private var successes = 0
    @State private var warnings = 0

    private var live: L05SeatsLive {
        if let lobby { return lobby.l05Live }
        guard opened else { return .loading }
        return registrationID == nil ? .missing : .unavailable
    }

    /// What the page draws: the lobby, or the one shown before a refresh that did not come through.
    private var shownContent: L05SeatsContent? {
        if case .ready(let content) = live { return content }
        if let kept, Self.keepsContent(live) { return kept }
        return nil
    }

    /// Picture runs cannot scroll: `@live-refused` and `@live-unknown` open where their message is. The app opens at the top.
    private var pictureAnchor: UnitPoint? {
        #if DEBUG
        return L05LiveSample.opensAtMessage ? .bottom : nil
        #else
        return nil
        #endif
    }

    private var signInShown: Bool { lobby?.l05SignInShown ?? false }

    private var reads: Int { lobby?.l05Reads ?? 0 }

    /// The lobby the server answered last; nil while only a kept one is on screen.
    private var current: L05SeatsContent? {
        if case .ready(let content) = live { return content }
        return nil
    }

    /// A tap on a kept lobby (its read failed or is still on its way): read again and say so, never act on old seats.
    private func stale() {
        lobby?.l05Load()
        toast = CheinCopy(zh: "加载失败", en: "Couldn't load")
        warnings += 1
    }

    var body: some View {
        L05Screen(
            title: CheinCopy(zh: "开局大厅", en: "Round lobby"),
            trailing: (shownContent?.canInvite ?? false)
                ? L05BarAction(symbol: "plus", label: CheinCopy(zh: "邀请同行", en: "Invite a companion"), action: presentInvite)
                : nil
        ) {
            if let content = shownContent {
                ScrollView {
                    lobbyBody(content)
                        .padding(.top, 4)
                }
                .defaultScrollAnchor(pictureAnchor)
                .refreshable { await refresh() }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if content.canGoToStart, let play = lobby?.l05PlayPage {
                        L05InvCTA {
                            CheinButton(CheinCopy(zh: "去起点", en: "Go to start").text(lang)) {
                                l05.open(CheinLink.to(play))
                            }
                        }
                    }
                }
            } else {
                ScrollView { blockedBody }
            }
        }
        .l05TitleGap()
        .overlay {
            L05SheetStack(covers: $covers) { cover in
                switch cover.kind {
                case "invite":
                    L05SeatsInviteSheet(lobby: lobby, live: live, gate: $gate) { toast = $0 }
                default:
                    if let lobby, let seat = transferSeat {
                        L05SeatsTransferSheet(lobby: lobby, seat: seat, onRefused: { handedOver(lobby, seat: seat, sent: false, $0) }) {
                            handedOver(lobby, seat: seat, sent: true, $0)
                        }
                    }
                }
            }
        }
        .l05AskOverlay($ask)
        .l05Toast($toast, haptic: nil)
        .onAppear(perform: appear)
        // iOS comes back by way of `.inactive`, so the way out is remembered: `was` is never `.background` here.
        .onChange(of: scenePhase) { _, now in
            if now == .background { left = true }
            if now == .active && left {
                left = false
                lobby?.l05ReloadOnShow()
            }
        }
        // As the old screen: once the sign-in sheet closes, the lobby is read again (signed in or not).
        .onChange(of: signInShown) { was, now in
            if was && !now { lobby?.l05Load() }
        }
        .onChange(of: provider.l05SeatsAccount) { _, now in accountChanged(now) }
        .onChange(of: live) { was, now in observe(was, now) }
        // The read after a withdrawal: the row gone is 已撤回; the row still there is a write that got no answer.
        .onChange(of: reads) { _, _ in withdrawalRead() }
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.warning, trigger: warnings)
    }

    // MARK: Reading

    private func appear() {
        if shown {
            // Back from another page (profile-edit, play): seats and own name are read again.
            withdrawing = nil
            lobby?.l05ReloadOnShow()
            return
        }
        shown = true
        opened = true
        account = provider.l05SeatsAccount
        openLobby()
    }

    /// A new lobby for the account that is signed in now: an older one keeps its seats until its next answer, and an
    /// answer still on its way would bring them back.
    private func openLobby() {
        lobby = registrationID.flatMap { provider.l05Lobby(registrationID: $0) }
        lobby?.l05Load()
    }

    private func accountChanged(_ now: String?) {
        guard opened, now != account else { return }
        account = now
        // The hand-over form clears when the account changes (its fields live only in the sheet).
        covers.removeAll()
        transferSeat = nil
        ask = nil
        kept = nil
        withdrawing = nil
        withdrawWrote = false
        gate = L05SeatWriteGate()
        openLobby()
    }

    /// Pull to refresh: reads again, keeps the lobby while reading; a failed read keeps it too.
    @MainActor private func refresh() async {
        await lobby?.l05Refresh()
    }

    private func withdrawalRead() {
        guard let id = withdrawing, withdrawWrote, let content = current, !content.writing else { return }
        withdrawing = nil
        withdrawWrote = false
        if content.actionError != nil { return }
        if content.invited.contains(where: { $0.id == id }) {
            toast = CheinCopy(zh: "结果未确认，请重试", en: "Not confirmed. Try again.")
            warnings += 1
        } else {
            toast = CheinCopy(zh: "已撤回", en: "Withdrawn")
            successes += 1
        }
    }

    private func observe(_ was: L05SeatsLive, _ now: L05SeatsLive) {
        gate.observe(now)
        if Self.closesInvite(now) { covers.removeAll { $0.kind == "invite" } }
        if case .ready(let content) = now {
            kept = content
            if let id = withdrawing {
                if content.writing { withdrawWrote = true }
                if content.actionError != nil {
                    withdrawing = nil
                } else if !content.writing, !content.invited.contains(where: { $0.id == id }) {
                    withdrawing = nil
                    toast = CheinCopy(zh: "已撤回", en: "Withdrawn")
                    successes += 1
                }
            }
        } else if Self.keepsContent(now) {
            // A read or a failed read with a lobby on screen keeps it; a failure says so once.
            if kept != nil, now == .failed, was != .failed {
                toast = CheinCopy(zh: "加载失败", en: "Couldn't load")
                warnings += 1
            }
        } else {
            // Missing, signed out, denied: nothing of the last lobby stays.
            kept = nil
        }
        if Self.inviteIssued(was, now) { successes += 1 }
        if Self.actionRefused(was, now) { warnings += 1 }
    }

    /// A read on its way or a failed read after a lobby was drawn keeps the lobby (pull to refresh, back on screen).
    /// After an account change nothing is kept, so another account's seats never show.
    static func keepsContent(_ live: L05SeatsLive) -> Bool {
        live == .failed || live == .loading
    }

    /// An open 邀请同行 sheet has nothing left to wait for: its link was used (the friend took the seat while the player
    /// was away) with no new one on its way, or the lobby itself is gone. A failed read keeps it (its own 重新加载).
    static func closesInvite(_ now: L05SeatsLive) -> Bool {
        switch now {
        case .loading, .failed: return false
        case .missing, .signedOut, .denied, .unavailable: return true
        case .ready(let content):
            return !content.writing && !content.hasInviteLink && !content.unconfirmed && content.actionError == nil
        }
    }

    static func inviteIssued(_ was: L05SeatsLive, _ now: L05SeatsLive) -> Bool {
        guard case .ready(let after) = now, after.hasInviteLink else { return false }
        if case .ready(let before) = was { return !before.hasInviteLink }
        return false
    }

    static func actionRefused(_ was: L05SeatsLive, _ now: L05SeatsLive) -> Bool {
        guard case .ready(let after) = now else { return false }
        let note = after.unconfirmed ? "unconfirmed" : after.actionError
        guard let note else { return false }
        if case .ready(let before) = was {
            let earlier: String? = before.unconfirmed ? "unconfirmed" : before.actionError
            return earlier != note || before.writing
        }
        return false
    }

    /// The approved page's state for a live lobby (`Catalog.swift`).
    static func htmlState(_ live: L05SeatsLive) -> String {
        switch live {
        case .loading: return "loading"
        case .missing: return "missing-param"
        case .signedOut: return "signed-out"
        case .denied: return "no-permission"
        case .failed, .unavailable: return "error"
        case .ready(let content):
            if content.unconfirmed { return "invite-unknown" }
            if content.actionError != nil { return "invite-fail" }
            return content.showsParty ? "normal" : "solo"
        }
    }

    // MARK: Writes

    private func presentInvite() {
        guard let content = current else {
            if shownContent != nil { stale() }
            return
        }
        guard content.canInvite else { return }
        if Self.asksForLink(content) {
            _ = L05SeatsTap.write(&gate, lobby) { $0.l05Invite() }
        }
        guard !covers.contains(where: { $0.kind == "invite" }) else { return }
        covers.append(L05Cover(kind: "invite", full: false, title: CheinCopy(zh: "邀请同行", en: "Invite a companion")))
    }

    /// + asks the server for a link when none is held. A line left from a refused invitation or withdrawal does not
    /// stop it (the write clears the line first); an unclear invitation is asked again only by 查询结果.
    static func asksForLink(_ content: L05SeatsContent) -> Bool {
        !content.hasInviteLink && !content.unconfirmed
    }

    private func askWithdraw(_ row: L05SeatInvited) {
        guard row.canCancel else { return }
        ask = L05Ask(
            title: CheinCopy(zh: "撤回邀请？", en: "Withdraw invitation?"),
            message: CheinCopy(zh: "第 \(row.no) 席的邀请将失效", en: "The invite for seat \(row.no) will stop working"),
            confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
            destructive: true
        ) {
            guard current != nil else { return stale() }
            if L05SeatsTap.write(&gate, lobby, { $0.l05Cancel(row.id) }) {
                withdrawing = row.id
                withdrawWrote = false
            }
        }
    }

    private func presentTransfer(_ seat: Int) {
        guard let content = current else {
            if shownContent != nil { stale() }
            return
        }
        guard content.transferable.contains(seat) else { return }
        transferSeat = seat
        covers.append(L05Cover(kind: "transfer", full: true, title: CheinCopy(zh: "转赠第 \(seat) 席", en: "Transfer seat \(seat)")))
    }

    /// Every answer to a hand-over reads the lobby again: a refused seat may have been taken by somebody else, an
    /// unclear one may be given away. The form shows its own line; once it is closed the page says it.
    private func handedOver(_ asked: any L05SeatsLobby, seat: Int, sent: Bool, _ outcome: CheinCopy) {
        // The answer to a hand-over of an account that is gone says nothing here.
        guard lobby.map({ ObjectIdentifier($0) }) == ObjectIdentifier(asked) else { return }
        asked.l05Load()
        if sent {
            toast = outcome
            successes += 1
        } else if !(transferSeat == seat && covers.contains(where: { $0.kind == "transfer" })) {
            toast = outcome
            warnings += 1
        }
    }

    // MARK: States

    @ViewBuilder
    private var blockedBody: some View {
        switch live {
        case .loading, .ready:
            L05InvSkeleton(kind: .profile)
        case .missing:
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) { l05.back() }
            if sessionPage != nil {
                L05LinkButton(title: CheinCopy(zh: "查看我的订单", en: "View my orders")) {
                    l05.open(CheinLink.to("order-list"))
                }
            }
        case .unavailable:
            L05Unavailable()
        case .denied(let message):
            // The server's reason when it sent one (报名单不存在或无权读取).
            L05Status(symbol: "lock", title: L05ServerLine.copy(message, or: CheinCopy(zh: "席位管理仅购票人可看", en: "Seat management is visible only to the ticket buyer")), boxed: true)
        case .signedOut:
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后进入开局大厅", en: "Sign in to enter the lobby"), detail: CheinCopy(zh: "席位、邀请和转赠都跟着账号走", en: "Seats, invites and transfers stay with your account"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) { lobby?.l05SignIn() }
        case .failed:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "席位暂未加载", en: "Seats haven't loaded yet"), detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true) { lobby?.l05Load() }
        }
    }

    // MARK: Lobby

    private func lobbyBody(_ content: L05SeatsContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title = content.title {
                L05SeatsCover(title: title, cover: content.cover)
            }
            if let name = content.meName {
                L05HitButton { l05.open(CheinLink.to("profile-edit")) } label: {
                    L05Group(inset: 6) {
                        L05Cell(title: CheinCopy(zh: "以 \(name) 身份游玩", en: "Play as \(name)"), value: CheinCopy(zh: "编辑", en: "Edit"))
                    }
                }
                .accessibilityLabel(Text(CheinCopy(zh: "以 \(name) 身份游玩，编辑", en: "Play as \(name), edit").text(lang)))
            }
            if content.showsParty {
                company(content)
            }
        }
        .padding(.bottom, CheinSpace.titleToContent)
    }

    private func company(_ content: L05SeatsContent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                L05Text(copy: CheinCopy(zh: "一起玩的人", en: "Who you play with"), style: .body, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                if let occupied = content.occupied, let count = content.seatCount {
                    L05Text(copy: CheinCopy(zh: "\(occupied)/\(count)", en: "\(occupied)/\(count)"), style: .body, weight: .medium, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.xs)
            }
            .frame(minHeight: CheinSpace.hit)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(content.circles) { circle in
                        L05LiveSeat(circle: circle, meName: content.meName) {
                            if circle.kind == .me {
                                toast = CheinCopy(zh: "这是你", en: "This is you")
                            } else if circle.tappable {
                                presentInvite()
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs - CheinRadius.xs / 4)
            }
            if !content.modes.isEmpty {
                L05BlockTitle(title: CheinCopy(zh: "怎么玩", en: "How to play"), top: CheinSpace.cardGap)
                L05SeatsModes(modes: content.modes)
            }
            let note = Self.note(content)
            if !content.invited.isEmpty || !content.transferable.isEmpty || note != nil {
                L05InvGroupTitle(title: CheinCopy(zh: "已邀请", en: "Invited"), top: CheinSpace.side + CheinRadius.xs * 0.75)
                if let note {
                    L05NoteBanner(copy: note)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, content.unconfirmed ? CheinRadius.xs : CheinRadius.s)
                    if content.unconfirmed {
                        // The same invitation asked again with the same request id: never a second one.
                        L05LinkButton(title: CheinCopy(zh: "查询结果", en: "Check the result")) {
                            guard current != nil else { return stale() }
                            _ = L05SeatsTap.write(&gate, lobby) { $0.l05Invite() }
                        }
                        .disabled(content.writing)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s)
                    }
                }
                ForEach(content.invited) { row in invitedRow(row) }
                ForEach(content.transferable, id: \.self) { seat in transferRow(seat) }
            }
        }
    }

    /// The line above the invited rows: an unclear invitation, or a refusal in the server's words.
    static func note(_ content: L05SeatsContent) -> CheinCopy? {
        if content.unconfirmed {
            return CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly.")
        }
        if let error = content.actionError { return refusal(error) }
        return nil
    }

    /// An invitation or a withdrawal the server refused, in its words; the English page has its own line.
    static func refusal(_ message: String) -> CheinCopy {
        L05ServerLine.copy(message, or: CheinCopy(zh: "未通过", en: "Not accepted"))
    }

    static func kindLabel(_ kind: L05SeatKind) -> CheinCopy {
        switch kind {
        case .me: CheinCopy(zh: "我", en: "Me")
        case .verified: CheinCopy(zh: "已核销", en: "Checked in")
        case .reserved: CheinCopy(zh: "已占用", en: "Taken")
        case .open: CheinCopy(zh: "空位", en: "Open spot")
        case .expired: CheinCopy(zh: "已过期", en: "Expired")
        case .invited: CheinCopy(zh: "等待领取", en: "Waiting to be claimed")
        case .claimed: CheinCopy(zh: "已领取", en: "Claimed")
        }
    }

    /// Number, text and button in one line; at the accessibility sizes one under the other (side by side the text was
    /// left a column one character wide).
    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
    }

    /// Who, the state, and until when: the value VoiceOver reads for an invited row.
    private func spoken(_ row: L05SeatInvited) -> String {
        let state: String = Self.kindLabel(row.kind).text(lang)
        let until: String? = L05Day.copy(row.expires)?.text(lang)
        let parts: [String?] = [row.who, state, until]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    private func invitedRow(_ row: L05SeatInvited) -> some View {
        L05Group(inset: 6) {
            rowLayout {
                Text(String(row.no))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.side + CheinRadius.xs / 4, alignment: .leading)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    if let who = row.who {
                        L05Text(copy: CheinCopy(zh: who, en: who), style: .body, weight: .medium)
                        L05Text(copy: Self.kindLabel(row.kind), style: .subhead, color: CheinColor.textTertiary)
                    } else {
                        L05Text(copy: Self.kindLabel(row.kind), style: .body, weight: .medium)
                        if let expires = L05Day.copy(row.expires) {
                            L05Text(copy: CheinCopy(zh: "链接 · \(expires.zh) 前有效", en: "Link · Valid until \(expires.en)"), style: .subhead, color: CheinColor.textTertiary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(CheinCopy(zh: "第 \(row.no) 席", en: "Seat \(row.no)").text(lang)))
                .accessibilityValue(Text(spoken(row)))
                if row.canCancel {
                    L05LinkButton(title: CheinCopy(zh: "撤回", en: "Withdraw"), danger: true) { askWithdraw(row) }
                        .disabled(current?.writing == true && withdrawing == row.id)
                        .accessibilityLabel(Text(CheinCopy(zh: "撤回第 \(row.no) 席邀请", en: "Withdraw the invitation for seat \(row.no)").text(lang)))
                }
            }
            .padding(.leading, CheinSpace.side + 2)
            .padding(.trailing, CheinRadius.xs + 2)
            .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.s : CheinRadius.xs)
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    private func transferRow(_ seat: Int) -> some View {
        L05Group(inset: 6) {
            rowLayout {
                Text(String(seat))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.side + CheinRadius.xs / 4, alignment: .leading)
                    .accessibilityHidden(true)
                L05Text(copy: CheinCopy(zh: "可转赠", en: "Transferable"), style: .body, weight: .medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(CheinCopy(zh: "第 \(seat) 席 · 可转赠", en: "Seat \(seat) · transferable").text(lang)))
                L05LinkButton(title: CheinCopy(zh: "转赠给同伴", en: "Transfer to a companion")) { presentTransfer(seat) }
                    .accessibilityLabel(Text(CheinCopy(zh: "第 \(seat) 席转赠给同伴", en: "Transfer seat \(seat) to a companion").text(lang)))
            }
            .padding(.leading, CheinSpace.side + 2)
            .padding(.trailing, CheinRadius.xs + 2)
            .padding(.vertical, typeSize.isAccessibilitySize ? CheinRadius.s : CheinRadius.xs)
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }
}

/// The page's write tap: through the gate, then to the lobby. Answers whether the write went out.
enum L05SeatsTap {
    @MainActor static func write(_ gate: inout L05SeatWriteGate, _ lobby: (any L05SeatsLobby)?,
                                 _ send: (any L05SeatsLobby) -> Void) -> Bool {
        guard let lobby, gate.allows(lobby.l05Live) else { return false }
        send(lobby)
        return true
    }
}

/// 150 pt cover with the route's name bottom-left: the server's picture (https), or the plain ground without one.
struct L05SeatsCover: View {
    let title: String
    let cover: String?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let cover, let url = URL(string: cover) {
                CheinRemotePicture(url: url, mode: .fill, fill: CheinColor.surface, ink: CheinColor.textTertiary)
                    .accessibilityHidden(true)
            } else {
                CheinColor.surface
            }
            LinearGradient(
                colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )
            L05Text(copy: CheinCopy(zh: title, en: title), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
        .accessibilityElement(children: .combine)
    }
}

/// `.§seat` with a live seat: the buyer's picture or letter with 房主, a dashed + for an open seat, the seat number
/// for the others; the caption under it. Only the buyer's seat and an open seat the buyer can invite into are buttons.
struct L05LiveSeat: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let circle: L05SeatCircle
    let meName: String?
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    private var open: Bool { circle.kind == .open }
    private var tappable: Bool { circle.kind == .me || circle.tappable }

    private var caption: CheinCopy {
        switch circle.kind {
        case .me:
            if let meName { return CheinCopy(zh: meName, en: meName) }
            return JourneySeatsLivePage.kindLabel(.me)
        case .open:
            return JourneySeatsLivePage.kindLabel(.open)
        default:
            let label = JourneySeatsLivePage.kindLabel(circle.kind)
            return CheinCopy(zh: "第 \(circle.no) 席 · \(label.zh)", en: "Seat \(circle.no) · \(label.en)")
        }
    }

    /// The caption, and 房主 on the buyer's own seat.
    private var spoken: String {
        let name = caption.text(lang)
        guard circle.kind == .me else { return name }
        return name + " · " + CheinCopy(zh: "房主", en: "Host").text(lang)
    }

    var body: some View {
        Group {
            if tappable {
                L05HitButton(action: action) { face }
            } else {
                face
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
        .accessibilityAddTraits(tappable ? .isButton : [])
    }

    private var face: some View {
        VStack(spacing: CheinRadius.xs - CheinRadius.xs / 4) {
            ZStack(alignment: .bottom) {
                ZStack {
                    if open || circle.kind == .invited {
                        Circle()
                            .strokeBorder(
                                CheinColor.textPrimary.opacity(open ? 0.35 : 1),
                                style: StrokeStyle(lineWidth: 1.5, dash: [CheinRadius.xs / 2 + 1, CheinRadius.xs / 2])
                            )
                        Text(open ? "+" : String(circle.no))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(open ? CheinColor.textSecondary : CheinColor.textPrimary)
                    } else if circle.kind == .me {
                        Circle().fill(CheinColor.primaryFill)
                        if let avatar = circle.avatar, let url = URL(string: avatar) {
                            CheinRemotePicture(url: url, mode: .fill, fill: CheinColor.primaryFill, ink: CheinColor.primaryText)
                                .clipShape(Circle())
                        } else {
                            Text(circle.initial ?? "")
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                    } else {
                        Circle().fill(CheinColor.secondaryFill)
                        Text(String(circle.no))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .frame(width: L05InvSize.seatCircle, height: L05InvSize.seatCircle)
                .opacity(circle.kind == .expired ? 0.45 : 1)
                if circle.kind == .me, !typeSize.isAccessibilitySize {
                    hostTag.offset(y: CheinRadius.xs / 2)
                }
            }
            // At the accessibility sizes 房主 stands under the face: over it, it hid the avatar.
            if circle.kind == .me, typeSize.isAccessibilitySize { hostTag }
            L05Text(copy: caption, style: .caption, color: CheinColor.textTertiary, align: .center)
                .frame(maxWidth: .infinity)
        }
        .frame(width: typeSize.isAccessibilitySize ? L05InvSize.seatColumn * 2.5 : L05InvSize.seatColumn)
        .frame(minHeight: CheinSpace.hit)
        .contentShape(Rectangle())
    }

    /// 房主 chip: black, white and grey only (colour rule).
    private var hostTag: some View {
        L05Text(copy: CheinCopy(zh: "房主", en: "Host"), style: .caption, weight: .semibold, color: CheinColor.textPrimary, align: .center)
            .fixedSize()
            .padding(.horizontal, CheinRadius.xs / 2 + 1)
            .padding(.vertical, 1)
            .background(CheinColor.settingsGround, in: CheinRadius.continuous(CheinRadius.xs / 2 + 1))
    }
}

/// 怎么玩 in the lobby: the server's modes in the same 2-column tiles as the landing, shown, not chosen (the
/// lobby writes no mode). One element per tile for VoiceOver.
struct L05SeatsModes: View {
    let modes: [L05LandingMode]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: CheinRadius.xs + CheinRadius.xs / 4),
                GridItem(.flexible(), spacing: CheinRadius.xs + CheinRadius.xs / 4)
            ],
            spacing: CheinRadius.xs + CheinRadius.xs / 4
        ) {
            ForEach(modes) { mode in tile(mode) }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tile(_ mode: L05LandingMode) -> some View {
        L05LiveModeLabel(mode: mode, modes: modes)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .topLeading)
            .padding(CheinRadius.s + CheinRadius.xs / 4)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .opacity(mode.available ? 1 : 0.45)
            .accessibilityElement(children: .combine)
    }
}

/// The share card: the route's name and who invites, with the seats left. Drawn on the plain ground when saved
/// (a picture still loading is never what gets saved). It carries no link and no code.
struct L05SeatsInviteCard: View {
    let content: L05SeatsContent
    var picture = true

    var line: CheinCopy {
        if let me = content.meName {
            return CheinCopy(zh: "\(me) 邀请你 · 剩 \(content.openCount) 席", en: "\(me) invites you · \(content.openCount) \(content.openCount == 1 ? "spot" : "spots") left")
        }
        return CheinCopy(zh: "还有 \(content.openCount) 个席位", en: "\(content.openCount) \(content.openCount == 1 ? "spot" : "spots") left")
    }

    var title: CheinCopy {
        if let title = content.title { return CheinCopy(zh: title, en: title) }
        return CheinCopy(zh: "一起来玩", en: "Come play together")
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if picture, let cover = content.cover, let url = URL(string: cover) {
                CheinRemotePicture(url: url, mode: .fill, fill: CheinColor.surface, ink: CheinColor.textTertiary)
                    .accessibilityHidden(true)
                CheinColor.settingsGround.opacity(0.55)
            } else {
                CheinColor.surface
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L05Text(copy: title, style: .title3, weight: .bold)
                L05Text(copy: line, style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.leading, CheinSpace.side)
            .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
            .padding(.trailing, CheinSpace.side)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: CheinSpace.rowHeight * 3 - CheinRadius.xs + CheinRadius.xs / 4)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }
}

/// Sheet 邀请同行 with a live lobby: the card, then the system share and copy for the seat link once the server
/// issued it (正在生成邀请链接… until then), and 保存图片, which saves the card to Photos and says so only after
/// Photos answered. A link that went out is spent when the sheet closes: the next free seat gets its own.
struct L05SeatsInviteSheet: View {
    let lobby: (any L05SeatsLobby)?
    let live: L05SeatsLive
    @Binding var gate: L05SeatWriteGate
    var outcome: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var handedOut = false
    @State private var saving = false
    @State private var saves = 0

    private var content: L05SeatsContent? {
        if case .ready(let content) = live { return content }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if let content {
                L05SeatsInviteCard(content: content)
                if content.hasInviteLink, let link = lobby?.l05InviteLink {
                    let card = L05SeatsInviteCard(content: content)
                    CheinShareTargets(title: card.title.text(lang), text: card.line.text(lang), link: link) {
                        handedOut = true
                        saves += 1
                        outcome(CheinShareTargets.copied)
                    }
                    .simultaneousGesture(TapGesture().onEnded { handedOut = true })
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if content.unconfirmed {
                    L05NoteBanner(copy: CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly."))
                    CheinCapsuleButton(CheinCopy(zh: "查询结果", en: "Check the result").text(lang), isLoading: content.writing) {
                        _ = L05SeatsTap.write(&gate, lobby) { $0.l05Invite() }
                    }
                } else if let error = content.actionError {
                    L05NoteBanner(copy: JourneySeatsLivePage.refusal(error))
                } else {
                    HStack(spacing: CheinRadius.xs) {
                        ProgressView().controlSize(.small)
                        L05Text(copy: CheinCopy(zh: "正在生成邀请链接…", en: "Preparing your invite link…"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .accessibilityElement(children: .combine)
                }
                CheinCapsuleButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary, isLoading: saving) {
                    save(content)
                }
            } else if live == .failed {
                // Back from another app without a network: the lobby could not be read again.
                L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "席位暂未加载", en: "Seats haven't loaded yet"), detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true) { lobby?.l05Load() }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                    .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
            }
        }
        .padding(CheinSpace.side)
        .cheinHaptic(.success, trigger: saves)
        .onDisappear {
            // MP seats `onShareAppMessage`: a seat link that went out is spent.
            if handedOut { lobby?.l05InviteShared() }
        }
    }

    private func save(_ content: L05SeatsContent) {
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            let card = L05SeatsInviteCard(content: content, picture: false)
                .frame(width: 340)
                .environment(\.cheinLang, lang)
            let saved = await CheinPhotoSave.save(card)
            saving = false
            if saved { saves += 1 }
            outcome(saved ? CheinPhotoSave.saved : CheinPhotoSave.denied)
        }
    }
}

/// Sheet 转赠第 N 席 with the live write: 称呼 (1–20) and a mainland mobile. A clear answer closes it; no clear
/// answer keeps the form locked with 结果还没确认，请再点一次 and 查询结果, which asks again with the same request
/// id (the same form, so the same id in Core), never as a second hand-over. Name and phone live only here and go
/// only into the call; they clear when the sheet closes.
struct L05SeatsTransferSheet: View {
    let lobby: any L05SeatsLobby
    let seat: Int
    /// Refused or without a clear answer: the form stays with its line (it may be closed by now).
    var onRefused: (CheinCopy) -> Void
    var onDone: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismissSheet
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var phone = ""
    @State private var phoneError = false
    @State private var sending = false
    @State private var pending = false
    @State private var failure: CheinCopy?
    @State private var notice: CheinCopy?
    @State private var warned = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05InsetField(
                    title: CheinCopy(zh: "称呼", en: "Name"),
                    prompt: CheinCopy(zh: "对方怎么称呼", en: "What to call them"),
                    text: $name,
                    limit: 20
                )
                .disabled(sending || pending)
                L05InsetField(
                    title: CheinCopy(zh: "手机号", en: "Phone number"),
                    prompt: CheinCopy(zh: "11 位手机号", en: "11-digit phone number"),
                    text: $phone,
                    // Room for a pasted +86 / 0086 number: cut at 11 it lost its last digits and was refused.
                    limit: 15,
                    digits: true,
                    error: phoneError,
                    hint: phoneError ? CheinCopy(zh: "手机号格式不对", en: "Enter a valid phone number") : nil
                )
                .disabled(sending || pending)
                if pending {
                    L05NoteBanner(copy: CheinCopy(zh: "结果还没确认，请再点一次", en: "The result isn't confirmed. Tap once more."))
                } else if let note = failure ?? notice {
                    L05NoteBanner(copy: note)
                }
                CheinCapsuleButton(
                    (pending ? CheinCopy(zh: "查询结果", en: "Check the result") : CheinCopy(zh: "确认转赠", en: "Confirm transfer")).text(lang),
                    isLoading: sending
                ) { submit() }
                .cheinHaptic(.warning, trigger: warned)
            }
            .padding(CheinSpace.side)
            .animation(CheinMotion.glass, value: phoneError)
        }
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        #endif
        // Nothing closes the form while the hand-over is on its way.
        .interactiveDismissDisabled(sending)
        .onDisappear {
            name = ""
            phone = ""
        }
    }

    private func submit() {
        guard !sending else { return }
        notice = nil
        guard L05SeatTransferForm.nameOK(name) else {
            warned += 1
            notice = CheinCopy(zh: "请填写称呼", en: "Enter a name")
            return
        }
        guard L05SeatTransferForm.phone(phone) != nil else {
            warned += 1
            phoneError = true
            return
        }
        phoneError = false
        failure = nil
        sending = true
        let sentName = name
        let sentPhone = phone
        Task { @MainActor in
            let result = await lobby.l05Transfer(seat: seat, name: sentName, phone: sentPhone)
            sending = false
            switch result {
            case .sent:
                pending = false
                name = ""
                phone = ""
                dismissSheet()
                onDone(CheinCopy(zh: "已转赠", en: "Transferred"))
            case .unconfirmed:
                pending = true
                warned += 1
                onRefused(CheinCopy(zh: "结果还没确认，请稍后查询", en: "The result isn't confirmed yet. Check again shortly."))
            case .failed(let message):
                pending = false
                warned += 1
                let line = L05ServerLine.copy(message, or: CheinCopy(zh: "转赠失败", en: "Couldn't transfer"))
                failure = line
                onRefused(line)
            }
        }
    }
}
