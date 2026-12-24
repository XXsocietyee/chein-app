import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - pickup-teams · the floor of tables and one table in the middle (spec r5-phones.html #tm, phone 1)
//
// Tables stand in two columns, the right one a little lower (one column at the accessibility sizes). Tapping a table
// brings it to the middle in a full-screen cover: system close leading, ⋯ menu trailing, zoom from the table on
// iOS 18 (a plain cover when Reduce Motion is on or the system is older). 加入 sends the request; my seat stays
// black and white until the server says yes.
//
// Whose answer wins: /api/team/my, then the answer to my own last write, then the nearby row's `applied`.
// A read that started before the last write is dropped. A change of account starts the page again.

enum L10TablesAction: Equatable {
    case join, withdraw, refresh, close, chat, report, leave, verify
}

/// The signed-in account, from the one account source the app registers (nil when signed out or not registered).
enum L10TablesAccount {
    @MainActor static func current() -> String? { CheinData.resolve(Studio2Account.self)?.id() }
}

struct L10TablesFloor: View {
    let teams: [L10TablesTeam]
    var subtitle: CheinCopy? = nil
    let live: L10TeamsData?
    /// Prototype host without a live source: the sample leader answers after a moment.
    let sample: Bool
    /// Review state: table / asking / refused / joined / failed / just-full open a table.
    var state: String = "normal"
    /// False only when the page knows I am not verified (sample `unverified`). Live, the server says it on 加入.
    var verified = true
    /// The first read of /api/team/nearby is still running: empty tables stand in.
    var loading = false
    let onStart: () -> Void
    /// The server says I lead a team: the page shows that team instead of the floor.
    var onLeading: ((Int) -> Void)? = nil
    /// Reads /api/team/nearby again (after every write).
    var onReload: (() async -> Void)? = nil
    /// The signed-in account changed: the page drops what it knew and starts again.
    var onAccountChange: (() -> Void)? = nil

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase

    @State private var mine: [Int: L10TablesMine] = [:]
    /// The answer to my own last write per table (wins over the nearby `applied`, loses to /api/team/my).
    @State private var local: [Int: L10TablesMine] = [:]
    /// /api/team/info members of a table I am in (I am one of them).
    @State private var members: [Int: [L10TablesMember]] = [:]
    @State private var codes: [Int: String] = [:]
    @State private var gate = L10TablesGate()
    @State private var fresh = L10TablesFreshness()
    /// The last request to this table did not go through: 未成功，请重试 above the button, nothing else changes.
    @State private var failed: Set<Int> = []
    /// The server's reason for the last refused request of a table (e.g. a ticket is needed); nil: the plain line.
    @State private var failedText: [Int: CheinCopy] = [:]
    /// Sent, outcome unknown, and /api/team/my had no answer either: 未确认 with 刷新, 加入 off.
    @State private var unconfirmed: Set<Int> = []
    /// Someone took the last seat while my request travelled: 已满, the table is dim on the floor.
    @State private var filled: Set<Int> = []
    /// The team /api/team/my says I am in, also when it is not in the nearby list.
    @State private var mineTeam: L10TablesTeam?
    @State private var openedMine = false
    @State private var focus: L10TablesTeam?
    @State private var seededState: String?
    @State private var account: String?
    @State private var accountRead = false
    /// Asks the server for the team's conversation before 群聊 opens it.
    @StateObject private var chat = L10TeamChatOpener()
    /// 群聊 did not open: the short line on that table.
    @State private var chatNotice: [Int: CheinCopy] = [:]
    @Namespace private var zoom

    /// The nearby tables, with the ones that just filled up drawn full.
    private var floor: [L10TablesTeam] {
        teams.map { team in
            guard filled.contains(team.id) else { return team }
            var full = team
            full.taken = full.size
            return full
        }
    }
    private var allFull: Bool { !floor.isEmpty && floor.allSatisfy { $0.full } }
    /// The table I sit at (server yes), if any: the floor button opens it.
    private var myTable: L10TablesTeam? {
        if let id = mine.first(where: { $0.value == .joined })?.key {
            if let team = floor.first(where: { $0.id == id }) { return team }
            if mineTeam?.id == id { return mineTeam }
        }
        return mineTeam
    }
    private var twoColumns: Bool { !typeSize.isAccessibilitySize }
    /// Changes while a request is with a leader: the live page asks the server again every 15 s.
    private var waitingKey: String {
        mine.filter { $0.value == .asking }.keys.sorted().map(String.init).joined(separator: ",")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let subtitle {
                    Text(subtitle.text(lang))
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.64))
                        .padding(.horizontal, CheinSpace.side)
                }
                if allFull {
                    Text(L10TablesWords.noSpots.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(Color.white.opacity(0.64))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 6)
                }
                if loading {
                    placeholders
                } else if floor.isEmpty {
                    empty
                } else {
                    grid
                }
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) { startButton }
        .l10TablesCover(item: $focus) { team in cover(team) }
        .task(id: state) { await seed() }
        .task(id: waitingKey) { await poll() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await readMine() } }
        }
        .onChange(of: focus?.id) { _, _ in chatNotice = [:] }
    }

    // MARK: floor

    private var grid: some View {
        let columns = twoColumns
            ? [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]
            : [GridItem(.flexible(), spacing: 0)]
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(floor.enumerated()), id: \.element.id) { index, team in
                tableButton(team)
                    .offset(y: twoColumns && index % 2 == 1 ? 44 : 0)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 20)
        .padding(.bottom, twoColumns ? 52 : 8)
    }

    private var placeholders: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: twoColumns ? 2 : 1)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(0..<4, id: \.self) { index in
                L10TablesTableView(size: 4, seats: Array(repeating: .free, count: 4), center: .blank)
                    .opacity(0.5)
                    .frame(maxWidth: .infinity)
                    .offset(y: twoColumns && index % 2 == 1 ? 44 : 0)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载附近的队伍", en: "Loading teams nearby").text(lang)))
    }

    private var empty: some View {
        VStack(spacing: 6) {
            L10TablesTableView(size: 4, seats: Array(repeating: .free, count: 4), center: .blank, big: true)
                .opacity(0.4)
                .padding(.bottom, 18)
            Text(L10TablesWords.noTeams.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.top, 28)
    }

    private func tableButton(_ team: L10TablesTeam) -> some View {
        let state = mine[team.id] ?? .none
        return Button { open(team) } label: {
            VStack(spacing: 2) {
                L10TablesTableView(size: team.size, seats: team.seats(mine: state, members: members[team.id] ?? []),
                                   center: .title(team.title), lit: state == .joined, myPicture: sample ? L10Faces.me : nil)
                if team.full {
                    Text(L10TablesWords.full.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(Color.white.opacity(0.64))
                } else if let distance = team.distance {
                    Text(verbatim: distance)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.64))
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .opacity(team.full ? 0.42 : 1)
        }
        .buttonStyle(CheinPressStyle(.card))
        .disabled(team.full)
        .l10TablesZoomSource(team.id, in: zoom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10TablesWords.sentence(team, mine: state).text(lang)))
    }

    @ViewBuilder private var startButton: some View {
        Group {
            if let table = myTable {
                Button { focus = table } label: {
                    Label(L10TablesWords.myTeam.text(lang), systemImage: "person")
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            } else {
                Button(action: onStart) {
                    Label(L10TablesWords.create.text(lang), systemImage: "plus")
                }
                .buttonStyle(CheinButtonStyle(allFull || (floor.isEmpty && !loading) ? .primary : .secondary, fullWidth: true))
                .disabled(loading)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .cheinBottomFade(overlapping: 8)
    }

    private func open(_ team: L10TablesTeam) {
        guard !team.full else { return }
        if let other = mine.first(where: { $0.key != team.id && $0.value.seated }) {
            session.say(other.value == .joined
                        ? CheinCopy(zh: "已在队伍中", en: "Already in a team")
                        : L10TablesWords.pending, lang)
            return
        }
        focus = team
    }

    // MARK: one table in the middle

    private func cover(_ team: L10TablesTeam) -> some View {
        let current = floor.first(where: { $0.id == team.id }) ?? team
        return NavigationStack {
            L10TablesFocus(team: current, mine: mine[team.id] ?? .none, members: members[team.id] ?? [],
                           code: codes[team.id], busy: gate.sending == team.id, failed: failed.contains(team.id), failedText: failedText[team.id],
                           unconfirmed: unconfirmed.contains(team.id), justFull: filled.contains(team.id),
                           sample: sample, verified: verified,
                           chatOffered: L10TeamChatOpener.offered(sample: sample, live: live),
                           chatBusy: chat.asking == team.id, chatNotice: chatNotice[team.id]) { action in
                act(action, team)
            }
        }
        .environmentObject(session)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .l10TablesZoom(team.id, in: zoom, enabled: !reduceMotion)
    }

    private func act(_ action: L10TablesAction, _ team: L10TablesTeam) {
        let id = String(team.id)
        switch action {
        case .close:
            if filled.contains(team.id) || mine[team.id] == .refused { failed.remove(team.id) }
            focus = nil
        case .join: join(team)
        case .withdraw: withdraw(team)
        case .refresh:
            Task { @MainActor in
                // Once /api/team/my answers, the outcome is known either way.
                if await readMine(force: true) { unconfirmed.remove(team.id) }
            }
        case .leave: leave(team)
        case .chat:
            guard sample else {
                openChat(team)
                return
            }
            focus = nil
            router.to("channel-chat", params: ["teamId": id, "name": team.title])
        case .report:
            focus = nil
            router.to("report", params: ["teamId": id])
        case .verify:
            focus = nil
            router.to("verify")
        }
    }

    /// 群聊, live: the server's conversation id first; the table closes only once it is there.
    private func openChat(_ team: L10TablesTeam) {
        guard let live, live.opensTeamChat, mine[team.id] == .joined, chat.asking == nil else { return }
        chatNotice[team.id] = nil
        Task { @MainActor in
            guard let answer = await chat.open(live: live, teamID: team.id, name: team.title) else { return }
            switch answer {
            case .open(let params):
                // The table was closed or I am not at it any more meanwhile: nothing opens.
                guard focus?.id == team.id, mine[team.id] == .joined else { return }
                focus = nil
                router.to("channel-chat", params: params)
            case .notMember:
                chatNotice[team.id] = L10TablesWords.chatFailed
                session.feel(.error)
                await readMine(force: true)
            case .failed(let copy):
                chatNotice[team.id] = copy
                session.feel(.error)
            }
        }
    }

    // MARK: requests (one at a time, never to a full table, and only the server's answer changes the seat)

    private func join(_ team: L10TablesTeam) {
        guard !filled.contains(team.id), !unconfirmed.contains(team.id), gate.begin(team, mine: mine) else { return }
        guard !sample, let live else {
            sampleJoin(team)
            return
        }
        fresh.wrote()
        let stamp = fresh.stamp
        Task { @MainActor in
            // The gate stays closed until the seat is decided (settle has read /nearby and /my): no second request.
            defer { gate.end(team.id) }
            let result = await live.applyToNearbyTeam(id: team.id)
            guard fresh.isCurrent(stamp) else { return }
            // Refused: if the nearby list now shows the table full, someone took the last seat meanwhile.
            if case .rejected = result, case .loaded(let rows) = await live.nearbyTeams(),
               L10TablesAnswer.nowFull(teamID: team.id, rows: rows) {
                failed.remove(team.id)
                filled.insert(team.id)
                session.feel(.warning)
                await onReload?()
                return
            }
            await settle(L10TablesAnswer.afterApply(result), for: team)
        }
    }

    private func withdraw(_ team: L10TablesTeam) {
        guard gate.beginWithdraw(team.id, mine: mine) else { return }
        guard !sample, let live else {
            Task { @MainActor in
                defer { gate.end(team.id) }
                try? await Task.sleep(nanoseconds: 600_000_000)
                take(.cleared, for: team)
            }
            return
        }
        fresh.wrote()
        let stamp = fresh.stamp
        Task { @MainActor in
            defer { gate.end(team.id) }
            let result = await live.withdrawApplication(teamID: team.id)
            guard fresh.isCurrent(stamp) else { return }
            await settle(L10TablesAnswer.afterWithdraw(result), for: team)
        }
    }

    /// After every write: keep its answer as `local`, read the nearby list and /api/team/my again; /my decides.
    /// An unknown outcome (sent, answer lost) is decided by /my alone, never by a second tap.
    private func settle(_ answer: L10TablesAnswer, for team: L10TablesTeam) async {
        switch answer {
        case .asking: local[team.id] = .asking
        case .cleared: local[team.id] = L10TablesMine.none
        case .failed, .unconfirmed, .signedOut: break
        }
        await onReload?()
        let mineRead = await readMine(force: true)
        if case .unconfirmed = answer {
            let now = mine[team.id] ?? .none
            if !mineRead || now == .none { unconfirmed.insert(team.id) } else { unconfirmed.remove(team.id) }
            return
        }
        // The leader may have said yes while the withdrawal travelled: /api/team/my says so, not the button.
        if case .cleared = answer, mine[team.id] == .joined {
            failed.remove(team.id)
            return
        }
        take(answer, for: team)
    }

    private func take(_ answer: L10TablesAnswer, for team: L10TablesTeam) {
        switch answer {
        case .asking:
            failed.remove(team.id)
            unconfirmed.remove(team.id)
            withAnimation(seatMotion) { mine[team.id] = .asking }
            session.feel(.light)
        case .cleared:
            failed.remove(team.id)
            unconfirmed.remove(team.id)
            withAnimation(seatMotion) { mine[team.id] = nil }
        case .failed(let copy):
            // Nothing changes before an answer: the line says it did not go through, with the server's reason.
            failed.insert(team.id)
            failedText[team.id] = copy
            session.feel(.error)
        case .unconfirmed:
            unconfirmed.insert(team.id)
        case .signedOut:
            session.say(CheinCopy(zh: "请先登录", en: "Sign in first"), lang)
        }
    }

    private func leave(_ team: L10TablesTeam) {
        guard gate.beginLeave(team.id, mine: mine) else { return }
        let done = {
            withAnimation(seatMotion) { mine[team.id] = nil }
            local[team.id] = L10TablesMine.none
            members[team.id] = nil
            if mineTeam?.id == team.id { mineTeam = nil }
            focus = nil
            session.say(CheinCopy(zh: "已退出 · 票仍有效", en: "Left · your ticket stays valid"), lang)
        }
        guard !sample, let live else {
            done()
            gate.end(team.id)
            return
        }
        fresh.wrote()
        Task { @MainActor in
            defer { gate.end(team.id) }
            failed.remove(team.id)
            unconfirmed.remove(team.id)
            let result: L10TeamWriteResult = await live.leaveTeam(id: team.id)
            switch result {
            case .done:
                done()
                await onReload?()
            case .unknown:
                // The answer was lost: /api/team/my says whether I am still at this table.
                await onReload?()
                let read = await readMine(force: true)
                if read && mine[team.id] != .joined {
                    done()
                } else if read {
                    failed.insert(team.id); failedText[team.id] = nil
                    session.feel(.error)
                } else {
                    unconfirmed.insert(team.id)
                }
            case .signedOut:
                session.say(CheinCopy(zh: "请先登录", en: "Sign in first"), lang)
            case .rejected:
                // A refusal says its reason.
                failed.insert(team.id); failedText[team.id] = L10LiveCopy.writeFailure(result)
                session.feel(.error)
            case .notSent:
                failed.insert(team.id); failedText[team.id] = nil
                session.feel(.error)
            }
        }
    }

    private var seatMotion: Animation? { reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.8) }

    // MARK: what the server says

    private func seed() async {
        if seededState != state {
            seededState = state
            if sample, let first = teams.first {
                switch state {
                case "table":
                    focus = first
                case "asking":
                    mine[first.id] = .asking
                    focus = first
                case "refused":
                    mine[first.id] = .refused
                    focus = first
                case "failed":
                    failed.insert(first.id)
                    focus = first
                case "just-full":
                    if let second = teams.dropFirst().first {
                        filled.insert(second.id)
                        focus = second
                    }
                case "joined":
                    mine[first.id] = .joined
                    members[first.id] = L10TablesSample.members(for: first, withMe: true)
                    codes[first.id] = L10TablesSample.code
                    focus = first
                default:
                    break
                }
            }
        }
        await readMine()
    }

    /// A new account: drop everything this page knew, including requests in flight, and start again.
    private func checkAccount() -> Bool {
        let now = L10TablesAccount.current()
        defer { account = now; accountRead = true }
        guard accountRead, now != account else { return false }
        mine = [:]
        local = [:]
        members = [:]
        codes = [:]
        failed = []
        unconfirmed = []
        filled = []
        mineTeam = nil
        openedMine = false
        focus = nil
        gate = L10TablesGate()
        fresh.wrote()
        onAccountChange?()
        return true
    }

    /// The leader's answer comes from /api/team/my: wait → asking, ok/lead → joined (colour), bad → refused.
    /// Returns whether /my answered. An answer that started before the last write is dropped.
    @discardableResult
    private func readMine(force: Bool = false) async -> Bool {
        if checkAccount() {
            await onReload?()
        }
        guard !sample, let live else { return false }
        let stamp = fresh.stamp
        let rows: [L10TeamRowData]
        switch await live.myTeams() {
        case .loaded(let value): rows = value
        case .empty: rows = []
        case .failed, .loading: return false
        }
        guard force || fresh.isCurrent(stamp) else { return false }
        if let lead = L10TablesAnswer.leading(rows) {
            onLeading?(lead.id)
            return true
        }
        var next: [Int: L10TablesMine] = [:]
        for team in teams {
            let state = L10TablesAnswer.mine(teamID: team.id, rows: rows, local: local[team.id], applied: team.applied)
            if state != .none { next[team.id] = state }
        }
        // /my answered for these tables: its answer replaces my own last write.
        for row in rows { local[row.id] = nil }
        // The team I am in may not be nearby any more (full, or farther away): build its table from /my and /info.
        var joinedTeam: L10TablesTeam?
        if let row = rows.first(where: { $0.group == .ok }) {
            next[row.id] = .joined
            if !teams.contains(where: { $0.id == row.id }) {
                joinedTeam = L10TablesTeam(id: row.id, title: row.title, leader: mineTeam?.leader ?? "",
                                           taken: max(0, (row.joinedCount ?? 1) - 1), size: row.maxMembers ?? L10TeamLimits.maxMembers)
            }
        }
        for id in next.keys where next[id] == .joined {
            guard case .loaded(let detail) = await live.team(id: id) else { continue }
            members[id] = detail.members.sorted { $0.captain && !$1.captain }
                .map { (member: L10TeamMemberData) -> L10TablesMember in
                    // /info: the member's picture once I am in (zzz-pickup-teams.js MATES); 城瘾玩家 without a name.
                    L10TablesMember(name: L10LiveCopy.person(member.name).text(lang), picture: member.avatar?.absoluteString,
                                    isMe: member.isMe)
                }
            codes[id] = detail.inviteCode
            if joinedTeam?.id == id {
                joinedTeam?.leader = detail.members.first(where: { $0.captain })?.name ?? ""
                if let size = detail.maxMembers { joinedTeam?.size = L10TablesLayout.clamp(size) }
            }
        }
        guard force || fresh.isCurrent(stamp) else { return false }
        mineTeam = joinedTeam
        let yes = next.contains { mine[$0.key] == .asking && $0.value == .joined }
        let no = next.contains { mine[$0.key] == .asking && $0.value == .refused }
        withAnimation(seatMotion) { mine = next }
        if yes { session.feel(.success) }
        if no { session.feel(.warning) }
        // Opening the page again: when the server says I am in a team, the page opens on it.
        if !openedMine, focus == nil, let table = myTable {
            openedMine = true
            focus = table
        }
        return true
    }

    /// While a request is with a leader, ask the server again every 15 seconds (live only).
    private func poll() async {
        guard !sample, live != nil, !waitingKey.isEmpty else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled else { return }
            await readMine()
        }
    }

    /// Review host only: the sample leader answers after a moment; 就两个人 says no.
    private func sampleJoin(_ team: L10TablesTeam) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            if L10TablesSample.takenMeanwhile(team.id) {
                filled.insert(team.id)
                session.feel(.warning)
                gate.end(team.id)
                return
            }
            take(.asking, for: team)
            gate.end(team.id)
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard mine[team.id] == .asking else { return }
            if L10TablesSample.refuses(team.id) {
                withAnimation(seatMotion) { mine[team.id] = .refused }
                session.feel(.warning)
            } else {
                members[team.id] = L10TablesSample.members(for: team, withMe: true)
                codes[team.id] = L10TablesSample.code
                withAnimation(seatMotion) { mine[team.id] = .joined }
                session.feel(.success)
            }
        }
    }
}

// MARK: - one table in the middle

private enum L10TablesFocusSheet: String, Identifiable {
    case safety, share
    var id: String { rawValue }
}

private struct L10TablesFocus: View {
    let team: L10TablesTeam
    let mine: L10TablesMine
    let members: [L10TablesMember]
    let code: String?
    let busy: Bool
    /// The last request did not go through.
    let failed: Bool
    /// Why, when the server said so.
    let failedText: CheinCopy?
    /// Sent, but neither the write nor /api/team/my said what happened.
    let unconfirmed: Bool
    /// Someone took the last seat meanwhile.
    let justFull: Bool
    let sample: Bool
    let verified: Bool
    /// 群聊 is there only where it opens the team's real chat (always on the sample pages).
    let chatOffered: Bool
    /// The conversation id is being asked for: 群聊 shows progress and takes no tap.
    let chatBusy: Bool
    /// 群聊 did not open: one short line.
    let chatNotice: CheinCopy?
    let act: (L10TablesAction) -> Void

    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L10Session
    @State private var sheet: L10TablesFocusSheet?
    @State private var leaveAsked = false
    @State private var verifyAsked = false

    var body: some View {
        ViewThatFits(in: .vertical) {
            column(fill: true)
            ScrollView { column(fill: false) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { act(.close) } label: { Image(systemName: "xmark") }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { sheet = .safety } label: { Label(CheinCopy(zh: "安全提示", en: "Safety").text(lang), systemImage: "lock") }
                    // Live: hidden until the report page takes a team (it reads only `memberID`).
                    if sample {
                        Button { act(.report) } label: { Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble") }
                    }
                    if mine == .joined {
                        Button(role: .destructive) { leaveAsked = true } label: {
                            Label(L10TablesWords.leave.text(lang), systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .disabled(busy)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
            }
        }
        .sheet(item: $sheet) { item in
            Group {
                switch item {
                case .safety: L10PickupSafetySheet { sheet = nil }
                case .share: L10PickupShareSheet(code: code ?? "") { sheet = nil }
                }
            }
            .environmentObject(session)
        }
        .alert(CheinCopy(zh: "退出队伍？", en: "Leave team?").text(lang), isPresented: $leaveAsked) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "退出", en: "Leave").text(lang), role: .destructive) { act(.leave) }
        } message: {
            Text(L10TablesWords.ticketValid.text(lang))
        }
        .alert(CheinCopy(zh: "先完成实名认证", en: "Verify your ID first").text(lang), isPresented: $verifyAsked) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "去认证", en: "Verify").text(lang)) { act(.verify) }
        } message: {
            Text(CheinCopy(zh: "加入公开队伍需完成实名认证", en: "Joining a public team requires ID verification").text(lang))
        }
        .onChange(of: mine) { _, now in
            AccessibilityNotification.Announcement(headline(now).text(lang)).post()
        }
        .onChange(of: justFull) { _, now in
            if now { AccessibilityNotification.Announcement(L10TablesWords.full.text(lang)).post() }
        }
        .onChange(of: failed) { _, now in
            if now { AccessibilityNotification.Announcement(L10TablesWords.failed.text(lang)).post() }
        }
        .onChange(of: unconfirmed) { _, now in
            if now { AccessibilityNotification.Announcement(L10TablesWords.unconfirmed.text(lang)).post() }
        }
        .onChange(of: chatNotice) { _, now in
            if let now { AccessibilityNotification.Announcement(now.text(lang)).post() }
        }
    }

    private func column(fill: Bool) -> some View {
        VStack(spacing: 0) {
            if fill { Spacer(minLength: 12) }
            L10TablesTableView(size: team.size, seats: team.seats(mine: justFull ? .none : mine, members: members), center: .title(team.title),
                               big: true, lit: mine == .joined && !justFull, myPicture: sample ? L10Faces.me : nil)
                .opacity(justFull ? 0.42 : 1)
            if fill { Spacer(minLength: 24) } else { Color.clear.frame(height: 24) }
            VStack(spacing: 4) {
                Text(headline(mine).text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(line.text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.64))
                    .multilineTextAlignment(.center)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 18)
            if let chatNotice, mine == .joined, !justFull {
                Text(chatNotice.text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 10)
            } else if (failed || unconfirmed) && !justFull && mine != .refused {
                Text((unconfirmed ? L10TablesWords.unconfirmed : (failedText ?? L10TablesWords.failed)).text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 10)
            } else if mine == .none, let refusal = team.refusal {
                // A greyed 加入 always says why.
                Text(refusal.text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 10)
            }
            actions
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private func headline(_ state: L10TablesMine) -> CheinCopy {
        if justFull { return L10TablesWords.full }
        switch state {
        case .joined: return L10TablesWords.joined
        case .asking: return L10TablesWords.pending
        case .refused: return L10TablesWords.refused
        case .none:
            // An unknown count is never a number: the table's name instead of 剩余 N 位.
            return team.countKnown ? L10TablesWords.missing(team.missing) : CheinCopy(zh: team.title, en: team.title)
        }
    }

    /// 队长 X · 剩余 N 位 (joined: counted from /api/team/info, where I am one of the members) or · distance.
    private var line: CheinCopy {
        let leads = L10TablesWords.leads(team.leader)
        switch mine {
        case .joined:
            let rest = L10TablesWords.missing(team.spotsLeft(mine: .joined, members: members))
            return team.leader.isEmpty ? rest : CheinCopy(zh: "\(leads.zh) · \(rest.zh)", en: "\(leads.en) · \(rest.en)")
        case .refused, .asking, .none:
            guard let distance = team.distance else { return leads }
            return CheinCopy(zh: "\(leads.zh) · \(distance)", en: "\(leads.en) · \(distance)")
        }
    }

    @ViewBuilder private var actions: some View {
        if justFull {
            Button { act(.close) } label: { Text(L10TablesWords.back.text(lang)) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        } else if unconfirmed && mine != .joined {
            VStack(spacing: 4) {
                Button { act(.refresh) } label: { Text(L10TablesWords.refresh.text(lang)) }
                    .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                Button {} label: { Text(mine == .asking ? L10TablesWords.withdraw.text(lang) : CheinCopy(zh: "加入", en: "Join").text(lang)) }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(true)
            }
        } else {
            mineActions
        }
    }

    @ViewBuilder private var mineActions: some View {
        switch mine {
        case .joined:
            if unconfirmed {
                Button { act(.refresh) } label: { Text(L10TablesWords.refresh.text(lang)) }
                    .buttonStyle(CheinButtonStyle(.text))
                    .frame(minHeight: CheinHit.minimum)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { chat; share }
                VStack(spacing: 9) { chat; share }
            }
        case .asking:
            Button { act(.withdraw) } label: { busyLabel(L10TablesWords.withdraw) }
                .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                .disabled(busy)
        case .refused:
            Button { act(.close) } label: { Text(L10TablesWords.back.text(lang)) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        case .none:
            Button {
                if verified { act(.join) } else { verifyAsked = true }
            } label: { busyLabel(CheinCopy(zh: "加入", en: "Join")) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(busy || !team.askable)
        }
    }

    @ViewBuilder private var chat: some View {
        if chatOffered {
            Button { act(.chat) } label: {
                if chatBusy {
                    ProgressView()
                        .accessibilityLabel(Text(L10TablesWords.chatOpening.text(lang)))
                } else {
                    Label(L10TablesWords.chat.text(lang), systemImage: "bubble.left")
                }
            }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
            .disabled(chatBusy)
        }
    }

    /// 邀请好友: the join code or its QR picture, only when the server gave a code.
    @ViewBuilder private var share: some View {
        if code != nil {
            Button { sheet = .share } label: {
                Label(L10TablesWords.invite.text(lang), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        }
    }

    @ViewBuilder private func busyLabel(_ title: CheinCopy) -> some View {
        if busy {
            ProgressView()
                .accessibilityLabel(Text(CheinCopy(zh: "正在发送", en: "Sending").text(lang)))
        } else {
            Text(title.text(lang))
        }
    }
}

// MARK: - zoom from the table (iOS 18), a plain cover otherwise

extension View {
    /// A full-screen cover on iOS; the package also builds for macOS, where it is a sheet.
    @ViewBuilder func l10TablesCover<Item: Identifiable, Cover: View>(item: Binding<Item?>,
                                                                       @ViewBuilder content: @escaping (Item) -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        sheet(item: item, content: content)
        #endif
    }

    @ViewBuilder func l10TablesZoomSource(_ id: Int, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder func l10TablesZoom(_ id: Int, in namespace: Namespace.ID, enabled: Bool) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *), enabled {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

// MARK: - review host samples (names, numbers and distances are samples; never in a release build)

enum L10TablesSample {
    static let code = "7K3Q9M"

    static func teams(_ lang: CheinLang, allFull: Bool = false) -> [L10TablesTeam] {
        #if DEBUG
        let rows: [(Int, CheinCopy, CheinCopy, Int, Int, Double)] = [
            (1, CheinCopy(zh: "慢慢走拍照队", en: "Slow photo walk"), CheinCopy(zh: "小鹿", en: "Xiaolu"), 2, 4, 320),
            (2, CheinCopy(zh: "冲榜小分队", en: "Leaderboard squad"), CheinCopy(zh: "Leo", en: "Leo"), 3, 4, 450),
            (3, CheinCopy(zh: "下班顺路组", en: "After-work crew"), CheinCopy(zh: "豆豆", en: "Doudou"), 2, 3, 600),
            (4, CheinCopy(zh: "就两个人", en: "Just two"), CheinCopy(zh: "阿哲", en: "Azhe"), 1, 2, 780),
            (5, CheinCopy(zh: "老码头集合", en: "Old Dock meetup"), CheinCopy(zh: "Momo", en: "Momo"), 4, 4, 820)
        ]
        return rows.map { row in
            L10TablesTeam(id: row.0, title: row.1.text(lang), leader: row.2.text(lang), taken: allFull ? row.4 : row.3,
                          size: row.4, distance: L10LiveCopy.distance(row.5, lang: lang))
        }
        #else
        return []
        #endif
    }

    static func refuses(_ teamID: Int) -> Bool { teamID == 4 }
    /// 冲榜小分队: someone else takes the last seat while my request travels.
    static func takenMeanwhile(_ teamID: Int) -> Bool { teamID == 2 }

    /// The members /api/team/info would list; with me among them once I am in.
    static func members(for team: L10TablesTeam, withMe: Bool = false) -> [L10TablesMember] {
        #if DEBUG
        let names = [team.leader, "林夏", "阿哲"]
        let others = (0..<min(team.taken, team.size - (withMe ? 1 : 0))).map {
            L10TablesMember(name: names[$0 % names.count], picture: L10Faces.all[$0 % 3])
        }
        return withMe ? others + [L10TablesMember(name: "我", picture: L10Faces.me, isMe: true)] : others
        #else
        return []
        #endif
    }
}

// MARK: - Previews (the round-5 states; the older ones are in L10PickupTeams.swift)

#Preview("pickup-teams table") { L10TeamsRoot(pageID: "pickup-teams", state: "table") }
#Preview("pickup-teams asking") { L10TeamsRoot(pageID: "pickup-teams", state: "asking") }
#Preview("pickup-teams refused") { L10TeamsRoot(pageID: "pickup-teams", state: "refused") }
#Preview("pickup-teams start") { L10TeamsRoot(pageID: "pickup-teams", state: "start") }
#Preview("pickup-teams code") { L10TeamsRoot(pageID: "pickup-teams", state: "code") }
#Preview("pickup-teams wrong-code") { L10TeamsRoot(pageID: "pickup-teams", state: "wrong-code") }
#Preview("pickup-teams empty") { L10TeamsRoot(pageID: "pickup-teams", state: "empty") }
#Preview("pickup-teams loading") { L10TeamsRoot(pageID: "pickup-teams", state: "loading") }
#Preview("pickup-teams failed") { L10TeamsRoot(pageID: "pickup-teams", state: "failed") }
#Preview("pickup-teams just-full") { L10TeamsRoot(pageID: "pickup-teams", state: "just-full") }
