#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The live L02Discover pages with scripted answers, for the picture pairs: `topic-list@live`, `my-likes@live`,
/// `notifications@live`, … in CheinHost and previews, beside the approved pages' sample states. The host launches the app
/// fresh for every shot, so a `live*` state registers these providers before the page is drawn (L02DiscoverScreen.init)
/// and the page then reads them in its own `.task`, exactly as it reads the app's. The app itself never shows them.
enum U3DiscoverLive {
    enum Mode: Equatable {
        case filled
        case empty
        case failed
    }

    /// `live` → filled, `live-empty` → empty, `live-error` → failed.
    static func mode(_ state: String) -> Mode {
        if state.hasSuffix("-empty") { return .empty }
        if state.hasSuffix("-error") { return .failed }
        return .filled
    }

    /// The pages and `live*` states these scripted providers draw (declared in each page's spec, Catalog.swift). Every
    /// other page keeps its own: `search-map@live` / `@live-empty` are #1023's `L02SMScript`.
    static let states: [String: [String]] = [
        "topic-list": ["live", "live-empty"],
        "activity-list": ["live"],
        "search": ["live"],
        "search-results": ["live"],
        // `live-more`: more saved posts and themes than one page (加载更多 on scroll, then 已加载全部).
        "my-likes": ["live", "live-empty", "live-more"],
        "notifications": ["live", "live-empty"],
        "notify-settings": ["live"]
    ]

    /// A declared `live*` state of `page` installs the scripted providers and opens the page as `normal` (the live page
    /// then reads them); any other page or state opens as itself.
    @MainActor static func open(_ page: String, _ state: String) -> String {
        guard states[page]?.contains(state) == true else { return state }
        install(state)
        return "normal"
    }

    /// Registers both scripted providers in `state`'s mode.
    @MainActor static func install(_ state: String) {
        let picked = Self.mode(state)
        U3DiscoverLiveSample.shared.mode = picked
        U3DiscoverSocialLiveSample.shared.mode = picked
        U3DiscoverSocialLiveSample.shared.more = state == "live-more"
        CheinData.register(L02DiscoverData.self, U3DiscoverLiveSample.shared)
        CheinData.register(L02DiscoverSocialData.self, U3DiscoverSocialLiveSample.shared)
    }

    /// A bundled picture by address (`assets/<path>`), so the live picture loader reads it the way it reads a server's.
    static func picture(_ path: String) -> String? {
        guard let bundle = Bundle.main.url(forResource: "CheinUI_CheinAssets", withExtension: "bundle").flatMap(Bundle.init(url:)) else {
            return nil
        }
        let url = bundle.url(forResource: path, withExtension: nil, subdirectory: "assets")
            ?? bundle.url(forResource: "assets/" + path, withExtension: nil)
        return url?.absoluteString
    }

    /// `M月d日` (Beijing time) of a day `days` from now, as the official-event and feed reads print their days.
    static func day(_ days: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = CheinZone.beijing
        formatter.dateFormat = "M月d日"
        return formatter.string(from: Date(timeIntervalSinceNow: Double(days) * 86_400))
    }

    /// A server time (`yyyy-MM-dd HH:mm:ss`, Beijing) `minutes` ago.
    static func stamp(minutesAgo minutes: Double) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = CheinZone.beijing
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date(timeIntervalSinceNow: -minutes * 60))
    }

    /// The inbox time line the app prints (App L02NoticeTime.text): 刚刚, N 分钟前, HH:mm, 昨天, M月d日.
    static func noticeTime(minutesAgo minutes: Double, english: Bool) -> String {
        let now = Date()
        let date = Date(timeIntervalSinceNow: -minutes * 60)
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return english ? "Just now" : "刚刚" }
        if seconds < 3600 {
            let count = Int(seconds / 60)
            return english ? "\(count) min ago" : "\(count) 分钟前"
        }
        let zone = CheinZone.player
        let calendar = CheinZone.calendar(zone)
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.timeZone = zone
        if calendar.isDate(date, inSameDayAs: now) {
            clock.dateFormat = "HH:mm"
            return clock.string(from: date)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return english ? "Yesterday" : "昨天"
        }
        clock.dateFormat = english ? "MMM d" : "M月d日"
        if english { clock.locale = Locale(identifier: "en_US") }
        return clock.string(from: date)
    }
}

// MARK: - part a: 首页 · 推荐主题 · 官方活动 · 搜索 · 搜索结果 · 地图找活动

@MainActor
final class U3DiscoverLiveSample: L02DiscoverData {
    static let shared = U3DiscoverLiveSample()

    var mode: U3DiscoverLive.Mode = .filled
    let l02SignedIn = true
    /// A China account with player writes: club hosting is open, as on the live app.
    let l02ClubHostingOpen = true
    private var history: [String] = ["武康路", "外滩夜行", "咖啡"]

    private static let categories: [L02LiveCategory] = [
        L02LiveCategory(id: 11, name: "城市漫步"),
        L02LiveCategory(id: 12, name: "解谜冒险"),
        L02LiveCategory(id: 13, name: "人文历史"),
        L02LiveCategory(id: 14, name: "美食探店"),
        L02LiveCategory(id: 15, name: "摄影"),
        L02LiveCategory(id: 16, name: "夜游"),
        L02LiveCategory(id: 17, name: "骑行")
    ]

    private static let topics: [L02LiveCard] = [
        L02LiveCard(id: "4101", kind: .topic, title: "外滩夜行档案", intro: "沿中山东一路找齐六枚夜色印章", eyebrow: "夜游",
                    tags: ["夜游", "6 个点位"], price: 39, place: "上海市黄浦区中山东一路 18 号",
                    cover: U3DiscoverLive.picture("fe-night.jpg"), distance: "1.2km", productType: 1, stops: 6),
        L02LiveCard(id: "4102", kind: .topic, title: "弄堂烟火切片", intro: "张园到石门一路，石库门里的早饭和晚饭", eyebrow: "城市漫步",
                    tags: ["城市漫步", "5 个点位"], price: 29, place: "上海市静安区威海路 590 弄",
                    cover: U3DiscoverLive.picture("shanghai-slice.jpg"), distance: "2.6km", productType: 2, stops: 5),
        L02LiveCard(id: "4103", kind: .topic, title: "武康路寻宝手记", intro: "一张旧地图，七道谜题，终点在武康大楼", eyebrow: "解谜冒险",
                    tags: ["解谜冒险", "7 个点位"], price: 49, place: "上海市徐汇区武康路 393 号",
                    cover: U3DiscoverLive.picture("treasure-hunter.jpg"), distance: "4.8km", productType: 1, stops: 7),
        L02LiveCard(id: "4104", kind: .topic, title: "豫园点心地图", intro: "蟹粉小笼、桂花糖藕和一碗小馄饨", eyebrow: "美食探店",
                    tags: ["美食探店", "4 个点位"], price: 59, place: "上海市黄浦区豫园老街 85 号",
                    cover: U3DiscoverLive.picture("flavor-tour.jpg"), distance: "1.9km", productType: 2, stops: 4),
        L02LiveCard(id: "4105", kind: .topic, title: "苏州河红砖光影", intro: "从外白渡桥到四行仓库，拍下老仓库的黄昏", eyebrow: "摄影",
                    tags: ["摄影", "5 个点位"], price: 0, place: "上海市黄浦区虎丘路 128 号",
                    cover: U3DiscoverLive.picture("gameplay/xm-sh-rockbund.jpg"), distance: "1.5km", productType: 2, stops: 5),
        L02LiveCard(id: "4106", kind: .topic, title: "衡复梧桐下午茶", intro: "安福路的书店二楼，晒一下午冬天的太阳", eyebrow: "人文历史",
                    tags: ["人文历史", "3 个点位"], price: 19, place: "上海市徐汇区安福路 322 号",
                    cover: U3DiscoverLive.picture("midlife-day.jpg"), distance: "5.3km", productType: 2, stops: 3),
        L02LiveCard(id: "4107", kind: .topic, title: "陆家嘴天际线", intro: "雾里的金茂和环球，换三个角度看浦江", eyebrow: "城市漫步",
                    tags: ["城市漫步", "4 个点位"], price: 35, place: "上海市浦东新区世纪大道 88 号",
                    cover: U3DiscoverLive.picture("home-search/fog.jpg"), distance: "3.4km", productType: 1, stops: 4)
    ]

    private static var activities: [L02LiveCard] {
        [
            L02LiveCard(id: "5201", kind: .activity, title: "外滩圣诞灯光夜行", intro: "跟着灯光找线索，集齐六枚印章换热红酒", eyebrow: "夜游",
                        tags: ["夜游", "限时"], price: 39, time: U3DiscoverLive.day(0) + " 19:00", place: "黄浦区 · 外滩",
                        cover: U3DiscoverLive.picture("gameplay/xm-sh-peninsula.jpg"), distance: "1.1km"),
            L02LiveCard(id: "5202", kind: .activity, title: "新年倒数 · 城市点亮", intro: "跨年夜一起点亮上海的 100 个角落", eyebrow: "城市漫步",
                        tags: ["城市漫步", "跨年"], price: 0, time: U3DiscoverLive.day(7) + " 20:00", place: "静安区 · 南京西路",
                        cover: U3DiscoverLive.picture("gameplay/xm-sh.jpg"), distance: "2.3km"),
            L02LiveCard(id: "5203", kind: .activity, title: "冬日梧桐骑行", intro: "从衡山路骑到徐家汇书院，全程 12 公里", eyebrow: "骑行",
                        tags: ["骑行", "周末"], price: 69, time: U3DiscoverLive.day(2) + " 09:30", place: "徐汇区 · 衡山路",
                        cover: U3DiscoverLive.picture("gameplay/xm-sh-bulgari.jpg"), distance: "4.6km")
        ]
    }

    func l02HomeSection(_ section: L02LiveSection) async -> CheinLoad<[L02LiveCard]> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled:
            switch section {
            case .recommended: return .loaded(Array(Self.topics.prefix(4)))
            case .nearby: return .loaded(Self.activities)
            case .upcoming: return .loaded(Array(Self.activities.suffix(2)))
            }
        }
    }

    func l02FeedPage(kind: L02LiveKind, page: Int) async -> CheinLoad<L02LivePage> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled:
            // One page holds everything: the list ends with 没有更多了 and the line counts every theme.
            guard page <= 1 else { return .loaded(L02LivePage(cards: [], page: page, hasMore: false)) }
            return .loaded(L02LivePage(cards: kind == .topic ? Self.topics : Self.activities, page: 1, hasMore: false))
        }
    }

    func l02OfficialEvents() async -> CheinLoad<L02LiveEvents> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .loaded(L02LiveEvents(events: [], signedIn: true))
        case .filled:
            let day = U3DiscoverLive.day
            return .loaded(L02LiveEvents(events: [
                L02LiveEvent(id: "301", title: "外滩圣诞灯光夜行", subtitle: "集齐六枚夜色印章，换一杯热红酒", bucket: 0,
                             time: "\(day(-4)) - \(day(2))", city: "上海", people: 1286, percent: 62, mine: true,
                             cover: U3DiscoverLive.picture("gameplay/xm-sh-peninsula.jpg")),
                L02LiveEvent(id: "302", title: "冬日梧桐 · 衡复落叶季", subtitle: "走完十二条马路，点亮衡复风貌区", bucket: 0,
                             time: "\(day(-23)) - \(day(7))", city: "上海", people: 864, percent: 47,
                             cover: U3DiscoverLive.picture("gameplay/xm-sh-bulgari.jpg")),
                L02LiveEvent(id: "303", title: "新年倒数 · 城市点亮计划", subtitle: "跨年夜一起点亮上海的 100 个角落", bucket: 1,
                             time: "\(day(7)) - \(day(8))", city: "上海", people: 312,
                             cover: U3DiscoverLive.picture("gameplay/xm-sh.jpg")),
                L02LiveEvent(id: "304", title: "苏州河冬季摄影周", subtitle: "九座桥，九张照片", bucket: 2,
                             time: "\(day(-39)) - \(day(-24))", city: "上海", people: 2041, percent: 100, mine: true,
                             cover: U3DiscoverLive.picture("gameplay/xm-sh-rockbund.jpg"))
            ], signedIn: true))
        }
    }

    func l02SearchEntry() async -> CheinLoad<L02LiveSearchEntry> {
        let hot = ["骑行", "城市", "外滩", "书店", "美术馆", "摄影", "苏州河", "菜场"]
        switch mode {
        case .failed: return .loaded(L02LiveSearchEntry(hot: hot, categories: [], categoriesFailed: true))
        case .empty: return .loaded(L02LiveSearchEntry(hot: hot, categories: []))
        case .filled: return .loaded(L02LiveSearchEntry(hot: hot, categories: Self.categories))
        }
    }

    func l02SearchHistory() -> [String] { history }

    func l02RememberSearch(_ keyword: String) -> [String] {
        let word = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return history }
        history = Array(([word] + history.filter { $0 != word }).prefix(10))
        return history
    }

    func l02ClearSearchHistory() { history = [] }

    func l02Search(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveResults> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled:
            let day = U3DiscoverLive.day
            return .loaded(L02LiveResults(results: [
                L02LiveResult(id: "4101", type: "topic", title: "外滩夜行档案", detail: "黄浦区 · 6 个点位 · ¥39", tags: ["夜游", "城市定向"],
                              cover: U3DiscoverLive.picture("fe-night.jpg")),
                L02LiveResult(id: "4103", type: "topic", title: "武康路寻宝手记", detail: "徐汇区 · 7 个点位 · ¥49", tags: ["解谜冒险"],
                              cover: U3DiscoverLive.picture("treasure-hunter.jpg")),
                L02LiveResult(id: "5201", type: "activity", title: "外滩圣诞灯光夜行", detail: "\(day(0)) 19:00 · 黄浦区外滩", tags: ["夜游", "限时"],
                              cover: U3DiscoverLive.picture("gameplay/xm-sh-peninsula.jpg")),
                L02LiveResult(id: "5203", type: "activity", title: "冬日梧桐骑行", detail: "\(day(2)) 09:30 · 徐汇区衡山路", tags: ["骑行"],
                              cover: U3DiscoverLive.picture("gameplay/xm-sh-bulgari.jpg")),
                L02LiveResult(id: "101", type: "club", title: "外滩夜行俱乐部", detail: "26 位成员 · 每周五晚出发", tags: ["免费加入"],
                              cover: U3DiscoverLive.picture("home-search/friends.jpg")),
                L02LiveResult(id: "102", type: "club", title: "苏州河摄影社", detail: "58 位成员 · 周末扫街", tags: ["免费加入"],
                              cover: U3DiscoverLive.picture("clubs-a/d_frametu.jpg")),
                L02LiveResult(id: "7301", type: "merchant", title: "老码头咖啡", detail: "黄浦区中山南路 505 号", tags: ["咖啡", "到店印章"],
                              cover: U3DiscoverLive.picture("home-search/shop.jpg")),
                L02LiveResult(id: "7302", type: "merchant", title: "九曲桥点心铺", detail: "黄浦区豫园老街 85 号", tags: ["小吃"],
                              cover: U3DiscoverLive.picture("flavor-tour.jpg"))
            ]))
        }
    }

    /// Server 品类 names of type=MERCHANT (migration_20261102_merchant_industry_categories.sql).
    func l02MapCategories() async -> CheinLoad<[L02LiveCategory]> {
        .loaded([
            L02LiveCategory(id: 61, name: "咖啡茶饮"), L02LiveCategory(id: 62, name: "书店"),
            L02LiveCategory(id: 63, name: "文创杂货"), L02LiveCategory(id: 64, name: "酒馆小酌"),
            L02LiveCategory(id: 65, name: "烘焙甜品"), L02LiveCategory(id: 66, name: "花店")
        ])
    }

    func l02SearchMap(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveMap> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .loaded(L02LiveMap(points: [], areaLabel: "上海"))
        case .filled:
            let day = U3DiscoverLive.day
            return .loaded(L02LiveMap(points: [
                L02LiveMapPoint(id: "5201", merchant: false, name: "外滩圣诞灯光夜行", tags: ["夜游"], address: "黄浦区中山东一路",
                                start: day(0), end: day(2), latitude: 31.2400, longitude: 121.4900, topicID: "4101"),
                L02LiveMapPoint(id: "5203", merchant: false, name: "冬日梧桐骑行", tags: ["骑行"], address: "徐汇区衡山路",
                                start: day(2), end: day(2), latitude: 31.2045, longitude: 121.4470, topicID: "4106"),
                L02LiveMapPoint(id: "7301", merchant: true, name: "老码头咖啡", tags: ["咖啡"], address: "黄浦区中山南路 505 号",
                                latitude: 31.2160, longitude: 121.5010),
                L02LiveMapPoint(id: "7302", merchant: true, name: "九曲桥点心铺", tags: ["小吃"], address: "黄浦区豫园老街 85 号",
                                latitude: 31.2270, longitude: 121.4920)
            ], areaLabel: "上海"))
        }
    }
}

// MARK: - part b: 帖文 · 我的收藏 · 通知 · 通知设置 · 扫一扫

@MainActor
final class U3DiscoverSocialLiveSample: L02DiscoverSocialData {
    static let shared = U3DiscoverSocialLiveSample()

    var mode: U3DiscoverLive.Mode = .filled
    /// `my-likes@live-more`: the saved lists run over more than one page.
    var more = false
    let isSignedIn = true

    private var post = L02LiveSquarePost(
        id: "8812", author: "阿柚", when: CheinPostTime.label(U3DiscoverLive.stamp(minutesAgo: 95)).zh,
        text: "外滩夜行第三站的线索藏在海关大楼的钟声里，整点前五分钟到最好。",
        imageURLs: [U3DiscoverLive.picture("gameplay/xm-sh-rockbund.jpg")].compactMap { $0 },
        likes: 128, liked: false, commentTotal: 2, mine: false,
        comments: [
            L02LiveSquareComment(id: "c1", author: "林野", when: CheinPostTime.label(U3DiscoverLive.stamp(minutesAgo: 70)).zh,
                                 text: "昨晚去了，钟声一响灯就亮了", likes: 6, liked: false, mine: false, removed: false, authorID: 2002),
            L02LiveSquareComment(id: "c2", author: "小北", when: CheinPostTime.label(U3DiscoverLive.stamp(minutesAgo: 40)).zh,
                                 text: "第五站在和平饭店门口，别走过头", likes: 3, liked: false, mine: false, removed: false, authorID: 2003)
        ],
        commentsFailed: false, authorID: 2001)

    private var savedPosts: [L02LiveSavedPost] = [
        L02LiveSavedPost(id: "8812", author: "阿柚", when: U3DiscoverLive.stamp(minutesAgo: 95),
                         text: "外滩夜行第三站的线索藏在海关大楼的钟声里，整点前五分钟到最好。", likes: 128, comments: 23,
                         imageURL: U3DiscoverLive.picture("gameplay/xm-sh-rockbund.jpg"),
                         authorAvatar: U3DiscoverLive.picture("member/memoji-2.webp")),
        L02LiveSavedPost(id: "8790", author: "林野", when: U3DiscoverLive.stamp(minutesAgo: 60 * 26),
                         text: "安福路口那家书店二楼还能晒到太阳，梧桐叶差不多掉光了。", likes: 64, comments: 9,
                         imageURL: U3DiscoverLive.picture("midlife-day.jpg"),
                         authorAvatar: U3DiscoverLive.picture("member/memoji-1.webp")),
        L02LiveSavedPost(id: "8755", author: "小北", when: U3DiscoverLive.stamp(minutesAgo: 60 * 24 * 4),
                         text: "九曲桥点心铺的蟹粉小笼排了 40 分钟，值得。印章在收银台旁边。", likes: 211, comments: 37,
                         imageURL: U3DiscoverLive.picture("flavor-tour.jpg"),
                         authorAvatar: U3DiscoverLive.picture("member/memoji-3.webp"))
    ]

    private var savedTopics: [L02LiveSavedTopic] = [
        L02LiveSavedTopic(id: "4101", name: "外滩夜行档案", detail: "夜游", imageURL: U3DiscoverLive.picture("fe-night.jpg")),
        L02LiveSavedTopic(id: "4102", name: "弄堂烟火切片", detail: "城市漫步", imageURL: U3DiscoverLive.picture("shanghai-slice.jpg")),
        L02LiveSavedTopic(id: "4103", name: "武康路寻宝手记", detail: "解谜冒险", imageURL: U3DiscoverLive.picture("treasure-hunter.jpg"))
    ]

    /// The inbox as the app lists it (App L02DiscoverSocialLive.notice): one row per conversation, the preview line
    /// names the conversation kind, and a conversation without a name is titled by its kind (城瘾小助手).
    private var notes: [L02LiveNotice] = {
        func row(_ id: Int, _ kind: String, _ name: String, minutes: Double, unread: Bool) -> L02LiveNotice {
            let tab: Int
            let symbol: String
            let preview: (zh: String, en: String)
            let fallback: (zh: String, en: String)
            switch kind {
            case "direct":
                tab = 1; symbol = "bubble.left"; preview = ("私信", "Direct message"); fallback = ("城瘾玩家", "Chein player")
            case "group":
                tab = 1; symbol = "person.3"; preview = ("群聊消息", "Group chat"); fallback = ("队伍", "Team")
            case "merchant":
                tab = 3; symbol = "storefront"; preview = ("商家消息", "Merchant message"); fallback = ("商家", "Merchant")
            default:
                tab = 3; symbol = "megaphone"; preview = ("系统通知", "System notice"); fallback = ("城瘾小助手", "Chein Helper")
            }
            return L02LiveNotice(id: "im-\(id)", kind: tab, unread: unread, symbol: symbol,
                                 title: name.isEmpty ? fallback.zh : name, body: preview.zh,
                                 when: U3DiscoverLive.noticeTime(minutesAgo: minutes, english: false),
                                 page: "im-chat", param: String(id),
                                 whenEN: U3DiscoverLive.noticeTime(minutesAgo: minutes, english: true),
                                 bodyEN: preview.en, titleEN: name.isEmpty ? fallback.en : name)
        }
        return [
            row(9101, "direct", "阿柚", minutes: 12, unread: true),
            row(9102, "group", "外滩夜行俱乐部", minutes: 38, unread: true),
            row(9103, "group", "二队 · 外滩夜行", minutes: 150, unread: false),
            row(9104, "direct", "林野", minutes: 60 * 26, unread: false),
            row(9105, "merchant", "老码头咖啡", minutes: 60 * 30, unread: false),
            row(9106, "system", "", minutes: 60 * 24 * 3, unread: true)
        ]
    }()

    // MARK: square

    func squarePost(id: String?) async -> CheinLoad<L02LiveSquarePost> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled: return .loaded(post)
        }
    }

    func squareLike(postID: String, on: Bool) async -> L02LiveWrite {
        let p = post
        guard p.id == postID, p.liked != on else { return .done }
        post = L02LiveSquarePost(id: p.id, author: p.author, when: p.when, text: p.text, imageURLs: p.imageURLs,
                                 likes: max(0, p.likes + (on ? 1 : -1)), liked: on, commentTotal: p.commentTotal, mine: p.mine,
                                 comments: p.comments, commentsFailed: p.commentsFailed, authorID: p.authorID)
        return .done
    }

    func squareComment(postID: String, text: String) async -> L02LiveWrite {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = post
        guard !body.isEmpty, p.id == postID else { return .done }
        let comment = L02LiveSquareComment(id: "c\(p.comments.count + 1)", author: "我", when: CheinPostTime.label(U3DiscoverLive.stamp(minutesAgo: 0)).zh,
                                           text: body, likes: 0, liked: false, mine: true, removed: false)
        post = L02LiveSquarePost(id: p.id, author: p.author, when: p.when, text: p.text, imageURLs: p.imageURLs, likes: p.likes,
                                 liked: p.liked, commentTotal: p.commentTotal + 1, mine: p.mine, comments: p.comments + [comment],
                                 commentsFailed: p.commentsFailed, authorID: p.authorID)
        return .done
    }

    // MARK: my-likes

    func saved() async -> CheinLoad<L02LiveSaved> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled:
            if more {
                let size = L02LiveSaved.pageSize
                return .loaded(L02LiveSaved(posts: Array(morePosts.prefix(size)), topics: Array(moreTopics.prefix(size)),
                                            postsHaveMore: morePosts.count > size, topicsHaveMore: moreTopics.count > size,
                                            scope: "sample", topicsTotal: moreTopics.count))
            }
            if savedPosts.isEmpty && savedTopics.isEmpty { return .empty }
            return .loaded(L02LiveSaved(posts: savedPosts, topics: savedTopics))
        }
    }

    /// Numbered pages over the `live-more` lists, as the app's readers page them (posts without a total).
    func savedPage(kind: String, page: Int, size: Int) async -> CheinLoad<L02LiveSavedPage> {
        guard more, mode == .filled, page > 1, size > 0 else { return .failed(message: "") }
        try? await Task.sleep(nanoseconds: 400_000_000)
        let start = (page - 1) * size
        if kind == "topic" {
            let rows = Array(moreTopics.dropFirst(start).prefix(size))
            return .loaded(L02LiveSavedPage(topics: rows, total: moreTopics.count, scope: "sample"))
        }
        return .loaded(L02LiveSavedPage(posts: Array(morePosts.dropFirst(start).prefix(size)), scope: "sample"))
    }

    /// 46 saved posts and 23 themes: three pages and two. Every row has its own text and a bundled picture.
    private static let morePlaces = ["外滩", "武康路", "豫园", "苏州河", "愚园路", "新天地", "田子坊", "陆家嘴"]
    private static let moreThings = ["夜行路线", "转角咖啡店", "老洋房门牌", "梧桐落叶", "城市印章点", "周末市集"]
    private static let moreThemes = ["漫步档案", "寻宝手记", "夜行切片"]
    private static let morePictures = ["gameplay/xm-sh-rockbund.jpg", "midlife-day.jpg", "flavor-tour.jpg",
                                       "fe-night.jpg", "shanghai-slice.jpg", "treasure-hunter.jpg"]
    private static let moreFaces = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp"]
    private static let moreAuthors = ["阿柚", "林野", "小北"]

    private lazy var morePosts: [L02LiveSavedPost] = (0..<46).map { index in
        let place = Self.morePlaces[index % Self.morePlaces.count]
        let thing = Self.moreThings[index / Self.morePlaces.count]
        return L02LiveSavedPost(id: String(8900 - index), author: Self.moreAuthors[index % Self.moreAuthors.count],
                                when: U3DiscoverLive.stamp(minutesAgo: Double(60 * 5 * (index + 1))),
                                text: "\(place)的\(thing)，下次还想再去。", likes: 12 + index * 3, comments: index % 9,
                                imageURL: U3DiscoverLive.picture(Self.morePictures[index % Self.morePictures.count]),
                                authorAvatar: U3DiscoverLive.picture(Self.moreFaces[index % Self.moreFaces.count]))
    }

    private lazy var moreTopics: [L02LiveSavedTopic] = (0..<23).map { index in
        let place = Self.morePlaces[index % Self.morePlaces.count]
        let theme = Self.moreThemes[index / Self.morePlaces.count]
        return L02LiveSavedTopic(id: String(4200 + index), name: place + theme, detail: "城市漫步",
                                 imageURL: U3DiscoverLive.picture(Self.morePictures[(index + 3) % Self.morePictures.count]))
    }

    func unsave(kind: String, id: String) async -> L02LiveWrite {
        if kind == "post" { savedPosts.removeAll { $0.id == id }; if more { morePosts.removeAll { $0.id == id } } }
        if kind == "topic" { savedTopics.removeAll { $0.id == id }; if more { moreTopics.removeAll { $0.id == id } } }
        return .done
    }

    // MARK: notifications

    func notices() async -> CheinLoad<[L02LiveNotice]> {
        switch mode {
        case .failed: return .failed(message: "")
        case .empty: return .empty
        case .filled: return notes.isEmpty ? .empty : .loaded(notes)
        }
    }

    func noticeRead(param: String) async -> L02LiveWrite {
        notes = notes.map { n in
            guard n.param == param, n.unread else { return n }
            return L02LiveNotice(id: n.id, kind: n.kind, unread: false, symbol: n.symbol, title: n.title, body: n.body, when: n.when,
                                 page: n.page, param: n.param, whenEN: n.whenEN, bodyEN: n.bodyEN, titleEN: n.titleEN)
        }
        return .done
    }

    func noticeMute(param: String) async -> L02LiveWrite { .done }

    func noticeHide(param: String) async -> L02LiveWrite {
        notes.removeAll { $0.param == param }
        return .done
    }

    // MARK: notify-settings

    func pushStatus() async -> L02LivePushStatus { .allowed }
    func requestPush() async -> L02LivePushStatus { .allowed }

    // MARK: scan-entry

    func scan(_ payload: String) -> L02LiveScan { .invalid }

    /// No camera in the host: the dark finder the camera layer sits on.
    func scanner(onCode: @escaping (String) -> Void) -> AnyView { AnyView(Color.black.ignoresSafeArea()) }
}

#Preview("topic-list live") {
    L02DiscoverScreen(pageID: "topic-list", state: "live")
}

#Preview("notifications live") {
    L02DiscoverScreen(pageID: "notifications", state: "live")
}
#endif
