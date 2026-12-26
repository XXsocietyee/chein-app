#if DEBUG
import CheinDesign
import CheinRoute
import SwiftUI

/// The live topic pages with scripted answers, for the pictures of batch 27: host states `<page>@live`,
/// `@live-empty` and `@live-error` draw what Release draws (the live views hide or change parts of the sample
/// page), beside the sample states that stay next to the HTML. Like `U3ChannelLiveSample` in L01Frame, the app
/// itself never shows it: it exists in DEBUG only and is installed by `L17TopicsScreen` for those states.
enum L17LiveSampleScenario: String {
    case filled = "live"
    case empty = "live-empty"
    case failed = "live-error"
    /// topic-detail: a free topic whose self-play opens (免费开玩).
    case selfPlay = "live-self-play"
    /// topic-detail: a topic without sessions (暂无场次, off; no 场次 section).
    case noSessions = "live-no-sessions"
    /// topic-detail: the 路线 tab of the live topic (no map card).
    case route = "live-route"
    /// template-detail: one of my own templates (member-template 12), read as my own, with 管理.
    case mine = "live-mine"
    /// template-detail: the live view of `live`, without its scripted cover: the "cover missing" look keeps a state.
    case noCover = "live-no-cover"

    /// The host states, by page, that have a live view of their own.
    static let pages: [String: [String]] = [
        "topic-detail": ["live", "live-self-play", "live-no-sessions", "live-route", "live-error"],
        "topic-tickets": ["live", "live-empty", "live-error"],
        "template-detail": ["live", "live-mine", "live-no-cover"],
        "topic-template-detail": ["live"],
        "template-shelf": ["live", "live-empty"],
        "my-templates": ["live", "live-empty"],
        "info-guide": ["live", "live-empty"],
        "info-detail": ["live"]
    ]

    static func states(for page: String) -> [String] { pages[page] ?? [] }

    /// The page state the live view opens in.
    var pageState: String {
        switch self {
        case .route: return "route"
        case .mine: return "mine"
        default: return "normal"
        }
    }

    /// The pushed id a live page reads (`params["id"]`), for the pages that need one.
    static func pushID(_ page: String, _ scenario: L17LiveSampleScenario) -> String? {
        switch page {
        case "topic-detail":
            switch scenario {
            case .selfPlay: return "903"
            case .noSessions, .empty: return "904"
            default: return "901"
            }
        case "template-detail": return scenario == .mine ? "live-template-12" : "501"
        case "topic-template-detail": return "301"
        case "info-detail": return "41"
        default: return nil
        }
    }
}

@MainActor
final class L17LiveSample: L17TopicsData {
    /// As the China app: 用这个模板 is drawn.
    var l17ThemeUseOpen: Bool { true }
    let scenario: L17LiveSampleScenario

    init(_ scenario: L17LiveSampleScenario) {
        self.scenario = scenario
    }

    let l17SignedIn = true
    let l17PassHeld = false

    private func answer<T: Sendable>(_ filled: T) -> CheinLoad<T> {
        switch scenario {
        case .filled, .selfPlay, .noSessions, .route, .mine, .noCover: return .loaded(filled)
        case .empty: return .empty
        case .failed: return .failed(message: "")
        }
    }

    // ui-2's pages read nothing here.
    func l17Earnings() async -> CheinLoad<L17LiveEarnings> { .empty }
    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> { .empty }
    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> { .empty }
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult { .done }

    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> {
        guard kind == "template" else { return .empty }
        return answer([
            L17LiveProject(id: 71, kind: "template", title: "秘密问答", state: "running", stateText: "已上架", when: "128 次采用", address: nil, signups: 0, views: 128, invite: false),
            L17LiveProject(id: 72, kind: "template", title: "街头拼图", state: "pending", stateText: "审核中", when: "提交于今天 10:24", address: nil, signups: 0, views: 0, invite: false),
            L17LiveProject(id: 73, kind: "template", title: "分支剧情", state: "draft", stateText: "草稿", when: "上次编辑 昨天", address: nil, signups: 0, views: 0, invite: false)
        ])
    }

    // MARK: topics

    private static func stop(_ name: String, _ address: String, _ game: String, _ minutes: Int, _ node: Int) -> L17LiveStop {
        L17LiveStop(name: name, address: address, game: game, minutes: minutes, nodeID: node)
    }

    private static let chapters: [L17LiveChapter] = [
        L17LiveChapter(id: 11, title: "第一章 · 门牌上的年份", story: "老洋房的门牌藏着落成的年份。沿着圆明园路往北，找到最早的那一块。",
                       stops: [stop("外滩源壹号", "圆明园路 169 号", "细节观察", 20, 1101), stop("圆明园公寓", "圆明园路 115 号", "拍照时刻", 15, 1102)],
                       minutes: 50, coverURL: L17Pic.cover("topic-old-movie")),
        L17LiveChapter(id: 12, title: "第二章 · 消失的钟楼", story: "钟声停在了 1949 年。问问路边的老店，钟楼去了哪里。",
                       stops: [stop("真光大楼", "圆明园路 209 号", "暗号接头", 25, 1201), stop("光陆大楼", "虎丘路 146 号", "秘密问答", 20, 1202),
                               stop("美丰大楼", "北京东路 2 号", "街头拼图", 25, 1203)],
                       minutes: 95, coverURL: L17Pic.cover("topic-time-pollution"))
    ]

    private static let topics: [L17LiveTopic] = [
        L17LiveTopic(id: 901, title: "外滩源夜色寻踪", subtitle: "沿着老洋房的门牌年份，找到夜色里的建筑细节", productType: 1, price: 39,
                     minutes: 150, stops: 5, sold: 128, rating: 4.7, author: "外滩夜行俱乐部", place: "上海 · 黄浦", chapters: chapters,
                     soldOut: false, ended: false, signedUp: false, coverURL: L17Pic.cover("topic-fe-night"),
                     tickets: [
                        L17LiveTicket(id: 1, name: "周六夜行场", price: 39, time: "12月27日 19:00 – 21:30", remaining: 8, soldOut: false),
                        L17LiveTicket(id: 2, name: "周日下午场", price: 49, time: "12月28日 14:00 – 17:00", remaining: 3, soldOut: false)
                     ], km: 3.4),
        L17LiveTopic(id: 902, title: "老弄堂味道地图", subtitle: "四条弄堂，六家老店，一张盖满印章的味道地图", productType: 1, price: 29,
                     minutes: 180, stops: 6, sold: 342, rating: 4.8, author: "城瘾官方", place: "上海 · 静安", chapters: [],
                     soldOut: false, ended: false, signedUp: false, coverURL: L17Pic.cover("topic-flavor-tour"), km: 2.6),
        L17LiveTopic(id: 903, title: "苏州河晨光漫步", subtitle: "从四行仓库到外白渡桥，看河岸的早晨一点点亮起来", productType: 1, price: 0,
                     minutes: 90, stops: 4, sold: 86, rating: 4.6, author: "苏州河摄影社", place: "上海 · 虹口", chapters: chapters,
                     soldOut: false, ended: false, signedUp: false, coverURL: L17Pic.cover("topic-shanghai-slice"), selfPlayPrice: 0, km: 4.1),
        // `live-no-sessions`: a topic whose sessions are not open yet (暂无场次, the button is off).
        L17LiveTopic(id: 904, title: "武康路梧桐日记", subtitle: "跟着落叶走一段武康路，把每一栋老房子记进日记", productType: 1, price: 0,
                     minutes: 120, stops: 5, sold: 0, rating: 0, author: "城瘾官方", place: "上海 · 徐汇", chapters: chapters,
                     soldOut: false, ended: false, signedUp: false, coverURL: L17Pic.cover("topic-midlife-day"), km: 2.2)
    ]

    func l17Topics() async -> CheinLoad<[L17LiveTopic]> { answer(Self.topics) }

    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> {
        if scenario == .failed { return .failed(message: "") }
        guard let topic = Self.topics.first(where: { $0.id == id }) else { return .empty }
        return .loaded(topic)
    }

    func l17Runs(topicID: Int, before: Int?) async -> CheinLoad<L17LiveRunPage> { .empty }
    func l17StartOffer(topicID: Int) -> L17StartOffer { .unchanged }
    /// `live-self-play`: the flow opens for this account (the page itself is the app's; the host draws no sheet).
    func l17SelfPlayOpens(topicID: Int) -> Bool { scenario == .selfPlay }
    func l17PassIncluded(topicID: Int) -> Bool { false }
    func l17Start(topicID: Int) async -> L17StartOutcome { .ignored }
    func l17StartedPage(topicID: Int) -> AnyView? { nil }

    // MARK: templates and guides

    private static let games: [L17LiveGame] = [
        L17LiveGame(id: 501, title: "细节观察", summary: "在建筑上找到指定细节并拍照，到点后打开任务卡，按规则完成就能点亮这一站。",
                    minutes: 20, players: "1–4 人", difficulty: "简单", uses: 1280, rating: "4.6"),
        L17LiveGame(id: 502, title: "拍照时刻", summary: "按提示的角度拍下这一站，和同伴的照片拼成一张。", minutes: 15, players: "1–6 人", difficulty: "简单", uses: 1650, rating: "4.5"),
        L17LiveGame(id: 503, title: "暗号接头", summary: "找到店员说出暗号，换一张下一站的线索卡。", minutes: 10, players: "2–6 人", difficulty: "中等", uses: 742, rating: "4.7")
    ]

    /// My own template 12 (`myinfo`); the library has no 12, so a library read of it finds nothing.
    private static let ownGame = L17LiveGame(id: 12, title: "门牌上的年份", summary: "沿街读门牌，拼出建筑落成的年份。",
                                             minutes: 25, players: "1–4 人", difficulty: "中等", uses: 36, rating: nil)

    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> {
        if scenario == .failed { return .failed(message: "") }
        if own { return id == Self.ownGame.id ? .loaded(Self.ownGame) : .empty }
        guard let game = Self.games.first(where: { $0.id == id }) else { return .empty }
        return .loaded(game)
    }

    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> { answer(Self.games) }
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> { answer(Self.games) }

    private static let themes: [L17LiveTheme] = [
        L17LiveTheme(id: 301, name: "老建筑年份线索", subtitle: "沿着城市年轮，找到建筑细节与街区故事", productType: 1, minutes: 240, chapters: 2, games: 5),
        L17LiveTheme(id: 302, name: "街头寻味猎人", subtitle: "四家老店，一张味道地图", productType: 1, minutes: 240, chapters: 4, games: 4),
        L17LiveTheme(id: 303, name: "末日广播：最后一座电台", subtitle: "零下 28°C，找到还在发声的电台", productType: 1, minutes: 180, chapters: 3, games: 6)
    ]

    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> { answer(Self.themes) }

    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> {
        if scenario == .failed { return .failed(message: "") }
        guard let theme = Self.themes.first(where: { $0.id == id }) else { return .empty }
        return .loaded(L17LiveThemeDetail(theme: theme, author: "城瘾官方", chapters: Self.chapters))
    }

    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> {
        answer([
            L17LiveDoc(id: 41, title: "新手上路指南", summary: "第一次玩城市定向？从买票到点亮第一站", time: "2026-11-20",
                       paragraphs: ["城市定向把一座城拆成几站，每一站都有一个小玩法。到达地点后打开主题，按提示完成任务，就能解锁下一站。",
                                    "出发当天打开定位，第一站附近会自动亮起。和朋友组队时，每个人都需要一张票。"]),
            L17LiveDoc(id: 42, title: "自由探索怎么玩", summary: "没有固定顺序，按自己的节奏走", time: "2026-11-24",
                       paragraphs: ["自由探索的站点没有先后，走到哪一站就玩哪一站，盖满印章即完成。"]),
            L17LiveDoc(id: 43, title: "漫游与城市印章", summary: "走过的街区会被点亮", time: "2026-12-02",
                       paragraphs: ["打开漫游后，你走过的街区会在地图上亮起，路过城市节点还能收下一枚印章。"])
        ])
    }
}

extension L17Live {
    /// The scenario of a `@live` host state; set by `L17TopicsScreen` for every page it opens (nil otherwise). Read by
    /// nonisolated `L17Data.showsSamples`; written on the main thread only.
    nonisolated(unsafe) static var sampleScenario: L17LiveSampleScenario?

    /// One scripted provider per scenario, so a page's reads and its later taps see the same answers.
    private static var sampleProviders: [L17LiveSampleScenario: L17LiveSample] = [:]

    static var sampleOverride: L17LiveSample? {
        guard let scenario = sampleScenario else { return nil }
        if let kept = sampleProviders[scenario] { return kept }
        let made = L17LiveSample(scenario)
        sampleProviders[scenario] = made
        return made
    }
}

extension L17Pic {
    /// Scripted answers only (DEBUG): the bundled cover the sample pages already use, by the scripted title, so review
    /// can judge the live pictures. Nil outside a `@live` state and in `@live-no-cover`; Release has no such map.
    private static let liveSampleCovers: [String: String] = [
        // games (template-detail, template-shelf, info-guide) and my own templates (my-templates)
        "细节观察": cover("game-detail-observation"), "拍照时刻": cover("game-photo-moment"), "暗号接头": cover("game-secret-code"),
        "门牌上的年份": routeCity, "秘密问答": cover("game-secret-question"), "街头拼图": cover("game-street-puzzle"),
        "分支剧情": cover("game-branch-story"),
        // themes (topic-template-detail, template-shelf)
        "老建筑年份线索": cover("topic-old-movie"), "街头寻味猎人": cover("topic-flavor-tour"),
        "末日广播：最后一座电台": cover("topic-anomaly-coordinate")
    ]

    static func liveSampleCover(_ title: String) -> String? {
        guard let scenario = L17Live.sampleScenario, scenario != .noCover else { return nil }
        return liveSampleCovers[title]
    }
}

#Preview("topic-detail · live") { L17TopicsScreen(pageID: "topic-detail", state: "live") }
#Preview("topic-detail · live-self-play") { L17TopicsScreen(pageID: "topic-detail", state: "live-self-play") }
#Preview("topic-detail · live-no-sessions") { L17TopicsScreen(pageID: "topic-detail", state: "live-no-sessions") }
#Preview("topic-detail · live-route") { L17TopicsScreen(pageID: "topic-detail", state: "live-route") }
#Preview("topic-tickets · live") { L17TopicsScreen(pageID: "topic-tickets", state: "live") }
#Preview("template-detail · live") { L17TopicsScreen(pageID: "template-detail", state: "live") }
#Preview("template-detail · live-no-cover") { L17TopicsScreen(pageID: "template-detail", state: "live-no-cover") }
#Preview("info-guide · live") { L17TopicsScreen(pageID: "info-guide", state: "live") }
#endif
