import Foundation

// MARK: - quest-cert (通关凭证) model and rules
//
// Same fields, limits and checks as the studio engine's completion cards (`App/StudioCompletionCards.swift` on
// feature/questify-city-play-1220): cardId, stages 1–128, partners, decisions 0–4, savedAt (ms), shareVersion,
// shareExpiresAt (ms); pages of 20; save with team and consent, list before an id, read one id, share, revoke, remove.
// Nothing here is declared again from the engine: these are this page's own small types, so one app file can map
// the engine's replies onto them later.

public struct QuestCertCard: Identifiable, Hashable, Sendable, Decodable {
    public let cardId: UUID
    public let stages: Int
    public let partners: Int
    public let decisions: Int
    /// Milliseconds since 1970.
    public let savedAt: Int64
    public let shareVersion: UUID
    /// Milliseconds since 1970; nil when no link is open.
    public let shareExpiresAt: Int64?

    public init(cardId: UUID, stages: Int, partners: Int, decisions: Int, savedAt: Int64, shareVersion: UUID, shareExpiresAt: Int64?) {
        self.cardId = cardId
        self.stages = stages
        self.partners = partners
        self.decisions = decisions
        self.savedAt = savedAt
        self.shareVersion = shareVersion
        self.shareExpiresAt = shareExpiresAt
    }

    public var id: UUID { cardId }

    public static let maxStages = 128
    public static let maxDecisions = 4

    /// The engine's field limits.
    public var valid: Bool {
        (1...Self.maxStages).contains(stages) && (0...stages).contains(partners) &&
            (0...Self.maxDecisions).contains(decisions) && partners + decisions <= stages &&
            savedAt > 0 && (shareExpiresAt.map { $0 > savedAt } ?? true)
    }

    /// The same finished run with the same three numbers and time (the share version may differ).
    public func sameRun(as other: QuestCertCard) -> Bool {
        cardId == other.cardId && savedAt == other.savedAt && stages == other.stages &&
            partners == other.partners && decisions == other.decisions
    }

    var savedDate: Date { Date(timeIntervalSince1970: Double(savedAt) / 1_000) }
}

/// One reply of the card routes, as the engine reads it.
public struct QuestCertPage: Sendable, Equatable {
    public var items: [QuestCertCard]
    public var hasMore: Bool
    public var removed: UUID?
    /// Only on a share reply. Never logged, never stored.
    public var token: String?

    public init(items: [QuestCertCard], hasMore: Bool = false, removed: UUID? = nil, token: String? = nil) {
        self.items = items
        self.hasMore = hasMore
        self.removed = removed
        self.token = token
    }

    public static let size = 20
}

/// What the finished run gives the page: the three numbers come from the server's recap, never from a link.
public struct QuestCertRun: Sendable, Hashable {
    public let teamID: Int
    public let roomID: String
    public let revision: Int
    public let stages: Int
    public let partners: Int
    public let decisions: Int
    /// Shown on the owner's own ticket only; never part of what other people see.
    public let title: String
    public let cover: String?

    public init(teamID: Int, roomID: String, revision: Int, stages: Int, partners: Int, decisions: Int, title: String, cover: String?) {
        self.teamID = teamID
        self.roomID = roomID
        self.revision = revision
        self.stages = stages
        self.partners = partners
        self.decisions = decisions
        self.title = title
        self.cover = cover
    }
}

/// The routes a reply is checked against.
public enum QuestCertRoute: Sendable, Equatable {
    case save(QuestCertRun)
    case list(before: UUID?)
    case read(UUID)
    case share(UUID, expectedVersion: UUID)
    case revoke(UUID, expectedVersion: UUID)
    case remove(UUID)
}

enum QuestCertLinkState: Equatable, Sendable {
    case noLink
    case open(hoursLeft: Int)
    case revoked
    case expired
}

/// A link made in this visit. The token sits only in the URL fragment; it lives in memory while the page is open.
struct QuestCertLink: Equatable, Sendable {
    let cardID: UUID
    let version: UUID
    let url: URL
}

enum QuestCertRules {
    static let linkLife: Int64 = 86_400_000
    static let clockSlack: Int64 = 60_000

    static func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1_000).rounded()) }

    static func active(_ card: QuestCertCard, at now: Date) -> Bool {
        guard let end = card.shareExpiresAt else { return false }
        return end > millis(now)
    }

    /// `revokedVersions`: versions this device saw revoked, so a closed link reads 收回了 rather than 还没有链接.
    static func linkState(_ card: QuestCertCard, now: Date, revoked: Bool) -> QuestCertLinkState {
        if let end = card.shareExpiresAt {
            let left = end - millis(now)
            if left <= 0 { return .expired }
            return .open(hoursLeft: Int((left + 3_600_000 - 1) / 3_600_000))
        }
        return revoked ? .revoked : .noLink
    }

    /// The engine's token shape: 43 characters of unpadded base64url for 32 bytes.
    static func canonicalToken(_ token: String) -> Bool {
        guard token.utf8.count == 43 else { return false }
        let padded = token.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "="
        guard let bytes = Data(base64Encoded: padded), bytes.count == 32 else { return false }
        return bytes.base64EncodedString().dropLast().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_") == token
    }

    /// Whether `page` is an acceptable reply to `route` (the engine's `matches`).
    static func accepts(_ page: QuestCertPage, for route: QuestCertRoute, now: Date = .now) -> Bool {
        guard page.items.allSatisfy(\.valid), page.items.count <= QuestCertPage.size,
              !page.hasMore || page.items.count == QuestCertPage.size,
              Set(page.items.map(\.id)).count == page.items.count else { return false }
        if case .remove(let id) = route { return page.removed == id && page.items.isEmpty && page.token == nil }
        guard page.removed == nil else { return false }
        if case .share(let id, let version) = route {
            guard page.items.count == 1, let card = page.items.first, card.id == id, card.shareVersion != version,
                  active(card, at: now), let end = card.shareExpiresAt,
                  end <= millis(now) + linkLife + clockSlack, let token = page.token else { return false }
            return canonicalToken(token)
        }
        guard page.token == nil else { return false }
        switch route {
        case .save(let run):
            guard page.items.count == 1, let card = page.items.first else { return false }
            return card.stages == run.stages && card.partners == run.partners && card.decisions == run.decisions
        case .list(let before):
            return !page.items.contains { $0.id == before }
        case .read(let id):
            return page.items.count == 1 && page.items.first?.id == id
        case .revoke(let id, let version):
            guard page.items.count == 1, let card = page.items.first else { return false }
            return card.id == id && card.shareVersion != version && card.shareExpiresAt == nil
        case .share, .remove:
            return false
        }
    }

    /// Appends an older page; nil when it repeats a card already shown (no doubles).
    static func appending(_ older: [QuestCertCard], to shown: [QuestCertCard]) -> [QuestCertCard]? {
        guard Set(shown.map(\.id)).isDisjoint(with: older.map(\.id)) else { return nil }
        return shown + older
    }

    /// Newest first, as the server pages them.
    static func newestFirst(_ cards: [QuestCertCard]) -> [QuestCertCard] {
        cards.sorted { $0.savedAt != $1.savedAt ? $0.savedAt > $1.savedAt : $0.cardId.uuidString > $1.cardId.uuidString }
    }

    /// The link: the share origin with the token only in the fragment (never in the path or query, never sent back).
    static func link(origin: URL, token: String) -> URL? {
        guard canonicalToken(token), var parts = URLComponents(url: origin, resolvingAgainstBaseURL: false),
              parts.scheme == "https", parts.query == nil, parts.fragment == nil else { return nil }
        parts.fragment = token
        return parts.url
    }

    /// What other people see, and the only text that goes into the share sheet: the three numbers, nothing else.
    /// No name, no story title, no date, no place.
    static func shared(_ card: QuestCertCard, en: Bool) -> String {
        en ? "Chein · A finished story: \(card.stages) chapters · \(card.partners) solved together · \(card.decisions) forks"
            : "城瘾 · 一张通关凭证：\(card.stages) 章走完 · \(card.partners) 题一起解开 · \(card.decisions) 个岔路口"
    }

    /// 今天收下 / 12月21日 on the owner's own stub.
    static func dayLabel(_ card: QuestCertCard, now: Date, calendar: Calendar = .current, en: Bool) -> String {
        let day = card.savedDate
        if calendar.isDate(day, inSameDayAs: now) { return en ? "Kept today" : "今天收下" }
        let parts = calendar.dateComponents([.month, .day], from: day)
        let month = parts.month ?? 1, date = parts.day ?? 1
        if en {
            let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            return "\(names[max(0, min(11, month - 1))]) \(date)"
        }
        return "\(month)月\(date)日"
    }
}

/// The story title and cover of a stub. The card routes carry neither, so the device keeps them for its own stubs
/// (never sent anywhere, removed with the card). Listed under "Needs from the server" in the PR.
/// Stored per account, and cleared for every account at sign-out and account deletion (`clearAll`, called from the
/// app's logout). Nothing is stored while no account is signed in.
public struct QuestCertLabels {
    public struct Label: Codable, Equatable, Sendable {
        public var title: String
        public var cover: String?
        public init(title: String, cover: String?) { self.title = title; self.cover = cover }
    }

    /// Posted by `clearAll`: an open page drops the old account's stubs and reads again.
    public static let accountDidChange = Notification.Name("quest-cert.account-did-change")
    static let prefix = "quest-cert.labels."
    static let index = "quest-cert.labels-accounts"
    /// The single shared key of the first version (before labels were per account).
    static let legacy = "quest-cert.labels"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    static func key(_ account: String) -> String { prefix + account }

    private func all(_ account: String?) -> [String: Label] {
        guard let account, !account.isEmpty, let data = defaults.data(forKey: Self.key(account)),
              let map = try? JSONDecoder().decode([String: Label].self, from: data) else { return [:] }
        return map
    }

    func label(_ id: UUID, account: String?) -> Label? { all(account)[id.uuidString] }

    func set(_ label: Label?, for id: UUID, account: String?) {
        guard let account, !account.isEmpty else { return }
        var map = all(account)
        map[id.uuidString] = label
        if map.isEmpty {
            clear(account: account)
            return
        }
        guard let data = try? JSONEncoder().encode(map) else { return }
        defaults.set(data, forKey: Self.key(account))
        var known = Set(defaults.stringArray(forKey: Self.index) ?? [])
        if known.insert(account).inserted { defaults.set(known.sorted(), forKey: Self.index) }
    }

    /// Removes one account's labels.
    public func clear(account: String) {
        defaults.removeObject(forKey: Self.key(account))
        var known = Set(defaults.stringArray(forKey: Self.index) ?? [])
        if known.remove(account) != nil { defaults.set(known.sorted(), forKey: Self.index) }
    }

    /// Sign-out and account deletion: removes every account's labels and tells an open page.
    public static func clearAll(defaults: UserDefaults = .standard) {
        for account in defaults.stringArray(forKey: index) ?? [] { defaults.removeObject(forKey: key(account)) }
        defaults.removeObject(forKey: index)
        defaults.removeObject(forKey: legacy)
        NotificationCenter.default.post(name: accountDidChange, object: nil)
    }
}
