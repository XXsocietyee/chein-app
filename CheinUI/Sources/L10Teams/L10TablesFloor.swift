import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - pickup-teams · the floor of tables and one table in the middle (spec r5-phones.html #tm, phone 1)
//
// Tables stand in two columns, the right one a little lower (one column at the accessibility sizes). Tapping a table
// brings it to the middle in a full-screen cover: system close leading, ⋯ menu trailing, zoom from the table on
// iOS 18 (a plain cover when Reduce Motion is on or the system is older). 加入 sends the request; my seat stays
// black and white until the server says yes.

enum L10TablesAction: Equatable {
    case join, withdraw, close, chat, report, leave, verify
}

struct L10TablesFloor: View {
    let teams: [L10TablesTeam]
    var subtitle: CheinCopy? = nil
    let live: L10TeamsData?
    /// Prototype host without a live source: the sample leader answers after a moment.
    let sample: Bool
    /// Review state: table / asking / refused / joined open the first table.
    var state: String = "normal"
    /// False only when the page knows I am not verified (sample `unverified`). Live, the server says it on 加入.
    var verified = true
    /// The first read of /api/team/nearby is still running: empty tables stand in.
    var loading = false
    let onStart: () -> Void
    /// The server says I lead a team: the page shows that team instead of the floor.
    var onLeading: ((Int) -> Void)? = nil

    @EnvironmentObject private var session: L10Session
    @Environment(\.l10Router) private var router
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var mine: [Int: L10TablesMine] = [:]
    @State private var members: [Int: [L10TablesMember]] = [:]
    @State private var codes: [Int: String] = [:]
    @State private var gate = L10TablesGate()
    /// The last request to this table did not go through: 没成，再试一次 above the button, nothing else changes.
    @State private var failed: Set<Int> = []
    /// Someone took the last seat while my request travelled: 刚刚满了, the table is dim on the floor.
    @State private var filled: Set<Int> = []
    /// The team /api/team/my says I am in (it may not be in the nearby list).
    @State private var mineTeam: L10TablesTeam?
    @State private var openedMine = false
    @State private var focus: L10TablesTeam?
    @State private var seededState: String?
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
    private var allFull: Bool { !floor.isEmpty && floor.allSatisfy(\.full) }
    /// The table I sit at (server yes), if any: the floor button opens it.
    private var myTable: L10TablesTeam? {
        if let id = mine.first(where: { $0.value == .joined })?.key { return floor.first { $0.id == id } ?? mineTeam }
        return mineTeam
    }
    private var twoColumns: Bool { !typeSize.isAccessibilitySize }
    /// Changes while a request is with a leader: the live page asks the server again now and then.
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
                    Text(CheinCopy(zh: "都满了，可以自己发起一队", en: "All full — start your own").text(lang))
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
        .safeAreaInset(edge: .bottom) { startButton }
        .l10TablesCover(item: $focus) { team in cover(team) }
        .task(id: state) { await seed() }
        .task(id: waitingKey) { await poll() }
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
        .accessibilityLabel(Text(CheinCopy(zh: "正在找附近的桌子", en: "Looking for tables nearby").text(lang)))
    }

    private var empty: some View {
        VStack(spacing: 6) {
            L10TablesTableView(size: 4, seats: Array(repeating: .free, count: 4), center: .blank, big: true)
                .opacity(0.4)
                .padding(.bottom, 18)
            Text(CheinCopy(zh: "附近还没有队伍", en: "No teams nearby yet").text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
            Text(CheinCopy(zh: "自己发起一队，附近的人能看到", en: "Start one — people nearby will see it").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(Color.white.opacity(0.64))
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
                        .font(.chein(.footnote))
                        .foregroundStyle(Color.white.opacity(0.64))
                } else if let distance = team.distance {
                    Text(verbatim: distance)
                        .font(.chein(.footnote))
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
                    Label(CheinCopy(zh: "发起一队", en: "Start a team").text(lang), systemImage: "plus")
                }
                .buttonStyle(CheinButtonStyle(allFull || (floor.isEmpty && !loading) ? .primary : .secondary, fullWidth: true))
                .disabled(loading)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func open(_ team: L10TablesTeam) {
        guard !team.full else { return }
        if let other = mine.first(where: { $0.key != team.id && $0.value.seated }) {
            let leader = teams.first(where: { $0.id == other.key })?.leader ?? ""
            session.say(other.value == .joined
                        ? CheinCopy(zh: "你已经在一支队伍里了", en: "You're already on a team")
                        : L10TablesWords.waiting(leader), lang)
            return
        }
        focus = team
    }

    // MARK: one table in the middle

    private func cover(_ team: L10TablesTeam) -> some View {
        NavigationStack {
            L10TablesFocus(team: floor.first { $0.id == team.id } ?? team, mine: mine[team.id] ?? .none, members: members[team.id] ?? [],
                           code: codes[team.id], busy: gate.sending == team.id, failed: failed.contains(team.id),
                           justFull: filled.contains(team.id), sample: sample, verified: verified) { action in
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
        switch action {
        case .close:
            if filled.contains(team.id) || mine[team.id] == .refused { failed.remove(team.id) }
            focus = nil
        case .join: join(team)
        case .withdraw: withdraw(team)
        case .leave: leave(team)
        case .chat:
            focus = nil
            router.to("channel-chat", params: ["name": team.title])
        case .report:
            focus = nil
            router.to("report")
        case .verify:
            focus = nil
            router.to("verify")
        }
    }

    // MARK: requests (one at a time, never to a full table)

    private func join(_ team: L10TablesTeam) {
        guard !filled.contains(team.id), gate.begin(team, mine: mine) else { return }
        guard !sample, let live else {
            sampleJoin(team)
            return
        }
        Task { @MainActor in
            let result = await live.applyToNearbyTeam(id: team.id)
            // Refused: if the nearby list now shows the table full, someone took the last seat meanwhile.
            if case .rejected = result, case .loaded(let rows) = await live.nearbyTeams(),
               L10TablesAnswer.nowFull(teamID: team.id, rows: rows) {
                gate.end()
                failed.remove(team.id)
                filled.insert(team.id)
                session.feel(.warning)
                return
            }
            gate.end()
            take(L10TablesAnswer.afterApply(result), for: team)
        }
    }

    private func withdraw(_ team: L10TablesTeam) {
        guard gate.beginWithdraw(team.id, mine: mine) else { return }
        guard !sample, let live else {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 600_000_000)
                gate.end()
                take(.cleared, for: team)
            }
            return
        }
        Task { @MainActor in
            let result = await live.withdrawApplication(teamID: team.id)
            gate.end()
            // The leader may have said yes while the withdrawal travelled: /api/team/my decides.
            await readMine()
            if mine[team.id] == .joined {
                failed.remove(team.id)
                session.say(CheinCopy(zh: "\(team.leader)已经同意了", en: "\(team.leader) already said yes"), lang)
                return
            }
            take(L10TablesAnswer.afterWithdraw(result), for: team)
        }
    }

    private func take(_ answer: L10TablesAnswer, for team: L10TablesTeam) {
        switch answer {
        case .asking:
            failed.remove(team.id)
            withAnimation(seatMotion) { mine[team.id] = .asking }
            session.feel(.light)
        case .cleared:
            failed.remove(team.id)
            withAnimation(seatMotion) { mine[team.id] = nil }
        case .failed:
            // Nothing changes before an answer: the line says it did not go through.
            failed.insert(team.id)
            session.feel(.error)
        case .signedOut:
            session.say(CheinCopy(zh: "登录后再操作", en: "Sign in to continue"), lang)
        }
    }

    private func leave(_ team: L10TablesTeam) {
        let done = {
            withAnimation(seatMotion) { mine[team.id] = nil }
            members[team.id] = nil
            focus = nil
            session.say(CheinCopy(zh: "已退出 · 票还有效", en: "You left · your ticket stays valid"), lang)
        }
        guard !sample, let live else {
            done()
            return
        }
        Task { @MainActor in
            let result = await live.leaveTeam(id: team.id)
            if result == .done { done() } else { session.say(L10LiveCopy.writeFailure(result), lang) }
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
                    members[first.id] = L10TablesSample.members(for: first)
                    codes[first.id] = L10TablesSample.code
                    focus = first
                default:
                    break
                }
            }
        }
        await readMine()
    }

    /// The leader's answer comes from /api/team/my: wait → asking, ok → joined (colour), bad → refused.
    private func readMine() async {
        guard !sample, let live else { return }
        let rows: [L10TeamRowData]
        switch await live.myTeams() {
        case .loaded(let value): rows = value
        case .empty: rows = []
        case .failed, .loading: return
        }
        if let lead = L10TablesAnswer.leading(rows) {
            onLeading?(lead.id)
            return
        }
        var next: [Int: L10TablesMine] = [:]
        for team in teams {
            let state = L10TablesAnswer.mine(teamID: team.id, rows: rows, applied: team.applied)
            if state != .none { next[team.id] = state }
        }
        // The team I am in may not be nearby any more: build its table from /my and /info.
        if let row = rows.first(where: { $0.group == .ok }) {
            next[row.id] = .joined
            if !teams.contains(where: { $0.id == row.id }) {
                var leader = mineTeam?.leader ?? ""
                if leader.isEmpty, case .loaded(let detail) = await live.team(id: row.id) {
                    leader = detail.members.first(where: \.captain)?.name ?? ""
                }
                mineTeam = L10TablesTeam(id: row.id, title: row.title, leader: leader, taken: max(0, (row.joinedCount ?? 1) - 1),
                                         size: row.maxMembers ?? L10TeamLimits.maxMembers)
            }
        } else {
            mineTeam = nil
        }
        for id in next.keys where next[id] == .joined && members[id] == nil {
            if case .loaded(let detail) = await live.team(id: id) {
                members[id] = detail.members.sorted { $0.captain && !$1.captain }.map { L10TablesMember(name: $0.name) }
                codes[id] = detail.inviteCode
            }
        }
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
            gate.end()
            if L10TablesSample.takenMeanwhile(team.id) {
                filled.insert(team.id)
                session.feel(.warning)
                return
            }
            take(.asking, for: team)
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard mine[team.id] == .asking else { return }
            if L10TablesSample.refuses(team.id) {
                withAnimation(seatMotion) { mine[team.id] = .refused }
                session.feel(.warning)
            } else {
                members[team.id] = L10TablesSample.members(for: team)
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
    /// Someone took the last seat meanwhile.
    let justFull: Bool
    let sample: Bool
    let verified: Bool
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
                    Button { act(.report) } label: { Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble") }
                    if mine == .joined {
                        Button(role: .destructive) { leaveAsked = true } label: {
                            Label(CheinCopy(zh: "退出这一队", en: "Leave this team").text(lang), systemImage: "rectangle.portrait.and.arrow.right")
                        }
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
        .alert(CheinCopy(zh: "退出这支队伍？", en: "Leave this team?").text(lang), isPresented: $leaveAsked) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "退出", en: "Leave").text(lang), role: .destructive) { act(.leave) }
        } message: {
            Text(CheinCopy(zh: "退队不会同步退票，你的票仍然有效。", en: "Leaving doesn't refund your ticket; it stays valid.").text(lang))
        }
        .alert(CheinCopy(zh: "先完成实名认证", en: "Verify your ID first").text(lang), isPresented: $verifyAsked) {
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            Button(CheinCopy(zh: "去认证", en: "Verify").text(lang)) { act(.verify) }
        } message: {
            Text(CheinCopy(zh: "加入陌生人的队伍前，需要完成一次认证。好友给的加入码不用认证。",
                           en: "Verify once before joining a stranger's team. A friend's join code needs no verification.").text(lang))
        }
        .onChange(of: mine) { _, now in
            AccessibilityNotification.Announcement(headline(now).text(lang)).post()
        }
        .onChange(of: justFull) { _, now in
            if now { AccessibilityNotification.Announcement(L10TablesWords.justFull.text(lang)).post() }
        }
        .onChange(of: failed) { _, now in
            if now { AccessibilityNotification.Announcement(L10TablesWords.failed.text(lang)).post() }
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
            if failed && !justFull && (mine == .none || mine == .asking) {
                Text(L10TablesWords.failed.text(lang))
                    .font(.chein(.subhead, weight: .medium))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 10)
            }
            actions
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private func headline(_ state: L10TablesMine) -> CheinCopy {
        if justFull { return L10TablesWords.justFull }
        switch state {
        case .joined: return L10TablesWords.joined
        case .asking: return L10TablesWords.waiting(team.leader)
        case .refused: return L10TablesWords.refused
        case .none: return L10TablesWords.missing(team.missing)
        }
    }

    private var line: CheinCopy {
        let leads = L10TablesWords.leads(team.leader)
        switch mine {
        case .joined:
            let rest = L10TablesWords.missing(team.missing - 1)
            return CheinCopy(zh: "\(leads.zh) · \(rest.zh)", en: "\(leads.en) · \(rest.en)")
        case .refused:
            return L10TablesWords.elsewhere
        case .asking, .none:
            if justFull { return L10TablesWords.elsewhere }
            guard let distance = team.distance else { return leads }
            return CheinCopy(zh: "\(leads.zh) · \(distance)", en: "\(leads.en) · \(distance)")
        }
    }

    @ViewBuilder private var actions: some View {
        if justFull {
            Button { act(.close) } label: { Text(CheinCopy(zh: "回到桌子", en: "Back to the tables").text(lang)) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        } else {
            mineActions
        }
    }

    @ViewBuilder private var mineActions: some View {
        switch mine {
        case .joined:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { chat; share }
                VStack(spacing: 9) { chat; share }
            }
        case .asking:
            Button { act(.withdraw) } label: { busyLabel(CheinCopy(zh: "不等了", en: "Stop waiting")) }
                .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                .disabled(busy)
        case .refused:
            Button { act(.close) } label: { Text(CheinCopy(zh: "回到桌子", en: "Back to the tables").text(lang)) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        case .none:
            Button {
                if verified { act(.join) } else { verifyAsked = true }
            } label: { busyLabel(CheinCopy(zh: "加入", en: "Join")) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(busy || !team.askable)
        }
    }

    private var chat: some View {
        Button { act(.chat) } label: {
            Label(CheinCopy(zh: "群聊", en: "Group chat").text(lang), systemImage: "bubble.left")
        }
        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
    }

    /// 叫朋友: the join code or its QR picture, only when the server gave a code.
    @ViewBuilder private var share: some View {
        if code != nil {
            Button { sheet = .share } label: {
                Label(CheinCopy(zh: "叫朋友", en: "Invite friends").text(lang), systemImage: "square.and.arrow.up")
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
                          size: row.4, distance: L10LiveCopy.distance(row.5))
        }
        #else
        return []
        #endif
    }

    static func refuses(_ teamID: Int) -> Bool { teamID == 4 }
    /// 冲榜小分队: someone else takes the last seat while my request travels.
    static func takenMeanwhile(_ teamID: Int) -> Bool { teamID == 2 }

    static func members(for team: L10TablesTeam) -> [L10TablesMember] {
        #if DEBUG
        let names = [team.leader, "林夏", "阿哲"]
        return (0..<team.taken).map { L10TablesMember(name: names[$0 % names.count], picture: L10Faces.all[$0 % 3]) }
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
