import CheinDesign
import CheinRoute
import Foundation

// MARK: - Live data for the 漫游 / 俱乐部 / 帖文 / 模板 roots and 本月足迹 (cloud data lane L01Frame)
//
// The app registers an `L01FrameData` (App/CheinDataL01FrameLive.swift) built from the same Core readers the old
// screens used. Pages resolve it with `CheinData.resolve(L01FrameData.self)`; when nothing is registered
// (previews, CheinHost, unit tests) they keep the prototype sample data, so every prototype state still renders.
// These types carry plain strings and numbers only — never Core types, tokens or ids beyond the public object id.

/// One club card (`.pcard.club-card`).
public struct L01LiveClub: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let city: String
    public let members: Int
    /// Upcoming groups (club home events) for this club. Nil: the server said nothing about this club's events.
    public let groups: Int?
    /// False when joining needs the owner's approval.
    public let free: Bool
    public let coverURL: String?

    public init(id: String, name: String, city: String, members: Int, groups: Int?, free: Bool, coverURL: String?) {
        self.id = id
        self.name = name
        self.city = city
        self.members = members
        self.groups = groups
        self.free = free
        self.coverURL = coverURL
    }
}

/// The three 俱乐部 tabs: 推荐 / 我加入的 / 附近.
public struct L01LiveClubs: Sendable, Equatable {
    public let recommended: [L01LiveClub]
    public let joined: [L01LiveClub]
    public let nearby: [L01LiveClub]
    /// False when 推荐 could not be read: the player's own clubs still show, and 推荐 offers 重试.
    public let recommendedRead: Bool

    public init(recommended: [L01LiveClub], joined: [L01LiveClub], nearby: [L01LiveClub], recommendedRead: Bool = true) {
        self.recommendedRead = recommendedRead
        self.recommended = recommended
        self.joined = joined
        self.nearby = nearby
    }

    public var isEmpty: Bool { recommended.isEmpty && joined.isEmpty && nearby.isEmpty }
}

/// 主页 › 帖文: the own posts read so far and whether the author has older ones.
public struct L01LiveOwnPosts: Sendable, Equatable {
    public let rows: [L01LivePost]
    public let hasMore: Bool

    public init(rows: [L01LivePost], hasMore: Bool) {
        self.rows = rows
        self.hasMore = hasMore
    }
}

/// Where the next page of 帖文 starts. `id`/`score`: the community lane, after this post (`nextCursor`,
/// `nextCursorScore`); `club`: the club lane, before this row (`beforeId`; nil: from its newest row). A lane that ended,
/// or that this viewer does not read (the club lane of a guest), is not read again.
public struct L01PostsCursor: Sendable, Hashable {
    public let id: Int
    public let score: Int?
    public let club: Int?
    public let communityEnded: Bool
    public let clubEnded: Bool

    public init(id: Int, score: Int? = nil, club: Int? = nil, communityEnded: Bool = false, clubEnded: Bool = true) {
        self.id = id
        self.score = score
        self.club = club
        self.communityEnded = communityEnded
        self.clubEnded = clubEnded
    }
}

/// One page of 帖文. `next` nil: the feed ends here. `feedRows` carry what a card needs beyond the post (its lane, theme,
/// follow and repost state); `rows` are their posts.
public struct L01LivePostsPage: Sendable, Equatable {
    public let feedRows: [L01FeedRow]
    public let next: L01PostsCursor?

    public var rows: [L01LivePost] { feedRows.map(\.post) }

    public init(rows: [L01LivePost], next: L01PostsCursor?) {
        self.feedRows = rows.map { L01FeedRow(post: $0) }
        self.next = next
    }

    public init(feedRows: [L01FeedRow], next: L01PostsCursor?) {
        self.feedRows = feedRows
        self.next = next
    }
}

/// One 帖文 thread card.
public struct L01LivePost: Sendable, Equatable, Identifiable {
    public let id: String
    public let author: String
    /// Club name or place line; nil hides the topic line.
    public let topic: String?
    /// Server publish time as sent ("yyyy-MM-dd HH:mm:ss"); the page shortens it.
    public let createTime: String
    public let body: String
    /// Nil when the server did not send a usable count (never painted as 0).
    public let likes: Int?
    public let comments: Int?
    public let reposts: Int?
    public let verified: Bool
    public let photoURLs: [String]
    public let avatarURL: String?
    /// The author's member id (opens their profile); nil when the server sent none.
    public let authorID: Int?
    /// The signed-in viewer wrote this post: 编辑 / 删除 instead of 举报 / 屏蔽.
    public let mine: Bool
    /// The viewer has liked it; `likes` already counts that like.
    public let liked: Bool

    public init(id: String, author: String, topic: String?, createTime: String, body: String, likes: Int?, comments: Int?,
                reposts: Int?, verified: Bool, photoURLs: [String], avatarURL: String?,
                authorID: Int? = nil, mine: Bool = false, liked: Bool = false) {
        self.authorID = authorID
        self.mine = mine
        self.liked = liked
        self.id = id
        self.author = author
        self.topic = topic
        self.createTime = createTime
        self.body = body
        self.likes = likes
        self.comments = comments
        self.reposts = reposts
        self.verified = verified
        self.photoURLs = photoURLs
        self.avatarURL = avatarURL
    }
}

/// One 模板 card / row (a topic template or a play template), also the 漫游 tickets.
public struct L01LiveTemplate: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let sub: String
    /// 城市定向 / 自由探索 / 玩法 badge, already localized by the app (zh + en).
    public let tagZh: String
    public let tagEn: String
    /// "1 个玩法 · 4 小时" style meta, zh + en.
    public let metaZh: String
    public let metaEn: String
    public let coverURL: String?
    /// Category ids (chip filter).
    public let categoryIDs: [String]
    /// Playable within two hours (两小时内玩完).
    public let quick: Bool

    public init(id: String, title: String, sub: String, tagZh: String, tagEn: String, metaZh: String, metaEn: String, coverURL: String?,
                categoryIDs: [String] = [], quick: Bool = false) {
        self.id = id
        self.title = title
        self.sub = sub
        self.tagZh = tagZh
        self.tagEn = tagEn
        self.metaZh = metaZh
        self.metaEn = metaEn
        self.coverURL = coverURL
        self.categoryIDs = categoryIDs
        self.quick = quick
    }
}

/// One category chip of the 模板 root.
public struct L01LiveChip: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// 模板 root: 主题 (topic templates) and 玩法 (play templates).
public struct L01LiveTemplates: Sendable, Equatable {
    public let themes: [L01LiveTemplate]
    public let games: [L01LiveTemplate]
    /// Category chips after 全部; empty hides nothing (全部 stays).
    public let chips: [L01LiveChip]
    /// False when the play templates could not be read: 玩法 offers 重试, never "no templates".
    public let gamesRead: Bool

    public init(themes: [L01LiveTemplate], games: [L01LiveTemplate], chips: [L01LiveChip], gamesRead: Bool = true) {
        self.gamesRead = gamesRead
        self.themes = themes
        self.games = games
        self.chips = chips
    }

    public var isEmpty: Bool { themes.isEmpty && games.isEmpty }
}

/// One 附近活动 card on the 漫游 root.
public struct L01LiveActivity: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    /// Start time as sent; the page writes it (`L01Live.startCopy`).
    public let startDate: String
    public let place: String
    /// Nil when the server omits the distance.
    public let distanceMeters: Double?
    public let coverURL: String?
    /// `productType` as sent: 1 城市定向, 2 自由探索 (the `.xcx-ac .tag` chip); nil when omitted.
    public let productType: Int?
    /// A theme, shown while no event is near: it opens `topic-detail`.
    public let isTopic: Bool

    public init(id: String, title: String, startDate: String, place: String, distanceMeters: Double?, coverURL: String?,
                productType: Int? = nil, isTopic: Bool = false) {
        self.isTopic = isTopic
        self.productType = productType
        self.id = id
        self.title = title
        self.startDate = startDate
        self.place = place
        self.distanceMeters = distanceMeters
        self.coverURL = coverURL
    }
}

/// 漫游 root: tickets (topic templates) and 附近活动.
public struct L01LiveRoam: Sendable, Equatable {
    public let tickets: [L01LiveTemplate]
    public let activities: [L01LiveActivity]
    /// Teams that recruit around the known area; 0 without an area, for a guest or when they were not read.
    public let teams: Int
    /// False when 附近活动 could not be read: the band offers 重试, never 附近暂无活动.
    public let nearbyRead: Bool

    public init(tickets: [L01LiveTemplate], activities: [L01LiveActivity], teams: Int = 0, nearbyRead: Bool = true) {
        self.nearbyRead = nearbyRead
        self.teams = teams
        self.tickets = tickets
        self.activities = activities
    }
}

/// One record of the month (a route, place or stamp) from the monthly recap.
public struct L01LiveMonthItem: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let day: Int
    public let month: Int

    public init(id: String, title: String, day: Int, month: Int) {
        self.id = id
        self.title = title
        self.day = day
        self.month = month
    }
}

/// 本月足迹 from `GET api/monthly-recap` (Asia/Shanghai month).
public struct L01LiveMonth: Sendable, Equatable {
    public let year: Int
    public let month: Int
    /// Today's day of month (Shanghai), for the spark line's 今天 marker.
    public let today: Int
    public let daysInMonth: Int
    public let routes: Int
    public let places: Int
    public let stamps: Int
    /// Route records of this month (first page, newest first).
    public let items: [L01LiveMonthItem]
    /// True when `items` is only the first page of the month.
    public let partial: Bool

    public init(year: Int, month: Int, today: Int, daysInMonth: Int, routes: Int, places: Int, stamps: Int,
                items: [L01LiveMonthItem], partial: Bool) {
        self.year = year
        self.month = month
        self.today = today
        self.daysInMonth = daysInMonth
        self.routes = routes
        self.places = places
        self.stamps = stamps
        self.items = items
        self.partial = partial
    }

    public var isEmpty: Bool { routes == 0 && places == 0 && stamps == 0 }

    /// Records per day of month (index 0 = day 1), up to today.
    public var daily: [Double] {
        var values: [Double] = Array(repeating: 0, count: max(today, 0))
        for item in items where item.month == month && item.day >= 1 && item.day <= values.count {
            values[item.day - 1] += 1
        }
        return values
    }
}

@MainActor
public protocol L01FrameData: AnyObject {
    /// False for a guest: the pages show the prototype's signed-out state and the deferred sign-in.
    var l01IsSignedIn: Bool { get }
    /// True while the app holds the open pages after an expired sign-in (`ExpiredPageHold`): the frame keeps its
    /// stack and sheet instead of signing out. False by default.
    var l01HoldsExpiredPages: Bool { get }
    /// 俱乐部: club home (owned + joined, nearby, events) and the public directory.
    func l01Clubs() async -> CheinLoad<L01LiveClubs>
    /// 帖文: the latest square feed, first page. Guests read it too; `.failed(L01LiveFail.signedOut)` when the server
    /// refuses a guest.
    func l01Posts() async -> CheinLoad<[L01LivePost]>
    /// 帖文, page by page: `after` nil reads the first page (as `l01Posts`), else the page the server's cursor names.
    func l01PostsPage(after cursor: L01PostsCursor?) async -> CheinLoad<L01LivePostsPage>
    /// 模板: topic templates (主题) and play templates (玩法).
    func l01Templates() async -> CheinLoad<L01LiveTemplates>
    /// 漫游: tickets (the first topic templates of the shelf) and the first page of 附近活动.
    func l01Roam() async -> CheinLoad<L01LiveRoam>
    /// 漫游 › the first ticket: the player's walk on this phone is not finished (its local journal), so the ticket says
    /// 继续漫游. False for a guest and while a finish is on its way.
    var l01WalkUnfinished: Bool { get }
    /// 本月足迹: this month's recap counts and route records.
    func l01Month() async -> CheinLoad<L01LiveMonth>
    /// 主页: the signed-in player's public profile, growth numbers and the newest orders.
    func l01Profile() async -> CheinLoad<L01LiveProfile>
    /// 漫游护照 pane: server totals (`GET api/roam/passport/summary`, so they survive a reinstall) plus the growth
    /// center's streak, level and EXP.
    func l01Passport() async -> CheinLoad<L01LivePassport>
    /// 首页 推荐主题 rail, 附近 list and its upcoming events (home-feed reader sections). `city`: the 首页 city in
    /// Chinese without 市 ("上海"), nil while none is chosen or located.
    func l01HomeSection(_ section: L01HomeSection, city: String?) async -> CheinLoad<[L01LiveHomeCard]>
    /// 首页 发现: one page of the 主题 (`activities: false`) or 活动 stream, 1-based.
    func l01HomeFeed(activities: Bool, page: Int) async -> CheinLoad<L01LiveHomePage>
    /// 首页 bell badge (unread inbox rows) and 我的票夹 (usable tickets).
    func l01HomeCounts() async -> L01LiveHomeCounts
    /// QA-197: false until the host session has restored (reads are not authorised yet); the home waits instead of failing.
    var l01HomeReady: Bool { get }
    /// 首页 city when the player chose none: the city of the device's location, ONLY when the location permission (and
    /// the app's own location consent) was given already; never asks. nil: no permission, no fix or no supported city.
    func l01LocatedCity() async -> String?
    /// The account's stamp total (QA-183): the server `total` of the stamp album the passport opens (集邮册,
    /// `api/roam/stamp/list`), the same count on 首页 and 主页. Not month-scoped.
    func l01StampTotal() async -> CheinLoad<Int>
    /// 首页 印章册: the account's newest stamps from the same album (the passport's 集邮册, `api/roam/stamp/list`), at
    /// most `limit`, with the album's total. `.empty` when the player has none.
    func l01StampSeals(limit: Int) async -> CheinLoad<L01LiveStampSeals>
    /// 主页 › 帖文: the signed-in player's own published posts (the reader of 个人主页's posts). `more: false` reads the
    /// first page again; `more: true` adds the next page to the rows already read. `rows` are every row read so far.
    func l01OwnPosts(more: Bool) async -> CheinLoad<L01LiveOwnPosts>
    /// 主页 › 关于 › 邀请好友: true only where the server's player code may be asked for; otherwise the row is hidden.
    var l01PlayerCodeOpen: Bool { get }
    /// 我的玩家码: the code picture of the signed-in player and their invitation link. The server may make the code on the
    /// first ask, so only the open sheet asks.
    func l01PlayerCode() async -> CheinLoad<L01LivePlayerCode>
    /// False when the 帮助与反馈 page `route` ("report-list" / "appeal") cannot load; its entries are hidden.
    func l01HelpEntryOpen(_ route: String) -> Bool
    /// club-links-1224: false where a club can neither be created nor applied for (创建俱乐部 / 成为主理人), as in the
    /// US market. Known at once, for a guest too: the entries are there or not from the first frame. True by default.
    var l01ClubHostingOpen: Bool { get }
}

public extension L01FrameData {
    var l01WalkUnfinished: Bool { false }
    var l01HoldsExpiredPages: Bool { false }
    func l01PostsPage(after cursor: L01PostsCursor?) async -> CheinLoad<L01LivePostsPage> {
        guard cursor == nil else { return .empty }
        switch await l01Posts() {
        case .loading: return .loading
        case .empty: return .empty
        case .failed(let message): return .failed(message: message)
        case .loaded(let rows): return .loaded(L01LivePostsPage(rows: rows, next: nil))
        }
    }
    func l01Profile() async -> CheinLoad<L01LiveProfile> { .failed(message: "") }
    func l01Passport() async -> CheinLoad<L01LivePassport> { .failed(message: "") }
    func l01HomeSection(_ section: L01HomeSection, city: String?) async -> CheinLoad<[L01LiveHomeCard]> { .failed(message: "") }
    func l01HomeFeed(activities: Bool, page: Int) async -> CheinLoad<L01LiveHomePage> { .failed(message: "") }
    func l01HomeCounts() async -> L01LiveHomeCounts { L01LiveHomeCounts(unread: nil, tickets: nil) }
    var l01HomeReady: Bool { true }
    func l01LocatedCity() async -> String? { nil }
    func l01StampTotal() async -> CheinLoad<Int> { .failed(message: "") }
    func l01StampSeals(limit: Int) async -> CheinLoad<L01LiveStampSeals> { .failed(message: "") }
    func l01OwnPosts(more: Bool) async -> CheinLoad<L01LiveOwnPosts> { .failed(message: "") }
    var l01PlayerCodeOpen: Bool { false }
    func l01PlayerCode() async -> CheinLoad<L01LivePlayerCode> { .failed(message: "") }
    func l01HelpEntryOpen(_ route: String) -> Bool { false }
    var l01ClubHostingOpen: Bool { true }
}

/// 我的玩家码 as the server issues it: a picture, no code to type.
public struct L01LivePlayerCode: Sendable, Equatable {
    public let pictureURL: String
    /// Nil without a public share address: 发给好友 is hidden then.
    public let inviteLink: String?

    public init(pictureURL: String, inviteLink: String?) {
        self.pictureURL = pictureURL
        self.inviteLink = inviteLink
    }
}

/// 首页 印章册: stamps the player really has (album rows, newest first) and the album total.
public struct L01LiveStampSeals: Sendable, Equatable {
    public let total: Int
    /// One caption per stamp (may be empty); the seal shows its first character, else 印.
    public let captions: [String]

    public init(total: Int, captions: [String]) {
        self.total = total
        self.captions = captions
    }
}

/// 首页 rails read through the same home-feed reader as the old home (`HomeFeedSection`).
public enum L01HomeSection: String, Sendable, Equatable {
    /// 推荐主题 rail.
    case recommended
    /// 附近 list: themes of the 首页 city (themes of every city when it has none); none without a city.
    case nearby
    /// Events that open soon: the last rows of the 附近 list (`hs.upcoming` in the approved page). Not tied to a city.
    case upcoming
}

/// One 推荐主题 stamp, 附近 row or 发现 card on 首页, already in display text.
public struct L01LiveHomeCard: Sendable, Equatable, Identifiable {
    public let id: String
    /// Opens `activity-detail` when true, otherwise `topic-detail`.
    public let isActivity: Bool
    public let title: String
    /// Category / club label (发现 eyebrow, 附近 subtitle).
    public let eyebrow: String
    /// Lowest price in yuan; nil unknown, 0 free.
    public let price: Int?
    /// Start time: the server's wall-clock text at the place, written by the page in the language on screen
    /// (`L01Live.startCopy`), or a text ready to show. Empty = long-term open.
    public let time: String
    public let place: String
    public let coverURL: String?
    /// "1.2 km" style, nil when not sent.
    public let distance: String?
    public let beta: Bool
    /// 1 城市定向, 2 自由探索; nil when not sent.
    public let productType: Int?
    /// Stop count (`locationCount`), nil when not sent.
    public let stops: Int?
    /// An upcoming event of 附近: the moment it starts, for 3 天后开始 in place of the date (MP 即将上线). Nil elsewhere.
    public let opensAt: Date?

    public init(id: String, isActivity: Bool, title: String, eyebrow: String = "", price: Int? = nil, time: String = "",
                place: String = "", coverURL: String? = nil, distance: String? = nil, beta: Bool = false,
                productType: Int? = nil, stops: Int? = nil, opensAt: Date? = nil) {
        self.opensAt = opensAt
        self.id = id
        self.isActivity = isActivity
        self.title = title
        self.eyebrow = eyebrow
        self.price = price
        self.time = time
        self.place = place
        self.coverURL = coverURL
        self.distance = distance
        self.beta = beta
        self.productType = productType
        self.stops = stops
    }
}

/// One page of the 发现 主题 / 活动 stream.
public struct L01LiveHomePage: Sendable, Equatable {
    public let cards: [L01LiveHomeCard]
    public let hasMore: Bool

    public init(cards: [L01LiveHomeCard], hasMore: Bool) {
        self.cards = cards
        self.hasMore = hasMore
    }
}

/// The bell badge and the 我的票夹 value; nil = not read (badge hidden, no value).
public struct L01LiveHomeCounts: Sendable, Equatable {
    public let unread: Int?
    public let tickets: Int?

    public init(unread: Int?, tickets: Int?) {
        self.unread = unread
        self.tickets = tickets
    }
}

/// 漫游护照 readings; nil = not sent (shown as "—").
public struct L01LivePassport: Sendable, Equatable {
    public let trips: Int?
    public let shops: Int?
    public let days: Int?
    public let kilometers: Double?
    public let streakDays: Int?
    public let level: Int?
    public let experience: Int?

    public init(trips: Int?, shops: Int?, days: Int?, kilometers: Double?, streakDays: Int?, level: Int?, experience: Int?) {
        self.trips = trips
        self.shops = shops
        self.days = days
        self.kilometers = kilometers
        self.streakDays = streakDays
        self.level = level
        self.experience = experience
    }
}

/// One 我的订单 cover card on 主页.
public struct L01LiveOrderCard: Sendable, Equatable, Identifiable {
    public enum Tone: Sendable, Equatable { case ok, warn, off }
    public let id: String
    public let title: String
    public let coverURL: String?
    /// 主页 `订单` row sub line pieces, as sent: start day ("yyyy-MM-dd…") and the amount paid.
    public let startDate: String?
    public let amount: Decimal?
    /// Nothing to pay: the row says 免费, as the order page does.
    public let free: Bool
    /// The order-history status word (已完成 / 待开始 …) and its dot tone; nil when it could not be derived.
    public let status: CheinCopy?
    public let tone: Tone

    public init(id: String, title: String, coverURL: String?, startDate: String? = nil, amount: Decimal? = nil,
                free: Bool = false, status: CheinCopy? = nil, tone: Tone = .off) {
        self.id = id
        self.title = title
        self.coverURL = coverURL
        self.startDate = startDate
        self.amount = amount
        self.free = free
        self.status = status
        self.tone = tone
    }
}

/// A season stamp book (冬季 · 老城): seal glyphs in order and whether each is stamped. Season stamps are not served
/// in v1 (owner decision 52), so the live profile sends nil and the 主页 strip stays out of the page.
public struct L01LiveStampBook: Sendable, Equatable {
    public let id: String
    public let title: String
    public let seals: [Seal]
    public struct Seal: Sendable, Equatable {
        public let glyph: String
        public let stamped: Bool
        public init(glyph: String, stamped: Bool) {
            self.glyph = glyph
            self.stamped = stamped
        }
    }
    public var stamped: Int { seals.filter(\.stamped).count }

    public init(id: String, title: String, seals: [Seal]) {
        self.id = id
        self.title = title
        self.seals = seals
    }
}

/// 主页 header, counters, 成就 and 关于. Every number is nil when the server did not send it (never painted as 0).
public struct L01LiveProfile: Sendable, Equatable {
    public let level: Int?
    public let city: String?
    public let following: Int?
    public let followers: Int?
    public let intro: String
    /// "yyyy-MM-dd…" as sent.
    public let joinDate: String?
    public let streakDays: Int?
    public let experience: Int?
    public let points: Int?
    public let pointsRank: Int?
    public let badgeCount: Int?
    /// Nil when the order history could not be read.
    public let orders: [L01LiveOrderCard]?
    /// The current season stamp book; nil while season stamps are not served (owner decision 52).
    public let stampBook: L01LiveStampBook?
    /// 印章: the account's stamp total (`L01FrameData.l01StampTotal`); nil when the album could not be read.
    public let stamps: Int?
    /// The leaderboard answered: only then does a nil `pointsRank` mean 未上榜.
    public let rankRead: Bool
    /// The public profile answered: only then does an empty `intro` mean that none was written.
    public let aboutRead: Bool

    public init(level: Int?, city: String?, following: Int?, followers: Int?, intro: String, joinDate: String?,
                streakDays: Int?, experience: Int?, points: Int?, pointsRank: Int?, badgeCount: Int?,
                orders: [L01LiveOrderCard]?, stampBook: L01LiveStampBook? = nil, stamps: Int? = nil,
                rankRead: Bool = true, aboutRead: Bool = true) {
        self.stampBook = stampBook
        self.stamps = stamps
        self.rankRead = rankRead
        self.aboutRead = aboutRead
        self.level = level
        self.city = city
        self.following = following
        self.followers = followers
        self.intro = intro
        self.joinDate = joinDate
        self.streakDays = streakDays
        self.experience = experience
        self.points = points
        self.pointsRank = pointsRank
        self.badgeCount = badgeCount
        self.orders = orders
    }
}

/// Failures a page shows as a state of its own.
public enum L01LiveFail {
    public static let signedOut = "l01.signed-out"
}

/// Page-side helpers shared by the live pages.
enum L01Live {
    /// A guest is looking at live content: reading is open, every write opens sign-in.
    @MainActor static var isGuest: Bool { provider?.l01IsSignedIn == false }

    @MainActor static var provider: L01FrameData? {
        #if DEBUG
        if let scripted { return scripted }
        #endif
        return CheinData.resolve(L01FrameData.self)
    }

    /// The first frame of a live root page (clubs, roam, template, impact-month) is its loading state, never the
    /// sample: `.task` sets the read only after the first frame. Nil (the sample page) without a provider.
    @MainActor static func firstFrame<Value: Sendable>(_ state: String) -> CheinLoad<Value>? {
        provider != nil && state == "normal" ? .loading : nil
    }

    #if DEBUG
    /// The `<tab>@live` picture states only (`L01LiveSampleRoot`): the scripted provider while such a state is shown.
    @MainActor static var scripted: L01FrameData?
    #endif

    /// Decision 13 (12-24): an entry to 我的举报 (`report-list`) or 我的申诉 (`appeal`) shows only while that page can
    /// load: the same check as 设置's rows (`L15SettingsData.settingsHelpAvailable`). Without a provider: previews only.
    @MainActor static func helpEntryOpen(_ route: String) -> Bool {
        provider?.l01HelpEntryOpen(route) ?? CheinData.samplesAllowed
    }

    /// club-links-1224: 创建俱乐部 / 成为主理人 are offered (`L01FrameData.l01ClubHostingOpen`). Without a provider
    /// (previews, the review host) everything stays as drawn.
    @MainActor static var clubHostingOpen: Bool { provider?.l01ClubHostingOpen ?? true }

    /// A server time ("2026-12-17 09:30:00", with `/` or `T` too, or only the day) as the approved pages write one:
    /// 12月17日 09:30 / Dec 17, 09:30, with the year when it is not this one. Anything else is shown as sent.
    static func startCopy(_ raw: String, thisYear: Int = CheinZone.calendar(CheinZone.player).component(.year, from: Date())) -> CheinCopy {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let sent = CheinCopy(zh: text, en: text)
        let marks = Array(text)
        guard marks.count == 10 || marks.count >= 16, marks[4] == "-" || marks[4] == "/", marks[7] == marks[4] else { return sent }
        guard let year = Int(String(marks[0...3])), let month = Int(String(marks[5...6])), let day = Int(String(marks[8...9])),
              (1...12).contains(month), (1...31).contains(day) else { return sent }
        var clock = ""
        if marks.count >= 16 {
            guard marks[10] == " " || marks[10] == "T", marks[13] == ":",
                  Int(String(marks[11...12])) != nil, Int(String(marks[14...15])) != nil else { return sent }
            // An offset or `Z` after the clock names another zone: not a wall-clock text.
            guard marks.dropFirst(16).allSatisfy({ $0 == ":" || $0 == "." || $0.isNumber }) else { return sent }
            clock = String(marks[11...15])
        }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let other = year != thisYear
        let dayZh = (other ? "\(year)年" : "") + "\(month)月\(day)日"
        let dayEn = names[month - 1] + " \(day)" + (other ? ", \(year)" : "")
        guard !clock.isEmpty else { return CheinCopy(zh: dayZh, en: dayEn) }
        return CheinCopy(zh: dayZh + " " + clock, en: dayEn + ", " + clock)
    }

    /// A level as a page writes it: Lv.6 / Lv 6 (TRANSLATION.md, Levels).
    static func level(_ value: String) -> CheinCopy { CheinCopy(zh: "Lv.\(value)", en: "Lv \(value)") }

    static func failedCopy(_ message: String) -> (zh: String, en: String) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            ? (zh: "加载失败，请稍后重试", en: "Couldn't load. Try again later")
            : (zh: trimmed, en: trimmed)
    }
}
