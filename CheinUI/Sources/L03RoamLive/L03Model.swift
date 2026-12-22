import SwiftUI
import CheinDesign

enum L03Tone {
    case warning, success, accent, destructive

    var color: CheinColorBox {
        switch self {
        case .warning: .warning
        case .success: .success
        case .accent: .accent
        case .destructive: .destructive
        }
    }
}

/// A color token named so model data can stay free of SwiftUI.
enum CheinColorBox {
    case warning, success, accent, destructive
}

struct L03POI: Identifiable {
    let id: String
    let name: CheinCopy
    let kind: CheinCopy
    let sub: CheinCopy
    let tone: L03Tone
    let x: Double
    let y: Double
    let along: Double
}

struct L03District: Identifiable {
    let id: String
    let name: CheinCopy
    let x: Double
    let y: Double
}

struct L03Node: Identifiable {
    let id: Int
    let name: CheinCopy
    let address: CheinCopy
    let stay: Int
    let located: Bool
    /// Prototype `img` (path under `assets/`); empty when the node has no photo.
    var image: String = ""
}

struct L03Official: Identifiable {
    let id: String
    let name: CheinCopy
    let city: CheinCopy
    let km: Double
    let mins: Int
    let nodes: [L03Node]
    /// Prototype `cover` (path under `assets/`).
    var cover: String = ""
}

struct L03StartChoice: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let symbol: String
    let tone: L03Tone
}

struct L03Runner: Identifiable {
    let id: String
    let name: CheinCopy
    let note: CheinCopy
    let pct: Int
    let km: Double
    let x: Double
    let y: Double
    let sameTeam: Bool
    /// Prototype `av` (path under `assets/`).
    var avatar: String = ""

    var mark: String { String(name.zh.prefix(1)) }
}

struct L03Team: Identifiable {
    let id: String
    let name: CheinCopy
    let sub: CheinCopy
    let faces: Int
    let x: Double
    let y: Double
    let blurb: CheinCopy
    /// Prototype list thumbnail (`RJ.covers[tm1 ? 0 : 1]`).
    var cover: String = ""
    /// Seats in the team (`.xcxn-card b` 3/4); nil when the source does not say.
    var capacity: Int? = nil
}

struct L03Past: Identifiable {
    let id: String
    let title: CheinCopy
    let when: CheinCopy
    let km: String
}

struct L03Reward: Identifiable {
    let id: String
    let mark: String
    let title: CheinCopy
}

struct L03Review: Identifiable {
    let id: String
    let name: CheinCopy
    let stars: Int
    let body: CheinCopy
    let mine: Bool
}

struct L03Cluster: Identifiable {
    let id: String
    let name: CheinCopy
    let count: Int
    let x: Double
    let y: Double
}

enum L03Data {
    static let cityCount = 24

    /// `RJ.covers` — the prototype's sample photos, in order.
    static let covers: [String] = ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "city-camera.jpg", "treasure-hunter.jpg", "midlife-day.jpg", "heat-escape.jpg", "home-bg.jpg"]
    /// `RJ.memoji` — merchant / team-member faces.
    static let memoji: [String] = ["roam-journey/memoji-1.png", "roam-journey/memoji-2.png", "roam-journey/memoji-3.png"]

    static let districts: [L03District] = [
        .init(id: "d0", name: CheinCopy(zh: "苏州河", en: "Suzhou Creek"), x: 0.128, y: 0.081),
        .init(id: "d1", name: CheinCopy(zh: "北外滩", en: "North Bund"), x: 0.368, y: 0.076),
        .init(id: "d2", name: CheinCopy(zh: "提篮桥", en: "Tilanqiao"), x: 0.625, y: 0.084),
        .init(id: "d3", name: CheinCopy(zh: "虹口港", en: "Hongkou Port"), x: 0.884, y: 0.089),
        .init(id: "d4", name: CheinCopy(zh: "静安寺", en: "Jing'an Temple"), x: 0.129, y: 0.253),
        .init(id: "d5", name: CheinCopy(zh: "南京西路", en: "West Nanjing Road"), x: 0.358, y: 0.250),
        .init(id: "d6", name: CheinCopy(zh: "人民广场", en: "People's Square"), x: 0.622, y: 0.253),
        .init(id: "d7", name: CheinCopy(zh: "外滩", en: "The Bund"), x: 0.892, y: 0.255),
        .init(id: "d8", name: CheinCopy(zh: "愚园路", en: "Yuyuan Road"), x: 0.126, y: 0.420),
        .init(id: "d9", name: CheinCopy(zh: "江宁路", en: "Jiangning Road"), x: 0.352, y: 0.418),
        .init(id: "d10", name: CheinCopy(zh: "南京东路", en: "East Nanjing Road"), x: 0.616, y: 0.421),
        .init(id: "d11", name: CheinCopy(zh: "陆家嘴", en: "Lujiazui"), x: 0.890, y: 0.423),
        .init(id: "d12", name: CheinCopy(zh: "武康路", en: "Wukang Rd"), x: 0.124, y: 0.588),
        .init(id: "d13", name: CheinCopy(zh: "淮海中路", en: "Huaihai Middle Road"), x: 0.347, y: 0.587),
        .init(id: "d14", name: CheinCopy(zh: "新天地", en: "Xintiandi"), x: 0.611, y: 0.589),
        .init(id: "d15", name: CheinCopy(zh: "豫园", en: "Yu Garden"), x: 0.887, y: 0.590),
        .init(id: "d16", name: CheinCopy(zh: "安福路", en: "Anfu Road"), x: 0.121, y: 0.755),
        .init(id: "d17", name: CheinCopy(zh: "思南路", en: "Sinan Road"), x: 0.343, y: 0.755),
        .init(id: "d18", name: CheinCopy(zh: "田子坊", en: "Tianzifang"), x: 0.606, y: 0.743),
        .init(id: "d19", name: CheinCopy(zh: "十六铺", en: "Shiliupu"), x: 0.885, y: 0.743),
        .init(id: "d20", name: CheinCopy(zh: "衡山路", en: "Hengshan Road"), x: 0.122, y: 0.916),
        .init(id: "d21", name: CheinCopy(zh: "徐家汇", en: "Xujiahui"), x: 0.357, y: 0.912),
        .init(id: "d22", name: CheinCopy(zh: "打浦桥", en: "Dapuqiao"), x: 0.614, y: 0.906),
        .init(id: "d23", name: CheinCopy(zh: "董家渡", en: "Dongjiadu"), x: 0.879, y: 0.910)
    ]

    static let litLive: Set<String> = ["d9", "d10", "d13", "d14", "d15", "d18", "d19", "d21", "d22"]
    static let litCity: Set<String> = ["d9", "d10", "d11", "d13", "d14", "d15", "d17", "d18", "d19", "d21", "d22"]
    static let litStart: Set<String> = ["d10", "d13", "d14", "d17", "d18", "d22"]

    /// Fixture route, normalized to the 400×800 city drawing.
    static let liveRoute: [(Double, Double)] = [
        (0.2400, 0.8300), (0.4400, 0.8187), (0.4450, 0.6787),
        (0.7725, 0.6663), (0.7775, 0.5275), (0.4500, 0.4825),
        (0.4550, 0.3425), (0.2550, 0.3538), (0.2500, 0.4938)
    ]

    static let lights: [(String, Double)] = [
        ("d21", 0.000), ("d22", 0.092), ("d18", 0.093), ("d19", 0.370),
        ("d15", 0.371), ("d14", 0.498), ("d10", 0.653), ("d9", 0.781), ("d13", 1.000)
    ]

    static let pois: [L03POI] = [
        .init(id: "p1", name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), kind: CheinCopy(zh: "咖啡", en: "Coffee"), sub: CheinCopy(zh: "城市据点 · 到店互动", en: "City bases · In-store interaction"), tone: .warning, x: 0.4400, y: 0.8187, along: 0.092),
        .init(id: "p2", name: CheinCopy(zh: "外滩源", en: "Rockbund"), kind: CheinCopy(zh: "地标", en: "Landmark"), sub: CheinCopy(zh: "官方据点 · 免费地点挑战", en: "Official stop · Free spot challenge"), tone: .success, x: 0.7725, y: 0.6663, along: 0.370),
        .init(id: "p3", name: CheinCopy(zh: "老门柱", en: "Old gatepost"), kind: CheinCopy(zh: "地点", en: "Place"), sub: CheinCopy(zh: "今日城市签 · 投一张换一张", en: "Today's city fortune · Draw one, swap one"), tone: .accent, x: 0.4500, y: 0.4825, along: 0.652),
        .init(id: "p4", name: CheinCopy(zh: "巷口豆浆", en: "Soy milk at the alley entrance"), kind: CheinCopy(zh: "小吃", en: "Snacks"), sub: CheinCopy(zh: "城市据点 · 到店互动", en: "City bases · In-store interaction"), tone: .destructive, x: 0.2550, y: 0.3538, along: 0.872),
        .init(id: "p5", name: CheinCopy(zh: "苏州河书店", en: "Suzhou Creek Bookstore"), kind: CheinCopy(zh: "书店", en: "Bookstores"), sub: CheinCopy(zh: "城市据点 · 到店互动", en: "City bases · In-store interaction"), tone: .accent, x: 0.4625, y: 0.1462, along: 1),
        .init(id: "p6", name: CheinCopy(zh: "弄堂照相馆", en: "Alley Photo Studio"), kind: CheinCopy(zh: "店铺", en: "Shop"), sub: CheinCopy(zh: "城市据点 · 到店互动", en: "City bases · In-store interaction"), tone: .warning, x: 0.7825, y: 0.3300, along: 1)
    ]

    static let livePOIs = ["p1", "p2", "p3", "p4"]

    static func poi(_ id: String) -> L03POI {
        pois.first { $0.id == id } ?? pois[0]
    }

    static let choices: [L03StartChoice] = [
        .init(id: "live", name: CheinCopy(zh: "外滩源一小圈", en: "Rockbund mini loop"), detail: CheinCopy(zh: "3.2 km · 约 1 小时 · 4 个据点", en: "3.2 km · about 1 hour · 4 stops"), symbol: "point.topleft.down.to.point.bottomright.curvepath", tone: .success),
        .init(id: "free", name: CheinCopy(zh: "自由漫游", en: "Free roam"), detail: CheinCopy(zh: "不设路线，走到哪亮到哪", en: "No route; it lights up wherever you walk"), symbol: "safari", tone: .accent),
        .init(id: "r1", name: CheinCopy(zh: "老城慢行", en: "Old town stroll"), detail: CheinCopy(zh: "官方线路 · 4 km · 1 小时 30 分", en: "Official route · 4 km · 1 hr 30 min"), symbol: "flag", tone: .warning)
    ]

    static let officials: [L03Official] = [
        .init(id: "r1", name: CheinCopy(zh: "老城慢行", en: "Old town stroll"), city: CheinCopy(zh: "上海", en: "Shanghai"), km: 4, mins: 90, nodes: [
            .init(id: 0, name: CheinCopy(zh: "第一站", en: "Stop 1"), address: CheinCopy(zh: "上海市黄浦区中山东一路", en: "Zhongshan East 1st Road, Huangpu District, Shanghai"), stay: 20, located: true, image: "fe-night.jpg"),
            .init(id: 1, name: CheinCopy(zh: "外滩源", en: "Rockbund"), address: CheinCopy(zh: "黄浦区圆明园路", en: "Yuanmingyuan Road, Huangpu District"), stay: 30, located: true, image: "shanghai-slice.jpg"),
            .init(id: 2, name: CheinCopy(zh: "老门柱", en: "Old gatepost"), address: CheinCopy(zh: "黄浦区四川中路 220 号", en: "220 Middle Sichuan Road, Huangpu District"), stay: 15, located: false),
            .init(id: 3, name: CheinCopy(zh: "巷口豆浆", en: "Soy milk at the alley entrance"), address: CheinCopy(zh: "黄浦区福州路 88 号", en: "88 Fuzhou Road, Huangpu District"), stay: 20, located: true, image: "flavor-tour.jpg")
        ], cover: "roam-journey/home-route-city-placeholder.jpg"),
        .init(id: "r2", name: CheinCopy(zh: "苏州河慢走", en: "Suzhou Creek slow walk"), city: CheinCopy(zh: "上海", en: "Shanghai"), km: 5.2, mins: 120, nodes: [
            .init(id: 0, name: CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), address: CheinCopy(zh: "静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District"), stay: 25, located: true, image: "city-camera.jpg"),
            .init(id: 1, name: CheinCopy(zh: "苏州河书店", en: "Suzhou Creek Bookstore"), address: CheinCopy(zh: "静安区南苏州路 1295 号", en: "1295 South Suzhou Road, Jing'an District"), stay: 20, located: true)
        ], cover: "shanghai-slice.jpg")
    ]

    static func official(_ id: String?) -> L03Official {
        officials.first { $0.id == id } ?? officials[0]
    }

    static let runners: [L03Runner] = [
        .init(id: "r1", name: CheinCopy(zh: "林野", en: "Lin Ye"), note: CheinCopy(zh: "正在走苏州河沿岸", en: "Walking along Suzhou Creek"), pct: 31, km: 2.4, x: 0.56, y: 0.38, sameTeam: false, avatar: "member/memoji-1.webp"),
        .init(id: "r2", name: CheinCopy(zh: "阿柚", en: "Ayou"), note: CheinCopy(zh: "刚点亮 外滩源", en: "Just lit up Rockbund"), pct: 18, km: 1.1, x: 0.34, y: 0.55, sameTeam: true, avatar: "member/memoji-2.webp"),
        .init(id: "r3", name: CheinCopy(zh: "老周", en: "Lao Zhou"), note: CheinCopy(zh: "在挑战 · 外白渡桥", en: "Challenging · Waibaidu Bridge"), pct: 44, km: 5.6, x: 0.70, y: 0.62, sameTeam: false, avatar: "member/memoji-3.webp")
    ]

    static let teams: [L03Team] = [
        .init(id: "tm1", name: CheinCopy(zh: "外滩夜行 · 三缺一", en: "Bund Night Walk · One more needed"), sub: CheinCopy(zh: "今晚 19:30 · 外滩源出发 · 3/4 人", en: "Tonight 19:30 · Departs from Rockbund · 3/4 people"), faces: 3, x: 0.7725, y: 0.6663, blurb: CheinCopy(zh: "一起走外滩源一小圈，路上解三道谜题。新手友好。", en: "Walk a small loop around Rockbund together and solve three puzzles along the way. Beginner friendly."), cover: "fe-night.jpg", capacity: 4),
        .init(id: "tm2", name: CheinCopy(zh: "苏州河胶片小队", en: "Suzhou Creek film squad"), sub: CheinCopy(zh: "周六 14:00 · 四行仓库 · 2/5 人", en: "Sat 14:00 · Four Banks Warehouse · 2/5 players"), faces: 2, x: 0.455, y: 0.3425, blurb: CheinCopy(zh: "一起走外滩源一小圈，路上解三道谜题。新手友好。", en: "Walk a small loop around Rockbund together and solve three puzzles along the way. Beginner friendly."), cover: "shanghai-slice.jpg", capacity: 5)
    ]

    static let recent: [L03Past] = [
        .init(id: "s1", title: CheinCopy(zh: "外滩源一小圈", en: "Rockbund mini loop"), when: CheinCopy(zh: "12月10日", en: "Dec 10"), km: "3.2"),
        .init(id: "s2", title: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek film plan"), when: CheinCopy(zh: "12月6日", en: "Dec 6"), km: "4.6")
    ]

    static let rewards: [L03Reward] = [
        .init(id: "coin", mark: "✦", title: CheinCopy(zh: "城币 +20", en: "Coins +20")),
        .init(id: "coupon", mark: "🎟️", title: CheinCopy(zh: "合作店 9 折", en: "Partner shops 10% off")),
        .init(id: "stamp", mark: "📮", title: CheinCopy(zh: "城市邮票", en: "City stamps"))
    ]

    static let eventTasks: [CheinCopy] = [
        CheinCopy(zh: "走到外滩源并打卡", en: "Go to Rockbund and check in"),
        CheinCopy(zh: "拍一张外白渡桥夜景", en: "Take a photo of the Waibaidu Bridge at night"),
        CheinCopy(zh: "和 1 位附近的人打招呼", en: "Say hi to 1 person nearby"),
        CheinCopy(zh: "点亮 3 个新街区", en: "Light up 3 new blocks")
    ]

    static let clusters: [L03Cluster] = [
        .init(id: "bund", name: CheinCopy(zh: "外滩一带", en: "Around the Bund"), count: 6, x: 0.30, y: 0.34),
        .init(id: "creek", name: CheinCopy(zh: "苏州河", en: "Suzhou Creek"), count: 4, x: 0.62, y: 0.46),
        .init(id: "xt", name: CheinCopy(zh: "新天地", en: "Xintiandi"), count: 9, x: 0.44, y: 0.66)
    ]

    static let ranges: [CheinCopy] = [
        CheinCopy(zh: "1 km", en: "1 km"),
        CheinCopy(zh: "3 km", en: "3 km"),
        CheinCopy(zh: "5 km", en: "5 km"),
        CheinCopy(zh: "全城", en: "Citywide")
    ]

    static let styles: [CheinCopy] = [
        CheinCopy(zh: "夜色", en: "Dusk"),
        CheinCopy(zh: "标准", en: "Standard"),
        CheinCopy(zh: "卫星", en: "Satellite")
    ]

    static let reviews: [L03Review] = [
        .init(id: "ayou", name: CheinCopy(zh: "阿柚", en: "Ayou"), stars: 5, body: CheinCopy(zh: "窗边的位置太好了，题目也有意思。", en: "The window seat is great, and the question is fun too."), mine: false),
        .init(id: "explorer", name: CheinCopy(zh: "探索者", en: "Explorer"), stars: 4, body: CheinCopy(zh: "豆子很新鲜，勋章做得很可爱。", en: "Fresh beans, and the badge is so cute."), mine: true)
    ]

    static let answers: [CheinCopy] = [
        CheinCopy(zh: "2 盏", en: "2 lamps"),
        CheinCopy(zh: "3 盏", en: "3 lamps"),
        CheinCopy(zh: "4 盏", en: "4 lamps")
    ]

    static let cityDot = (x: 0.445, y: 0.6788)
    static let nearbyDot = (x: 0.450, y: 0.4825)
    static let startViewport = (x: 0.10, y: 0.2875, w: 0.80, h: 0.5875)
    static let routeViewport = (x: 0.055, y: 0.41, w: 0.90, h: 0.22)

    static func names(in ids: Set<String>, lang: CheinLang) -> [String] {
        districts.filter { ids.contains($0.id) }.map { $0.name.text(lang) }
    }

    static func routeLine(city: String, km: Double, mins: Int, lang: CheinLang) -> String {
        let kmText = km.rounded() == km ? String(format: "%.0f", km) : String(format: "%.1f", km)
        let hours = mins / 60
        let minutes = mins % 60
        let dur: String
        if lang == .en {
            var parts: [String] = []
            if hours > 0 { parts.append("\(hours) h") }
            if minutes > 0 { parts.append("\(minutes) min") }
            dur = parts.joined(separator: " ")
        } else {
            var parts: [String] = []
            if hours > 0 { parts.append("\(hours) 小时") }
            if minutes > 0 { parts.append("\(minutes) 分") }
            dur = parts.joined(separator: " ")
        }
        return "\(city) · \(kmText) km · \(dur)"
    }

    static func stay(_ mins: Int, _ lang: CheinLang) -> String {
        lang == .en ? "\(mins) min" : "\(mins) 分钟"
    }

    static func clock(_ seconds: Double) -> String {
        let whole = max(0, Int(seconds))
        return String(format: "%02d:%02d", whole / 60, whole % 60)
    }

    static func countdown(_ seconds: Int) -> String {
        let left = max(0, seconds)
        return "\(left / 60):" + String(format: "%02d", left % 60)
    }

    static func recapClock(_ elapsed: Double) -> String {
        let mins = Int((max(elapsed, 4320) / 60).rounded())
        return "\(mins / 60):" + String(format: "%02d", mins % 60)
    }

    static func meters(progress: Double, along: Double) -> Int {
        max(40, Int((abs(along - progress) * 3200).rounded()))
    }

    static func approxMeters(runnerXPercent: Double) -> Int {
        Int((200 + runnerXPercent * 6).rounded())
    }

    static let handoff: [String: CheinCopy] = [
        "login": CheinCopy(zh: "登录", en: "Log in"),
        "roam": CheinCopy(zh: "漫游", en: "Roam"),
        "roam-record": CheinCopy(zh: "本次漫游", en: "This Roam"),
        "roam-passport": CheinCopy(zh: "漫游护照", en: "Roam passport"),
        "city-stamp": CheinCopy(zh: "今日城市签", en: "Today's city fortune"),
        "city-picker": CheinCopy(zh: "切换城市", en: "Switch city"),
        "search-map": CheinCopy(zh: "搜索地点", en: "Search places"),
        "p3-badge-wall": CheinCopy(zh: "勋章", en: "Badges"),
        "citynode-code": CheinCopy(zh: "核销码", en: "Redemption code"),
        "official-detail": CheinCopy(zh: "活动详情", en: "Event details"),
        "friend-profile": CheinCopy(zh: "主页", en: "Profile"),
        "team-create": CheinCopy(zh: "发起组队", en: "Start a team"),
        "my-teams": CheinCopy(zh: "我的队伍", en: "My teams"),
        "activity-detail": CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"),
        "team-detail": CheinCopy(zh: "队伍", en: "Team"),
        "report": CheinCopy(zh: "举报", en: "Report"),
        "p3-stamp-camera": CheinCopy(zh: "拍照", en: "Take a photo"),
        "journey-xmas": CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt"),
        "im-new": CheinCopy(zh: "添加联系人", en: "Add a contact"),
        "safety-share": CheinCopy(zh: "夜行安全", en: "Night Walk Safety")
    ]
}

enum L03Text {
    static let start = CheinCopy(zh: "开始漫游", en: "Start roaming")
    static let roaming = CheinCopy(zh: "漫游中", en: "Roaming")
    static let cityMap = CheinCopy(zh: "城市地图", en: "City map")
    static let nearbyGames = CheinCopy(zh: "附近的局", en: "Nearby sessions")
    static let spot = CheinCopy(zh: "据点详情", en: "Stronghold details")
    static let routes = CheinCopy(zh: "官方线路", en: "Official route")
    static let routeDetail = CheinCopy(zh: "线路详情", en: "Route details")
    static let signInDetail = CheinCopy(zh: "登录后开始漫游，点亮你走过的街区", en: "Log in to start roaming and light up the districts you’ve walked")
    static let signInTitle = CheinCopy(zh: "登录后查看", en: "Log in to view")
    static let signIn = CheinCopy(zh: "登录", en: "Log in")
    static let today = CheinCopy(zh: "上海 · 今天 12月11日 · 多云 9°", en: "Shanghai · Today Dec 11 · Cloudy 9°")
    static let unfinished = CheinCopy(zh: "有一次漫游还没结束（已走 1.4 km）", en: "A Roam hasn't ended yet (1.4 km walked)")
    static let endSave = CheinCopy(zh: "结束并保存", en: "End and save")
    static let resume = CheinCopy(zh: "继续漫游", en: "Continue Roam")
    static let endLastTitle = CheinCopy(zh: "结束上一次漫游？", en: "End your last Roam?")
    static let endLastMsg = CheinCopy(zh: "会保存已走的 1.4 km 和点亮的街区", en: "Saves the 1.4 km you've walked and the blocks you lit")
    static let tapPins = CheinCopy(zh: "点地图上的据点看看", en: "Tap a spot on the map to take a look")
    static let pickRoute = CheinCopy(zh: "选一条路线", en: "Pick a route")
    static let settings = CheinCopy(zh: "漫游设置", en: "Roam settings")
    static let record = CheinCopy(zh: "记录轨迹", en: "Record route")
    static let recordSub = CheinCopy(zh: "结束后生成足迹卡", en: "A footprint card is created when it ends")
    static let notify = CheinCopy(zh: "到达据点时提醒", en: "Notify when reaching a base")
    static let background = CheinCopy(zh: "允许后台定位", en: "Allow background location")
    static let backgroundSub = CheinCopy(zh: "锁屏也能继续点亮", en: "Keep lighting up even with the screen locked")
    static let checks = CheinCopy(zh: "出发前检查", en: "Pre-trip check")
    static let permission = CheinCopy(zh: "定位权限", en: "Location permission")
    static let off = CheinCopy(zh: "未开启", en: "Off")
    static let on = CheinCopy(zh: "已开启", en: "On")
    static let camera = CheinCopy(zh: "相机", en: "Camera")
    static let safety = CheinCopy(zh: "安全提示", en: "Safety tips")
    static let safetySub = CheinCopy(zh: "注意路况，别边走边看手机", en: "Watch the road. Don't walk while looking at your phone")
    static let allowTitle = CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?")
    static let allowMap = CheinCopy(zh: "用于在地图上点亮你走过的街区", en: "Used to light up the districts you’ve walked on the map")
    static let allowCity = CheinCopy(zh: "用于显示附近路线和点亮城市地图", en: "Used to show nearby routes and light up the city map")
    static let allowRoam = CheinCopy(zh: "仅在漫游时使用", en: "Only while roaming")
    static let allow = CheinCopy(zh: "允许", en: "Allow")
    static let locationOn = CheinCopy(zh: "定位已开启", en: "Location on")
    static let cameraOn = CheinCopy(zh: "相机已开启", en: "Camera is on")
    static let safety1 = CheinCopy(zh: "· 过马路时先抬头，地图会继续记录。", en: "· Look up first when crossing the street. The map keeps recording.")
    static let safety2 = CheinCopy(zh: "· 天黑后尽量走主路，据点营业时间以现场为准。", en: "· After dark, stick to main roads; venue hours are subject to on-site notice.")
    static let safety3 = CheinCopy(zh: "· 遇到紧急情况请拨打当地报警电话，中国内地是 110。", en: "· In an emergency, call the local number: 110 in mainland China, 911 in the US.")
    static let gotIt = CheinCopy(zh: "知道了", en: "Got it")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let locationBlocks = CheinCopy(zh: "定位未开启，打开后才能开始漫游", en: "Location is off. Turn it on to start roaming.")
    static let routeDone = CheinCopy(zh: "路线完成", en: "Route complete")
    static let duration = CheinCopy(zh: "用时", en: "Time taken")
    static let litBlocks = CheinCopy(zh: "点亮街区", en: "Light up a district")
    static let stamps = CheinCopy(zh: "城市印章", en: "City stamps")
    static let litSection = CheinCopy(zh: "点亮的街区", en: "Lit districts")
    static let collected = CheinCopy(zh: "收集的印章", en: "Collected stamps")
    static let reward = CheinCopy(zh: "解锁奖励", en: "Unlock reward")
    static let stroller = CheinCopy(zh: "老城慢行者", en: "Old town stroller")
    static let strollerSub = CheinCopy(zh: "成就 · 一次漫游超过 3 公里", en: "Achievement · Roam over 3 km in one go")
    static let shareCard = CheinCopy(zh: "分享足迹卡", en: "Share footprint card")
    static let viewRecord = CheinCopy(zh: "查看本次记录", en: "View this record")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let thisRoam = CheinCopy(zh: "本次漫游", en: "This Roam")
    static let share = CheinCopy(zh: "分享", en: "Share")
    static let leaveTitle = CheinCopy(zh: "离开漫游页面？", en: "Leave Roam?")
    static let leaveMsg = CheinCopy(zh: "漫游会在后台继续记录轨迹", en: "Roam keeps recording your track in the background")
    static let leave = CheinCopy(zh: "离开", en: "Leave")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let shareLive = CheinCopy(zh: "分享实时位置", en: "Share live location")
    static let endRoam = CheinCopy(zh: "结束漫游", en: "End Roam")
    static let endTitle = CheinCopy(zh: "结束本次漫游？", en: "End this Roam?")
    static let endRecap = CheinCopy(zh: "结束后生成本次漫游回顾", en: "A recap of this Roam is created when it ends")
    static let endSaved = CheinCopy(zh: "已走的轨迹和点亮的街区都会保存", en: "Your walked trail and lit districts are saved")
    static let end = CheinCopy(zh: "结束", en: "End")
    static let time = CheinCopy(zh: "时长", en: "Duration")
    static let km = CheinCopy(zh: "公里", en: "km")
    static let paused = CheinCopy(zh: "已暂停", en: "Paused")
    static let liveChip = CheinCopy(zh: "漫游中", en: "Roaming")
    static let next = CheinCopy(zh: "下一站 · ", en: "Next stop · ")
    static let almost = CheinCopy(zh: "快到终点了", en: "Almost at the finish")
    static let checked = CheinCopy(zh: "已打卡", en: "Checked in")
    static let checkedSuffix = CheinCopy(zh: "，已打卡", en: ", checked in")
    static let arrivedHere = CheinCopy(zh: "你已到达这里", en: "You've arrived here")
    static let stampIn = CheinCopy(zh: "已打卡 · 印章已收进护照", en: "Checked in · Stamp added to your passport")
    static let stampReason = CheinCopy(zh: "印章已收进护照", en: "The stamp is already in your passport")
    static let checkIn = CheinCopy(zh: "打卡，盖一个城市印章", en: "Check in and collect a city stamp")
    static let checkShort = CheinCopy(zh: "打卡", en: "Check in")
    static let notYet = CheinCopy(zh: "还没到，走近一点", en: "Not there yet. Get closer")
    static let within = CheinCopy(zh: "走到 50 m 以内才能打卡", en: "Get within 50 m to check in")
    static let code = CheinCopy(zh: "核销码", en: "Redemption code")
    static let layers = CheinCopy(zh: "地图图层", en: "Map layers")
    static let fog = CheinCopy(zh: "迷雾", en: "Fog")
    static let pins = CheinCopy(zh: "据点", en: "Stronghold")
    static let names = CheinCopy(zh: "街区名", en: "District name")
    static let route = CheinCopy(zh: "路线", en: "Route")
    static let fogFoot = CheinCopy(zh: "关掉迷雾就能看到整座城", en: "Clear the fog to see the whole city")
    static let saveAlbum = CheinCopy(zh: "保存到相册", en: "Save to Photos")
    static let savedAlbum = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    static let wechat = CheinCopy(zh: "微信分享", en: "Share on WeChat")
    static let wechatFriend = CheinCopy(zh: "微信好友", en: "WeChat friends")
    static let moments = CheinCopy(zh: "朋友圈", en: "Moments")
    static let copyLink = CheinCopy(zh: "复制链接", en: "Copy link")
    static let makePoster = CheinCopy(zh: "生成海报", en: "Create poster")
    static let saveImage = CheinCopy(zh: "保存图片", en: "Save image")
    static let sentWechat = CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")
    static let sharedMoments = CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")
    static let copiedLink = CheinCopy(zh: "已复制链接", en: "Link copied")
    static let posterReady = CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Press and hold to save.")
    static let challengeOn = CheinCopy(zh: "限时挑战进行中", en: "Timed challenge in progress")
    static let listSee = CheinCopy(zh: "用列表查看地图内容", en: "View map content as a list")
    static let manageA11y = CheinCopy(zh: "正在共享实时路线，点按管理", en: "Sharing your live route. Tap to manage")
    static let noFriends = CheinCopy(zh: "还没有可以分享的好友。加一位好友，或设置一位紧急联系人。", en: "You don't have anyone to share with yet. Add a friend or set an emergency contact.")
    static let islandBody = CheinCopy(zh: "点按时间旁的蓝色胶囊可以管理或停止", en: "Tap the blue pill by the clock to manage or stop")
    static let shareHourEnd = CheinCopy(zh: "已共享满 1 小时，自动结束", en: "Sharing ended after 1 hour")
    static let shareBegan = CheinCopy(zh: "已开始与", en: "Sharing with ")
    static let cardDone = CheinCopy(zh: "完成 · 2026年12月11日", en: "Completed · Dec 11, 2026")
    static let explore = CheinCopy(zh: "探索度", en: "Exploration level")
    static let places = CheinCopy(zh: "处到达", en: " places reached")
    static let brand = CheinCopy(zh: "城瘾 · CityFog", en: "Chein · CityFog")
    static let pausedRec = CheinCopy(zh: "已暂停记录", en: "Recording paused")
    static let backHere = CheinCopy(zh: "已回到当前位置", en: "Back to current location")
    static let laterToast = CheinCopy(zh: "可以稍后在据点上打卡", en: "You can check in at the base later")
    static let later = CheinCopy(zh: "稍后", en: "Later")
    static let arrived = CheinCopy(zh: "到达", en: "Arrive")
    static let navigate = CheinCopy(zh: "导航", en: "Directions")
    static let apple = CheinCopy(zh: "苹果地图", en: "Apple Maps")
    static let amap = CheinCopy(zh: "高德地图", en: "Amap")
    static let tencent = CheinCopy(zh: "腾讯地图", en: "Tencent Maps")
    static let openApple = CheinCopy(zh: "打开苹果地图", en: "Open Apple Maps")
    static let openAmap = CheinCopy(zh: "打开高德地图", en: "Open Amap")
    static let openTencent = CheinCopy(zh: "打开腾讯地图", en: "Open Tencent Maps")
    static let cast = CheinCopy(zh: "在这里投一张城市签", en: "Cast a city fortune here")
    static let search = CheinCopy(zh: "搜索地点", en: "Search places")
    static let shanghai = CheinCopy(zh: "上海", en: "Shanghai")
    static let litPct = CheinCopy(zh: "已点亮", en: "Lit up")
    static let turnOnBlocks = CheinCopy(zh: "开启定位后才能点亮附近的街区", en: "Turn on location to light up nearby districts")
    static let turnOn = CheinCopy(zh: "开启", en: "Turn on")
    static let fogCity = CheinCopy(zh: "整座城还在迷雾里。走一次，就亮一片。", en: "The whole city is still in the mist. Walk once and a patch lights up.")
    static let recommended = CheinCopy(zh: "推荐线路", en: "Recommended routes")
    static let recentTitle = CheinCopy(zh: "最近记录", en: "Recent records")
    static let offlineCache = CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time")
    /// State-gap lane (play): roam-start without a connection — the run still starts and records locally.
    static let offlineStart = CheinCopy(zh: "网络未连接，可以先出发，轨迹先存在本机，联网后同步", en: "No connection. You can still set off; your route is saved on this device and syncs when online")
    static let offlineTrack = CheinCopy(zh: "网络未连接，轨迹先存在本机，联网后同步", en: "No connection. Your route is saved on this device first and syncs when online")
    static let locationOff = CheinCopy(zh: "定位已关闭", en: "Location turned off")
    static let locationFollow = CheinCopy(zh: "打开定位后，地图才能跟着你走、点亮街区", en: "Turn on location so the map can follow you and light up districts")
    static let goTurnOn = CheinCopy(zh: "去开启", en: "Turn on")
    static let recoverTitle = CheinCopy(zh: "继续上次的漫游？", en: "Resume your last roam?")
    static let recoverMsg = CheinCopy(zh: "昨天 21:40 · 已走 1.8 公里 · 点亮 6 个街区。App 被系统关掉了，轨迹已经保存在本机。", en: "Yesterday 21:40 · Walked 1.8 km · Lit up 6 blocks. The system closed the app, and your route is saved on this device.")
    static let recoverEndTitle = CheinCopy(zh: "结束并保存上次的漫游？", en: "End and save your last roam?")
    static let recoverEndMsg = CheinCopy(zh: "已走的 1.8 公里和 6 个街区都会保存，本次从零开始。", en: "The 1.8 km and 6 blocks you covered are saved. This round starts from zero.")
    static let bgTitle = CheinCopy(zh: "锁屏后不会记录轨迹", en: "Routes aren't recorded when the screen is locked")
    static let bgMsg = CheinCopy(zh: "定位权限是\"使用 App 期间\"。想在口袋里也点亮街区，请在设置里改为\"始终\"。", en: "Location permission is \"While Using the App\". To light up blocks in your pocket too, change this in Settings to \"Always\".")
    static let fine = CheinCopy(zh: "先这样", en: "Fine for now")
    static let settingsTitle = CheinCopy(zh: "打开系统设置？", en: "Open system Settings?")
    static let settingsMsg = CheinCopy(zh: "设置 › 城瘾 › 位置 › 始终", en: "Settings › Chein › Location › Always")
    static let goSettings = CheinCopy(zh: "去设置", en: "Go to settings")
    static let approxTitle = CheinCopy(zh: "精确位置已关闭", en: "Precise location is off")
    static let approxMsg = CheinCopy(zh: "漫游进度已保留。精确位置关闭时，街区不会被点亮，打卡也无法确认。", en: "Your progress is saved. Blocks won't light up and check-ins can't be confirmed.")
    static let preciseTitle = CheinCopy(zh: "允许使用精确位置？", en: "Allow precise location?")
    static let precise = CheinCopy(zh: "打开精确位置", en: "Turn On Precise Location")
    static let challenge = CheinCopy(zh: "限时挑战", en: "Timed challenge")
    static let festival = CheinCopy(zh: "🎪 外滩夜行节", en: "🎪 Bund Night Walk Festival")
    static let list = CheinCopy(zh: "列表", en: "List")
    static let hiddenChip = CheinCopy(zh: "你已对附近隐身", en: "You're hidden from people nearby")
    static let challengeTitle = CheinCopy(zh: "限时挑战 · 外白渡桥", en: "Timed challenge · Waibaidu Bridge")
    static let challengeMsg = CheinCopy(zh: "15 分钟内走到外白渡桥并打卡，奖励 ✦50 和一枚\"桥\"字印。距离 640 m，步行约 9 分钟。", en: "15 min to walk to Waibaidu Bridge and check in for ✦50 and a “Bridge” seal. 640 m away, about a 9-minute walk.")
    static let notNow = CheinCopy(zh: "不了", en: "Not now")
    static let collapse = CheinCopy(zh: "收起", en: "Collapse")
    static let acceptChallenge = CheinCopy(zh: "接受挑战", en: "Accept challenge")
    static let getDirections = CheinCopy(zh: "导航过去", en: "Get directions")
    static let challengeStart = CheinCopy(zh: "挑战开始 · 15 分钟", en: "Challenge started · 15 minutes")
    static let walkingOpened = CheinCopy(zh: "已在地图 App 打开步行路线", en: "Walking route opened in Maps")
    static let eventTitle = CheinCopy(zh: "🎪 外滩夜行节 · 官方活动", en: "🎪 Bund Night Walk Festival · Official event")
    static let eventMsg = CheinCopy(zh: "全城一起点亮外滩：集体进度 68%，今晚 22:00 结束。", en: "Light up the Bund together: Group progress 68%, ends tonight at 22:00.")
    static let eventPage = CheinCopy(zh: "活动详情", en: "Event details")
    static let goFinish = CheinCopy(zh: "去完成", en: "Go complete")
    static let taskDone = CheinCopy(zh: "任务完成 · 集体进度 +1%", en: "Task complete · Group progress +1%")
    static let pickReward = CheinCopy(zh: "选一份奖励", en: "Pick a reward")
    static let pickOne = CheinCopy(zh: "三选一，选好就收进护照。", en: "Pick one and it goes into your passport.")
    static let acceptReward = CheinCopy(zh: "收下", en: "Accept")
    static let explorers = CheinCopy(zh: "附近的探索者", en: "Nearby explorers")
    static let nearbyThree = CheinCopy(zh: "附近 3 人", en: "Nearby 3 people")
    static let nearbyThreeA11y = CheinCopy(zh: "附近 3 位探索者", en: "Nearby 3 explorers")
    static let fuzz = CheinCopy(zh: "头像只显示大致位置，误差约 200 m。", en: "The avatar shows only an approximate location, off by about 200 m.")
    static let sayHi = CheinCopy(zh: "打招呼", en: "Say hi")
    static let sayHiWave = CheinCopy(zh: "打招呼 👋", en: "Say hi 👋")
    static let saidHi = CheinCopy(zh: "已打招呼", en: "Said hi")
    static let saidHiToast = CheinCopy(zh: "已打招呼 · 对方会收到一条私信", en: "Said hi · They'll get a message")
    static let hiNote = CheinCopy(zh: "打招呼会发一条私信，对方可以忽略。", en: "Saying hi sends a message. They can ignore it.")
    static let visible = CheinCopy(zh: "对附近的人可见", en: "Visible to people nearby")
    static let visibleSub = CheinCopy(zh: "关闭后别人看不到你，你也看不到别人", en: "When off, others can't see you and you can't see them")
    static let visibleOn = CheinCopy(zh: "附近的人能看到你", en: "People nearby can see you")
    static let visibleOff = CheinCopy(zh: "已对附近隐身", en: "Hidden from people nearby")
    static let profile = CheinCopy(zh: "看主页", en: "View profile")
    static let teammate = CheinCopy(zh: "队友", en: "Teammates")
    static let mapContent = CheinCopy(zh: "地图内容", en: "Map content")
    static let notArrived = CheinCopy(zh: "未到达", en: "Not arrived")
    static let canCheck = CheinCopy(zh: "已到达，可打卡", en: "Arrived, ready to check in")
    static let people = CheinCopy(zh: "附近的人", en: "Nearby people")
    static let blocksLit = CheinCopy(zh: "已点亮街区", en: "Blocks lit")
    static let noneYet = CheinCopy(zh: "还没有", en: "None yet")
    static let zoomIn = CheinCopy(zh: "放大", en: "Zoom in")
    static let zoomOut = CheinCopy(zh: "缩小", en: "Zoom out")
    static let startTeam = CheinCopy(zh: "发起组队", en: "Start a team")
    static let all = CheinCopy(zh: "全部", en: "All")
    static let themeTeams = CheinCopy(zh: "主题队伍", en: "Theme teams")
    static let placeGame = CheinCopy(zh: "地点玩法", en: "Place game")
    static let needNearby = CheinCopy(zh: "开启定位后才能看到附近的局", en: "Turn on location to see games nearby")
    static let radius = CheinCopy(zh: "范围", en: "Radius")
    static let mapStyle = CheinCopy(zh: "地图样式", en: "Map style")
    static let myTeams = CheinCopy(zh: "我的队伍", en: "My teams")
    static let swipeUp = CheinCopy(zh: "上滑展开", en: "Swipe up to expand")
    static let pullDown = CheinCopy(zh: "下滑收起", en: "Pull down to collapse")
    static let noNodes = CheinCopy(zh: "附近暂无节点", en: "No nodes nearby")
    static let noNodesSub = CheinCopy(zh: "换个范围试试，或者自己发起一个局", en: "Try another range, or start a game yourself")
    static let nearbyFail = CheinCopy(zh: "附近信息获取失败", en: "Couldn't get nearby info")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let cantView = CheinCopy(zh: "当前内容无法查看", en: "This content can't be viewed right now")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static let placeLine = CheinCopy(zh: "地点玩法 · 拍下你到达这里的样子", en: "Place game · Snap yourself arriving here")
    static let readonly = CheinCopy(zh: "只读活动 · 今晚 19:30", en: "Read-only event · Tonight 19:30")
    static let nightWalk = CheinCopy(zh: "外滩夜行", en: "Bund Night Walk")
    static let join = CheinCopy(zh: "申请加入", en: "Request to join")
    static let joined = CheinCopy(zh: "已申请加入，等队长同意", en: "Requested to join; waiting for the captain")
    static let viewTeam = CheinCopy(zh: "查看队伍", en: "View team")
    static let reportTeam = CheinCopy(zh: "举报队伍", en: "Report team")
    static let copyPlace = CheinCopy(zh: "复制地点名去搜笔记", en: "Copy place name to search notes")
    static let copied = CheinCopy(zh: "已复制", en: "Copied")
    static let open = CheinCopy(zh: "营业中 · 10:00–22:00", en: "Open now · 10:00–22:00")
    static let baseNo = CheinCopy(zh: "城市据点 · 第 12 号", en: "City base · No. 12")
    static let pet = CheinCopy(zh: "可带宠物", en: "Pets allowed")
    static let quiet = CheinCopy(zh: "安静", en: "Quiet")
    static let album = CheinCopy(zh: "店铺相册", en: "Shop photo album")
    static let featured = CheinCopy(zh: "招牌主推", en: "Signature pick")
    static let blend = CheinCopy(zh: "手冲 · 苏州河拼配", en: "Pour-over · Suzhou Creek blend")
    static let story = CheinCopy(zh: "品牌故事", en: "Brand story")
    static let basics = CheinCopy(zh: "基本信息", en: "Basics")
    static let placeDetails = CheinCopy(zh: "地点详情", en: "Place details")
    static let reviews = CheinCopy(zh: "玩家评价", en: "Player reviews")
    static let save = CheinCopy(zh: "收藏", en: "Save")
    static let saved = CheinCopy(zh: "已收藏", en: "Saved")
    static let unsaved = CheinCopy(zh: "已取消收藏", en: "Removed from saved")
    static let drop = CheinCopy(zh: "投一张", en: "Drop one in")
    static let startChallenge = CheinCopy(zh: "开始挑战", en: "Start challenge")
    static let challengeDone = CheinCopy(zh: "挑战已完成", en: "Challenge completed")
    static let pending = CheinCopy(zh: "结果待确认", en: "Result pending")
    static let merchant = CheinCopy(zh: "商家名称", en: "Merchant name")
    static let category = CheinCopy(zh: "品类", en: "Category")
    static let fee = CheinCopy(zh: "收费方式", en: "Fee method")
    static let inStore = CheinCopy(zh: "到店消费", en: "In-store spending")
    static let status = CheinCopy(zh: "营业状态", en: "Business status")
    static let openNow = CheinCopy(zh: "营业中", en: "Open now")
    static let address = CheinCopy(zh: "门店地址", en: "Store address")
    static let addressValue = CheinCopy(zh: "静安区南苏州路 1295 号", en: "1295 South Suzhou Road, Jing'an District")
    static let coffeeFood = CheinCopy(zh: "咖啡 · 轻食", en: "Coffee · light bites")
    static let sourceMore = CheinCopy(zh: "资料来源 展开", en: "Source (expand)")
    static let sourceLess = CheinCopy(zh: "资料来源 收起", en: "Source (collapse)")
    static let writeReview = CheinCopy(zh: "写评价", en: "Write a review")
    static let deleteReview = CheinCopy(zh: "删除我的评价？", en: "Delete my review?")
    static let delete = CheinCopy(zh: "删除", en: "Delete")
    static let deleted = CheinCopy(zh: "评价已删除", en: "Review deleted")
    static let undo = CheinCopy(zh: "撤销", en: "Undo")
    static let submitted = CheinCopy(zh: "评价已发布", en: "Review posted")
    static let reviewFail = CheinCopy(zh: "评价没有发出去，请重试", en: "The review didn't send. Try again.")
    static let cantOpen = CheinCopy(zh: "节点无法打开", en: "Can’t open stop")
    static let cantOpenDetail = CheinCopy(zh: "这个节点暂时打不开", en: "This stop can’t open right now")
    static let nodeDetail = CheinCopy(zh: "节点详情", en: "Stop details")
    static let offlineStop = CheinCopy(zh: "节点未开放或已下线", en: "Stop isn’t open or has been taken offline")
    static let backMap = CheinCopy(zh: "返回地图", en: "Back to map")
    static let missingNode = CheinCopy(zh: "找不到这个节点", en: "Can't find this node")
    static let merchantFail = CheinCopy(zh: "商家信息无法打开", en: "Merchant info can't be opened")
    static let checkStatus = CheinCopy(zh: "查询当前状态", en: "Check current status")
    static let stillChecking = CheinCopy(zh: "仍在确认中", en: "Still being confirmed")
    static let recheck = CheinCopy(zh: "重新现场核验", en: "Re-verify on site")
    static let coffeeTitle = CheinCopy(zh: "河边的那杯咖啡", en: "The coffee by the river")
    static let coffeeSub = CheinCopy(zh: "到场拍照，观察答题，收藏勋章 · 完成领券", en: "Take photos on site, observe and answer, collect badges · Complete to claim a coupon")
    static let coffeeBody = CheinCopy(zh: "拍一张窗边那盆龟背竹，再回答一道观察题。", en: "Photograph the monstera by the window, then answer an observation question.")
    static let photoNote = CheinCopy(zh: "照片仅作任务凭证，不会自动公开到评价。", en: "Photos serve only as task proof and won’t be published to reviews automatically.")
    static let finishBadge = CheinCopy(zh: "完成挑战，收藏本地点探索勋章", en: "Finish the challenge to collect this spot's exploration badge")
    static let badgeIn = CheinCopy(zh: "地点挑战已完成，勋章已进入我的收藏", en: "Place challenge complete. The badge is in My collection.")
    static let pendingLine = CheinCopy(zh: "结果待确认：商家正在核对你的打卡照片", en: "Result pending: the merchant is checking your check-in photo")
    static let brandStory = CheinCopy(zh: "开在苏州河边的第三年。老板每天早上沿河走一圈，再开门。", en: "In its third year on the Suzhou Creek bank. The owner walks the creek every morning before opening.")
    static let placeBody = CheinCopy(zh: "河边的老仓库改的，二楼窗边能看见整段苏州河。", en: "Converted from an old riverside warehouse. From the window seat upstairs you can see a whole stretch of Suzhou Creek.")
    static let photoCredit = CheinCopy(zh: "照片由店主提供 · 2026", en: "Photo provided by the owner · 2026")
    static let scoreLine = CheinCopy(zh: "4.8 分 · 12 条评价", en: "4.8 · 12 reviews")
    static let didChallenge = CheinCopy(zh: "已完成挑战", en: "Challenge completed")
    static let rate = CheinCopy(zh: "评价据点", en: "Rate this spot")
    static let reviewHint = CheinCopy(zh: "写下真实游玩感受", en: "Write about your real play experience")
    static let submitReview = CheinCopy(zh: "提交评价", en: "Submit review")
    static let submit = CheinCopy(zh: "提交", en: "Submit")
    static let takePhoto = CheinCopy(zh: "去拍照", en: "Take a photo")
    static let question = CheinCopy(zh: "观察题：吧台上方挂着几盏灯？", en: "Observation question: how many lamps hang above the bar?")
    static let shootPlant = CheinCopy(zh: "拍一张窗边那盆龟背竹", en: "Photograph the monstera by the window")
    static let limited = CheinCopy(zh: "每日限量 20 杯。完成地点挑战可领 5 元券。", en: "20 cups daily. Complete the place challenge for a ¥5 coupon.")
    static let ok = CheinCopy(zh: "好", en: "OK")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let catalogAddress = CheinCopy(zh: "黄浦区圆明园路（北京东路至南苏州路）", en: "Yuanmingyuan Road, Huangpu District (Beijing East Road to South Suzhou Road)")
    static let historic = CheinCopy(zh: "历史建筑", en: "Historic buildings")
    static let free = CheinCopy(zh: "免费", en: "Free")
    static let photogenic = CheinCopy(zh: "拍照好看", en: "Photogenic")
    static let catalogBody = CheinCopy(zh: "十九世纪的洋行旧址群，傍晚灯亮时最好看。这是一处城市名录地点，暂未开放互动。", en: "Former trading houses from the 19th century, best when the lights come on at dusk. This is a city directory spot. Interaction isn't open yet.")
    static let catalogSource = CheinCopy(zh: "资料来源：上海市文物局 · 2026", en: "Source: Shanghai Municipal Administration of Cultural Heritage · 2026")
    static let placeAlbum = CheinCopy(zh: "地点相册", en: "Place album")
    static let processing = CheinCopy(zh: "处理中…", en: "Processing…")
    static let xmas = CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt")
    static let xmasSub = CheinCopy(zh: "10 座城 · 88 棵圣诞树 · 一个狄更斯的圣诞故事", en: "10 cities · 88 Christmas trees · one Dickens Christmas story")
    static let routeFail = CheinCopy(zh: "线路加载失败", en: "Couldn’t load route")
    static let noRoutes = CheinCopy(zh: "还没有上架的官方线路", en: "No official routes listed yet")
    static let along = CheinCopy(zh: "沿这条线路漫游", en: "Roam along this route")
    static let gone = CheinCopy(zh: "这条线路不存在或已下架", en: "This route doesn't exist or has been removed")
    static let noStops = CheinCopy(zh: "这条线路还没有节点", en: "This route has no stops yet")
    static let stops = CheinCopy(zh: "节点", en: "Stop")
    static let suggested = CheinCopy(zh: "参考停留", en: "Suggested stay")
    static let copyName = CheinCopy(zh: "复制线路名", en: "Copy route name")
    static let network = CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment.")
    static let loading = CheinCopy(zh: "正在读取", en: "Loading")
    static let depart = CheinCopy(zh: "外滩源一小圈 · 12月11日 15:42 出发", en: "Rockbund mini loop · Departs Dec 11 15:42")
    static let show = CheinCopy(zh: "显示", en: "Show")
    static let hide = CheinCopy(zh: "隐藏", en: "Hide")
    static let showFog = CheinCopy(zh: "显示迷雾", en: "Show Fog")
    static let hideFog = CheinCopy(zh: "隐藏迷雾", en: "Hide Fog")
    static let showPins = CheinCopy(zh: "显示据点", en: "Show Stronghold")
    static let hidePins = CheinCopy(zh: "隐藏据点", en: "Hide Stronghold")
    static let showNames = CheinCopy(zh: "显示街区名", en: "Show District name")
    static let hideNames = CheinCopy(zh: "隐藏街区名", en: "Hide District name")
    static let showRouteLayer = CheinCopy(zh: "显示路线", en: "Show Route")
    static let hideRouteLayer = CheinCopy(zh: "隐藏路线", en: "Hide Route")
    static let litUp = CheinCopy(zh: "点亮了 ", en: "Lit up ")
    static let selected = CheinCopy(zh: "已选：", en: "Selected:")
    static let about = CheinCopy(zh: "距你约 ", en: "About ")
    static let metersUnit = CheinCopy(zh: " m", en: " m")
    static let needAnswer = CheinCopy(zh: "还没选择答案", en: "Pick an answer first")
    static let needStars = CheinCopy(zh: "还没选星级", en: "Pick a star rating first")
    static let needWords = CheinCopy(zh: "还没写下感受", en: "Write a few words first")
    static let radiusPrefix = CheinCopy(zh: "范围：", en: "Radius: ")
    static let stylePrefix = CheinCopy(zh: "地图样式：", en: "Map style: ")
    static let acceptedPrefix = CheinCopy(zh: "已收下 · ", en: "Accepted · ")
    static let stampPrefix = CheinCopy(zh: "盖章成功 · ", en: "Stamped · ")
    static let stampSuffix = CheinCopy(zh: " 已收进护照", en: " Added to passport")
    static let litSuffix = CheinCopy(zh: " · 已点亮", en: " · lit")
    static let locate = CheinCopy(zh: "定位", en: "Location")
    static let speedUp = CheinCopy(zh: "加速演示", en: "Speed up demo")
    static let shoot = CheinCopy(zh: "拍城市签", en: "Photograph a city sign")
    static let pause = CheinCopy(zh: "暂停", en: "Pause")
    static let play = CheinCopy(zh: "继续", en: "Continue")
    static let safetyA11y = CheinCopy(zh: "安全 · 分享实时路线", en: "Safety · share your live route")
    static let nightTitle = CheinCopy(zh: "夜行安全", en: "Night Walk Safety")
    static let nightHead = CheinCopy(zh: "把实时路线分享给朋友", en: "Share your live route with a friend")
    static let nightBody = CheinCopy(zh: "夜里走路时，让一个信任的人知道你在哪。只有对方能看到，结束后立刻停止。", en: "When you walk at night, let someone you trust know where you are. Only they can see it, and it stops the moment you end it.")
    static let shareWith = CheinCopy(zh: "分享给", en: "Share with")
    static let howLong = CheinCopy(zh: "共享多久", en: "Share for")
    static let untilArrive = CheinCopy(zh: "到达终点", en: "Until I arrive")
    static let oneHour = CheinCopy(zh: "1 小时", en: "1 hour")
    static let untilStop = CheinCopy(zh: "直到我关闭", en: "Until I stop")
    static let startShare = CheinCopy(zh: "开始共享", en: "Start sharing")
    static let sharing = CheinCopy(zh: "正在共享实时路线", en: "Sharing your live route")
    static let callTitle = CheinCopy(zh: "拨打 110？", en: "Call 110?")
    static let callMsg = CheinCopy(zh: "将用电话拨打 110。通话时，你的实时路线会继续分享给已选的朋友。", en: "This will call 110. During the call, your live route keeps being shared with the friend you chose.")
    static let call = CheinCopy(zh: "拨打 110", en: "Call 110")
    static let calling = CheinCopy(zh: "正在呼叫 110（演示）", en: "Calling 110 (demo)")
    static let danger = CheinCopy(zh: "遇到危险", en: "In danger?")
    static let dangerSub = CheinCopy(zh: "请先报警，再告诉朋友。", en: "Call the police first, then tell a friend.")
    static let durArrive = CheinCopy(zh: "到达外滩源后自动结束", en: "Ends automatically when you reach the Bund Origin")
    static let durHour = CheinCopy(zh: "1 小时后自动结束", en: "Ends automatically after 1 hour")
    static let durUntil = CheinCopy(zh: "一直共享，直到你关闭；每过 1 小时会提醒你一次", en: "Keeps sharing until you turn it off — we'll remind you every hour")
    static let theySee = CheinCopy(zh: "对方能看到", en: "They can see")
    static let seeRoute = CheinCopy(zh: "实时路线", en: "Live route")
    static let seeRouteSub = CheinCopy(zh: "你走过的路和现在的位置", en: "Where you've walked and where you are now")
    static let alwaysOn = CheinCopy(zh: "始终包含", en: "Always on")
    static let battery = CheinCopy(zh: "手机电量", en: "Phone battery")
    static let batterySub = CheinCopy(zh: "电量低于 15% 时也会提醒对方", en: "They'll also be alerted if your battery drops below 15%")
    static let eta = CheinCopy(zh: "预计到达时间", en: "Estimated arrival")
    static let etaSub = CheinCopy(zh: "按你的步速估算", en: "Based on your walking pace")
    static let etaShort = CheinCopy(zh: "预计到达", en: "ETA")
    static let previewLead = CheinCopy(zh: "探索者 正在夜行，和你共享了实时路线。", en: "Explorer is walking at night and shared their live route with you.")
    static let previewETA = CheinCopy(zh: "预计 21:40 到达外滩源。", en: "Expected at the Bund Origin around 21:40.")
    static let previewBattery = CheinCopy(zh: "手机电量 64%。", en: "Battery 64%.")
    static let privacyFoot = CheinCopy(zh: "城瘾不会把你的位置给其他任何人。共享结束后，这段路线 24 小时内从服务器删除。", en: "Chein never gives your location to anyone else. When sharing ends, the route is deleted from our servers within 24 hours.")
    static let contactsBook = CheinCopy(zh: "通讯录", en: "Contacts")
    static let addContact = CheinCopy(zh: "添加联系人", en: "Add a contact")
    static let gotThere = CheinCopy(zh: "我已安全到达", en: "I got there safely")
    static let addHalfHour = CheinCopy(zh: "延长 30 分钟", en: "Add 30 minutes")
    static let stopShare = CheinCopy(zh: "停止共享", en: "Stop sharing")
    static let stopShareTitle = CheinCopy(zh: "停止共享？", en: "Stop sharing?")
    static let stopShareMsg = CheinCopy(zh: "对方会立刻看不到你的位置，并收到一条「已停止共享」的通知。", en: "They'll stop seeing your location right away and get a \"Sharing stopped\" notification.")
    static let sharingNow = CheinCopy(zh: "共享中", en: "Sharing")
    static let extended = CheinCopy(zh: "已延长 30 分钟", en: "Extended by 30 minutes")
    static let clubNight = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
    static let walksOften = CheinCopy(zh: "常一起走", en: "Walks with you often")
    static let emergency = CheinCopy(zh: "紧急联系人", en: "Emergency contact")
    static let clubHost = CheinCopy(zh: "俱乐部主理人", en: "Club host")
    static let mum = CheinCopy(zh: "妈妈", en: "Mum")
    static let untilArriveBig = CheinCopy(zh: "到达外滩源", en: "Until you arrive")
    static let afterArrive = CheinCopy(zh: "后自动结束", en: "the Bund Origin")
    static let untilStopBig = CheinCopy(zh: "直到你关闭", en: "Until you stop")
    static let minLeft = CheinCopy(zh: "分钟后结束", en: "min left")
    static let themeTeam = CheinCopy(zh: "主题队伍", en: "Theme teams")
    static let roamTag = CheinCopy(zh: "漫游 · 到店互动", en: "Roam · in-store")
    static let fullPhoto = CheinCopy(zh: "完整照片", en: "Full photo")
    static let cityLit = CheinCopy(zh: "点亮城市", en: "Light up the city")
    static let kmToday = CheinCopy(zh: "今天公里", en: "km today")
    static let continueZero = CheinCopy(zh: "本次从零开始", en: "This round starts from zero")
    static let handoffLead = CheinCopy(zh: "这一页在别的流程里接着走。", en: "This continues in its own flow.")
    static let deleteMine = CheinCopy(zh: "删除我的评价", en: "Delete my review")
    static let starLabel = CheinCopy(zh: "星", en: " stars")
    static let reading = CheinCopy(zh: "正在读取漫游", en: "Loading")
    static let emptyHint = CheinCopy(zh: "这里还没有内容", en: "Nothing here yet")
    static let couldnt = CheinCopy(zh: "加载失败", en: "Couldn't load")
}

struct L03Layers {
    var fog = true
    var pins = true
    var labels = true
    var route = true
}

final class L03Live: ObservableObject {
    @Published var progress: Double = 0
    @Published var elapsed: Double = 0
    @Published var lit: Set<String> = []
    @Published var arrived: Set<String> = []
    @Published var done: Set<String> = []
    @Published var paused = false
    @Published var speed = 1
    @Published var finished = false
    @Published var waiting: String?
    @Published var approximate = false
    @Published var held = false
    @Published var visible = true
    @Published var greeted: Set<String> = []
    @Published var challengeAccepted = false
    @Published var challengeLeft = 15 * 60
    @Published var challengeLive = false
    @Published var eventDone: [Bool] = [true, true, false, false]
    @Published var rewardID = "coin"
    @Published var lastFind = "p2"
    @Published var layers = L03Layers()
    private var challengeAcc: Double = 0

    var km: Double { progress * 3.2 }

    func nextID() -> String? {
        L03Data.livePOIs.first { !arrived.contains($0) }
    }

    /// Advances the fixture walk. Returns district ids newly lit, or "done".
    func tick(dt: Double) -> [String] {
        guard !approximate else { return [] }
        if challengeLive {
            challengeAcc += dt
            while challengeAcc >= 1, challengeLeft > 0 {
                challengeAcc -= 1
                challengeLeft -= 1
            }
        }
        guard !paused, !held, waiting == nil, !finished else { return [] }
        progress = min(1, progress + dt * Double(speed) / 45)
        elapsed += dt * 96
        var newly: [String] = []
        for (id, at) in L03Data.lights where progress + 0.0001 >= at && !lit.contains(id) {
            lit.insert(id)
            newly.append(id)
        }
        if let id = nextID(), let poi = L03Data.pois.first(where: { $0.id == id }), progress >= poi.along {
            arrived.insert(id)
            waiting = id
        }
        if progress >= 1 {
            finished = true
            newly.append("done")
        }
        return newly
    }

    func checkIn(_ id: String) -> Bool {
        guard !approximate else { return false }
        done.insert(id)
        waiting = nil
        lastFind = id
        return true
    }
}
