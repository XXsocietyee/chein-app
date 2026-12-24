import CheinDesign
import CheinRoute

struct L02City: Identifiable, Equatable {
    var id: String { zh }
    let zh: String
    let en: String
    let letter: String

    var name: CheinCopy { CheinCopy(zh: zh, en: en) }
    func short(_ lang: CheinLang) -> String {
        if lang == .en { return en }
        return zh.hasSuffix("市") ? String(zh.dropLast()) : zh
    }

    static let shanghai = L02City(zh: "上海市", en: "Shanghai", letter: "S")

    static let all: [L02City] = [
        .init(zh: "北京市", en: "Beijing", letter: "B"),
        .init(zh: "上海市", en: "Shanghai", letter: "S"),
        .init(zh: "广州市", en: "Guangzhou", letter: "G"),
        .init(zh: "深圳市", en: "Shenzhen", letter: "S"),
        .init(zh: "杭州市", en: "Hangzhou", letter: "H"),
        .init(zh: "成都市", en: "Chengdu", letter: "C"),
        .init(zh: "重庆市", en: "Chongqing", letter: "C"),
        .init(zh: "武汉市", en: "Wuhan", letter: "W"),
        .init(zh: "西安市", en: "Xi’an", letter: "X"),
        .init(zh: "南京市", en: "Nanjing", letter: "N"),
        .init(zh: "苏州市", en: "Suzhou", letter: "S"),
        .init(zh: "天津市", en: "Tianjin", letter: "T"),
        .init(zh: "长沙市", en: "Changsha", letter: "C"),
        .init(zh: "郑州市", en: "Zhengzhou", letter: "Z"),
        .init(zh: "青岛市", en: "Qingdao", letter: "Q"),
        .init(zh: "厦门市", en: "Xiamen", letter: "X"),
        .init(zh: "昆明市", en: "Kunming", letter: "K"),
        .init(zh: "沈阳市", en: "Shenyang", letter: "S"),
        .init(zh: "济南市", en: "Jinan", letter: "J"),
        .init(zh: "合肥市", en: "Hefei", letter: "H")
    ]

    static let hot = ["上海市", "北京市", "杭州市", "成都市", "广州市", "深圳市"]
    static let recentSeed = ["杭州市", "苏州市"]
}

struct L02Topic: Identifiable {
    let id: String
    let title: CheinCopy
    let sub: CheinCopy
    let tag: CheinCopy
    let meta: CheinCopy
    let place: CheinCopy
    let price: Int
    let beta: Bool
    /// Overlay line on the home carousel. It is not the topic-card meta.
    let line: CheinCopy
    let dist: CheinCopy?
    let kind: CheinCopy
    /// Live cover URL (nil: the prototype picture for `id`).
    var cover: String? = nil
    /// Live rows without a server price show — instead of 免费.
    var unknownPrice: Bool = false

    func priceText(_ lang: CheinLang) -> String {
        if unknownPrice { return "—" }
        return price == 0 ? L02Copy.free.text(lang) : CheinCopy(zh: "¥\(price) 起", en: "from ¥\(price)").text(lang)
    }
}

enum L02Topics {
    static let all: [L02Topic] = [
        .init(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), sub: CheinCopy(zh: "一条巷子一口味道", en: "One alley, one flavor"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 4 小时", en: "1 game · 4h"), place: CheinCopy(zh: "黄浦区", en: "Huangpu District"), price: 39, beta: false, line: CheinCopy(zh: "上海 · 4 个据点 · 约 4 小时", en: "Shanghai · 4 spots · About 4 hours"), dist: CheinCopy(zh: "1.2km", en: "1.2 km"), kind: CheinCopy(zh: "自由探索", en: "Free Explore")),
        .init(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), sub: CheinCopy(zh: "沿苏州河寻找四个镜头", en: "Find four shots along Suzhou Creek"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 5 小时", en: "1 game · 5h"), place: CheinCopy(zh: "静安区", en: "Jing'an District"), price: 49, beta: true, line: CheinCopy(zh: "上海 · 4 个镜头 · 约 5 小时", en: "Shanghai · 4 shots · About 5 hours"), dist: CheinCopy(zh: "2.8km", en: "2.8 km"), kind: CheinCopy(zh: "自由探索", en: "Free Explore")),
        .init(id: "t3", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), sub: CheinCopy(zh: "浦东四座室内方舟", en: "Four indoor arks in Pudong"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 6 小时", en: "1 game · 6h"), place: CheinCopy(zh: "浦东新区", en: "Pudong New Area"), price: 59, beta: false, line: CheinCopy(zh: "浦东 · 4 座方舟 · 约 6 小时", en: "Pudong · 4 arks · about 6 hours"), dist: nil, kind: CheinCopy(zh: "自由探索", en: "Free Explore")),
        .init(id: "t4", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), sub: CheinCopy(zh: "今天偏离标准答案一次", en: "Strayed from the standard answer once today"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 3 小时", en: "1 game · 3h"), place: CheinCopy(zh: "长宁区", en: "Changning District"), price: 29, beta: false, line: CheinCopy(zh: "上海 · 5 个任务 · 约 3 小时", en: "Shanghai · 5 tasks · About 3 hours"), dist: nil, kind: CheinCopy(zh: "自由探索", en: "Free Explore")),
        .init(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), sub: CheinCopy(zh: "把一天过成一部短片", en: "Turn a day into a short film"), tag: CheinCopy(zh: "城市剧情", en: "City story"), meta: CheinCopy(zh: "2 个玩法 · 3 小时", en: "2 games · 3h"), place: CheinCopy(zh: "徐汇区", en: "Xuhui District"), price: 39, beta: false, line: CheinCopy(zh: "上海 · 5 个任务 · 约 3 小时", en: "Shanghai · 5 tasks · about 3 hours"), dist: CheinCopy(zh: "3.5km", en: "3.5 km"), kind: CheinCopy(zh: "城市定向", en: "City Orienteering")),
        .init(id: "t6", title: CheinCopy(zh: "城市相机", en: "City Camera"), sub: CheinCopy(zh: "用一卷胶片记住一座城", en: "Remember a city with a roll of film"), tag: CheinCopy(zh: "玩法", en: "Games"), meta: CheinCopy(zh: "拍照 · 2 小时", en: "Photo · 2h"), place: CheinCopy(zh: "黄浦区", en: "Huangpu District"), price: 0, beta: false, line: CheinCopy(zh: "上海 · 拍照 · 2 小时", en: "Shanghai · photos · 2 hours"), dist: nil, kind: CheinCopy(zh: "玩法", en: "Games"))
    ]
    static var reco: [L02Topic] { Array(all.prefix(4)) }
    static var nearby: [L02Topic] { all.filter { ["t1", "t2", "t5"].contains($0.id) } }
}

struct L02FeedCard: Identifiable {
    let id: String
    let name: CheinCopy
    let eyebrow: CheinCopy
    let tags: [CheinCopy]
    let price: Int
    let time: CheinCopy
    let place: CheinCopy
    let page: String
    let day: String
    /// Live cover URL (nil: the prototype picture for `id`).
    var cover: String? = nil
    /// Live rows without a server price show — instead of 免费.
    var unknownPrice: Bool = false

    /// Nil: the card shows no price (`CheinRoutePrice`).
    func priceText(_ lang: CheinLang) -> String? {
        if unknownPrice { return "—" }
        guard CheinRoutePrice.shows(price, isEvent: page == "activity-detail") else { return nil }
        return price == 0 ? L02Copy.free.text(lang) : CheinCopy(zh: "¥\(price) 起", en: "from ¥\(price)").text(lang)
    }

    /// The card's VoiceOver label.
    func spokenText(_ lang: CheinLang) -> String {
        [eyebrow.text(lang), name.text(lang), priceText(lang), time.text(lang)].compactMap { $0 }.joined(separator: "，")
    }
}

enum L02Feed {
    static let topics: [L02FeedCard] = [
        .init(id: "t1", name: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), eyebrow: CheinCopy(zh: "自由探索", en: "Free Explore"), tags: [CheinCopy(zh: "美食", en: "Food"), CheinCopy(zh: "老街", en: "Old street"), CheinCopy(zh: "4 小时", en: "4 h")], price: 39, time: L02Copy.openLong, place: CheinCopy(zh: "黄浦区 · 云南南路", en: "Huangpu District · South Yunnan Road"), page: "topic-detail", day: ""),
        .init(id: "t2", name: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), eyebrow: CheinCopy(zh: "自由探索", en: "Free Explore"), tags: [CheinCopy(zh: "摄影", en: "Photography"), CheinCopy(zh: "苏州河", en: "Suzhou Creek")], price: 49, time: L02Copy.openLong, place: CheinCopy(zh: "静安区 · 苏州河", en: "Jing'an District · Suzhou Creek"), page: "topic-detail", day: ""),
        .init(id: "t3", name: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), eyebrow: CheinCopy(zh: "城市定向", en: "City Orienteering"), tags: [CheinCopy(zh: "生存", en: "Survival"), CheinCopy(zh: "室内", en: "Indoor")], price: 59, time: CheinCopy(zh: "12月13日 10:00", en: "Dec 13 10:00"), place: CheinCopy(zh: "浦东新区 · 陆家嘴", en: "Pudong New Area · Lujiazui"), page: "topic-detail", day: "2"),
        .init(id: "t5", name: CheinCopy(zh: "中年的一天", en: "A day in midlife"), eyebrow: CheinCopy(zh: "城市剧情", en: "City story"), tags: [CheinCopy(zh: "剧情", en: "Story"), CheinCopy(zh: "3 小时", en: "3 h")], price: 39, time: L02Copy.openLong, place: CheinCopy(zh: "徐汇区 · 武康路", en: "Xuhui District · Wukang Road"), page: "topic-detail", day: "")
    ]
    static let moreTopics: [L02FeedCard] = [
        .init(id: "t4", name: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), eyebrow: CheinCopy(zh: "自由探索", en: "Free Explore"), tags: [CheinCopy(zh: "反套路", en: "Anti-routine")], price: 29, time: L02Copy.openLong, place: CheinCopy(zh: "长宁区 · 愚园路", en: "Changning District · Yuyuan Road"), page: "topic-detail", day: ""),
        .init(id: "t6", name: CheinCopy(zh: "城市相机", en: "City Camera"), eyebrow: CheinCopy(zh: "玩法", en: "Games"), tags: [CheinCopy(zh: "拍照", en: "Take photo"), CheinCopy(zh: "2 小时", en: "2 h")], price: 0, time: L02Copy.openLong, place: CheinCopy(zh: "黄浦区 · 外滩", en: "Huangpu District · The Bund"), page: "topic-detail", day: "")
    ]
    static let activities: [L02FeedCard] = [
        .init(id: "a1", name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), eyebrow: CheinCopy(zh: "官方活动", en: "Official events"), tags: [CheinCopy(zh: "夜游", en: "Night tours"), CheinCopy(zh: "剩 6 席", en: "6 spots left")], price: 68, time: CheinCopy(zh: "今晚 19:30", en: "Tonight 19:30"), place: CheinCopy(zh: "黄浦区 · 外滩", en: "Huangpu District · The Bund"), page: "activity-detail", day: "1"),
        .init(id: "a2", name: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), eyebrow: CheinCopy(zh: "俱乐部活动", en: "Club events"), tags: [CheinCopy(zh: "免费", en: "Free"), CheinCopy(zh: "摄影", en: "Photography")], price: 0, time: CheinCopy(zh: "周六 14:00", en: "Sat 14:00"), place: CheinCopy(zh: "徐汇区 · 武康路", en: "Xuhui District · Wukang Road"), page: "activity-detail", day: "3"),
        .init(id: "a3", name: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), eyebrow: CheinCopy(zh: "官方活动", en: "Official events"), tags: [CheinCopy(zh: "亲子", en: "Family"), CheinCopy(zh: "剩 12 席", en: "12 spots left")], price: 88, time: CheinCopy(zh: "周日 10:00", en: "Sun 10:00"), place: CheinCopy(zh: "黄浦区 · 豫园", en: "Huangpu District · Yu Garden"), page: "activity-detail", day: "2")
    ]
}

struct L02Upcoming: Identifiable {
    let id: String
    let name: CheinCopy
    let remaining: CheinCopy
    let page: String
    var cover: String? = nil
}

enum L02UpcomingEvents {
    static let all: [L02Upcoming] = [
        .init(id: "a3", name: CheinCopy(zh: "寻宝猎人 · 豫园站", en: "Treasure Hunter · Yu Garden stop"), remaining: CheinCopy(zh: "3 天后开始", en: "Starts in 3 days"), page: "activity-detail")
    ]
}

struct L02Xmas: Identifiable {
    let id: String
    let no: Int
    let name: CheinCopy
    let blurb: CheinCopy
    let trees: Int
    let best: CheinCopy
}

enum L02XmasCities {
    static let all: [L02Xmas] = [
        .init(id: "sh", no: 1, name: CheinCopy(zh: "上海 · 外滩到武康路", en: "Shanghai · the Bund to Wukang Road"), blurb: CheinCopy(zh: "沿着外滩的灯，一路找到武康路尽头那棵最高的树。", en: "Follow the Bund's lights to the tallest tree at the end of Wukang Road."), trees: 12, best: CheinCopy(zh: "最佳 18:00 后", en: "Best after 18:00")),
        .init(id: "bj", no: 2, name: CheinCopy(zh: "北京 · 三里屯到国贸", en: "Beijing · Sanlitun to Guomao"), blurb: CheinCopy(zh: "在胡同与玻璃幕墙之间，听见第一声颂歌。", en: "Between the hutong and the glass curtain wall, hear the first carol."), trees: 9, best: CheinCopy(zh: "最佳 17:30 后", en: "Best after 17:30")),
        .init(id: "gz", no: 3, name: CheinCopy(zh: "广州 · 沙面到花城", en: "Guangzhou · Shamian to Huacheng"), blurb: CheinCopy(zh: "南方没有雪，但有一整条会发光的江。", en: "No snow in the south, but a whole river that glows."), trees: 7, best: CheinCopy(zh: "最佳 19:00 后", en: "Best after 19:00"))
    ]
    static var trees: Int { all.reduce(0) { $0 + $1.trees } }
}

struct L02Event: Identifiable {
    let id: String
    let title: CheinCopy
    let sub: CheinCopy
    let tab: Int
    let status: CheinCopy
    let live: Bool
    let tone: String
    let time: CheinCopy
    let city: CheinCopy
    let people: Int?
    let pct: Int
    let gap: CheinCopy?
    let mine: Bool
    let hasCover: Bool
    var cover: String? = nil
}

enum L02Events {
    static let all: [L02Event] = [
        .init(id: "a1", title: CheinCopy(zh: "外滩夜行 · 冬夜篇", en: "Bund Night Walk · Winter Night"), sub: CheinCopy(zh: "跟着灯光点亮整条外滩", en: "Follow the lights to light up the whole Bund"), tab: 0, status: CheinCopy(zh: "进行中", en: "In progress"), live: true, tone: "success", time: CheinCopy(zh: "12月1日 - 12月31日", en: "Dec 1 - Dec 31"), city: CheinCopy(zh: "上海", en: "Shanghai"), people: 1284, pct: 37, gap: nil, mine: true, hasCover: true),
        .init(id: "a2", title: CheinCopy(zh: "苏州河胶片计划 · 全城接力", en: "Suzhou Creek Film Project · citywide relay"), sub: CheinCopy(zh: "每人一站，拼出一条完整的河", en: "One stop each, together forming a whole river"), tab: 0, status: CheinCopy(zh: "进行中", en: "In progress"), live: true, tone: "success", time: CheinCopy(zh: "11月20日 - 12月20日", en: "Nov 20 - Dec 20"), city: CheinCopy(zh: "上海", en: "Shanghai"), people: 632, pct: 62, gap: nil, mine: false, hasCover: true),
        .init(id: "a4", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), sub: CheinCopy(zh: "选一座城，去找圣诞树", en: "Pick a city and go find Christmas trees"), tab: 1, status: CheinCopy(zh: "即将上线", en: "Coming soon"), live: false, tone: "warning", time: CheinCopy(zh: "12月20日 - 12月26日", en: "Dec 20 - Dec 26"), city: CheinCopy(zh: "上海", en: "Shanghai"), people: nil, pct: -1, gap: CheinCopy(zh: "报名 12月15日 开放", en: "Sign-ups open Dec 15"), mine: false, hasCover: false),
        .init(id: "a5", title: CheinCopy(zh: "城市相机 · 秋日限定", en: "City Camera · Autumn limited"), sub: CheinCopy(zh: "用一卷胶片记住梧桐区", en: "Remember the plane-tree district with a roll of film"), tab: 2, status: CheinCopy(zh: "已结束", en: "Ended"), live: false, tone: "", time: CheinCopy(zh: "10月1日 - 11月15日", en: "Oct 1 - Nov 15"), city: CheinCopy(zh: "上海", en: "Shanghai"), people: 2310, pct: 100, gap: nil, mine: true, hasCover: true)
    ]
}

enum L02SearchData {
    static let hot = [
        CheinCopy(zh: "骑行", en: "Cycling"),
        CheinCopy(zh: "城市", en: "City"),
        CheinCopy(zh: "外滩", en: "The Bund"),
        CheinCopy(zh: "书店", en: "Bookstores"),
        CheinCopy(zh: "美术馆", en: "Art museum"),
        CheinCopy(zh: "摄影", en: "Photography"),
        CheinCopy(zh: "苏州河", en: "Suzhou Creek"),
        CheinCopy(zh: "菜场", en: "Market")
    ]
    static let categories: [(CheinCopy, String)] = [
        (CheinCopy(zh: "城市探索", en: "Explore"), "safari"),
        (CheinCopy(zh: "美食", en: "Food"), "bag"),
        (CheinCopy(zh: "摄影", en: "Photography"), "camera"),
        (CheinCopy(zh: "夜游", en: "Night tours"), "moon"),
        (CheinCopy(zh: "骑行", en: "Cycling"), "bicycle"),
        (CheinCopy(zh: "书店", en: "Bookstores"), "book"),
        (CheinCopy(zh: "自然", en: "Nature"), "leaf"),
        (CheinCopy(zh: "亲子", en: "Family"), "person.2")
    ]
}

struct L02Result: Identifiable {
    let id: String
    let type: String
    let label: CheinCopy
    let title: CheinCopy
    let detail: CheinCopy
    let tags: [CheinCopy]
    let page: String
    let price: Int?
    let day: String
    var cover: String? = nil
    /// Live: the server id the detail page opens (`id` stays unique across result kinds).
    var item: String? = nil
}

enum L02Results {
    static let all: [L02Result] = [
        .init(id: "t2", type: "topic", label: CheinCopy(zh: "主题", en: "Themes"), title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), detail: CheinCopy(zh: "沿苏州河寻找四个镜头 · 5 小时", en: "Find four shots along Suzhou Creek · 5 hours"), tags: [CheinCopy(zh: "摄影", en: "Photography"), CheinCopy(zh: "苏州河", en: "Suzhou Creek")], page: "topic-detail", price: 49, day: ""),
        .init(id: "t1", type: "topic", label: CheinCopy(zh: "主题", en: "Themes"), title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), detail: CheinCopy(zh: "外滩 · 4 小时", en: "The Bund · 4 hours"), tags: [CheinCopy(zh: "美食", en: "Food"), CheinCopy(zh: "夜行", en: "Night walk")], page: "topic-detail", price: 39, day: ""),
        .init(id: "a1", type: "activity", label: CheinCopy(zh: "活动", en: "Events"), title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), detail: CheinCopy(zh: "今晚 19:30 · 外滩 · 剩 6 席", en: "Tonight 19:30 · The Bund · 6 seats left"), tags: [CheinCopy(zh: "夜游", en: "Night tours")], page: "activity-detail", price: 68, day: "1"),
        .init(id: "a2", type: "activity", label: CheinCopy(zh: "活动", en: "Events"), title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), detail: CheinCopy(zh: "周六 14:00 · 武康路 · 免费", en: "Sat 14:00 · Wukang Road · Free"), tags: [CheinCopy(zh: "摄影", en: "Photography")], page: "activity-detail", price: 0, day: "3"),
        .init(id: "t6", type: "template", label: CheinCopy(zh: "玩法模板", en: "Game templates"), title: CheinCopy(zh: "城市相机", en: "City Camera"), detail: CheinCopy(zh: "拍照 · 2 小时", en: "Photos · 2 hours"), tags: [], page: "template-detail", price: 0, day: ""),
        .init(id: "p2", type: "post", label: CheinCopy(zh: "帖文", en: "Posts"), title: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), detail: CheinCopy(zh: "阿柚 · 苏州河摄影社 · 昨天", en: "Ayou · Suzhou Creek Photo Club · Yesterday"), tags: [], page: "square", price: nil, day: ""),
        .init(id: "c2", type: "club", label: CheinCopy(zh: "俱乐部", en: "Club"), title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), detail: CheinCopy(zh: "58 位成员 · 1 个近期团", en: "58 members · 1 upcoming group"), tags: [CheinCopy(zh: "免费加入", en: "Free to join")], page: "club-detail", price: nil, day: ""),
        .init(id: "m1", type: "merchant", label: CheinCopy(zh: "商家", en: "Merchant"), title: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), detail: CheinCopy(zh: "静安区南苏州路 1247 号 · 08:00-20:00", en: "1247 South Suzhou Road, Jing'an District · 08:00–20:00"), tags: [CheinCopy(zh: "咖啡", en: "Coffee"), CheinCopy(zh: "城市据点", en: "City spot")], page: "poi-detail", price: nil, day: "")
    ]
    static let more: [L02Result] = [
        .init(id: "p1", type: "post", label: CheinCopy(zh: "帖文", en: "Posts"), title: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), detail: CheinCopy(zh: "探索者 · 外滩夜行俱乐部 · 2 小时前", en: "Explorer · Bund Night Walk Club · 2 hours ago"), tags: [], page: "square", price: nil, day: "")
    ]

    static func matches(_ item: L02Result, filter: L02Filter, keyword: String) -> Bool {
        if let price = item.price, price < filter.minPrice || price > filter.maxPrice { return false }
        if !filter.date.isEmpty {
            if item.day.isEmpty || item.day != filter.date { return false }
        }
        if !filter.category.isEmpty {
            let blob = ([item.title.zh, item.title.en] + item.tags.map(\.zh) + item.tags.map(\.en)).joined(separator: " ")
            if !blob.localizedCaseInsensitiveContains(filter.category) { return false }
        }
        if !filter.tag.isEmpty {
            let blob = ([item.title.zh, item.detail.zh] + item.tags.map(\.zh)).joined(separator: " ")
            if !blob.localizedCaseInsensitiveContains(filter.tag) { return false }
        }
        if !filter.role.isEmpty {
            let blob = item.title.zh + item.detail.zh
            if !blob.localizedCaseInsensitiveContains(filter.role) { return false }
        }
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty || key == "路线" { return true }
        if key == "冰雕" || key == "zzz" || key == "xyz" || key == "无" { return false }
        let blob = item.title.zh + item.title.en + item.detail.zh + item.detail.en + item.tags.map(\.zh).joined()
        return blob.localizedCaseInsensitiveContains(key)
    }
}

struct L02MapPoint: Identifiable {
    let id: String
    let name: CheinCopy
    let label: CheinCopy
    let x: Double
    let y: Double
    let tags: [CheinCopy]
    let address: CheinCopy
    let start: String
    let end: String
    let topicID: String
    let merchant: Bool
    let page: String
    /// Live: the server id the detail page opens (`id` stays unique across pin kinds).
    var item: String? = nil
}

enum L02Map {
    static let points: [L02MapPoint] = [
        .init(id: "a1", name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), label: CheinCopy(zh: "活动节点", en: "Event stops"), x: 0.66, y: 0.40, tags: [CheinCopy(zh: "夜游", en: "Night tours"), CheinCopy(zh: "城市定向", en: "City Orienteering")], address: CheinCopy(zh: "黄浦区中山东一路 外滩观景平台", en: "The Bund viewing deck, Zhongshan East 1st Road, Huangpu"), start: "12-12 19:30", end: "12-12 22:00", topicID: "t1", merchant: false, page: "activity-detail"),
        .init(id: "a2", name: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), label: CheinCopy(zh: "活动节点", en: "Event stops"), x: 0.30, y: 0.62, tags: [CheinCopy(zh: "摄影", en: "Photography")], address: CheinCopy(zh: "徐汇区武康路 393 号", en: "393 Wukang Road, Xuhui"), start: "12-13 14:00", end: "12-13 17:00", topicID: "t6", merchant: false, page: "activity-detail"),
        .init(id: "a3", name: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), label: CheinCopy(zh: "活动节点", en: "Event stops"), x: 0.74, y: 0.58, tags: [CheinCopy(zh: "亲子", en: "Family"), CheinCopy(zh: "寻物", en: "Scavenger hunt")], address: CheinCopy(zh: "黄浦区豫园路 85 号", en: "85 Yuyuan Road, Huangpu"), start: "12-14 10:00", end: "12-14 16:00", topicID: "", merchant: false, page: "activity-detail"),
        .init(id: "m1", name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), label: CheinCopy(zh: "商家据点", en: "Merchant spots"), x: 0.46, y: 0.30, tags: [CheinCopy(zh: "咖啡", en: "Coffee")], address: CheinCopy(zh: "静安区南苏州路 1247 号", en: "1247 South Suzhou Road, Jing'an District"), start: "每天 08:00", end: "20:00", topicID: "t2", merchant: true, page: "poi-detail")
    ]
}

struct L02Comment: Identifiable {
    let id: String
    var who: CheinCopy
    var when: CheinCopy
    var text: CheinCopy
    var likes: Int
    var liked: Bool = false
    var followed: Bool
    var mine: Bool
    var removed: Bool
}

enum L02SquareCopy {
    static let hub = CheinCopy(
        zh: "发现小程序的\"路线智能规划\"太懂上海了！输入外滩、豫园两个目的地，自动生成\"老城厢逛吃 + 外滩夜景\"一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～",
        en: "Found the mini-program's \"Smart route planning\" So Shanghai! Enter two destinations, the Bund and Yu Garden, and it generates automatically \"Old city quarter eats + Bund night view\" A one-day route that also marks the must-eat Nanxiang soup dumpling window in Yu Garden. Lazy travelers can just copy it."
    )
    static let long = CheinCopy(
        zh: "周六跟着「苏州河胶片计划」从四行仓库一路走到外白渡桥，整整五个小时。\n\n第一站在四行仓库西墙，弹孔还在，下午三点的光斜着打过来，墙上的影子像一张旧照片。第二站是河边的老码头，现在改成了咖啡馆，老板说以前这里每天要停二十多条运煤船。第三站要找一扇绿色铁门，我们绕了三圈才发现它藏在一家修车铺后面——这是整条路线里我最喜欢的一个谜题，答案就写在门牌背面。\n\n最后一站是外白渡桥，天刚好黑下来，桥上的灯一盏一盏亮起来。整卷胶片拍完的时候，手机显示我们走了 9.4 公里。\n\n给后来的人几条建议：一定穿舒服的鞋；第三站别急着看提示；在老码头那家店点一杯热的，老板会多讲一点运煤船的故事。",
        en: "Saturday’s Suzhou Creek Film Project walk took five hours, from Sihang Warehouse to Waibaidu Bridge.\n\nFirst, the warehouse’s west wall. At 3 pm, slanting light cast shadows over the bullet holes like an old photo. Next, the old dock, now a café. The owner says over 20 coal boats tied up daily. My favorite puzzle was stop three. It took three laps to spot the green iron door behind a repair shop. The answer was on the back of the house number plate.\n\nWe reached Waibaidu Bridge at dusk. Lights came on one by one. As I finished my roll, my phone showed we’d walked 9.4\u{00A0}km.\n\nWear comfy shoes. Don’t rush to check the hint at stop three. Order a hot drink at the dock for more coal boat stories."
    )
    static let reasons: [CheinCopy] = [
        .init(zh: "垃圾广告", en: "Spam ads"),
        .init(zh: "色情低俗", en: "Pornographic or vulgar"),
        .init(zh: "违法违规", en: "Illegal or non-compliant"),
        .init(zh: "人身攻击", en: "Personal attacks"),
        .init(zh: "虚假信息", en: "Misinformation"),
        .init(zh: "侵犯隐私", en: "Privacy violation"),
        .init(zh: "其他", en: "Other")
    ]
}

struct L02Fav: Identifiable {
    let id: String
    let name: CheinCopy
    let type: CheinCopy
    let page: String
    let kind: String
    /// Live server cover (nil for the prototype sample).
    var imageURL: String? = nil
}

enum L02Favs {
    static let posts: [L02PostCard] = [
        .init(id: "p1", who: CheinCopy(zh: "探索者", en: "Explorer"), when: CheinCopy(zh: "2 小时前", en: "2 hours ago"), text: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), likes: 23, comments: 5),
        .init(id: "p2", who: CheinCopy(zh: "阿柚", en: "Ayou"), when: CheinCopy(zh: "昨天", en: "Yesterday"), text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), likes: 41, comments: 9)
    ]
    static let topics: [L02Fav] = [
        .init(id: "t1", name: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), type: CheinCopy(zh: "自由探索 · 4 小时", en: "Free Explore · 4 hours"), page: "topic-detail", kind: "topic"),
        .init(id: "t2", name: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), type: CheinCopy(zh: "自由探索 · 5 小时", en: "Free Explore · 5 hours"), page: "topic-detail", kind: "topic"),
        .init(id: "t5", name: CheinCopy(zh: "中年的一天", en: "A day in midlife"), type: CheinCopy(zh: "城市剧情 · 3 小时", en: "City story · 3 hours"), page: "topic-detail", kind: "topic")
    ]
    static let nodes: [L02Fav] = [
        .init(id: "m1", name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), type: CheinCopy(zh: "静安区南苏州路 1247 号", en: "1247 South Suzhou Road, Jing'an District"), page: "poi-detail", kind: "node"),
        .init(id: "m2", name: CheinCopy(zh: "梧桐书房", en: "Plane Tree Study"), type: CheinCopy(zh: "徐汇区武康路 99 号", en: "99 Wukang Road, Xuhui District"), page: "poi-detail", kind: "node")
    ]
}

struct L02PostCard: Identifiable {
    let id: String
    let who: CheinCopy
    let when: CheinCopy
    let text: CheinCopy
    let likes: Int
    let comments: Int
    /// Live server picture (nil for the prototype sample).
    var imageURL: String? = nil
}

struct L02Notice: Identifiable {
    let id: String
    let kind: Int
    var unread: Bool
    let symbol: String
    let title: CheinCopy
    let body: CheinCopy
    let when: CheinCopy
    let page: String
    let param: String
}

extension L02Notice {
    static let seed: [L02Notice] = [
        .init(id: "n0", kind: 1, unread: true, symbol: "person.2", title: CheinCopy(zh: "林夏 邀请你加入「三队 · 苏河」", en: "Lin Xia invited you to Team 3 · Suhe"), body: CheinCopy(zh: "「周六晚上一起走外滩，缺一个会拍照的！」", en: "\"Walking the Bund on Saturday night — we need someone who can take photos!\""), when: CheinCopy(zh: "10 分钟前", en: "10 min ago"), page: "my-teams", param: ""),
        .init(id: "n1", kind: 1, unread: true, symbol: "heart", title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "Ayou liked your post"), body: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), when: CheinCopy(zh: "2 分钟前", en: "2 min ago"), page: "square", param: "p1"),
        .init(id: "n2", kind: 1, unread: true, symbol: "bubble.left", title: CheinCopy(zh: "林野 评论了你", en: "Lin Ye commented on your post"), body: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "\"I found the third clue too! In front of the coffee shop at Old Dock.\""), when: CheinCopy(zh: "18 分钟前", en: "18 min ago"), page: "square", param: "p1"),
        .init(id: "n3", kind: 2, unread: true, symbol: "ticket", title: CheinCopy(zh: "外滩夜行 今晚 19:30 开始", en: "Bund Night Walk starts tonight at 19:30"), body: CheinCopy(zh: "记得提前 15 分钟到老码头集合，电子票在票夹里。", en: "Arrive at the Old Dock 15 minutes early. Your e-ticket is in your ticket wallet."), when: CheinCopy(zh: "1 小时前", en: "1 hour ago"), page: "ticket-detail", param: "k1"),
        .init(id: "n4", kind: 1, unread: false, symbol: "person", title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), body: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), page: "friend-profile", param: "小北"),
        .init(id: "n5", kind: 3, unread: false, symbol: "person.3", title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), body: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), when: CheinCopy(zh: "昨天", en: "Yesterday"), page: "club-detail", param: "c1"),
        .init(id: "n6", kind: 2, unread: false, symbol: "calendar", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), body: CheinCopy(zh: "报名 12月15日 开放，先收藏不错过。", en: "Sign-ups open Dec 15; save it so you don't miss it."), when: CheinCopy(zh: "周一", en: "Monday"), page: "activity-list", param: ""),
        .init(id: "n7", kind: 3, unread: false, symbol: "storefront", title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application under review"), body: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1–3 business days."), when: CheinCopy(zh: "12月8日", en: "Dec 8"), page: "merchant-intro", param: "applied"),
        .init(id: "n8", kind: 3, unread: false, symbol: "megaphone", title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), body: CheinCopy(zh: "新的城市主题上线了：苏州河胶片计划。", en: "A new city theme is live: Suzhou Creek Film Project."), when: CheinCopy(zh: "12月8日", en: "Dec 8"), page: "topic-detail", param: "t2")
    ]
}

enum L02NotifyGroups {
    static let rows: [(CheinCopy, [(CheinCopy, CheinCopy, Bool)])] = [
        (CheinCopy(zh: "活动与订单", en: "Events and orders"), [
            (CheinCopy(zh: "报名成功", en: "You're in"), CheinCopy(zh: "付款完成后告诉你集合时间和地点", en: "Get the meeting time and place after payment"), true),
            (CheinCopy(zh: "活动开始提醒", en: "Event start reminders"), CheinCopy(zh: "开始前 2 小时和 15 分钟", en: "2 hours and 15 minutes before start"), true),
            (CheinCopy(zh: "退款进度", en: "Refund progress"), CheinCopy(zh: "退款受理、到账", en: "Refund accepted, credited"), true),
            (CheinCopy(zh: "票即将过期", en: "Ticket expiring soon"), CheinCopy(zh: "过期前 3 天", en: "3 days before expiry"), true)
        ]),
        (CheinCopy(zh: "漫游", en: "Roam"), [
            (CheinCopy(zh: "漫游召回", en: "Roam reminders"), CheinCopy(zh: "一周没出门时，推荐一条附近的路线", en: "Get a nearby route suggestion after a week at home"), false),
            (CheinCopy(zh: "城市点亮里程碑", en: "City lighting milestones"), CheinCopy(zh: "点亮 10%、25%、50% 时", en: "At 10%, 25%, and 50% lit"), true),
            (CheinCopy(zh: "组队邀请", en: "Team-up invitations"), CheinCopy(zh: "好友邀请你一起走", en: "A friend invited you to walk together"), true)
        ]),
        (CheinCopy(zh: "社交", en: "Social"), [
            (CheinCopy(zh: "频道 @ 提及", en: "Channel @mentions"), CheinCopy(zh: "有人在频道里 @ 你", en: "Someone @mentions you in a channel"), true),
            (CheinCopy(zh: "私信", en: "Direct messages"), CheinCopy(zh: "新的私信", en: "New message"), true),
            (CheinCopy(zh: "点赞与评论", en: "Likes and comments"), CheinCopy(zh: "你的帖文有新互动", en: "Your post has new activity"), false),
            (CheinCopy(zh: "新粉丝", en: "New followers"), CheinCopy(zh: "", en: ""), false)
        ])
    ]
}

enum L02MerchantCopy {
    static let industries: [CheinCopy] = [
        .init(zh: "咖啡", en: "Coffee"),
        .init(zh: "茶饮", en: "Tea"),
        .init(zh: "餐饮", en: "Dining"),
        .init(zh: "烘焙甜品", en: "Bakery"),
        .init(zh: "酒吧", en: "Bar"),
        .init(zh: "书店", en: "Bookstore"),
        .init(zh: "文创", en: "Creative goods"),
        .init(zh: "展览", en: "Exhibitions"),
        .init(zh: "买手店", en: "Boutique"),
        .init(zh: "手作体验", en: "Hands-on craft"),
        .init(zh: "民宿", en: "Guesthouse"),
        .init(zh: "健身", en: "Fitness")
    ]
    static let days: [CheinCopy] = [
        .init(zh: "一", en: "Mon"),
        .init(zh: "二", en: "Tue"),
        .init(zh: "三", en: "Wed"),
        .init(zh: "四", en: "Thu"),
        .init(zh: "五", en: "Fri"),
        .init(zh: "六", en: "Sat"),
        .init(zh: "日", en: "Sun")
    ]
    static let heads: [CheinCopy] = [
        .init(zh: "先认识你的店", en: "Tell us about your shop"),
        .init(zh: "告诉大家怎样找到你", en: "Tell people\nhow to find you"),
        .init(zh: "补齐审核需要的资料", en: "Complete the\nreview details"),
        .init(zh: "确认这份入驻信息", en: "Confirm your\nsign-up details")
    ]
    static let steps: [CheinCopy] = [
        .init(zh: "基础信息", en: "Basic info"),
        .init(zh: "经营信息", en: "Business info"),
        .init(zh: "资质信息", en: "Credential info"),
        .init(zh: "预览确认", en: "Preview confirmation")
    ]
}
