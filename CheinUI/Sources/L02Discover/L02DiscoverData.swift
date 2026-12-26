import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// MARK: - Live data for the L02Discover pages (part a: home-feed, topic-list, activity-list, search,
// search-results, search-map).
//
// The app registers `L02DiscoverData` at launch (`App/CheinDataL02DiscoverLive.swift`). Pages resolve it with
// `CheinData.resolve(L02DiscoverData.self)`; when nothing is registered (previews, CheinHost, tests) they keep the
// prototype sample data and every prototype state.

/// What a home / topic card is.
public enum L02LiveKind: String, Sendable, Equatable {
    case topic
    case activity
}

/// The three home rails (首页 推荐主题 / 附近活动 / 即将开始).
public enum L02LiveSection: String, Sendable, Equatable {
    case recommended
    case nearby
    case upcoming
}

/// One topic or activity row, already in display text (server text is not translated).
public struct L02LiveCard: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: L02LiveKind
    public var title: String
    public var intro: String
    /// Category or club label above the title.
    public var eyebrow: String
    public var tags: [String]
    /// Lowest price in yuan. Nil is unknown (shown as —), 0 is free.
    public var price: Int?
    /// Start time display text; empty means long-term open.
    public var time: String
    public var place: String
    public var cover: String?
    public var distance: String?
    public var beta: Bool
    /// Topic product type (1 城市定向, 2 自由探索); nil when not sent.
    public var productType: Int?
    /// Topic stop count (`locationCount`); nil when not sent.
    public var stops: Int?

    public init(id: String, kind: L02LiveKind, title: String, intro: String = "", eyebrow: String = "",
                tags: [String] = [], price: Int? = nil, time: String = "", place: String = "",
                cover: String? = nil, distance: String? = nil, beta: Bool = false,
                productType: Int? = nil, stops: Int? = nil) {
        self.productType = productType
        self.stops = stops
        self.id = id
        self.kind = kind
        self.title = title
        self.intro = intro
        self.eyebrow = eyebrow
        self.tags = tags
        self.price = price
        self.time = time
        self.place = place
        self.cover = cover
        self.distance = distance
        self.beta = beta
    }
}

/// One page of the 主题 / 活动 stream.
public struct L02LivePage: Sendable, Equatable {
    public var cards: [L02LiveCard]
    public var page: Int
    public var hasMore: Bool

    public init(cards: [L02LiveCard], page: Int, hasMore: Bool) {
        self.cards = cards
        self.page = page
        self.hasMore = hasMore
    }
}

/// One official event (官方活动). `bucket`: 0 进行中, 1 即将上线, 2 已结束, -1 unknown status.
public struct L02LiveEvent: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var bucket: Int
    public var time: String
    public var city: String
    public var people: Int?
    /// My progress 0…100, or -1 when there is none.
    public var percent: Int
    public var mine: Bool
    public var cover: String?

    public init(id: String, title: String, subtitle: String = "", bucket: Int, time: String = "", city: String = "",
                people: Int? = nil, percent: Int = -1, mine: Bool = false, cover: String? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.bucket = bucket
        self.time = time
        self.city = city
        self.people = people
        self.percent = percent
        self.mine = mine
        self.cover = cover
    }
}

/// The official event list plus whether the 我的 tab could be read.
public struct L02LiveEvents: Sendable, Equatable {
    public var events: [L02LiveEvent]
    public var signedIn: Bool
    /// The 我的 read failed (rows on the public tabs still show).
    public var mineFailed: Bool
    /// `GET api/official/can-publish` answered true: the ⋯ menu offers 我发布的 (MP activity/list `canPublish`).
    public var canPublish: Bool

    public init(events: [L02LiveEvent], signedIn: Bool, mineFailed: Bool = false, canPublish: Bool = false) {
        self.events = events
        self.signedIn = signedIn
        self.mineFailed = mineFailed
        self.canPublish = canPublish
    }
}

/// A search category from the server.
public struct L02LiveCategory: Sendable, Equatable, Identifiable {
    public var id: Int
    public var name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

/// The search entry page: suggested keywords and categories.
public struct L02LiveSearchEntry: Sendable, Equatable {
    public var hot: [String]
    public var categories: [L02LiveCategory]
    public var categoriesFailed: Bool

    public init(hot: [String], categories: [L02LiveCategory], categoriesFailed: Bool = false) {
        self.hot = hot
        self.categories = categories
        self.categoriesFailed = categoriesFailed
    }
}

/// A search request. Days are `yyyy-MM-dd`; prices are yuan.
public struct L02LiveSearchQuery: Sendable, Equatable {
    public var keyword: String
    public var categoryID: Int?
    public var startDay: String?
    public var endDay: String?
    public var minPrice: Int?
    public var maxPrice: Int?
    /// search-map 商家发现: 探索标签, 城市角色 and the 品类 name (the adapter looks up the server's id for it).
    public var tag: String = ""
    public var cityRole: String = ""
    public var merchantCategory: String = ""
    /// search-map: the city chosen on city-picker; empty when none was chosen.
    public var city: String = ""
    /// search-map: the centre the player moved the map to (搜索这片区域); nil searches the city or the roam area.
    public var area: L02LiveArea? = nil
    /// search-map: search around the player's own fix, read after a tap on 定位.
    public var nearMe: Bool = false

    public init(keyword: String, categoryID: Int? = nil, startDay: String? = nil, endDay: String? = nil,
                minPrice: Int? = nil, maxPrice: Int? = nil) {
        self.keyword = keyword
        self.categoryID = categoryID
        self.startDay = startDay
        self.endDay = endDay
        self.minPrice = minPrice
        self.maxPrice = maxPrice
    }
}

/// One search result. `type`: topic, activity, club or merchant.
public struct L02LiveResult: Sendable, Equatable, Identifiable {
    public var id: String
    public var type: String
    public var title: String
    public var detail: String
    public var tags: [String]
    public var cover: String?

    public init(id: String, type: String, title: String, detail: String = "", tags: [String] = [], cover: String? = nil) {
        self.id = id
        self.type = type
        self.title = title
        self.detail = detail
        self.tags = tags
        self.cover = cover
    }
}

public struct L02LiveResults: Sendable, Equatable {
    public var results: [L02LiveResult]
    /// 俱乐部 search was refused for this account; the other lanes still show.
    public var clubDenied: Bool
    /// all-in 6 reasons: the lanes (`topic`, `activity`) whose page came back full, so a next page may exist.
    public var moreKinds: Set<String>

    public init(results: [L02LiveResult], clubDenied: Bool = false, moreKinds: Set<String> = []) {
        self.results = results
        self.clubDenied = clubDenied
        self.moreKinds = moreKinds
    }
}

/// One pin on 地图找活动.
public struct L02LiveMapPoint: Sendable, Equatable, Identifiable {
    public var id: String
    public var merchant: Bool
    public var name: String
    public var tags: [String]
    public var address: String
    public var start: String
    public var end: String
    public var latitude: Double
    public var longitude: Double
    public var topicID: String
    /// A city node that is no shop (an ordinary place); events and shops are false.
    public var place: Bool
    /// The server's picture (https), nil when it sent none.
    public var cover: String?
    /// The shop behind a shop pin (`merchantId`), "" when the server sent none.
    public var merchantID: String

    public init(id: String, merchant: Bool, name: String, tags: [String] = [], address: String = "", start: String = "",
                end: String = "", latitude: Double, longitude: Double, topicID: String = "", place: Bool = false,
                cover: String? = nil, merchantID: String = "") {
        self.place = place
        self.cover = cover
        self.merchantID = merchantID
        self.id = id
        self.merchant = merchant
        self.name = name
        self.tags = tags
        self.address = address
        self.start = start
        self.end = end
        self.latitude = latitude
        self.longitude = longitude
        self.topicID = topicID
    }
}

public struct L02LiveMap: Sendable, Equatable {
    public var points: [L02LiveMapPoint]
    /// No search area has been chosen yet (the player picks it on the roam map or allows location).
    public var needsArea: Bool
    public var areaLabel: String
    /// The centre that was searched (the city, the roam area, the player's fix or the moved map).
    public var centre: L02LiveArea?
    /// The server has another page of events for the same search.
    public var hasMore: Bool

    public init(points: [L02LiveMapPoint], needsArea: Bool = false, areaLabel: String = "", centre: L02LiveArea? = nil,
                hasMore: Bool = false) {
        self.points = points
        self.needsArea = needsArea
        self.areaLabel = areaLabel
        self.centre = centre
        self.hasMore = hasMore
    }
}

/// A point on the map in the map's own datum: GCJ-02 inside mainland China (as the server and MapKit there use),
/// WGS-84 elsewhere.
public struct L02LiveArea: Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// The answer to a tap on 定位 on search-map.
/// all-in 6 reasons, city-picker 当前定位: the home-city location consent as home reads it.
public enum L02HomeCityConsent: Sendable, Equatable {
    /// Signed out, revoked, not readable or not offered: no card and no 当前定位.
    case off
    /// Not on record yet: the consent card opens first.
    case ask
    /// On record: 当前定位 and 重新定位 are drawn.
    case given
}

/// One foreground fix matched on this device to the nearest supported city (the coordinate is never sent).
public enum L02HomeCityFix: Sendable, Equatable {
    case city(String)
    /// A fix, but no supported city within range.
    case outOfRange
    case denied
    case failed
}

public enum L02LiveLocate: Sendable, Equatable {
    case located(L02LiveArea)
    /// Location is off for the app (or for the phone): only Settings can change it.
    case denied
    /// No fix this time.
    case failed
}

/// Reads for 首页, 推荐主题, 官方活动, 搜索, 搜索结果 and 地图找活动. All reads; no writes.
@MainActor public protocol L02DiscoverData: AnyObject {
    var l02SignedIn: Bool { get }
    func l02HomeSection(_ section: L02LiveSection) async -> CheinLoad<[L02LiveCard]>
    func l02FeedPage(kind: L02LiveKind, page: Int) async -> CheinLoad<L02LivePage>
    func l02OfficialEvents() async -> CheinLoad<L02LiveEvents>
    func l02SearchEntry() async -> CheinLoad<L02LiveSearchEntry>
    /// Recent searches kept on this device (at most 10).
    func l02SearchHistory() -> [String]
    func l02RememberSearch(_ keyword: String) -> [String]
    func l02ClearSearchHistory()
    func l02Search(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveResults>
    /// all-in 6 reasons: search-results 加载更多: page `page` (2…) of one lane (`topic` or `activity`) of the same search.
    func l02SearchMore(_ query: L02LiveSearchQuery, kind: String, page: Int) async -> CheinLoad<L02LiveResults>
    func l02SearchMap(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveMap>
    /// search-map 加载更多: page `page` (2…) of the events of the same search, around `query.area`.
    func l02SearchMapMore(_ query: L02LiveSearchQuery, page: Int) async -> CheinLoad<L02LiveMap>
    /// Location is already allowed. Never prompts.
    var l02LocationAllowed: Bool { get }
    /// One foreground fix after a tap on 定位, through the app's permission flow. The fix is kept for the search only.
    func l02Locate() async -> L02LiveLocate
    /// u3-allin2-1226: club hosting is open (the gate Settings and the Clubs ＋ menu use for club-apply); home-feed
    /// draws 创建俱乐部 only then.
    var l02ClubHostingOpen: Bool { get }
    /// u3-allin2-1226: the 品类 of the map's 商家发现 as the server names them (type=MERCHANT).
    func l02MapCategories() async -> CheinLoad<[L02LiveCategory]>
    /// all-in 6 reasons: city-picker reads the home-city location consent before it draws 当前定位.
    func l02HomeCityConsent() async -> L02HomeCityConsent
    /// 同意定位 on the consent card, as home: the consent is recorded (a failed record says so once).
    func l02AgreeHomeCity() async -> Bool
    /// 暂不定位 on the consent card, kept on this device as home keeps it.
    func l02DeclineHomeCity()
    /// One foreground fix for 当前定位 / 重新定位, matched on this device to a 首页 city.
    func l02LocateHomeCity() async -> L02HomeCityFix
}

public extension L02DiscoverData {
    func l02SearchMore(_ query: L02LiveSearchQuery, kind: String, page: Int) async -> CheinLoad<L02LiveResults> { .failed(message: "notConfigured") }
    func l02SearchMapMore(_ query: L02LiveSearchQuery, page: Int) async -> CheinLoad<L02LiveMap> { .failed(message: "notConfigured") }
    var l02LocationAllowed: Bool { false }
    func l02Locate() async -> L02LiveLocate { .failed }
    var l02ClubHostingOpen: Bool { false }
    func l02MapCategories() async -> CheinLoad<[L02LiveCategory]> { .failed(message: "notConfigured") }
    func l02HomeCityConsent() async -> L02HomeCityConsent { .off }
    func l02AgreeHomeCity() async -> Bool { false }
    func l02DeclineHomeCity() {}
    func l02LocateHomeCity() async -> L02HomeCityFix { .failed }
}

// MARK: - lane helpers

@MainActor
enum L02Live {
    /// The registered provider, or nil in previews / CheinHost / tests.
    static var data: (any L02DiscoverData)? { CheinData.resolve(L02DiscoverData.self) }

    /// Pages in this part that show their own native page with live data once a provider is registered.
    static let nativePages: Set<String> = ["home-feed", "topic-list", "activity-list", "search", "search-results", "search-map"]

    /// A server text in both languages. The server sends one name; a name `L02ProtoEnglish.pair` knows (the app's
    /// own category words, QA-389) gets its English, any other stays as the server sent it.
    static func copy(_ text: String) -> CheinCopy { CheinCopy(zh: text, en: L02ProtoEnglish.pair[text] ?? text) }

    static func state<Value: Sendable>(_ load: CheinLoad<Value>) -> String {
        switch load {
        case .loading: return "loading"
        case .loaded: return "normal"
        case .empty: return "empty"
        case .failed: return "error"
        }
    }

    /// How many results a search returned; nil when it failed.
    static func count(_ load: CheinLoad<L02LiveResults>) -> Int? {
        switch load {
        case .loaded(let value): return value.results.count
        case .empty: return 0
        case .failed, .loading: return nil
        }
    }

    static func value<Value: Sendable>(_ load: CheinLoad<Value>) -> Value? {
        if case .loaded(let value) = load { return value }
        return nil
    }

    static func topic(_ card: L02LiveCard) -> L02Topic {
        let place = copy(card.place.isEmpty ? "—" : district(card.place))
        let line = [card.place, card.time].filter { !$0.isEmpty }.joined(separator: " · ")
        let label: CheinCopy = card.eyebrow.isEmpty ? (card.tags.first.map { copy($0) } ?? productType(card.productType)) : copy(card.eyebrow)
        return L02Topic(
            id: card.id,
            title: copy(card.title),
            sub: copy(card.intro),
            tag: label,
            meta: card.tags.isEmpty ? stops(card.stops) : copy(card.tags.joined(separator: " · ")),
            place: place,
            price: card.price ?? 0,
            beta: card.beta,
            line: copy(line.isEmpty ? card.intro : line),
            dist: card.distance.map { copy($0) },
            kind: copy(card.eyebrow.isEmpty ? (card.tags.first ?? "") : card.eyebrow),
            cover: card.cover,
            unknownPrice: card.price == nil
        )
    }

    /// `.tcard .k` plate when the topic has no category: its product type.
    static func productType(_ type: Int?) -> CheinCopy {
        switch type {
        case 1: return CheinCopy(zh: "城市定向", en: "City Orienteering")
        case 2: return CheinCopy(zh: "自由探索", en: "Free Explore")
        default: return CheinCopy(zh: "", en: "")
        }
    }

    static func stops(_ count: Int?) -> CheinCopy {
        guard let count, count > 0 else { return CheinCopy(zh: "", en: "") }
        return CheinCopy(zh: "\(count) 个点位", en: count == 1 ? "1 stop" : "\(count) stops")
    }

    /// `上海市黄浦区南京东路 188 号` → `黄浦区` (the card's place pill is the district); other text stays as sent.
    static func district(_ address: String) -> String {
        let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        var start = text.startIndex
        if let city = text.range(of: "市") { start = city.upperBound }
        let rest = text[start...]
        for marker in ["区", "县"] {
            if let end = rest.range(of: marker) {
                let name = String(rest[rest.startIndex..<end.upperBound])
                if name.count >= 2 && name.count <= 6 { return name }
            }
        }
        return text
    }

    static func feedCard(_ card: L02LiveCard) -> L02FeedCard {
        L02FeedCard(
            id: card.id,
            name: copy(card.title),
            eyebrow: card.eyebrow.isEmpty
                ? (card.kind == .activity ? CheinCopy(zh: "活动", en: "Event") : CheinCopy(zh: "主题", en: "Theme"))
                : copy(card.eyebrow),
            tags: card.tags.prefix(2).map { copy($0) },
            price: card.price ?? 0,
            time: card.time.isEmpty ? L02Copy.openLong : copy(card.time),
            place: copy(card.place.isEmpty ? "—" : card.place),
            page: card.kind == .activity ? "activity-detail" : "topic-detail",
            day: "",
            cover: card.cover,
            unknownPrice: card.price == nil
        )
    }

    static func upcoming(_ card: L02LiveCard) -> L02Upcoming {
        L02Upcoming(
            id: card.id,
            name: copy(card.title),
            remaining: card.time.isEmpty ? CheinCopy(zh: "即将开始", en: "Starting soon") : copy(card.time),
            page: card.kind == .activity ? "activity-detail" : "topic-detail",
            cover: card.cover
        )
    }

    static func event(_ item: L02LiveEvent) -> L02Event {
        let status: CheinCopy
        let tone: String
        switch item.bucket {
        case 0: status = CheinCopy(zh: "进行中", en: "In progress"); tone = "success"
        case 1: status = CheinCopy(zh: "即将上线", en: "Coming soon"); tone = "warning"
        case 2: status = CheinCopy(zh: "已结束", en: "Ended"); tone = ""
        default: status = CheinCopy(zh: "—", en: "—"); tone = ""
        }
        return L02Event(
            id: item.id,
            title: copy(item.title),
            sub: copy(item.subtitle),
            // Unknown statuses show only under 我的 (the old list kept them out of the three status tabs).
            tab: item.bucket,
            status: status,
            live: item.bucket == 0,
            tone: tone,
            time: copy(item.time.isEmpty ? "—" : item.time),
            city: copy(item.city.isEmpty ? "—" : item.city),
            people: item.people,
            pct: item.percent,
            gap: nil,
            mine: item.mine,
            hasCover: item.cover != nil,
            cover: item.cover
        )
    }

    static func result(_ item: L02LiveResult) -> L02Result {
        let label: CheinCopy
        let page: String
        switch item.type {
        case "topic": label = CheinCopy(zh: "主题", en: "Themes"); page = "topic-detail"
        case "activity": label = CheinCopy(zh: "活动", en: "Events"); page = "activity-detail"
        case "club": label = CheinCopy(zh: "俱乐部", en: "Club"); page = "club-detail"
        default: label = CheinCopy(zh: "商家", en: "Merchant"); page = "poi-detail"
        }
        return L02Result(
            id: "\(item.type)-\(item.id)",
            type: item.type,
            label: label,
            title: copy(item.title),
            detail: copy(item.detail),
            tags: item.tags.map { copy($0) },
            page: page,
            price: nil,
            day: "",
            cover: item.cover,
            item: item.id
        )
    }

    /// The results page's filter, as a live query.
    static func query(keyword: String, categoryID: Int?, filter: L02Filter) -> L02LiveSearchQuery {
        var start: String?
        var end: String?
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let now = Date()
        switch filter.date {
        case "1":
            start = formatter.string(from: now)
            end = start
        case "2":
            let tomorrow = Calendar(identifier: .gregorian).date(byAdding: .day, value: 1, to: now) ?? now
            start = formatter.string(from: tomorrow)
            end = start
        case "3":
            start = formatter.date(from: filter.start) == nil ? nil : filter.start
            end = formatter.date(from: filter.end) == nil ? nil : filter.end
            // u3-allin-1226: a start after the end is refused by Core's validate() before any request, which the page
            // showed as a network error that 重试 never cleared. The two days are sent in order instead.
            if let first = start, let last = end, first > last {
                start = last
                end = first
            }
        default:
            break
        }
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        return L02LiveSearchQuery(
            keyword: trimmed,
            categoryID: categoryID,
            startDay: start,
            endDay: end,
            minPrice: filter.minPrice > 0 ? filter.minPrice : nil,
            maxPrice: filter.maxPrice < 500 ? filter.maxPrice : nil
        )
    }
}

/// A live cover when the server sent one. A cover that is missing or cannot load (ATS-blocked `http://`, a dead link,
/// a non-image body) shows the shared placeholder; the prototype picture stands in only where no live data is
/// registered (previews, CheinHost, tests). `http://` and protocol-relative `//host/…` links are read over https,
/// since the app has no ATS exception for plain http.
struct L02LivePicture: View {
    let url: String?
    let fallback: String
    var title = ""

    static func link(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        #if DEBUG
        // The scripted `live` host states (U3DiscoverLiveSample) hand bundled pictures by file address.
        if text.hasPrefix("file://"), let file = URL(string: text), file.isFileURL { return file }
        #endif
        if text.hasPrefix("//") { text = "https:" + text }
        if text.lowercased().hasPrefix("http://") { text = "https://" + String(text.dropFirst(7)) }
        guard let link = URL(string: text), link.scheme?.lowercased() == "https",
              let host = link.host, !host.isEmpty else { return nil }
        return link
    }

    /// A bundled sample never stands in for a live picture (QA-404).
    static func showsSample(_ state: CheinPictureState, live: Bool, title: String) -> Bool {
        !live && (state == .noAddress || (state == .failed && title.isEmpty))
    }

    var body: some View {
        let live = L02Live.data != nil
        if let link = Self.link(url) {
            CheinRemotePicture(url: link) { state in stand(state, live: live) }
        } else {
            stand(.noAddress, live: live)
        }
    }

    @ViewBuilder private func stand(_ state: CheinPictureState, live: Bool) -> some View {
        if Self.showsSample(state, live: live, title: title) {
            CheinPicture(fallback)
        } else {
            CheinPicturePlaceholder(state, title: title, fill: CheinPaper.card, ink: CheinPaper.ink2)
        }
    }
}

/// The way into a shop that the row knows only by its shop id (`api/merchant/list`): `poi-detail` with only
/// `merchantId`. The page reads the shop's place itself (找不到这个节点 for a closed shop, 重试 when no answer comes,
/// 登录 for a guest); `id` / `poiId` would win over it there, so they are never sent with it.
enum L02ShopWay {
    /// The params for `poi-detail`, or nil when the id is no positive whole number (the row then stays plain).
    static func params(_ shopID: String?) -> [String: String]? {
        guard let raw = shopID?.trimmingCharacters(in: .whitespacesAndNewlines), let id = Int(raw), id > 0 else { return nil }
        return ["merchantId": String(id)]
    }
}
