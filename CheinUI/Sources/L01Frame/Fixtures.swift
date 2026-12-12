import CheinDesign
import Foundation

enum L01Fixtures {
    struct Topic: Identifiable {
        let id: String
        let title: CheinCopy
        let sub: CheinCopy
        let tag: CheinCopy
        let meta: CheinCopy
    }

    struct Activity: Identifiable {
        let id: String
        let title: CheinCopy
        let when: CheinCopy
        let place: CheinCopy
    }

    struct Club: Identifiable {
        let id: String
        let name: CheinCopy
        let city: CheinCopy
        let members: Int
        let groups: Int
        let free: Bool
    }

    struct Post: Identifiable {
        let id: String
        let name: CheinCopy
        let whereText: CheinCopy
        let when: CheinCopy
        let body: CheinCopy
        let likes: Int
        let comments: Int
        let verified: Bool
        let photoCount: Int
    }

    struct Channel: Identifiable {
        let id: String
        let mark: String
        let name: CheinCopy
        let time: CheinCopy
        let preview: CheinCopy
        let unread: Int
    }

    struct Shop: Identifiable {
        let id: String
        let name: CheinCopy
        let whereText: CheinCopy
        let did: CheinCopy
        let when: CheinCopy
        let visits: Int
        let page: String
    }

    struct Building: Identifiable {
        let id: String
        let name: CheinCopy
        let year: Int
        let x: Double
        let y: Double
        let found: CheinCopy
        let confirmed: Bool
    }

    struct District: Identifiable {
        let id: String
        let name: CheinCopy
        let area: CheinCopy
        let glyph: String
    }

    struct Contact: Identifiable {
        let id: String
        let name: CheinCopy
        let role: CheinCopy
        let glyph: String
    }

    static let city = CheinCopy(zh: "上海", en: "Shanghai")
    static let meName = CheinCopy(zh: "探索者", en: "Explorer")
    static let meLevel = CheinCopy(zh: "Lv.6 城市探索者", en: "Lv.6 City Explorer")
    static let meLevelEmpty = CheinCopy(zh: "Lv.1 新手探索者", en: "Lv.1 New explorer")
    static let playerCode = "CHEIN-7Q4K"

    static let topics: [Topic] = [
        Topic(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), sub: CheinCopy(zh: "一条巷子一口味道", en: "One alley, one flavor"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 4 小时", en: "1 game · 4 hours")),
        Topic(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), sub: CheinCopy(zh: "沿苏州河寻找四个镜头", en: "Find four shots along Suzhou Creek"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 5 小时", en: "1 game · 5 hours")),
        Topic(id: "t3", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), sub: CheinCopy(zh: "浦东四座室内方舟", en: "Four indoor arks in Pudong"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 6 小时", en: "1 game · 6 hours")),
        Topic(id: "t4", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), sub: CheinCopy(zh: "今天偏离标准答案一次", en: "Strayed from the standard answer once today"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 3 小时", en: "1 game · 3 hours")),
        Topic(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), sub: CheinCopy(zh: "把一天过成一部短片", en: "Turn a day into a short film"), tag: CheinCopy(zh: "城市剧情", en: "City story"), meta: CheinCopy(zh: "2 个玩法 · 3 小时", en: "2 games · 3 hours")),
        Topic(id: "t6", title: CheinCopy(zh: "城市相机", en: "City Camera"), sub: CheinCopy(zh: "用一卷胶片记住一座城", en: "Remember a city with a roll of film"), tag: CheinCopy(zh: "玩法", en: "Games"), meta: CheinCopy(zh: "拍照 · 2 小时", en: "Photo · 2 hours"))
    ]

    /// Prototype badge falls back to 8 when `data.games` is absent.
    static let gameBadgeCount = 8

    static let templateChips: [CheinCopy] = [
        CheinCopy(zh: "全部", en: "All"),
        CheinCopy(zh: "城市探索", en: "City exploration"),
        CheinCopy(zh: "生存逃脱", en: "Survival escape"),
        CheinCopy(zh: "怀旧", en: "Nostalgia"),
        CheinCopy(zh: "约会", en: "Date")
    ]

    static let templateAllow: [[String]?] = [
        nil,
        ["t1", "t2", "t4", "t6"],
        ["t3"],
        ["t2", "t5", "t6"],
        ["t1", "t2", "t6"]
    ]

    static let activities: [Activity] = [
        Activity(id: "a1", title: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), when: CheinCopy(zh: "今晚 19:30", en: "Tonight 19:30"), place: CheinCopy(zh: "外滩 · 2.1 km", en: "The Bund · 2.1 km")),
        Activity(id: "a2", title: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"), when: CheinCopy(zh: "周六 14:00", en: "Sat 14:00"), place: CheinCopy(zh: "武康路 · 3.4 km", en: "Wukang Road · 3.4 km")),
        Activity(id: "a3", title: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), when: CheinCopy(zh: "周日 10:00", en: "Sun 10:00"), place: CheinCopy(zh: "豫园 · 5.0 km", en: "Yu Garden · 5.0 km"))
    ]

    static let clubs: [Club] = [
        Club(id: "c1", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), city: city, members: 26, groups: 3, free: true),
        Club(id: "c2", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), city: city, members: 58, groups: 1, free: true),
        Club(id: "c3", name: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), city: city, members: 12, groups: 0, free: false)
    ]

    static let posts: [Post] = [
        Post(id: "official", name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), whereText: CheinCopy(zh: "城瘾", en: "Chein"), when: CheinCopy(zh: "2 分钟", en: "2 min"), body: CheinCopy(zh: "外滩夜行路线本周更新：第 3 站换成老码头，夜里灯光最好看。今晚 19:30 集合 👇", en: "Bund Night Walk route update this week: stop 3 moves to Old Dock, where the lights look best at night. Meet tonight at 19:30 👇"), likes: 391, comments: 36, verified: true, photoCount: 3),
        Post(id: "p1", name: meName, whereText: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2 小时前", en: "2 hours ago"), body: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), likes: 23, comments: 5, verified: false, photoCount: 1),
        Post(id: "p2", name: CheinCopy(zh: "阿柚", en: "Ayou"), whereText: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), body: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), likes: 41, comments: 9, verified: false, photoCount: 1)
    ]

    static let channels: [Channel] = [
        Channel(id: "night", mark: "夜", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), time: CheinCopy(zh: "21:04", en: "21:04"), preview: CheinCopy(zh: "群主：今晚 19:30 老码头集合", en: "Group owner: meet at the Old Dock at 19:30 tonight"), unread: 3),
        Channel(id: "photo", mark: "摄", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), preview: CheinCopy(zh: "阿柚：第二站的照片已上传", en: "Ayou: photos for stop 2 are uploaded"), unread: 0),
        Channel(id: "carol", mark: "圣", name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · city night"), time: CheinCopy(zh: "周一", en: "Monday"), preview: CheinCopy(zh: "活动通知：线索更新", en: "Event notice: clue updated"), unread: 1),
        Channel(id: "official", mark: "印", name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), time: CheinCopy(zh: "12月8日", en: "Dec 8"), preview: CheinCopy(zh: "新的城市主题上线了", en: "A new city theme is live"), unread: 0)
    ]

    static let shops: [Shop] = [
        Shop(id: "s1", name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), whereText: CheinCopy(zh: "苏州河 · 咖啡", en: "Suzhou Creek · Coffee"), did: CheinCopy(zh: "盖了城市印章 · 用掉一张到店券", en: "Stamped your passport · used an in-store coupon"), when: CheinCopy(zh: "12月10日", en: "Dec 10"), visits: 2, page: "poi-detail"),
        Shop(id: "s2", name: CheinCopy(zh: "步高里书店", en: "Cité Bourgogne Books"), whereText: CheinCopy(zh: "陕西南路 · 书店", en: "S. Shaanxi Rd · Bookshop"), did: CheinCopy(zh: "买了一本旧书 · 答对了门牌年份题", en: "Bought a secondhand book · solved the door-plate year"), when: CheinCopy(zh: "12月7日", en: "Dec 7"), visits: 1, page: "play-merchant"),
        Shop(id: "s3", name: CheinCopy(zh: "永嘉路照相馆", en: "Yongjia Road Photo Studio"), whereText: CheinCopy(zh: "永嘉路 · 照相馆", en: "Yongjia Rd · Photo studio"), did: CheinCopy(zh: "和林野拍了一张合照", en: "Took a photo together with Lin Ye"), when: CheinCopy(zh: "12月6日", en: "Dec 6"), visits: 1, page: "play-merchant"),
        Shop(id: "s4", name: CheinCopy(zh: "一只猫咖啡", en: "One Cat Café"), whereText: CheinCopy(zh: "武康路 · 咖啡", en: "Wukang Rd · Coffee"), did: CheinCopy(zh: "坐了 40 分钟 · 听店主讲这条街", en: "Stayed 40 minutes · heard the owner's story of the street"), when: CheinCopy(zh: "12月3日", en: "Dec 3"), visits: 1, page: "play-merchant")
    ]

    static let buildings: [Building] = [
        Building(id: "m0", name: CheinCopy(zh: "英国领事馆旧址", en: "Former British Consulate"), year: 1873, x: 0.55, y: 0.30, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m1", name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge"), year: 1907, x: 0.60, y: 0.22, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m2", name: CheinCopy(zh: "东方汇理银行大楼", en: "Banque de l'Indochine Building"), year: 1914, x: 0.57, y: 0.41, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m3", name: CheinCopy(zh: "亚细亚大楼", en: "Asia Building"), year: 1916, x: 0.54, y: 0.58, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m4", name: CheinCopy(zh: "汇丰银行大楼", en: "HSBC Building"), year: 1923, x: 0.56, y: 0.50, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m5", name: CheinCopy(zh: "邮政大楼", en: "Post Office Building"), year: 1924, x: 0.47, y: 0.20, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m6", name: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), year: 1924, x: 0.14, y: 0.80, found: CheinCopy(zh: "12月3日", en: "Dec 3"), confirmed: true),
        Building(id: "m7", name: CheinCopy(zh: "海关大楼", en: "Customs House"), year: 1927, x: 0.58, y: 0.47, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m8", name: CheinCopy(zh: "和平饭店", en: "Peace Hotel"), year: 1929, x: 0.58, y: 0.36, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m9", name: CheinCopy(zh: "步高里", en: "Cité Bourgogne"), year: 1930, x: 0.22, y: 0.74, found: CheinCopy(zh: "12月7日", en: "Dec 7"), confirmed: true),
        Building(id: "m10", name: CheinCopy(zh: "百老汇大厦", en: "Broadway Mansions"), year: 1934, x: 0.63, y: 0.17, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: false),
        Building(id: "m11", name: CheinCopy(zh: "中国银行大楼", en: "Bank of China Building"), year: 1937, x: 0.59, y: 0.33, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: false)
    ]

    static let districts: [District] = [
        District(id: "xh", name: CheinCopy(zh: "徐汇", en: "Xuhui"), area: CheinCopy(zh: "衡复风貌区", en: "Hengfu Historic Area"), glyph: "徐"),
        District(id: "hp", name: CheinCopy(zh: "黄浦", en: "Huangpu"), area: CheinCopy(zh: "外滩", en: "The Bund"), glyph: "黄"),
        District(id: "ja", name: CheinCopy(zh: "静安", en: "Jing'an"), area: CheinCopy(zh: "张园", en: "Zhangyuan"), glyph: "静"),
        District(id: "cn", name: CheinCopy(zh: "长宁", en: "Changning"), area: CheinCopy(zh: "新华路", en: "Xinhua Road"), glyph: "长"),
        District(id: "hk", name: CheinCopy(zh: "虹口", en: "Hongkou"), area: CheinCopy(zh: "北外滩", en: "North Bund"), glyph: "虹"),
        District(id: "pd", name: CheinCopy(zh: "浦东", en: "Pudong"), area: CheinCopy(zh: "陆家嘴", en: "Lujiazui"), glyph: "浦")
    ]

    static let contacts: [Contact] = [
        Contact(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), role: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), glyph: "柚"),
        Contact(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), role: CheinCopy(zh: "常一起走", en: "Walks with you often"), glyph: "林"),
        Contact(id: "mom", name: CheinCopy(zh: "妈妈", en: "Mum"), role: CheinCopy(zh: "紧急联系人", en: "Emergency contact"), glyph: "妈"),
        Contact(id: "host", name: CheinCopy(zh: "老周", en: "Lao Zhou"), role: CheinCopy(zh: "俱乐部主理人", en: "Club host"), glyph: "周")
    ]

    static let stamps: [(glyph: String, name: CheinCopy, date: String)] = [
        ("外", CheinCopy(zh: "外滩", en: "The Bund"), "12·11"),
        ("老", CheinCopy(zh: "老码头", en: "Old Dock"), "12·10"),
        ("豫", CheinCopy(zh: "豫园", en: "Yu Garden"), "12·09"),
        ("武", CheinCopy(zh: "武康路", en: "Wukang Road"), "12·07"),
        ("思", CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), "12·06"),
        ("新", CheinCopy(zh: "新天地", en: "Xintiandi"), "12·04")
    ]

    struct Month {
        let km: Double
        let shops: Int
        let years: Int
        let club: Int
        let lit: Int
        let daily: [Double]
        let list: [Shop]
    }

    static let monthNormal = Month(km: 23.4, shops: 4, years: 12, club: 3, lit: 9, daily: [2.1, 0, 3.4, 1.2, 0, 4.6, 3.8, 0.9, 0, 5.2, 2.2], list: shops)
    static let monthFirst = Month(km: 3.1, shops: 1, years: 2, club: 0, lit: 2, daily: [0, 0, 0, 0, 0, 0, 0, 0, 0, 3.1, 0], list: [shops[0]])

    struct MemoryDot: Identifiable {
        let id: String
        let year: Int
        let x: Double
        let y: Double
        let count: Int
        let mine: Bool
        let name: CheinCopy?
        let found: CheinCopy?
        let confirmed: Bool
    }

    /// Community finds from the prototype LCG (`seed 20261211`).
    static let community: [MemoryDot] = {
        var seed = 20261211
        func next() -> Double {
            seed = Int(Int32(truncatingIfNeeded: seed &* 1103515245 &+ 12345)) & 0x7fffffff
            return Double(seed) / Double(0x7fffffff)
        }
        return (0..<78).map { i in
            let band = next()
            let x = band < 0.45 ? 48 + next() * 18 : band < 0.75 ? 8 + next() * 30 : 20 + next() * 60
            let y = band < 0.45 ? 12 + next() * 60 : band < 0.75 ? 55 + next() * 35 : 10 + next() * 80
            let year = Int((1860 + pow(next(), 0.8) * 120).rounded())
            let count = 2 + Int(floor(next() * 9))
            return MemoryDot(id: "c\(i)", year: year, x: x / 100, y: y / 100, count: count, mine: false, name: nil, found: nil, confirmed: true)
        }
    }()

    static let continueTitle = CheinCopy(zh: "外滩夜行计划", en: "Bund Night Walk")
    static let continueChapter = CheinCopy(zh: "继续游戏 · 第 3 章", en: "Continue game · Chapter 3")

    static let homeMenu: [(title: CheinCopy, eyebrow: String, page: String, big: Bool)] = [
        (CheinCopy(zh: "推荐主题", en: "Featured themes"), "EDITOR'S PICKS", "topic-list", false),
        (CheinCopy(zh: "附近活动", en: "Nearby events"), "NEARBY", "activity-list", false),
        (CheinCopy(zh: "创建俱乐部", en: "Create club"), "CLUBS", "club-apply", false),
        (CheinCopy(zh: "成为商家", en: "Partner with Chein"), "MERCHANTS", "merchant-intro", false),
        (CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), "CHRISTMAS CAROL", "xmas-intro", false)
    ]
}

enum L01Copy {
    static func title(_ id: String) -> CheinCopy {
        switch id {
        case "home": CheinCopy(zh: "首页", en: "Home")
        case "roam": CheinCopy(zh: "漫游", en: "Roam")
        case "clubs": CheinCopy(zh: "俱乐部", en: "Clubs")
        case "post-feed": CheinCopy(zh: "帖文", en: "Posts")
        case "template": CheinCopy(zh: "模板", en: "Templates")
        case "me": CheinCopy(zh: "主页", en: "Profile")
        case "channel": CheinCopy(zh: "频道", en: "Channels")
        case "login": CheinCopy(zh: "登录城瘾", en: "Sign in to Chein")
        case "onb-hero": CheinCopy(zh: "欢迎", en: "Welcome")
        case "onb-location": CheinCopy(zh: "开启定位", en: "Turn on location")
        case "onb-stamp": CheinCopy(zh: "第一枚印", en: "First stamp")
        case "onb-account": CheinCopy(zh: "延迟登录", en: "Sign in later")
        case "impact-month": CheinCopy(zh: "本月足迹", en: "This month")
        case "impact-memory": CheinCopy(zh: "老城记忆", en: "Old City Memory")
        case "safety-share": CheinCopy(zh: "夜行安全", en: "Night safety")
        case "privacy-nearby": CheinCopy(zh: "附近可见", en: "Nearby visibility")
        case "widgets-gallery": CheinCopy(zh: "小组件", en: "Widgets")
        default: CheinCopy(zh: id, en: id)
        }
    }
}
