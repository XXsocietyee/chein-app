import Foundation
import SwiftUI
import CheinRoute
import CheinDesign
import CheinAssets

// Live data for the L05Journey pages that used to open an old session screen:
// journey-promo, journey-xmas, p3-badge-wall, p3-stamp-album, p3-stamp-camera, p3-object-cards.
//
// The app registers `L05JourneyData` (App/CheinDataL05JourneyLive.swift). When nothing is registered
// (previews, CheinHost, tests) every page keeps its prototype sample data and states.

/// `CheinLoad.failed(message:)` value meaning "the account is signed out or the session expired":
/// pages show their prototype `signed-out` state instead of the error state.
public let L05JourneySignedOut = "signed-out"
/// `CheinLoad.failed(message:)` value meaning "this account may not read it": pages show `no-permission`.
public let L05JourneyNoPermission = "no-permission"

@MainActor public protocol L05JourneyData: AnyObject {
    /// A signed-in account is present (guest pages show the prototype's signed-out state).
    var l05IsSignedIn: Bool { get }

    /// Counts the changes of the signed-in account; read in a page's body (Observation). A page opened before the
    /// saved sign-in is back, or by the account before, reads again when it changes.
    var l05AccountEpoch: Int { get }

    /// journey-promo: `GET /api/marketing/affiliate/summary` (read only; no payout or withdraw).
    func l05Promo() async -> CheinLoad<L05JourneyPromoLive>

    /// journey-xmas: whether the 圣诞寻树 routes are live, plus per-city tree / route counts and the cards
    /// collected on this device. `.failed` shows 暂时无法查看圣诞路线.
    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive>

    /// p3-badge-wall: identity badges and medals. `.empty` = nothing lit and nothing to unlock.
    func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive>

    /// p3-stamp-album: one page (1-based) of the stamp album.
    func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive>

    /// p3-object-cards: the latest cards in one category (`all`, `food`, `books`, `bags`, `clothing`,
    /// `electronics`, `daily`, `toys`, `other`).
    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive>

    /// Rename an object card (`api/object-card/rename`).
    func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult

    /// p3-stamp-camera: the live camera may upload and create a stamp for this account.
    var l05StampCameraEnabled: Bool { get }

    /// p3-stamp-camera: upload a captured photo (JPEG) and create the stamp. The app crops to 4:5,
    /// strips metadata and uses the existing upload + `api/roam/stamp/create` path.
    func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult
}

public extension L05JourneyData {
    /// A provider whose account never changes while a page is open (samples, fixtures, tests).
    var l05AccountEpoch: Int { 0 }
}

// MARK: - journey-promo

public struct L05JourneyPromoBucket: Sendable, Identifiable {
    /// `pending` 待确认 · `confirmed` 已确认 · `paid` 已标记付款 · `reversed` 已冲销.
    public var kind: String
    /// Formatted amount (`¥12.00`); nil reads 多币种暂不合计 when `multiCurrency`, else 未知.
    public var amount: String?
    public var multiCurrency: Bool
    public var count: Int?
    public var id: String { kind }

    public init(kind: String, amount: String?, multiCurrency: Bool, count: Int?) {
        self.kind = kind
        self.amount = amount
        self.multiCurrency = multiCurrency
        self.count = count
    }
}

public struct L05JourneyPromoDeal: Sendable, Identifiable {
    public var id: String
    public var title: String?
    public var attributed: Int?
    public var paid: Int?
    public var refunded: Int?

    public init(id: String, title: String?, attributed: Int?, paid: Int?, refunded: Int?) {
        self.id = id
        self.title = title
        self.attributed = attributed
        self.paid = paid
        self.refunded = refunded
    }
}

public struct L05JourneyPromoLink: Sendable, Identifiable {
    public var id: String
    public var title: String?
    public var active: Bool
    /// Beijing day (`2026.12.20`).
    public var expires: String?
    /// The invitation's own link (landing with its token). Nil: the row shows its state only. Never logged.
    public var shareLink: String?

    public init(id: String, title: String?, active: Bool, expires: String?, shareLink: String? = nil) {
        self.id = id
        self.title = title
        self.active = active
        self.expires = expires
        self.shareLink = shareLink
    }
}

public struct L05JourneyPromoLive: Sendable {
    public var buckets: [L05JourneyPromoBucket]
    public var heldOrders: Int?
    public var deals: [L05JourneyPromoDeal]
    public var links: [L05JourneyPromoLink]
    /// Mini-program `hasRecords`: allocations or deals. Links alone still read 暂无可核实记录.
    public var hasRecords: Bool { !buckets.isEmpty || !deals.isEmpty }

    public init(buckets: [L05JourneyPromoBucket], heldOrders: Int?, deals: [L05JourneyPromoDeal], links: [L05JourneyPromoLink]) {
        self.buckets = buckets
        self.heldOrders = heldOrders
        self.deals = deals
        self.links = links
    }
}

// MARK: - journey-xmas

public struct L05JourneyXmasCity: Sendable, Identifiable {
    public var id: String
    public var trees: Int
    public var routes: Int
    /// Cards collected on this device for this city (shown as 已点亮 N when > 0).
    public var lit: Int

    public init(id: String, trees: Int, routes: Int, lit: Int) {
        self.id = id
        self.trees = trees
        self.routes = routes
        self.lit = lit
    }
}

public struct L05JourneyXmasLive: Sendable {
    public var cities: [L05JourneyXmasCity]

    public init(cities: [L05JourneyXmasCity]) {
        self.cities = cities
    }
}

// MARK: - p3-badge-wall

public struct L05JourneyBadgeLive: Sendable, Identifiable {
    public enum Family: String, Sendable {
        case identity, city, achievement
    }

    public var id: String
    public var code: String
    public var family: Family
    public var name: String
    public var nameEn: String
    /// Identity track 0…4 (探索 / 创造 / 组织 / 连接 / 共创); 0 for medals.
    public var track: Int
    public var statement: String
    public var condition: String
    /// `YYYY-MM-DD` when lit and dated.
    public var obtained: String?
    public var locked: Bool
    public var image: String

    public init(id: String, code: String, family: Family, name: String, nameEn: String, track: Int, statement: String,
                condition: String, obtained: String?, locked: Bool, image: String) {
        self.id = id
        self.code = code
        self.family = family
        self.name = name
        self.nameEn = nameEn
        self.track = track
        self.statement = statement
        self.condition = condition
        self.obtained = obtained
        self.locked = locked
        self.image = image
    }
}

public struct L05JourneyBadgeWallLive: Sendable {
    public var badges: [L05JourneyBadgeLive]
    /// Identities arrived but medals did not (prototype `partial`).
    public var partial: Bool

    public init(badges: [L05JourneyBadgeLive], partial: Bool) {
        self.badges = badges
        self.partial = partial
    }
}

// MARK: - p3-stamp-album

public struct L05JourneyStampLive: Sendable, Identifiable {
    public var id: String
    public var picture: String
    public var caption: String
    /// `MM.dd`.
    public var date: String

    public init(id: String, picture: String, caption: String, date: String) {
        self.id = id
        self.picture = picture
        self.caption = caption
        self.date = date
    }
}

public struct L05JourneyStampPageLive: Sendable {
    public var stamps: [L05JourneyStampLive]
    public var hasMore: Bool

    public init(stamps: [L05JourneyStampLive], hasMore: Bool) {
        self.stamps = stamps
        self.hasMore = hasMore
    }
}

// MARK: - p3-stamp-camera

public enum L05JourneyStampSaveResult: Sendable {
    case saved(id: Int)
    /// Upload or create failed; the photo is kept so the player can retry.
    case failed
    /// The camera write is not available for this account or deployment.
    case unavailable
}

// MARK: - p3-object-cards

public struct L05JourneyObjectLive: Sendable, Identifiable {
    public var id: String
    public var title: String
    /// Lane category key (`food`, `books`, …, `other`).
    public var category: String
    public var place: String
    public var picture: String
    public var generating: Bool

    public init(id: String, title: String, category: String, place: String, picture: String, generating: Bool) {
        self.id = id
        self.title = title
        self.category = category
        self.place = place
        self.picture = picture
        self.generating = generating
    }
}

public struct L05JourneyObjectsLive: Sendable {
    public var objects: [L05JourneyObjectLive]

    public init(objects: [L05JourneyObjectLive]) {
        self.objects = objects
    }
}

public enum L05JourneyRenameResult: Sendable {
    case renamed(title: String)
    /// The request did not arrive (network); nothing changed.
    case dropped
    /// The server refused; its sentence when it sent one.
    case failed(message: String?)
}

// MARK: - Lane helpers

/// Live lists the sheets and the 3D page read by index or id (they open after the list page loaded).
enum L05JourneyLiveCache {
    nonisolated(unsafe) static var badges: [L05Badge] = []
    nonisolated(unsafe) static var objects: [L05Object] = []
}

enum L05JourneyLive {
    @MainActor static var data: L05JourneyData? { CheinData.resolve(L05JourneyData.self) }

    /// `CheinLoad.failed(message:)` value for a read this build does not have (outside the China market).
    static let unavailable = "unavailable"

    /// The journey reads (runs, seats, invitations and earnings share one source) do not exist in this build.
    @MainActor static var runsClosed: Bool { CheinData.resolve(L05JourneySettleData.self)?.l05ReadsRuns == false }

    /// Maps a failed live read onto the prototype state that page already draws.
    static func failedState(_ message: String) -> String {
        if message == L05JourneySignedOut { return "signed-out" }
        if message == L05JourneyNoPermission { return "no-permission" }
        return "error"
    }

    static func copy(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: text) }

    static func glyph(_ name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "★" }
        return String(first)
    }

    static func tone(_ seed: String) -> Int {
        let sum = seed.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return ((sum % 4) + 4) % 4
    }

    /// 12月10日, with its year when that is not this one: an old badge is not read as a new one.
    static func day(_ value: String?, lang: CheinLang, thisYear: Int = CheinZone.calendar(CheinZone.player).component(.year, from: Date())) -> CheinCopy? {
        guard let value, value.count >= 10 else { return nil }
        let parts = value.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let month = months[min(max(parts[1] - 1, 0), 11)]
        guard parts[0] == thisYear else {
            return CheinCopy(zh: "\(parts[0])年\(parts[1])月\(parts[2])日", en: "\(month) \(parts[2]), \(parts[0])")
        }
        return CheinCopy(zh: "\(parts[1])月\(parts[2])日", en: "\(month) \(parts[2])")
    }

    static func badge(_ live: L05JourneyBadgeLive) -> L05Badge {
        let tracks: [CheinCopy] = [
            CheinCopy(zh: "探索", en: "Explore"), CheinCopy(zh: "创造", en: "Create"), CheinCopy(zh: "组织", en: "Organize"),
            CheinCopy(zh: "连接", en: "Connect"), CheinCopy(zh: "共创", en: "Co-create")
        ]
        let group: CheinCopy
        let rarity: CheinCopy
        let detail: CheinCopy
        switch live.family {
        case .identity:
            group = CheinCopy(zh: "身份", en: "Identities")
            rarity = tracks[tracks.indices.contains(live.track) ? live.track : 0]
            detail = copy(live.statement)
        case .city:
            group = L05Badges.city
            rarity = L05Badges.cityRarity
            detail = L05Badges.reward
        case .achievement:
            group = L05Badges.feat
            rarity = L05Badges.featRarity
            detail = CheinCopy(zh: "", en: "")
        }
        let name = CheinCopy(zh: live.name, en: live.nameEn.isEmpty ? live.name : live.nameEn)
        let condition = live.condition.trimmingCharacters(in: .whitespacesAndNewlines)
        let meta: CheinCopy
        if live.locked {
            meta = condition.isEmpty ? CheinCopy(zh: "尚未点亮", en: "Not lit yet") : copy(condition)
        } else {
            meta = day(live.obtained, lang: .zh) ?? CheinCopy(zh: "已点亮", en: "Lit up")
        }
        return L05Badge(group: group, name: name, meta: meta, glyph: glyph(live.name), tone: tone(live.code.isEmpty ? live.id : live.code),
                        detail: detail, condition: copy(condition), rarity: rarity, locked: live.locked)
    }

    static func stamp(_ live: L05JourneyStampLive, index: Int) -> L05Stamp {
        let caption = live.caption.trimmingCharacters(in: .whitespacesAndNewlines)
        return L05Stamp(id: "st\(index)", place: caption.isEmpty ? CheinCopy(zh: "邮票", en: "Stamp") : copy(caption),
                        date: live.date, tone: index % 4, remote: live.picture.isEmpty ? nil : live.picture)
    }

    static func object(_ live: L05JourneyObjectLive, index: Int) -> L05Object {
        // No category from the server: the 其他 symbol, but no category name (the sheet leaves the row out).
        let known = L05Objects.categories.first { $0.key == live.category }
        let category = known ?? L05Objects.categories[L05Objects.categories.count - 1]
        let title = live.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return L05Object(id: live.id, title: title.isEmpty ? CheinCopy(zh: "藏品", en: "Collectible") : copy(title),
                         category: known?.name ?? CheinCopy(zh: "", en: ""), key: known?.key ?? "", place: copy(live.place), symbol: category.symbol, tone: index % 4,
                         generating: live.generating, remote: live.picture.isEmpty ? nil : live.picture)
    }
}

extension L05JourneyLive {
    static func renamed(_ object: L05Object, title: String) -> L05Object {
        L05Object(id: object.id, title: copy(title), category: object.category, key: object.key, place: object.place,
                  symbol: object.symbol, tone: object.tone, generating: object.generating, remote: object.remote)
    }
}

/// A bundled prototype picture, or a server image (`https://…`) loaded on demand.
struct L05JourneyPicture: View {
    let path: String
    var mode: ContentMode = .fill

    var body: some View {
        if path.hasPrefix("https://"), let url = URL(string: path) {
            CheinRemotePicture(url: url, mode: mode, fill: CheinColor.surface, ink: CheinColor.textSecondary)
        } else {
            CheinPicture(path, mode: mode)
        }
    }
}
