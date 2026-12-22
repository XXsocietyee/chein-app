import Foundation
import CheinRoute

// MARK: - quest-cert data
//
// The engine's card routes (POST, signed in, test host only today): /api/studio/memory/save-card (teamId, roomId,
// revision, consent), /cards (beforeCardId or cardId), /share-card and /revoke-card (cardId, expectedVersion),
// /remove-card (cardId). They are not on the main server, so a real build gets `QuestCertNotOpen`, which answers
// "not open yet" for every call, and the page shows that once with a way back. The app registers a live source with
// `CheinData.register(QuestCertSource.self, …)` once the routes are on (the protocol and its types are public). The sample lives inside `#if DEBUG`.

public enum QuestCertReply: Sendable {
    case page(QuestCertPage)
    /// An authenticated "no such card" (the engine's 404): the only proof that a removal happened.
    case missing
    /// The run already has a card: the server refuses a second one.
    case alreadyKept
    case signedOut
    case notOpen
    case failed
}

public enum QuestCertRunReply: Sendable {
    case ready(QuestCertRun, alreadyKept: Bool)
    case notFinished
    case signedOut
    case notOpen
    case failed
}

/// The app registers its live source with `CheinData.register(QuestCertSource.self, …)`.
@MainActor
public protocol QuestCertSource: AnyObject {
    /// The https origin other people open; nil while the server has none.
    var shareOrigin: URL? { get }
    /// The signed-in account (nil when signed out). The page keys its labels by it and reloads when it changes.
    var accountID: String? { get }
    /// The finished run's recap (the three numbers come from here, never from the link that opened the page).
    func run(teamID: Int, roomID: String) async -> QuestCertRunReply
    func call(_ route: QuestCertRoute) async -> QuestCertReply
}

/// Live implementation while the routes are not on the main server: everything is "not open yet".
@MainActor
final class QuestCertNotOpen: QuestCertSource {
    var shareOrigin: URL? { nil }
    var accountID: String? { nil }
    func run(teamID: Int, roomID: String) async -> QuestCertRunReply { .notOpen }
    func call(_ route: QuestCertRoute) async -> QuestCertReply { .notOpen }
}

@MainActor
enum QuestCertSources {
    /// The registered source; in DEBUG without a live session the sample for `state`; otherwise "not open yet".
    static func current(state: String) -> QuestCertSource {
        if let live = CheinData.resolve(QuestCertSource.self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return QuestCertSample(state: state) }
        #endif
        return QuestCertNotOpen()
    }
}

// MARK: - store: every write is read back before the page shows success

@MainActor
final class QuestCertStore: ObservableObject {
    enum Phase: Equatable { case loading, ready, signedOut, notOpen, failed }
    enum Outcome: Equatable { case done, alreadyKept, unconfirmed, signedOut, notOpen }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var cards: [QuestCertCard] = []
    @Published private(set) var hasMore = false
    @Published private(set) var pending = false
    /// A link opened in this visit. Memory only: never logged, never written to disk.
    @Published private(set) var link: QuestCertLink?
    /// Cards whose link was revoked in this visit (the routes cannot tell "revoked" from "never opened").
    @Published private(set) var revoked: Set<UUID> = []

    let source: QuestCertSource
    let labels: QuestCertLabels
    var now: () -> Date = { .now }
    /// The account the shown stubs belong to.
    @Published private(set) var account: String?
    nonisolated(unsafe) private var accountObserver: NSObjectProtocol?

    init(source: QuestCertSource, labels: QuestCertLabels = QuestCertLabels()) {
        self.source = source
        self.labels = labels
        self.account = source.accountID
        accountObserver = NotificationCenter.default.addObserver(forName: QuestCertLabels.accountDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.syncAccount(force: true) }
        }
    }

    deinit {
        if let accountObserver { NotificationCenter.default.removeObserver(accountObserver) }
    }

    /// The label of a stub, for the account it belongs to.
    func label(_ id: UUID) -> QuestCertLabels.Label? { labels.label(id, account: account) }

    /// The signed-in account changed (sign-out, deletion, another account): drop the old account's stubs and link
    /// at once, then read again for the new one. Returns whether anything changed.
    @discardableResult
    func syncAccount(force: Bool = false) async -> Bool {
        guard force || source.accountID != account else { return false }
        cards = []
        hasMore = false
        link = nil
        revoked = []
        account = source.accountID
        await load()
        return true
    }

    /// Before every write: a write never goes out under an account other than the one whose stubs are shown.
    /// (Signed out on both sides goes through: the source answers signed out or not open itself.)
    private var accountHolds: Bool { source.accountID == account }

    private func ok(_ reply: QuestCertReply, _ route: QuestCertRoute) -> QuestCertPage? {
        guard case .page(let page) = reply, QuestCertRules.accepts(page, for: route, now: now()) else { return nil }
        return page
    }

    func load() async {
        phase = .loading
        link = nil
        account = source.accountID
        let reply = await source.call(.list(before: nil))
        switch reply {
        case .signedOut: phase = .signedOut
        case .notOpen: phase = .notOpen
        default:
            if let page = ok(reply, .list(before: nil)) {
                cards = page.items
                hasMore = page.hasMore
                phase = .ready
            } else {
                cards = []
                hasMore = false
                phase = .failed
            }
        }
    }

    /// The page before the last id; false (and nothing changes) when it fails or repeats a card.
    @discardableResult
    func loadOlder() async -> Bool {
        guard !pending, hasMore, let last = cards.last else { return false }
        guard accountHolds else {
            await syncAccount()
            return false
        }
        pending = true
        defer { pending = false }
        let route = QuestCertRoute.list(before: last.id)
        guard let page = ok(await source.call(route), route),
              let merged = QuestCertRules.appending(page.items, to: cards) else { return false }
        cards = merged
        hasMore = page.hasMore
        return true
    }

    /// Saves the three numbers and the time (holding was the consent), then reads the card again.
    func keep(_ run: QuestCertRun) async -> Outcome {
        guard !pending else { return .unconfirmed }
        guard accountHolds else {
            await syncAccount()
            return .signedOut
        }
        pending = true
        defer { pending = false }
        let reply = await source.call(.save(run))
        switch reply {
        case .alreadyKept: return .alreadyKept
        case .signedOut: return .signedOut
        case .notOpen: return .notOpen
        default: break
        }
        guard let saved = ok(reply, .save(run))?.items.first,
              let read = ok(await source.call(.read(saved.id)), .read(saved.id))?.items.first,
              read == saved else { return .unconfirmed }
        labels.set(.init(title: run.title, cover: run.cover), for: saved.id, account: account)
        cards = QuestCertRules.newestFirst(cards.filter { $0.id != saved.id } + [saved])
        return .done
    }

    /// Opens a 24 h link (the server closes the old one). Success only after the read-back matches the receipt.
    func share(_ card: QuestCertCard) async -> Outcome {
        guard !pending else { return .unconfirmed }
        guard accountHolds else {
            await syncAccount()
            return .signedOut
        }
        guard let origin = source.shareOrigin else { return .notOpen }
        pending = true
        defer { pending = false }
        link = nil
        let route = QuestCertRoute.share(card.id, expectedVersion: card.shareVersion)
        let reply = await source.call(route)
        if case .notOpen = reply { return .notOpen }
        if case .signedOut = reply { return .signedOut }
        guard let receipt = ok(reply, route), let issued = receipt.items.first, let token = receipt.token,
              let verified = ok(await source.call(.read(card.id)), .read(card.id))?.items.first,
              verified == issued, card.sameRun(as: verified),
              let url = QuestCertRules.link(origin: origin, token: token) else { return .unconfirmed }
        replace(verified)
        revoked.remove(card.id)
        link = QuestCertLink(cardID: card.id, version: verified.shareVersion, url: url)
        return .done
    }

    /// Closes the link at once.
    func revoke(_ card: QuestCertCard) async -> Outcome {
        guard !pending else { return .unconfirmed }
        guard accountHolds else {
            await syncAccount()
            return .signedOut
        }
        pending = true
        defer { pending = false }
        let route = QuestCertRoute.revoke(card.id, expectedVersion: card.shareVersion)
        let reply = await source.call(route)
        if case .notOpen = reply { return .notOpen }
        if case .signedOut = reply { return .signedOut }
        guard let issued = ok(reply, route)?.items.first,
              let verified = ok(await source.call(.read(card.id)), .read(card.id))?.items.first,
              verified == issued, card.sameRun(as: verified) else { return .unconfirmed }
        replace(verified)
        if link?.cardID == card.id { link = nil }
        revoked.insert(card.id)
        return .done
    }

    /// Deletes for good. Only an authenticated "missing" on the read-back confirms it.
    func remove(_ card: QuestCertCard) async -> Outcome {
        guard !pending else { return .unconfirmed }
        guard accountHolds else {
            await syncAccount()
            return .signedOut
        }
        pending = true
        defer { pending = false }
        let reply = await source.call(.remove(card.id))
        if case .notOpen = reply { return .notOpen }
        if case .signedOut = reply { return .signedOut }
        guard ok(reply, .remove(card.id)) != nil, case .missing = await source.call(.read(card.id)) else { return .unconfirmed }
        cards.removeAll { $0.id == card.id }
        labels.set(nil, for: card.id, account: account)
        if link?.cardID == card.id { link = nil }
        revoked.remove(card.id)
        return .done
    }

    func card(_ id: UUID) -> QuestCertCard? { cards.first { $0.id == id } }

    /// Reads one card again after a write that could not be confirmed, keeping every page already loaded.
    /// An authenticated "missing" means the card is gone; any other failure leaves what is shown unchanged.
    @discardableResult
    func reread(_ id: UUID) async -> Bool {
        let reply = await source.call(.read(id))
        if case .missing = reply {
            cards.removeAll { $0.id == id }
            labels.set(nil, for: id, account: account)
            if link?.cardID == id { link = nil }
            revoked.remove(id)
            return true
        }
        guard let fresh = ok(reply, .read(id))?.items.first, card(id).map({ fresh.sameRun(as: $0) }) ?? false else { return false }
        replace(fresh)
        if let link, link.cardID == id, link.version != fresh.shareVersion { self.link = nil }
        return true
    }

    private func replace(_ card: QuestCertCard) {
        if let index = cards.firstIndex(where: { $0.id == card.id }) { cards[index] = card }
    }
}

// MARK: - sample (previews, CheinHost and unit tests only)

#if DEBUG
@MainActor
final class QuestCertSample: QuestCertSource {
    var shareOrigin: URL? { URL(string: "https://example.invalid/c") }
    var accountID: String? = "sample"
    private(set) var cards: [QuestCertCard]
    private var keptRuns: Set<String> = []
    private let state: String
    /// Set by tests to make a call fail.
    var failing: Set<String> = []

    static let finished = QuestCertRun(teamID: 7, roomID: "sample-room", revision: 3, stages: 4, partners: 2, decisions: 1,
                                       title: "老楼散步", cover: "gameplay/xm-sh-bulgari.jpg")

    init(state: String, now: Date = .now) {
        self.state = state
        let ms = QuestCertRules.millis(now)
        let day: Int64 = 86_400_000, hour: Int64 = 3_600_000
        func card(_ n: Int, _ s: Int, _ p: Int, _ d: Int, _ at: Int64, expires: Int64? = nil) -> QuestCertCard {
            QuestCertCard(cardId: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012ld", n)) ?? UUID(),
                          stages: s, partners: p, decisions: d, savedAt: at, shareVersion: UUID(), shareExpiresAt: expires)
        }
        var all = [card(4, 12, 3, 2, ms - day - 2 * hour), card(3, 8, 2, 1, ms - 4 * day), card(2, 6, 1, 0, ms - 13 * day)]
        let keptExpiry: Int64? = state == "link-open" ? ms + 18 * hour - 20 * 60_000 : state == "link-expired" ? ms - 2 * hour : nil
        let kept = card(5, 4, 2, 1, ms - 3 * hour, expires: keptExpiry)
        switch state {
        case "empty", "normal", "holding", "kept", "loading": break
        case "many":
            // partners + decisions never exceed the stages (QuestCertCard.valid), or the whole page is refused
            all = (0..<26).map { n -> QuestCertCard in
                let p = n % 3, d = min(4, n % 5)
                return card(100 + n, max(3 + (n * 5) % 14, p + d), p, d, ms - Int64(n + 1) * day - Int64(n) * hour)
            }
        default: all.insert(kept, at: 0)
        }
        if state == "empty" { all = [] }
        cards = QuestCertRules.newestFirst(all)
        if state == "already-kept" { keptRuns.insert(Self.finished.roomID) }
    }

    func run(teamID: Int, roomID: String) async -> QuestCertRunReply {
        switch state {
        case "signed-out": return .signedOut
        case "error": return .failed
        case "not-open": return .notOpen
        default: return .ready(Self.finished, alreadyKept: keptRuns.contains(roomID))
        }
    }

    func call(_ route: QuestCertRoute) async -> QuestCertReply {
        switch state {
        case "signed-out": return .signedOut
        case "not-open": return .notOpen
        case "error": return .failed
        default: break
        }
        if failing.contains(String(describing: route).components(separatedBy: "(").first ?? "") { return .failed }
        let now = QuestCertRules.millis(.now)
        switch route {
        case .save(let run):
            guard !keptRuns.contains(run.roomID) else { return .alreadyKept }
            keptRuns.insert(run.roomID)
            let card = QuestCertCard(cardId: UUID(), stages: run.stages, partners: run.partners, decisions: run.decisions,
                                     savedAt: now, shareVersion: UUID(), shareExpiresAt: nil)
            cards.insert(card, at: 0)
            return .page(QuestCertPage(items: [card]))
        case .list(let before):
            var rest = cards[...]
            if let before, let index = cards.firstIndex(where: { $0.id == before }) { rest = cards[(index + 1)...] }
            let items = Array(rest.prefix(QuestCertPage.size))
            return .page(QuestCertPage(items: items, hasMore: rest.count > QuestCertPage.size))
        case .read(let id):
            guard let card = cards.first(where: { $0.id == id }) else { return .missing }
            return .page(QuestCertPage(items: [card]))
        case .share(let id, let version):
            guard let index = cards.firstIndex(where: { $0.id == id }), cards[index].shareVersion == version else { return .failed }
            let old = cards[index]
            let card = QuestCertCard(cardId: id, stages: old.stages, partners: old.partners, decisions: old.decisions,
                                     savedAt: old.savedAt, shareVersion: UUID(), shareExpiresAt: now + QuestCertRules.linkLife)
            cards[index] = card
            var bytes = [UInt8](repeating: 0, count: 32)
            for i in bytes.indices { bytes[i] = UInt8.random(in: 0...255) }
            let token = Data(bytes).base64EncodedString().dropLast().replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
            return .page(QuestCertPage(items: [card], token: token))
        case .revoke(let id, let version):
            guard let index = cards.firstIndex(where: { $0.id == id }), cards[index].shareVersion == version else { return .failed }
            let old = cards[index]
            let card = QuestCertCard(cardId: id, stages: old.stages, partners: old.partners, decisions: old.decisions,
                                     savedAt: old.savedAt, shareVersion: UUID(), shareExpiresAt: nil)
            cards[index] = card
            return .page(QuestCertPage(items: [card]))
        case .remove(let id):
            cards.removeAll { $0.id == id }
            return .page(QuestCertPage(items: [], removed: id))
        }
    }
}
#endif
