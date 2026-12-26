import SwiftUI
import CheinDesign
import CheinRoute

// 主题详情 (topic-detail) player actions on a live topic: 收藏, 场次 → 票种 → 报名, 组队.
// The look is the page's sample (Topics.swift `dockButtons`, `L17SessionSheet.sampleBody`, `teamRow`), with real data
// and neutral colours. Topics.swift only hooks these in. The app implements `L17TopicActionsData` on its live L17
// provider; without it (previews, US build, DEBUG `@live` samples) every control here stays hidden.

// MARK: - Provider

/// The server's 收藏 state of one topic for the signed-in player.
public enum L17FavRead: Sendable, Equatable {
    case liked(Bool)
    case signedOut
    case failed
}

/// The answer to one 收藏 write.
public enum L17FavWrite: Sendable, Equatable {
    /// The server answered; the state it now has.
    case saved(Bool)
    /// The server said no. Our own text is shown, never the server's.
    case refused
    /// No answer: the state was read again (nil when that read failed too).
    case unconfirmed(Bool?)
    case signedOut
}

/// Why a session or a ticket cannot be picked.
public enum L17PickBlock: String, Sendable, Equatable {
    case ended
    case soldOut
    case notOnSale
    /// A paid ticket while the app takes no payment (no payment change here).
    case paidClosed
}

/// One session (an activity of the topic).
public struct L17LiveSession: Sendable, Identifiable, Equatable {
    public let id: Int
    public let name: String
    /// Start – end at the place, as the page shows ticket times.
    public let time: String
    public let place: String
    /// Known before its tickets are read (ended); nil otherwise.
    public let block: L17PickBlock?

    public init(id: Int, name: String, time: String, place: String, block: L17PickBlock?) {
        self.id = id
        self.name = name
        self.time = time
        self.place = place
        self.block = block
    }
}

/// One ticket type of a session.
public struct L17LiveSessionTicket: Sendable, Identifiable, Equatable {
    public let id: Int
    public let name: String
    /// Yuan, rounded up; nil when the server sent no price.
    public let price: Int?
    public let time: String
    public let remaining: Int?
    public let block: L17PickBlock?

    public init(id: Int, name: String, price: Int?, time: String, remaining: Int?, block: L17PickBlock?) {
        self.id = id
        self.name = name
        self.price = price
        self.time = time
        self.remaining = remaining
        self.block = block
    }
}

/// The tickets read of one session.
public enum L17SessionTicketsRead: Sendable, Equatable {
    case tickets([L17LiveSessionTicket])
    /// Only club members may sign up for this session.
    case clubOnly
    /// The host cancelled this session.
    case cancelled
    case failed
}

/// One open team of the topic.
public struct L17LiveTeam: Sendable, Identifiable, Equatable {
    public let id: Int
    public let title: String
    /// Start (at the place) · meeting point; either may be missing.
    public let line: String
    public let joined: Int
    /// 0 when the server sent no size.
    public let size: Int
    /// The viewer leads or belongs to this team.
    public let mine: Bool

    public init(id: Int, title: String, line: String, joined: Int, size: Int, mine: Bool = false) {
        self.mine = mine
        self.id = id
        self.title = title
        self.line = line
        self.joined = joined
        self.size = size
    }
}

/// The teams read of one topic.
public enum L17TeamsRead: Sendable, Equatable {
    /// `opens`: this player may ask to join a team (signed up for the topic).
    case teams([L17LiveTeam], opens: Bool)
    case signedOut
    case failed
}

@MainActor
public protocol L17TopicActionsData: AnyObject {
    /// True when 收藏 can reach the server for this topic (China host, reviewed route, guests too: they sign in).
    func l17FavoriteOffered(topicID: Int) -> Bool
    func l17FavoriteRead(topicID: Int) async -> L17FavRead
    func l17FavoriteWrite(topicID: Int, liked: Bool) async -> L17FavWrite
    /// The topic's sessions, from the topic read (read again when there is none yet).
    func l17Sessions(topicID: Int) async -> CheinLoad<[L17LiveSession]>
    func l17SessionTickets(topicID: Int, sessionID: Int) async -> L17SessionTicketsRead
    /// The app's existing sign-up page for the session last read, with the ticket chosen; nil when there is none.
    func l17SignUpPage(sessionID: Int, ticketID: Int) -> AnyView?
    /// True when the teams read can reach the server (China host, reviewed route) and the topic has a stop to search from.
    func l17TeamsOffered(topicID: Int) -> Bool
    func l17Teams(topicID: Int) async -> L17TeamsRead
}

@MainActor
enum L17TopicActions {
    /// The live provider when it also serves these actions. A DEBUG `@live` sample does not: the controls stay hidden.
    static var provider: L17TopicActionsData? { L17Live.provider as? L17TopicActionsData }
    static var accountKey: String? { L17Live.provider?.l17AccountKey }
    static var signedIn: Bool { L17Live.provider?.l17SignedIn ?? false }
}

// MARK: - Rules (no drawing; unit-tested)

enum L17TopicActionRules {
    /// The first reason that applies: ended, then sold out, then not on sale, then payment.
    static func block(ended: Bool, soldOut: Bool, notOnSale: Bool, paidClosed: Bool) -> L17PickBlock? {
        if ended { return .ended }
        if soldOut { return .soldOut }
        if notOnSale { return .notOnSale }
        if paidClosed { return .paidClosed }
        return nil
    }

    /// A session's own reason, else what its tickets say: none open, or all sold out.
    static func sessionBlock(_ session: L17LiveSession, tickets: [L17LiveSessionTicket]?) -> L17PickBlock? {
        if let own = session.block { return own }
        guard let tickets else { return nil }
        if tickets.isEmpty { return .notOnSale }
        if tickets.allSatisfy({ $0.block == .soldOut }) { return .soldOut }
        if tickets.allSatisfy({ $0.block == .ended }) { return .ended }
        return nil
    }

    static func reason(_ block: L17PickBlock) -> CheinCopy {
        switch block {
        case .ended: return L17Copy("已结束", "Ended")
        case .soldOut: return L17Copy("已售罄", "Sold out")
        case .notOnSale: return L17Copy("暂未开售", "Not on sale yet")
        case .paidClosed: return L17Copy("暂不支持在线支付", "Online payment unavailable")
        }
    }

    /// The ticket picked first: the kept one when it is still pickable, else the first pickable one.
    static func pick(_ tickets: [L17LiveSessionTicket], keeping kept: Int?) -> Int? {
        if let kept, tickets.contains(where: { $0.id == kept && $0.block == nil }) { return kept }
        return tickets.first(where: { $0.block == nil })?.id
    }

    /// A late answer is shown only for the topic and the account that asked.
    static func current(asked: (topic: Int, account: String?), now: (topic: Int, account: String?)) -> Bool {
        asked.topic == now.topic && asked.account == now.account
    }

    /// The viewer's own team and teams with a free place, at most five.
    static func openTeams(_ rows: [L17LiveTeam]) -> [L17LiveTeam] {
        Array(rows.filter { $0.mine || $0.size == 0 || $0.joined < $0.size }.prefix(5))
    }

    static func teamLink(_ team: L17LiveTeam, opens: Bool) -> L17TeamLink? {
        if team.mine { return .team(team.id) }
        return opens ? .pickup : nil
    }

    static func missing(_ team: L17LiveTeam) -> Int { team.size > team.joined ? team.size - team.joined : 0 }

    /// 已组 N 支队伍 / "1 team", "N teams".
    static func teamCount(_ count: Int) -> CheinCopy {
        L17Copy("\(count) 支队伍", count == 1 ? "1 team" : "\(count) teams")
    }

    static func placesLeft(_ count: Int) -> CheinCopy {
        L17Copy("还差 \(count) 人", count == 1 ? "1 place left" : "\(count) places left")
    }

    /// The notice after a write, and the heart it leaves (nil: keep what is shown).
    static func after(_ write: L17FavWrite) -> (notice: CheinCopy, shown: Bool?) {
        switch write {
        case .saved(true): return (L17Copy("已收藏", "Saved"), true)
        case .saved(false): return (L17Copy("已取消收藏", "Removed from saved"), false)
        case .refused: return (L17Copy("收藏没有保存，请重试", "Not saved. Try again"), nil)
        case .unconfirmed(let liked): return (L17Copy("未能确认收藏结果，已重新读取", "Couldn't confirm. State read again"), liked)
        case .signedOut: return (L17Copy("请先登录", "Sign in first"), nil)
        }
    }

    static func price(_ yuan: Int?) -> CheinCopy? {
        guard let yuan else { return nil }
        return yuan == 0 ? L17Copy("免费", "Free") : L17Copy("¥\(yuan)", "¥\(yuan)")
    }
}

// MARK: - 收藏 (dock heart)

/// The dock's glass heart on a live topic: the server's state, one write at a time, nothing shown before its answer.
struct L17TopicFavHeart: View {
    let topicID: Int
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var shown: Bool?
    @State private var busy = false
    @State private var failed = false
    @State private var taps = 0

    private var key: String { "\(topicID)-\(L17TopicActions.accountKey ?? "guest")" }
    private var saved: Bool { shown ?? false }

    var body: some View {
        Button(action: tap) {
            Image(systemName: "heart.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(saved ? CheinPaper.ink : CheinPaper.ink2)
                .opacity(busy ? 0.45 : 1)
                .symbolEffect(.bounce, value: taps)
        }
        .buttonStyle(CheinDockButtonStyle(.glass))
        .cheinHaptic(.light, trigger: taps)
        .accessibilityLabel(Text(L17Copy("收藏", "Save").text(lang)))
        .accessibilityValue(Text(value.text(lang)))
        .accessibilityAddTraits(saved ? .isSelected : [])
        .task(id: key) { await read() }
    }

    private var value: CheinCopy {
        if busy { return L17Copy("正在处理", "Working") }
        if shown == nil { return failed ? L17Copy("状态未加载", "State not loaded") : L17Copy("正在加载", "Loading") }
        return saved ? L17Copy("已收藏", "Saved") : L17Copy("未收藏", "Not saved")
    }

    private func read() async {
        shown = nil
        failed = false
        guard L17TopicActions.signedIn, let provider = L17TopicActions.provider else { return }
        let asked: (topic: Int, account: String?) = (topicID, L17TopicActions.accountKey)
        let result: L17FavRead = await provider.l17FavoriteRead(topicID: topicID)
        guard !Task.isCancelled, L17TopicActionRules.current(asked: asked, now: (topicID, L17TopicActions.accountKey)) else { return }
        switch result {
        case .liked(let liked): shown = liked
        case .signedOut: shown = nil
        case .failed: failed = true
        }
    }

    private func tap() {
        guard !busy else { return }
        guard L17TopicActions.signedIn else { return session.go(CheinLink.to("login")) }
        guard let provider = L17TopicActions.provider else { return }
        guard let current = shown else {
            // Still reading: the tap waits for the answer. A failed read is read again, never guessed.
            guard failed else { return }
            session.report(L17Copy("收藏状态未加载，正在重试", "Saved state not loaded. Retrying"))
            Task { await read() }
            return
        }
        busy = true
        let asked: (topic: Int, account: String?) = (topicID, L17TopicActions.accountKey)
        let id = topicID
        Task { @MainActor in
            let write: L17FavWrite = await provider.l17FavoriteWrite(topicID: id, liked: !current)
            busy = false
            guard L17TopicActionRules.current(asked: asked, now: (topicID, L17TopicActions.accountKey)) else { return }
            if write == .signedOut { return session.go(CheinLink.to("login")) }
            let outcome: (notice: CheinCopy, shown: Bool?) = L17TopicActionRules.after(write)
            if let next = outcome.shown { shown = next }
            if case .saved = write { taps += 1 }
            session.report(outcome.notice)
        }
    }
}

// MARK: - 场次 → 票种 → 报名

/// The live session sheet: pick a session, then one of its tickets, then go on to the app's sign-up page with both.
struct L17TopicSessionPicker: View {
    let topicID: Int
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase: Equatable { case loading, loaded([L17LiveSession]), empty, failed }
    private enum TicketPhase: Equatable { case idle, loading, loaded([L17LiveSessionTicket]), clubOnly, cancelled, failed }

    @State private var phase: Phase = .loading
    @State private var picked: Int?
    @State private var tickets: TicketPhase = .idle
    @State private var ticket: Int?
    @State private var request = 0
    @State private var page: AnyView?
    @State private var pushed = false
    @State private var picks = 0

    private var key: String { "\(topicID)-\(L17TopicActions.accountKey ?? "guest")" }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        content
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.inset)
                }
                if case .loaded = phase { commitBar }
            }
            .navigationDestination(isPresented: $pushed) { page }
            .navigationTitle(L17Copy("选择场次", "Choose a session").text(lang))
            .navigationBarTitleDisplayMode(.inline)
            .cheinSheetClose(L17Copy("关闭", "Close").text(lang)) { session.dismissSheet() }
        }
        .cheinHaptic(.selection, trigger: picks)
        .task(id: key) { await loadSessions() }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            L17Skeleton(rows: 3).padding(.vertical, L17Metric.tight)
        case .empty:
            L17EmptyState(symbol: "calendar", title: L17Copy("暂无场次", "No sessions"), compact: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinSpace.sectionTop)
        case .failed:
            L17ErrorState(title: L17Copy("场次没有加载", "Sessions didn't load")) { Task { await loadSessions() } }
                .padding(.vertical, CheinSpace.sectionTop)
        case .loaded(let rows):
            label(L17Copy("场次", "Sessions"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.tight) {
                    ForEach(rows) { chip($0) }
                }
            }
            if let current = rows.first(where: { $0.id == picked }), !current.place.isEmpty || !current.time.isEmpty {
                L17Text(L17Copy(detailLine(current), detailLine(current)), style: .caption, color: CheinColor.textTertiary)
                    .padding(.horizontal, 4)
                    .padding(.top, L17Metric.tight)
            }
            label(L17Copy("票种", "Ticket types"))
            ticketContent
        }
    }

    private func detailLine(_ row: L17LiveSession) -> String {
        [row.time, row.place].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var loadedTickets: [L17LiveSessionTicket]? {
        if case .loaded(let rows) = tickets { return rows }
        return nil
    }

    private func sessionBlock(_ row: L17LiveSession) -> L17PickBlock? {
        L17TopicActionRules.sessionBlock(row, tickets: row.id == picked ? loadedTickets : nil)
    }

    private func chip(_ row: L17LiveSession) -> some View {
        let block: L17PickBlock? = sessionBlock(row)
        let on: Bool = picked == row.id
        return Button(action: { choose(row) }) {
            VStack(spacing: 2) {
                L17Text(L17Copy(row.name, row.name), style: .subhead, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                if let block {
                    L17Text(L17TopicActionRules.reason(block), style: .caption, color: on ? CheinColor.primaryText.opacity(0.7) : CheinColor.textTertiary)
                } else if !row.time.isEmpty {
                    L17Text(L17Copy(row.time, row.time), style: .caption, color: on ? CheinColor.primaryText.opacity(0.7) : CheinColor.textTertiary)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                }
            }
            .padding(.vertical, CheinRadius.s - 2)
            .padding(.horizontal, CheinRadius.s)
            .frame(minWidth: CheinSpace.rowHeight + CheinRadius.s - 2, maxWidth: 220, minHeight: CheinHit.minimum)
            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.12), lineWidth: 1))
            .opacity(block != nil && !on ? 0.45 : 1)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("场次 \(row.name)", "Session \(row.name)").text(lang)))
        .accessibilityValue(Text(row.time))
        .accessibilityHint(block.map { Text(L17TopicActionRules.reason($0).text(lang)) } ?? Text(""))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var ticketContent: some View {
        switch tickets {
        case .idle:
            L17EmptyState(symbol: "calendar", title: L17Copy("先选一个场次", "Pick a session first"), compact: true)
                .frame(maxWidth: .infinity)
        case .loading:
            L17Skeleton(rows: 2)
        case .clubOnly:
            L17EmptyState(symbol: "person.3", title: L17Copy("该场次仅限俱乐部成员报名", "This session is for club members only"), compact: true)
                .frame(maxWidth: .infinity)
        case .cancelled:
            L17EmptyState(symbol: "calendar", title: L17Copy("场次已取消", "Session canceled"), compact: true)
                .frame(maxWidth: .infinity)
        case .failed:
            L17ErrorState(title: L17Copy("票种没有加载", "Ticket types didn't load")) {
                if let picked { Task { await loadTickets(picked) } }
            }
        case .loaded(let rows):
            if rows.isEmpty {
                L17EmptyState(symbol: "ticket", title: L17Copy("该场次暂未开售", "This session isn't on sale yet"), compact: true)
                    .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: L17Metric.tight) {
                    ForEach(rows) { ticketRow($0) }
                }
            }
        }
    }

    private var ticketLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s - 2))
    }

    private func ticketRow(_ item: L17LiveSessionTicket) -> some View {
        let on: Bool = ticket == item.id
        return Button(action: {
            if let block = item.block { session.report(L17TopicActionRules.reason(block)) }
            else { withAnimation(reduceMotion ? nil : CheinMotion.push) { ticket = item.id }; picks += 1 }
        }) {
            ticketLayout {
                VStack(alignment: .leading, spacing: 2) {
                    L17Text(L17Copy(item.name, item.name), style: .subhead, weight: .semibold)
                    if !item.time.isEmpty {
                        L17Text(L17Copy(item.time, item.time), style: .caption, color: CheinColor.textTertiary)
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: L17Metric.tight) }
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    if let price = L17TopicActionRules.price(item.price) {
                        L17Text(price, style: .subhead, weight: .semibold)
                    }
                    if let block = item.block {
                        L17Text(L17TopicActionRules.reason(block), style: .caption, color: CheinColor.textTertiary)
                    } else if let remaining = item.remaining {
                        L17Text(L17Copy("余 \(remaining) 张", "\(remaining) left"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
            }
            .padding(CheinRadius.s + 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).stroke(on ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0), lineWidth: 1.5))
            .opacity(item.block != nil ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(item.block.map { Text(L17TopicActionRules.reason($0).text(lang)) } ?? Text(""))
    }

    private var chosen: L17LiveSessionTicket? { loadedTickets?.first { $0.id == ticket && $0.block == nil } }

    private var commitBar: some View {
        VStack(spacing: CheinRadius.s - 2) {
            HStack {
                L17Text(chosen.map { L17Copy($0.name, $0.name) } ?? L17Copy("未选票种", "No ticket chosen"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Text(chosen.flatMap { L17TopicActionRules.price($0.price)?.text(lang) } ?? "—")
                    .font(.chein(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
            L17Commit(title: L17Copy("下一步 · 去报名", "Next · Sign up"), isComplete: chosen != nil, missing: missingText) { next() }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, L17Metric.inset)
        .background(.ultraThinMaterial)
    }

    private var missingText: CheinCopy {
        if picked == nil { return L17Copy("请先选择场次", "Choose a session first") }
        return L17Copy("请选择还有余量的票种", "Choose a ticket type that is still available")
    }

    private func next() {
        guard let picked, let chosen else { return session.report(missingText) }
        guard L17TopicActions.signedIn else {
            session.dismissSheets()
            return session.go(CheinLink.to("login"))
        }
        guard let next = L17TopicActions.provider?.l17SignUpPage(sessionID: picked, ticketID: chosen.id) else {
            return session.report(L17Copy("暂时无法报名，请稍后再试", "Sign-up isn't available right now. Try again later"))
        }
        page = next
        pushed = true
    }

    private func choose(_ row: L17LiveSession) {
        if let block = row.block { return session.report(L17TopicActionRules.reason(block)) }
        guard picked != row.id || tickets == .failed else { return }
        picks += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) { picked = row.id }
        Task { await loadTickets(row.id) }
    }

    private func loadSessions() async {
        phase = .loading
        picked = nil
        tickets = .idle
        ticket = nil
        guard let provider = L17TopicActions.provider else { phase = .failed; return }
        let asked: (topic: Int, account: String?) = (topicID, L17TopicActions.accountKey)
        let result: CheinLoad<[L17LiveSession]> = await provider.l17Sessions(topicID: topicID)
        guard !Task.isCancelled, L17TopicActionRules.current(asked: asked, now: (topicID, L17TopicActions.accountKey)) else { return }
        switch result {
        case .loaded(let rows) where !rows.isEmpty:
            phase = .loaded(rows)
            // One session open for sale goes straight to its tickets.
            let open: [L17LiveSession] = rows.filter { $0.block == nil }
            if open.count == 1, let only = open.first {
                picked = only.id
                await loadTickets(only.id)
            }
        case .loaded, .empty: phase = .empty
        case .failed, .loading: phase = .failed
        }
    }

    private func loadTickets(_ sessionID: Int) async {
        guard let provider = L17TopicActions.provider else { tickets = .failed; return }
        request += 1
        let mine: Int = request
        let asked: (topic: Int, account: String?) = (topicID, L17TopicActions.accountKey)
        tickets = .loading
        let kept: Int? = ticket
        let result: L17SessionTicketsRead = await provider.l17SessionTickets(topicID: topicID, sessionID: sessionID)
        guard mine == request, picked == sessionID,
              L17TopicActionRules.current(asked: asked, now: (topicID, L17TopicActions.accountKey)) else { return }
        switch result {
        case .tickets(let rows):
            tickets = .loaded(rows)
            ticket = L17TopicActionRules.pick(rows, keeping: kept)
        case .clubOnly: tickets = .clubOnly; ticket = nil
        case .cancelled: tickets = .cancelled; ticket = nil
        case .failed: tickets = .failed; ticket = nil
        }
    }

    private func label(_ title: CheinCopy) -> some View {
        L17Text(title, style: .footnote, color: CheinColor.textTertiary)
            .padding(.horizontal, 4)
            .padding(.top, CheinRadius.s + 2)
            .padding(.bottom, L17Metric.tight)
    }
}

// MARK: - 组队

/// 组队 on a live topic: this topic's open teams near its first stop. The viewer's own team opens its page; a signed-up
/// player opens 找队友 to ask for a place in another one.
struct L17TopicTeamsSection: View {
    let topicID: Int
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private enum Phase: Equatable { case loading, loaded([L17LiveTeam], opens: Bool), signedOut, failed }

    @State private var phase: Phase = .loading

    private var key: String { "\(topicID)-\(L17TopicActions.accountKey ?? "guest")" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(L17Copy("组队", "Team up").text(lang)) {
                if case .loaded(let rows, _) = phase, !rows.isEmpty {
                    Text(L17TopicActionRules.teamCount(rows.count).text(lang))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
            CheinPaperList { rows }
        }
        .task(id: key) { await load() }
    }

    @ViewBuilder private var rows: some View {
        switch phase {
        case .loading:
            CheinPaperRow(L17Copy("正在加载队伍…", "Loading teams…").text(lang), chevron: false) { EmptyView() }
        case .signedOut:
            CheinPaperRow(L17Copy("登录后查看队伍", "Sign in to see teams").text(lang), action: { session.go(CheinLink.to("login")) }) {
                CheinPaperLeadIcon("person.fill")
            }
        case .failed:
            CheinPaperRow(L17Copy("队伍没有加载", "Teams didn't load").text(lang), subtitle: L17Copy("点按重试", "Tap to try again").text(lang),
                          action: { Task { await load() } }) {
                CheinPaperLeadIcon("arrow.clockwise")
            }
        case .loaded(let teams, let opens):
            if teams.isEmpty {
                CheinPaperRow(L17Copy("暂无招募中的队伍", "No open teams yet").text(lang), chevron: false) { EmptyView() }
            } else {
                ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
                    teamRow(team, opens: opens, first: index == 0)
                }
                if !opens {
                    CheinPaperRow(L17Copy("报名后可加入队伍", "Sign up to join a team").text(lang), chevron: false, separator: 16, minHeight: CheinHit.minimum) { EmptyView() }
                }
            }
        }
    }

    /// The sample's row: name, time · meeting point; faces over 还差 N 人 or 已满. No chevron.
    private func teamRow(_ team: L17LiveTeam, opens: Bool, first: Bool) -> some View {
        let missing: Int = L17TopicActionRules.missing(team)
        let faces: Int = max(1, min(4, team.size > 0 ? team.size : team.joined))
        let link: L17TeamLink? = L17TopicActionRules.teamLink(team, opens: opens)
        let action: (() -> Void)? = link.map { (to: L17TeamLink) -> () -> Void in { open(to) } }
        return CheinPaperRow(team.title.isEmpty ? L17Copy("未命名队伍", "Untitled team").text(lang) : team.title,
                             subtitle: team.line, chevron: false, separator: first ? nil : 16, action: action) {
            EmptyView()
        } trailing: {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: -8) {
                    ForEach(0..<faces, id: \.self) { index in
                        if index < team.joined {
                            Image(systemName: "person.fill")
                                .font(.caption)
                                .foregroundStyle(CheinPaper.ink2)
                                .frame(width: 26, height: 26)
                                .background(CheinPaper.ink3.opacity(0.3), in: Circle())
                                .overlay(Circle().stroke(CheinPaper.card, lineWidth: 2))
                        } else {
                            Circle()
                                .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                .frame(width: 26, height: 26)
                        }
                    }
                }
                .accessibilityHidden(true)
                Text(team.size == 0 ? L17Copy("已加入 \(team.joined) 人", team.joined == 1 ? "1 joined" : "\(team.joined) joined").text(lang)
                     : missing == 0 ? L17Copy("已满", "Full").text(lang) : L17TopicActionRules.placesLeft(missing).text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinPaper.ink2)
            }
            .fixedSize()
        }
        .accessibilityHint(link.map { Text($0.hint.text(lang)) } ?? Text(""))
    }

    private func open(_ link: L17TeamLink) {
        session.go(CheinLink.to(link.page), params: link.params)
    }

    private func load() async {
        phase = .loading
        guard L17TopicActions.signedIn else { phase = .signedOut; return }
        guard let provider = L17TopicActions.provider else { phase = .failed; return }
        let asked: (topic: Int, account: String?) = (topicID, L17TopicActions.accountKey)
        let result: L17TeamsRead = await provider.l17Teams(topicID: topicID)
        guard !Task.isCancelled, L17TopicActionRules.current(asked: asked, now: (topicID, L17TopicActions.accountKey)) else { return }
        switch result {
        case .teams(let rows, let opens): phase = .loaded(L17TopicActionRules.openTeams(rows), opens: opens)
        case .signedOut: phase = .signedOut
        case .failed: phase = .failed
        }
    }
}

/// Where a team row leads: the native team page needs membership, 找队友 takes applications.
enum L17TeamLink: Equatable {
    case team(Int)
    case pickup

    var page: String { self == .pickup ? "pickup-teams" : "team-detail" }
    var params: [String: String] {
        if case .team(let id) = self { return ["teamId": String(id)] }
        return [:]
    }
    var hint: CheinCopy { self == .pickup ? L17Copy("打开找队友", "Opens Find teammates") : L17Copy("打开队伍", "Opens the team") }
}
