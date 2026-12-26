import CheinDesign
import Foundation

enum L01Fixtures {
    struct Topic: Identifiable {
        let id: String
        let title: CheinCopy
        let sub: CheinCopy
        let tag: CheinCopy
        let meta: CheinCopy
        /// QA-404: `.live` for server data (L01FrameData); `.sample` draws the bundled prototype picture.
        var cover: L01Cover = .sample
    }

    struct Activity: Identifiable {
        let id: String
        let title: CheinCopy
        let when: CheinCopy
        let place: CheinCopy
        /// QA-404: `.live` for server data (L01FrameData); `.sample` draws the bundled prototype picture.
        var cover: L01Cover = .sample
        /// `.xcx-ac .tag`: 城市定向 (blue) / 自由探索 (green `.free`); nil hides the chip.
        var tag: CheinCopy? = nil
        var tagFree = false
        /// A live theme in the band (`L01LiveActivity.isTopic`).
        var isTopic = false
        var page: String { isTopic ? "topic-detail" : "activity-detail" }
    }

    struct Club: Identifiable {
        let id: String
        let name: CheinCopy
        let city: CheinCopy
        let members: Int
        let groups: Int
        let free: Bool
        /// QA-404: `.live` for server data (L01FrameData); `.sample` draws the bundled prototype picture.
        var cover: L01Cover = .sample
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
    static let meLevel = CheinCopy(zh: "Lv.6 城市探索者", en: "Lv 6 City Explorer")
    static let meLevelEmpty = CheinCopy(zh: "Lv.1 新手探索者", en: "Lv 1 New Explorer")
    static let following = 12
    static let fans = 34
    static let streak = 5
    static let exp = 1280
    static let expNext = 1500
    static let points = 2860
    static let playerCode = "CHEIN-7Q4K"

    static let topics: [Topic] = [
        Topic(id: "t1", title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), sub: CheinCopy(zh: "一条巷子一口味道", en: "One alley, one flavor"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 4 小时", en: "1 game · 4h")),
        Topic(id: "t2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), sub: CheinCopy(zh: "沿苏州河寻找四个镜头", en: "Find four shots along Suzhou Creek"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 5 小时", en: "1 game · 5h")),
        Topic(id: "t3", title: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), sub: CheinCopy(zh: "浦东四座室内方舟", en: "Four indoor arks in Pudong"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 6 小时", en: "1 game · 6h")),
        Topic(id: "t4", title: CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"), sub: CheinCopy(zh: "今天偏离标准答案一次", en: "Strayed from the standard answer once today"), tag: CheinCopy(zh: "自由探索", en: "Free Explore"), meta: CheinCopy(zh: "1 个玩法 · 3 小时", en: "1 game · 3h")),
        Topic(id: "t5", title: CheinCopy(zh: "中年的一天", en: "A day in midlife"), sub: CheinCopy(zh: "把一天过成一部短片", en: "Turn a day into a short film"), tag: CheinCopy(zh: "城市剧情", en: "City story"), meta: CheinCopy(zh: "2 个玩法 · 3 小时", en: "2 games · 3h")),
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
        Post(id: "p2", name: CheinCopy(zh: "阿柚", en: "A-You"), whereText: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), body: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), likes: 41, comments: 9, verified: false, photoCount: 1)
    ]

    static let channels: [Channel] = [
        Channel(id: "night", mark: "夜", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), time: CheinCopy(zh: "21:04", en: "21:04"), preview: CheinCopy(zh: "群主：今晚 19:30 老码头集合", en: "Group owner: meet at the Old Dock at 19:30 tonight"), unread: 3),
        Channel(id: "photo", mark: "摄", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), preview: CheinCopy(zh: "阿柚：第二站的照片已上传", en: "A-You: photos for stop 2 are uploaded"), unread: 0),
        Channel(id: "carol", mark: "圣", name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), time: CheinCopy(zh: "周一", en: "Monday"), preview: CheinCopy(zh: "活动通知：线索更新", en: "Event notification: clue update"), unread: 1),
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
        Building(id: "m1", name: CheinCopy(zh: "外白渡桥", en: "Waibaidu Bridge"), year: 1907, x: 0.60, y: 0.22, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m2", name: CheinCopy(zh: "东方汇理银行大楼", en: "Banque de l'Indochine Building"), year: 1914, x: 0.57, y: 0.41, found: CheinCopy(zh: "12月10日", en: "Dec 10"), confirmed: true),
        Building(id: "m3", name: CheinCopy(zh: "亚细亚大楼", en: "Asia Building"), year: 1916, x: 0.54, y: 0.58, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m4", name: CheinCopy(zh: "汇丰银行大楼", en: "HSBC Building"), year: 1923, x: 0.56, y: 0.50, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m5", name: CheinCopy(zh: "邮政大楼", en: "General Post Office"), year: 1924, x: 0.47, y: 0.20, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
        Building(id: "m6", name: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), year: 1924, x: 0.14, y: 0.80, found: CheinCopy(zh: "12月3日", en: "Dec 3"), confirmed: true),
        Building(id: "m7", name: CheinCopy(zh: "海关大楼", en: "Custom House"), year: 1927, x: 0.58, y: 0.47, found: CheinCopy(zh: "12月6日", en: "Dec 6"), confirmed: true),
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
        Contact(id: "you", name: CheinCopy(zh: "阿柚", en: "A-You"), role: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), glyph: "柚"),
        Contact(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), role: CheinCopy(zh: "常一起走", en: "Walks with you often"), glyph: "林"),
        Contact(id: "mom", name: CheinCopy(zh: "妈妈", en: "Mom"), role: CheinCopy(zh: "紧急联系人", en: "Emergency contact"), glyph: "妈"),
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
    /// proto.js mini player: `继续 · ` + mode name + ` · ` + chapter.
    static let continueChapter = CheinCopy(zh: "继续 · 城市定向 · 第 3 章", en: "Continue · City Orienteering · Chapter 3")

    struct PassStat: Identifiable {
        let id: String
        let value: String
        let label: CheinCopy
    }

    struct PassTile: Identifiable {
        let id: String
        let title: CheinCopy
        let detail: CheinCopy
        let page: String
    }

    static let passportStats: [PassStat] = [
        PassStat(id: "trips", value: "4", label: CheinCopy(zh: "漫游", en: "Roams")),
        PassStat(id: "shops", value: "7", label: CheinCopy(zh: "探店", en: "Shop visits")),
        PassStat(id: "days", value: "5", label: CheinCopy(zh: "活跃日", en: "Active days")),
        PassStat(id: "km", value: "12.6", label: CheinCopy(zh: "公里", en: "km"))
    ]

    static let passportTiles: [PassTile] = [
        PassTile(id: "history", title: CheinCopy(zh: "漫游记录", en: "Roam history"), detail: CheinCopy(zh: "4 次已完成旅程", en: "4 journeys completed"), page: "roam-history"),
        PassTile(id: "stamp", title: CheinCopy(zh: "集邮册", en: "Stamp album"), detail: CheinCopy(zh: "7 张本机邮票", en: "7 stamps on this device"), page: "p3-stamp-album"),
        PassTile(id: "goals", title: CheinCopy(zh: "探索目标", en: "Exploration goals"), detail: CheinCopy(zh: "给自己定个小目标", en: "Set yourself a small goal"), page: "tools-goals")
    ]

    static let passportPlays: [PassTile] = [
        PassTile(id: "event", title: CheinCopy(zh: "官方活动", en: "Official event"), detail: CheinCopy(zh: "限时任务与奖励", en: "Timed tasks and rewards"), page: "official-detail"),
        PassTile(id: "routes", title: CheinCopy(zh: "官方路线", en: "Official route"), detail: CheinCopy(zh: "6 条路线", en: "6 routes"), page: "official-routes"),
        PassTile(id: "discover", title: CheinCopy(zh: "发现附近店铺", en: "Discover nearby shops"), detail: CheinCopy(zh: "现在能去哪", en: "Where you can go now"), page: "roam-nearby")
    ]

    struct Room: Identifiable {
        let id: String
        let name: CheinCopy
        /// text, announce, or voice
        let kind: String
        let unread: Int
        let mention: Int
        let speaking: [CheinCopy]
    }

    struct RoomGroup: Identifiable {
        let id: String
        let title: CheinCopy
        let rooms: [Room]
    }

    struct Server: Identifiable {
        let id: String
        let mark: String
        let name: CheinCopy
        let members: Int
        let online: Int
        let hasClub: Bool
        let blurb: CheinCopy
        let boost: CheinCopy?
        let events: Int
        let groups: [RoomGroup]

        var mention: Int { groups.flatMap(\.rooms).reduce(0) { $0 + $1.mention } }
        var unread: Int { groups.flatMap(\.rooms).reduce(0) { $0 + $1.unread } }
    }

    struct Direct: Identifiable {
        let id: String
        let mark: String
        let name: CheinCopy
        let preview: CheinCopy
        let time: CheinCopy
        let unread: Int
        let startsMuted: Bool
    }

    static let directs: [Direct] = [
        Direct(id: "sys", mark: "助", name: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), preview: CheinCopy(zh: "[系统卡片] 报名成功", en: "[Card] You're in"), time: CheinCopy(zh: "10:02", en: "10:02"), unread: 2, startsMuted: false),
        Direct(id: "you", mark: "柚", name: CheinCopy(zh: "阿柚", en: "A-You"), preview: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Sihang Warehouse"), time: CheinCopy(zh: "21:04", en: "21:04"), unread: 2, startsMuted: false),
        Direct(id: "lin", mark: "林", name: CheinCopy(zh: "林野", en: "Lin Ye"), preview: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), unread: 0, startsMuted: false),
        Direct(id: "hubdm", mark: "官", name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), preview: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Monday"), unread: 1, startsMuted: false),
        Direct(id: "bei", mark: "北", name: CheinCopy(zh: "小北", en: "Xiao Bei"), preview: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "12月8日", en: "Dec 8"), unread: 4, startsMuted: true)
    ]

    static let invitees: [Contact] = [
        Contact(id: "lin", name: CheinCopy(zh: "林野", en: "Lin Ye"), role: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), glyph: "林"),
        Contact(id: "you", name: CheinCopy(zh: "阿柚", en: "A-You"), role: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), glyph: "柚"),
        Contact(id: "bei", name: CheinCopy(zh: "小北", en: "Xiao Bei"), role: CheinCopy(zh: "杭州", en: "Hangzhou"), glyph: "北"),
        Contact(id: "mo", name: CheinCopy(zh: "墨墨", en: "Mo Mo"), role: CheinCopy(zh: "上海", en: "Shanghai"), glyph: "墨")
    ]

    static let servers: [Server] = [
        Server(id: "c1", mark: "夜", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), members: 6, online: 4, hasClub: true, blurb: CheinCopy(zh: "城瘾俱乐部 · 每周夜行与骑行，欢迎新朋友。", en: "Chein Club · Weekly night walks and rides. New friends welcome."), boost: CheinCopy(zh: "俱乐部等级 2 · 再 3 次活动升级", en: "Club level 2 · 3 more events to level up"), events: 4, groups: [
            RoomGroup(id: "c1-info", title: CheinCopy(zh: "信息", en: "Info"), rooms: [
                Room(id: "c1~notice", name: CheinCopy(zh: "公告", en: "Announcements"), kind: "announce", unread: 0, mention: 0, speaking: []),
                Room(id: "c1~events", name: CheinCopy(zh: "活动通知", en: "Event updates"), kind: "text", unread: 2, mention: 0, speaking: [])
            ]),
            RoomGroup(id: "c1-chat", title: CheinCopy(zh: "聊天", en: "Chat"), rooms: [
                Room(id: "c1", name: CheinCopy(zh: "闲聊", en: "Chat"), kind: "text", unread: 3, mention: 1, speaking: []),
                Room(id: "c1~meet", name: CheinCopy(zh: "集合点", en: "Meeting point"), kind: "text", unread: 1, mention: 1, speaking: []),
                Room(id: "c1~photo", name: CheinCopy(zh: "照片墙", en: "Photo wall"), kind: "text", unread: 0, mention: 0, speaking: [])
            ]),
            RoomGroup(id: "c1-voice", title: CheinCopy(zh: "语音", en: "Voice"), rooms: [
                Room(id: "c1~voice", name: CheinCopy(zh: "夜行语音", en: "Night walk voice"), kind: "voice", unread: 0, mention: 0, speaking: [CheinCopy(zh: "群主·老陈", en: "Lao Chen"), CheinCopy(zh: "林野", en: "Lin Ye")])
            ])
        ]),
        Server(id: "c2", mark: "摄", name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), members: 4, online: 3, hasClub: true, blurb: CheinCopy(zh: "城瘾俱乐部 · 每周夜行与骑行，欢迎新朋友。", en: "Chein Club · Weekly night walks and rides. New friends welcome."), boost: CheinCopy(zh: "俱乐部等级 2 · 再 3 次活动升级", en: "Club level 2 · 3 more events to level up"), events: 2, groups: [
            RoomGroup(id: "c2-info", title: CheinCopy(zh: "信息", en: "Info"), rooms: [
                Room(id: "c2~notice", name: CheinCopy(zh: "公告", en: "Announcements"), kind: "announce", unread: 0, mention: 0, speaking: [])
            ]),
            RoomGroup(id: "c2-chat", title: CheinCopy(zh: "聊天", en: "Chat"), rooms: [
                Room(id: "c2", name: CheinCopy(zh: "闲聊", en: "Chat"), kind: "text", unread: 0, mention: 0, speaking: []),
                Room(id: "c2~gear", name: CheinCopy(zh: "器材交流", en: "Gear talk"), kind: "text", unread: 0, mention: 0, speaking: [])
            ]),
            RoomGroup(id: "c2-voice", title: CheinCopy(zh: "语音", en: "Voice"), rooms: [
                Room(id: "c2~voice", name: CheinCopy(zh: "外拍语音", en: "Outdoor shoot voice"), kind: "voice", unread: 0, mention: 0, speaking: [])
            ])
        ]),
        Server(id: "c3", mark: "圣", name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), members: 4, online: 3, hasClub: false, blurb: CheinCopy(zh: "城瘾官方服务器 · 活动与更新。", en: "Chein Official Server · Events and updates."), boost: nil, events: 1, groups: [
            RoomGroup(id: "c3-act", title: CheinCopy(zh: "活动", en: "Events"), rooms: [
                Room(id: "c3", name: CheinCopy(zh: "线索广播", en: "Clue broadcast"), kind: "text", unread: 1, mention: 0, speaking: []),
                Room(id: "c3~team", name: CheinCopy(zh: "组队大厅", en: "Team lobby"), kind: "text", unread: 4, mention: 0, speaking: [])
            ]),
            RoomGroup(id: "c3-voice", title: CheinCopy(zh: "语音", en: "Voice"), rooms: [
                Room(id: "c3~voice", name: CheinCopy(zh: "夜游语音", en: "Night tour voice"), kind: "voice", unread: 0, mention: 0, speaking: [CheinCopy(zh: "阿柚", en: "A-You")])
            ])
        ]),
        Server(id: "c4", mark: "印", name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), members: 2, online: 2, hasClub: false, blurb: CheinCopy(zh: "城瘾官方服务器 · 活动与更新。", en: "Chein Official Server · Events and updates."), boost: nil, events: 0, groups: [
            RoomGroup(id: "c4-off", title: CheinCopy(zh: "官方", en: "Official"), rooms: [
                Room(id: "c4", name: CheinCopy(zh: "公告", en: "Announcements"), kind: "announce", unread: 0, mention: 0, speaking: []),
                Room(id: "c4~news", name: CheinCopy(zh: "新主题上线", en: "New theme live"), kind: "announce", unread: 0, mention: 0, speaking: [])
            ])
        ])
    ]

    static let homeMenu: [(title: CheinCopy, eyebrow: String, page: String, big: Bool)] = [
        (CheinCopy(zh: "推荐主题", en: "Featured themes"), "EDITOR'S PICKS", "topic-list", false),
        (CheinCopy(zh: "附近活动", en: "Nearby events"), "NEARBY", "activity-list", false),
        (CheinCopy(zh: "创建俱乐部", en: "Create club"), "CLUBS", "club-apply", false),
        (CheinCopy(zh: "成为商家", en: "Become a merchant"), "MERCHANTS", "merchant-intro", false),
        (CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), "CHRISTMAS CAROL", "xmas-intro", false)
    ]

    struct FeedAct {
        let title: CheinCopy
        let page: String
    }

    struct FeedPlay {
        let kind: CheinCopy
        let title: CheinCopy
        let sub: CheinCopy
        let aria: CheinCopy
        let actions: [FeedAct]
        let host: CheinCopy?
        let hostTitle: CheinCopy?
    }

    struct FeedCard: Identifiable {
        let id: String
        let name: CheinCopy
        let follow: CheinCopy?
        let topic: CheinCopy?
        let when: CheinCopy
        let body: CheinCopy
        let likes: Int
        let comments: Int
        let reposts: Int
        let shares: Int
        let verified: Bool
        let photos: Int
        let play: FeedPlay?
        let mine: Bool
        /// Live photos and avatar (L01FrameData); empty / nil for sample data.
        var photoURLs: [String] = []
        var avatarURL: String? = nil
        /// Live posts only: the server post id, the author's member id and the viewer's like.
        var liveID: Int? = nil
        var authorID: Int? = nil
        var liveLiked = false
    }

    struct FeedRec: Identifiable {
        let id: String
        let name: CheinCopy
        let bio: CheinCopy
    }

    static let feedRecs: [FeedRec] = [
        FeedRec(id: "zhou", name: CheinCopy(zh: "老周", en: "Lao Zhou"), bio: CheinCopy(zh: "外滩夜行俱乐部主理人 · 带队 120 次", en: "Bund Night Walk Club host · Led 120 groups")),
        FeedRec(id: "kiki", name: CheinCopy(zh: "Kiki", en: "Kiki"), bio: CheinCopy(zh: "苏州河摄影社 · 胶片和夜景", en: "Suzhou Creek Photo Club · film and night views")),
        FeedRec(id: "man", name: CheinCopy(zh: "小满", en: "Xiao Man"), bio: CheinCopy(zh: "城市寻宝 / 解谜爱好者", en: "City treasure hunt / puzzle fans")),
        FeedRec(id: "bei-rec", name: CheinCopy(zh: "阿北", en: "A-Bei"), bio: CheinCopy(zh: "杭州 · 周末城市漫游", en: "Hangzhou · Weekend city roam"))
    ]

    static let feed: [FeedCard] = [
        FeedCard(id: "th-a", name: CheinCopy(zh: "chein.official", en: "chein.official"), follow: CheinCopy(zh: "关注 chein.official", en: "Follow chein.official"), topic: CheinCopy(zh: "城市夜行", en: "City night walk"), when: CheinCopy(zh: "23小时", en: "23h"), body: CheinCopy(zh: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？", en: "Bund Night Walk update this week: stop 3 moves to Old Dock, where the river lights look best at night. Remember what day you first walked this route?"), likes: 2935, comments: 50, reposts: 136, shares: 476, verified: true, photos: 3, play: nil, mine: false),
        FeedCard(id: "p1", name: meName, follow: nil, topic: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2小时", en: "2h"), body: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), likes: 23, comments: 5, reposts: 4, shares: 3, verified: false, photos: 1, play: nil, mine: true),
        FeedCard(id: "p2", name: CheinCopy(zh: "阿柚", en: "A-You"), follow: CheinCopy(zh: "关注 阿柚", en: "Follow A-You"), topic: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), body: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), likes: 41, comments: 9, reposts: 7, shares: 5, verified: false, photos: 1, play: nil, mine: false),
        FeedCard(id: "th-b", name: CheinCopy(zh: "ayou.film", en: "ayou.film"), follow: CheinCopy(zh: "关注 ayou.film", en: "Follow ayou.film"), topic: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), when: CheinCopy(zh: "17小时", en: "17h"), body: CheinCopy(zh: "The morning after", en: "The morning after"), likes: 1483, comments: 15, reposts: 31, shares: 19, verified: false, photos: 1, play: nil, mine: false),
        FeedCard(id: "th-c", name: CheinCopy(zh: "lin.walks", en: "lin.walks"), follow: CheinCopy(zh: "关注 lin.walks", en: "Follow lin.walks"), topic: nil, when: CheinCopy(zh: "4小时", en: "4h"), body: CheinCopy(zh: "研究了半个小时终于把「异常事务局」第二关解开了！提示：看路牌的背面。", en: "Spent half an hour and finally solved Level 2 of “Bureau of Anomalies”! Hint: look at the back of the street sign."), likes: 1197, comments: 45, reposts: 3, shares: 18, verified: false, photos: 0, play: FeedPlay(kind: CheinCopy(zh: "主题", en: "Themes"), title: CheinCopy(zh: "异常事务局：不存在的坐标", en: "Bureau of Anomalies: Coordinates That Don't Exist"), sub: CheinCopy(zh: "城市定向 · 3 章 · 约 3 小时", en: "City Orienteering · 3 chapters · about 3 hours"), aria: CheinCopy(zh: "主题：异常事务局：不存在的坐标", en: "Theme: Bureau of Anomalies: Coordinates That Don't Exist"), actions: [FeedAct(title: CheinCopy(zh: "试玩", en: "Try it"), page: "play-hub"), FeedAct(title: CheinCopy(zh: "看看模板", en: "Browse templates"), page: "template")], host: nil, hostTitle: nil), mine: false),
        FeedCard(id: "th-d", name: CheinCopy(zh: "chein.market", en: "chein.market"), follow: CheinCopy(zh: "关注 chein.market", en: "Follow chein.market"), topic: nil, when: CheinCopy(zh: "赞助内容", en: "Sponsored content"), body: CheinCopy(zh: "城市通行证上线：一张卡解锁 130+ 条城市路线和限定印章。", en: "City Pass is live: one card unlocks 130+ city routes and limited stamps."), likes: 20, comments: 0, reposts: 0, shares: 0, verified: true, photos: 0, play: FeedPlay(kind: CheinCopy(zh: "赞助内容", en: "Sponsored content"), title: CheinCopy(zh: "城瘾通行证 · 130+ 路线", en: "Chein Pass · 130+ routes"), sub: CheinCopy(zh: "打开应用", en: "Open app"), aria: CheinCopy(zh: "城瘾通行证 · 130+ 路线", en: "Chein Pass · 130+ routes"), actions: [FeedAct(title: CheinCopy(zh: "打开应用", en: "Open app"), page: "play-hub")], host: CheinCopy(zh: "打开应用", en: "Open app"), hostTitle: CheinCopy(zh: "城瘾通行证 · 130+ 路线", en: "Chein Pass · 130+ routes")), mine: false),
        FeedCard(id: "th-e", name: CheinCopy(zh: "mo.hunts", en: "mo.hunts"), follow: CheinCopy(zh: "关注 mo.hunts", en: "Follow mo.hunts"), topic: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), when: CheinCopy(zh: "1天", en: "1 day"), body: CheinCopy(zh: "南翔小笼窗口排了 20 分钟，值。下一站去吃葱油拌面 🍜", en: "The Nanxiang soup dumpling window had a 20-minute line. Worth it. Next stop: scallion oil noodles 🍜"), likes: 4843, comments: 31, reposts: 325, shares: 240, verified: false, photos: 3, play: FeedPlay(kind: CheinCopy(zh: "玩法模板", en: "Game template"), title: CheinCopy(zh: "招牌菜猜猜看", en: "Guess the signature dish"), sub: CheinCopy(zh: "玩法模板 · 拍照 + 答题 · 已被改编 38 次", en: "Game template · Photo + quiz · Remixed 38 times"), aria: CheinCopy(zh: "玩法模板：招牌菜猜猜看", en: "Game template: Guess the signature dish"), actions: [FeedAct(title: CheinCopy(zh: "改编", en: "Remix"), page: "post-compose")], host: nil, hostTitle: nil), mine: false)
    ]

    struct InboxItem: Identifiable {
        let id: String
        let title: CheinCopy
        let body: CheinCopy
        let time: CheinCopy
        let tag: CheinCopy?
        let status: CheinCopy?
        let page: String
        let kind: String
        let actions: [CheinCopy]
    }

    static let inbox: [InboxItem] = {
        let read = CheinCopy(zh: "标已读", en: "Mark read")
        let mute = CheinCopy(zh: "免打扰", en: "Do Not Disturb")
        let unmute = CheinCopy(zh: "恢复提醒", en: "Unmute")
        let delete = CheinCopy(zh: "删除", en: "Delete")
        let sent = CheinCopy(zh: "已发送", en: "Sent")
        let system = CheinCopy(zh: "系统", en: "System")
        return [
            InboxItem(id: "n1", title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "A-You liked your post"), body: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at Old Dock"), time: CheinCopy(zh: "2 分钟前", en: "2 min ago"), tag: nil, status: nil, page: "square", kind: "note", actions: [read, delete]),
            InboxItem(id: "n2", title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), body: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: #""I found the third clue too! In front of the coffee shop at Old Dock.""#), time: CheinCopy(zh: "18 分钟前", en: "18 min ago"), tag: nil, status: nil, page: "square", kind: "note", actions: [read, delete]),
            InboxItem(id: "you", title: CheinCopy(zh: "阿柚", en: "A-You"), body: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Sihang Warehouse"), time: CheinCopy(zh: "26 分钟前", en: "26 min ago"), tag: nil, status: nil, page: "im-chat", kind: "conv", actions: [read, mute, delete]),
            InboxItem(id: "n9", title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), body: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer remember to bring last time's clear card"), time: CheinCopy(zh: "27 分钟前", en: "27 min ago"), tag: nil, status: nil, page: "channel-chat", kind: "note", actions: [read, delete]),
            InboxItem(id: "s1", title: CheinCopy(zh: "阿柚", en: "A-You"), body: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), time: CheinCopy(zh: "42 分钟前", en: "42 min ago"), tag: sent, status: CheinCopy(zh: "已读", en: "Read"), page: "im-chat", kind: "sent", actions: [delete]),
            InboxItem(id: "n3", title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), body: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Meet at Old Dock 15 minutes early. Your e-ticket is in your ticket wallet."), time: CheinCopy(zh: "20:28", en: "20:28"), tag: system, status: nil, page: "ticket-detail", kind: "note", actions: [read, delete]),
            InboxItem(id: "s2", title: CheinCopy(zh: "林野", en: "Lin Ye"), body: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), time: CheinCopy(zh: "15:10", en: "15:10"), tag: sent, status: CheinCopy(zh: "待接受", en: "Awaiting reply"), page: "im-chat", kind: "sent", actions: [CheinCopy(zh: "撤回", en: "Withdraw"), delete]),
            InboxItem(id: "iv1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), body: CheinCopy(zh: "邀请你合作", en: "invited you to collaborate"), time: CheinCopy(zh: "14:30", en: "14:30"), tag: CheinCopy(zh: "邀请", en: "Invite"), status: CheinCopy(zh: "待确认", en: "Pending"), page: "invite", kind: "invite", actions: [CheinCopy(zh: "拒绝", en: "Decline"), CheinCopy(zh: "接受", en: "Accept")]),
            InboxItem(id: "sys", title: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), body: CheinCopy(zh: "[系统卡片] 报名成功", en: "[System card] You're in"), time: CheinCopy(zh: "10:02", en: "10:02"), tag: nil, status: nil, page: "im-chat", kind: "conv", actions: [read, mute, delete]),
            InboxItem(id: "lin", title: CheinCopy(zh: "林野", en: "Lin Ye"), body: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: nil, status: nil, page: "im-chat", kind: "conv", actions: [read, mute, delete]),
            InboxItem(id: "n10", title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund of ¥68 received"), body: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · Refunded to WeChat Pay"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: system, status: nil, page: "order-list", kind: "note", actions: [delete]),
            InboxItem(id: "n4", title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), body: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: nil, status: nil, page: "friend-profile", kind: "note", actions: [delete]),
            InboxItem(id: "n5", title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), body: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), time: CheinCopy(zh: "昨天", en: "Yesterday"), tag: system, status: nil, page: "club-detail", kind: "note", actions: [delete]),
            InboxItem(id: "s3", title: CheinCopy(zh: "小北", en: "Xiao Bei"), body: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I've put together the Hangzhou route, sending it over"), time: CheinCopy(zh: "周三", en: "Wed"), tag: sent, status: CheinCopy(zh: "发送失败", en: "Not sent"), page: "im-chat", kind: "sent", actions: [CheinCopy(zh: "重发", en: "Resend"), delete]),
            InboxItem(id: "n7", title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application under review"), body: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1-3 business days."), time: CheinCopy(zh: "周二", en: "Tue"), tag: system, status: nil, page: "merchant-intro", kind: "note", actions: [delete]),
            InboxItem(id: "bei", title: CheinCopy(zh: "小北", en: "Xiao Bei"), body: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "周二", en: "Tue"), tag: CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on"), status: nil, page: "im-chat", kind: "conv", actions: [read, unmute, delete]),
            InboxItem(id: "n6", title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol · City night walk opens for sign-up soon"), body: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Sign-up opens Dec 15 at 10:00. Save it so you don't miss it."), time: CheinCopy(zh: "周一", en: "Monday"), tag: system, status: nil, page: "activity-list", kind: "note", actions: [delete]),
            InboxItem(id: "hubdm", title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), body: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Monday"), tag: CheinCopy(zh: "官方", en: "Official"), status: nil, page: "im-chat", kind: "conv", actions: [read, mute, delete]),
            InboxItem(id: "iv2", title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), body: CheinCopy(zh: "合作邀请", en: "Collaboration invite"), time: CheinCopy(zh: "周日", en: "Sunday"), tag: sent, status: CheinCopy(zh: "已接受", en: "Accepted"), page: "invite", kind: "outvite", actions: [delete]),
            InboxItem(id: "iv3", title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), body: CheinCopy(zh: "合作邀请", en: "Collaboration invite"), time: CheinCopy(zh: "11月30日", en: "Nov 30"), tag: sent, status: CheinCopy(zh: "已拒绝", en: "Declined"), page: "invite", kind: "outvite", actions: [delete])
        ]
    }()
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
