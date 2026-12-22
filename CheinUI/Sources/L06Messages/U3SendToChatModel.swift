import Foundation
import CheinRoute

// u3 · 12-22 send-to-chat (发给朋友) — handoff/u3b/send-to-chat.md, drawing send-to-chat.html phone 1.
// The first thing every share button offers is a person: the item as a picture card, the last eight chats (pick up to
// nine), search for friends and groups, the system share targets, one optional line and one send button.
// Sending is one `/api/im/message/send` per chat, each with its own client id; a retry reuses that id so a message can
// never arrive twice. A timeout is "not confirmed": the model reads first, then offers retry.
// No UI in this file, so the rules are unit tested without UI (Tests/L06MessagesTests/U3SendToChatTests.swift).

// MARK: - Values

/// What is being sent. theme and route travel as the `route` card (by topicId); event and club as a card once the
/// server accepts it (`U3SendToChatCards`), until then as a text line with the link; photo as a picture message.
public enum U3SendToChatKind: String, Sendable, CaseIterable {
    case theme, event, club, route, photo
}

/// A bundled prototype picture (`CheinPicture` path) or an https picture.
public enum U3SendToChatPicture: Sendable, Hashable {
    case asset(String)
    case remote(URL)

    /// "https://…" → remote, a relative path → bundled asset; anything else (http, file, empty) → nil.
    public static func parse(_ raw: String?) -> U3SendToChatPicture? {
        guard let clean = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !clean.isEmpty else { return nil }
        if clean.lowercased().hasPrefix("https://") {
            guard let url = URL(string: clean), url.host != nil else { return nil }
            return .remote(url)
        }
        if clean.contains("://") || clean.hasPrefix("/") { return nil }
        return .asset(clean)
    }
}

/// The one item a share button hands to the sheet. Price and seats are never part of it (they are read fresh on open).
public struct U3SendToChatItem: Sendable, Hashable, Identifiable {
    public let kind: U3SendToChatKind
    public let id: String
    public let title: String
    /// One short line under the title (e.g. "6 站 · 3.2 公里 · 上海"); empty for none.
    public let line: String
    public let picture: U3SendToChatPicture?
    /// The public link (`CheinShareLink.link(...)`); nil hides copy link and leaves the link out of a text fallback.
    public let link: String?

    public init(kind: U3SendToChatKind, id: String, title: String, line: String = "", picture: U3SendToChatPicture? = nil, link: String? = nil) {
        self.kind = kind
        self.id = id
        self.title = title
        self.line = line
        self.picture = picture
        self.link = link
    }
}

/// One chat that can receive the item: a person or a group.
public struct U3SendToChatChat: Sendable, Hashable, Identifiable {
    /// The conversation key the send goes to.
    public let id: String
    public let name: String
    public let isGroup: Bool
    public let picture: U3SendToChatPicture?
    /// People who only accept message requests are never listed (spec); the model drops them.
    public let requestsOnly: Bool

    public init(id: String, name: String, isGroup: Bool = false, picture: U3SendToChatPicture? = nil, requestsOnly: Bool = false) {
        self.id = id
        self.name = name
        self.isGroup = isGroup
        self.picture = picture
        self.requestsOnly = requestsOnly
    }

    /// The letter on a grey circle when there is no picture (drawing: 小北 → 北, 林夏 → 夏).
    public var initial: String {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = clean.last else { return "?" }
        return String(last).uppercased()
    }
}

/// Server capability switch: which cards beyond `route` the send endpoint accepts. Off until the server says so.
public struct U3SendToChatCards: Sendable, Equatable {
    public var event: Bool
    public var club: Bool

    public init(event: Bool = false, club: Bool = false) {
        self.event = event
        self.club = club
    }

    public static let routeOnly = U3SendToChatCards()
}

/// The message body for one chat.
public enum U3SendToChatPayload: Sendable, Equatable {
    /// `type: card, card: route, topicId`.
    case route(topicID: String)
    /// `event` / `club` card (only while `U3SendToChatCards` says the server accepts it).
    case card(kind: U3SendToChatKind, id: String)
    case picture(U3SendToChatPicture)
    case text(String)

    public static func make(for item: U3SendToChatItem, cards: U3SendToChatCards) -> U3SendToChatPayload {
        switch item.kind {
        case .theme, .route:
            return .route(topicID: item.id)
        case .event:
            return cards.event ? .card(kind: .event, id: item.id) : .text(textLine(item))
        case .club:
            return cards.club ? .card(kind: .club, id: item.id) : .text(textLine(item))
        case .photo:
            if let picture = item.picture { return .picture(picture) }
            return .text(textLine(item))
        }
    }

    /// The text fallback: the title, then the link when there is one.
    static func textLine(_ item: U3SendToChatItem) -> String {
        [Optional(item.title), item.link]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

/// One send request (`/api/im/message/send`).
public struct U3SendToChatOutgoing: Sendable, Equatable {
    public let conversationID: String
    /// Made once per chat and kept for every retry of that message.
    public let clientID: String
    public let payload: U3SendToChatPayload
    /// The optional line (≤ 200 characters), nil when empty.
    public let note: String?
    /// What the sheet was opened for. `route` (from inside a game) never goes into a team chat; nil is treated like `route`.
    public let kind: U3SendToChatKind?

    public init(conversationID: String, clientID: String, payload: U3SendToChatPayload, note: String?, kind: U3SendToChatKind? = nil) {
        self.conversationID = conversationID
        self.clientID = clientID
        self.payload = payload
        self.note = note
        self.kind = kind
    }
}

/// What the server said about one send.
public enum U3SendToChatOutcome: Sendable, Equatable {
    case sent
    case failed
    /// No answer in time: not confirmed, not failed.
    case timedOut
    case offline
}

/// Where one page send stands across its retries; the app keeps one per page client id. A route card goes first,
/// then the line as a text message. Nothing here is a read or delivered mark: only the server's send answer.
public struct U3SendToChatProgress: Sendable, Equatable {
    public let hasCard: Bool
    /// The card was acknowledged (or there is none).
    public var cardDone: Bool
    /// The card left the phone and was not refused (sent, or no answer): from now on only that same message.
    public var cardStarted: Bool
    /// The text was acknowledged (or there is none).
    public var textDone: Bool
    public let text: String
    /// The text sender's client id, once the text left the phone.
    public var textWireID: String?

    public init(hasCard: Bool, text: String) {
        self.hasCard = hasCard
        cardDone = !hasCard
        cardStarted = false
        textDone = text.isEmpty
        self.text = text
        textWireID = nil
    }

    public var finished: Bool { cardDone && textDone }

    /// True when any part of this send may already be on the server.
    public var somethingWentOut: Bool { cardStarted || (hasCard && cardDone) || textWireID != nil }

    /// The outcome when a send stops before anything new leaves the phone in this call: nothing out yet is `failed`
    /// (safe to send); anything out is `timedOut` (not confirmed, never "not sent").
    public var stopOutcome: U3SendToChatOutcome { somethingWentOut ? .timedOut : .failed }
}

/// Where one chat's message stands. No read or delivered marks: the server's send answer is all we know.
public enum U3SendToChatDelivery: Sendable, Equatable {
    case sending
    case sent
    case failed
    /// Timed out and the read could not prove either way: retry is offered (same client id).
    case unconfirmed
}

// MARK: - Live data

/// The app registers this with `CheinData.register((any U3SendToChatData).self, …)`. Nothing registered: while
/// `CheinData.showsSample` allows it, `U3SendToChatSampleData`, Release shows only the system share targets (no people).
@MainActor
public protocol U3SendToChatData: AnyObject {
    var isSignedIn: Bool { get }
    var isOffline: Bool { get }
    var cards: U3SendToChatCards { get }
    /// Capability switch: true once a friend-and-group search endpoint exists. False: search only filters the chats
    /// already loaded (nothing is asked of the server).
    var searchesServer: Bool { get }
    /// The last chats, newest first (conversations endpoint).
    func recentChats(limit: Int) async throws -> [U3SendToChatChat]
    /// Friends and groups whose name matches.
    func searchChats(_ query: String) async throws -> [U3SendToChatChat]
    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome
    /// After a timeout: did the message with this client id arrive? nil when that could not be read.
    func arrived(_ message: U3SendToChatOutgoing) async -> Bool?
}

// MARK: - Picking

/// The picked chats, in the order they were picked. At most nine.
public struct U3SendToChatPicks: Sendable, Equatable {
    public static let limit = 9

    public enum Change: Sendable, Equatable {
        case picked
        case released
        /// Ten would be too many: nothing changed.
        case full
    }

    public private(set) var ids: [String] = []

    public init(_ ids: [String] = []) {
        self.ids = Array(ids.prefix(Self.limit))
    }

    public var isEmpty: Bool { ids.isEmpty }
    public var count: Int { ids.count }

    public func contains(_ id: String) -> Bool { ids.contains(id) }

    @discardableResult
    public mutating func toggle(_ id: String) -> Change {
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
            return .released
        }
        guard ids.count < Self.limit else { return .full }
        ids.append(id)
        return .picked
    }

    public mutating func keepOnly(_ keep: Set<String>) {
        ids.removeAll { !keep.contains($0) }
    }
}

// MARK: - Model

@MainActor
public final class U3SendToChatModel: ObservableObject {
    public enum Phase: Sendable, Equatable {
        case loading
        case ready
        /// Signed in but no chat yet: the lower row plus 搜索朋友.
        case noChats
        /// Signed out (or no live data in Release): only the lower row, no people.
        case signedOut
        /// The last chats could not be read: inline retry.
        case failed
    }

    /// The send button's words.
    public enum SendLabel: Sendable, Equatable {
        case choose
        case one(String)
        case many(Int)
    }

    public static let recentLimit = 8
    public static let noteLimit = 200

    @Published public private(set) var phase: Phase
    @Published public private(set) var recent: [U3SendToChatChat] = []
    @Published public private(set) var picks = U3SendToChatPicks()
    @Published public var query: String = ""
    @Published public private(set) var results: [U3SendToChatChat] = []
    @Published public private(set) var searchFailed = false
    @Published public private(set) var deliveries: [String: U3SendToChatDelivery] = [:]
    @Published public private(set) var isSending = false
    @Published public private(set) var offline: Bool
    @Published public private(set) var note: String = ""
    /// True once every picked chat has been sent: the sheet closes and 已发送 appears.
    @Published public private(set) var finished = false
    /// Haptic triggers: selection on pick, warning when a send did not go through.
    @Published public private(set) var pickTicks = 0
    @Published public private(set) var problemTicks = 0

    public let item: U3SendToChatItem
    private let data: (any U3SendToChatData)?
    private let makeClientID: () -> String
    /// Every chat seen (recent and search) so picked search results keep their name and picture.
    private var known: [String: U3SendToChatChat] = [:]
    /// One client id per chat for this sheet; reused by retry.
    private var clientIDs: [String: String] = [:]

    public init(item: U3SendToChatItem, data: (any U3SendToChatData)?, makeClientID: @escaping () -> String = { UUID().uuidString.lowercased() }) {
        self.item = item
        self.data = data
        self.makeClientID = makeClientID
        self.offline = data?.isOffline ?? false
        self.phase = (data?.isSignedIn ?? false) ? .loading : .signedOut
    }

    // MARK: Reading

    /// People are shown (grid, search, footer) only to a signed-in player with live data.
    public var peopleShown: Bool { phase != .signedOut }

    /// False: search only looks through the chats already loaded, and the sheet's words say so.
    public var searchesServer: Bool { data?.searchesServer ?? false }

    public func start() async {
        guard phase == .loading, let data else { return }
        guard data.isSignedIn else {
            phase = .signedOut
            return
        }
        offline = data.isOffline
        do {
            // ask for more than eight: people who only accept requests are dropped before the eight are taken
            let chats = try await data.recentChats(limit: Self.recentLimit * 2).filter { !$0.requestsOnly }
            recent = Array(chats.prefix(Self.recentLimit))
            remember(recent)
            phase = recent.isEmpty ? .noChats : .ready
        } catch {
            phase = .failed
        }
    }

    public func retryLoad() async {
        guard phase == .failed else { return }
        phase = .loading
        await start()
    }

    /// The grid: chats picked from search that are not among the last eight come first, then the last eight.
    public var gridChats: [U3SendToChatChat] {
        let shown = Set(recent.map(\.id))
        let extra = picks.ids.filter { !shown.contains($0) }.compactMap { known[$0] }
        return extra + recent
    }

    public func chat(_ id: String) -> U3SendToChatChat? { known[id] }

    // MARK: Search

    /// Searches friends and groups for `query`: names already seen first, then the server's matches.
    /// People who only accept requests are not listed.
    public func search() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        searchFailed = false
        guard !q.isEmpty else {
            results = []
            return
        }
        let local = known.values.filter { $0.name.localizedCaseInsensitiveContains(q) && !$0.requestsOnly }
            .sorted { $0.name < $1.name }
        results = local
        guard let data, data.searchesServer else { return }
        do {
            let found = try await data.searchChats(q)
            guard query.trimmingCharacters(in: .whitespacesAndNewlines) == q else { return } // a newer query is running
            var seen = Set<String>()
            let merged = (local + found).filter { !$0.requestsOnly && seen.insert($0.id).inserted }
            remember(merged)
            results = merged
        } catch {
            guard query.trimmingCharacters(in: .whitespacesAndNewlines) == q else { return }
            searchFailed = true
        }
    }

    /// True while a query is typed and nothing matches it.
    public var noResult: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && results.isEmpty
    }

    // MARK: Picking

    @discardableResult
    public func toggle(_ chat: U3SendToChatChat) -> U3SendToChatPicks.Change {
        guard !isSending, !chat.requestsOnly else { return .full }
        remember([chat])
        let change = picks.toggle(chat.id)
        switch change {
        case .picked:
            pickTicks += 1
        case .released:
            deliveries[chat.id] = nil
            pickTicks += 1
        case .full:
            break
        }
        return change
    }

    public var sendLabel: SendLabel {
        switch picks.count {
        case 0: return .choose
        case 1: return .one(known[picks.ids[0]]?.name ?? "")
        default: return .many(picks.count)
        }
    }

    public func setNote(_ text: String) {
        note = String(text.prefix(Self.noteLimit))
    }

    // MARK: Sending

    /// Offline does not turn the button off: a tap checks the network again and sends with the same client ids.
    public var canSend: Bool { data != nil && peopleShown && !picks.isEmpty && !isSending }

    /// The picked chats whose last send did not go through (failed or not confirmed), in pick order.
    public var problems: [U3SendToChatChat] {
        picks.ids.filter { deliveries[$0] == .failed || deliveries[$0] == .unconfirmed }.compactMap { known[$0] }
    }

    /// True when every problem is a timeout that could not be confirmed (the line then says so, not "没有发给").
    public var problemsUnconfirmed: Bool {
        let p = problems
        return !p.isEmpty && p.allSatisfy { deliveries[$0.id] == .unconfirmed }
    }

    public func clientID(for chatID: String) -> String? { clientIDs[chatID] }

    public func send() async {
        await deliver(picks.ids)
    }

    /// Sends again to the chats that did not go through, each with its own earlier client id.
    public func retry() async {
        await deliver(problems.map(\.id))
    }

    private func deliver(_ ids: [String]) async {
        guard let data, !ids.isEmpty, !isSending, peopleShown else { return }
        // Checked again on every tap: still offline keeps the picks (and their client ids) for the next tap.
        offline = data.isOffline
        guard !offline else {
            problemTicks += 1
            return
        }
        isSending = true
        let payload = U3SendToChatPayload.make(for: item, cards: data.cards)
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let line: String? = trimmed.isEmpty ? nil : trimmed
        for id in ids {
            // A chat that already received this sheet's message gets a new message (and id) if picked again.
            if deliveries[id] == .sent { clientIDs[id] = nil }
            if clientIDs[id] == nil { clientIDs[id] = makeClientID() }
            deliveries[id] = .sending
        }
        for id in ids {
            guard let clientID = clientIDs[id] else { continue }
            let message = U3SendToChatOutgoing(conversationID: id, clientID: clientID, payload: payload, note: line, kind: item.kind)
            let outcome = await data.send(message)
            deliveries[id] = await settle(outcome, message, data)
        }
        isSending = false
        let open = ids.filter { deliveries[$0] != .sent }
        if open.isEmpty {
            finished = true
        } else {
            // Stay open: the chats that did not go through stay picked, the sent ones are let go.
            picks.keepOnly(Set(open))
            problemTicks += 1
        }
    }

    private func settle(_ outcome: U3SendToChatOutcome, _ message: U3SendToChatOutgoing, _ data: any U3SendToChatData) async -> U3SendToChatDelivery {
        switch outcome {
        case .sent:
            offline = false
            return .sent
        case .failed:
            offline = false
            return .failed
        case .offline:
            offline = true
            return .failed
        case .timedOut:
            switch await data.arrived(message) {
            case .some(true):
                offline = false
                return .sent
            case .some(false):
                offline = false
                return .failed
            case .none:
                return .unconfirmed
            }
        }
    }

    private func remember(_ chats: [U3SendToChatChat]) {
        for chat in chats { known[chat.id] = chat }
    }

    #if DEBUG
    /// Previews only: put the sheet straight into one of its states. Does nothing unless samples are allowed.
    func previewSeed(phase: Phase, recent: [U3SendToChatChat], picked: [String] = [], query: String = "",
                     results: [U3SendToChatChat] = [], deliveries: [String: U3SendToChatDelivery] = [:],
                     sending: Bool = false, offline: Bool = false, note: String = "") {
        guard CheinData.samplesAllowed else { return }
        self.phase = phase
        self.recent = recent
        remember(recent)
        remember(results)
        self.picks = U3SendToChatPicks(picked)
        self.query = query
        self.results = results
        self.deliveries = deliveries
        self.isSending = sending
        self.offline = offline
        self.note = note
    }
    #endif
}
