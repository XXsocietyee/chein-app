import SwiftUI
import CheinDesign

struct L11Person: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
}

struct L11Ticket: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let price: Double
    let left: Int
    let date: CheinCopy
    let deadline: CheinCopy
    let detail: CheinCopy
    let people: [Int]
    var seats: Int = 1
    var passed: Bool = false

    func meta(forceSoldOut: Bool, lang: CheinLang) -> String {
        let remaining = forceSoldOut ? 0 : left
        if id == "std" && remaining == 6 {
            return L11TextPair(zh: "12月12日 19:30 · 剩余 6 张", en: "Dec 12 19:30 · Remaining 6").text(lang)
        }
        if id == "duo" && remaining == 2 {
            return L11TextPair(zh: "12月12日 19:30 · 剩余 2 张", en: "Dec 12 19:30 · Remaining 2").text(lang)
        }
        if id == "early" && remaining == 4 {
            return L11TextPair(zh: "12月5日 19:30 · 剩余 4 张 · 该场次已过", en: "Dec 5 19:30 · Remaining 4 · This session has passed").text(lang)
        }
        let stock = remaining <= 0
            ? L11TextPair(zh: "已售罄", en: "Sold out").text(lang)
            : L11TextPair(zh: "剩余 \(remaining) 张", en: "Remaining \(remaining)").text(lang)
        let when = date.zh.isEmpty ? L11TextPair(zh: "场次时间待定", en: "Session time TBD").text(lang) : date.text(lang)
        var line = "\(when) · \(stock)"
        if passed {
            line += L11TextPair(zh: " · 该场次已过", en: " · This session has passed").text(lang)
        }
        return line
    }

    func deadlineLine(lang: CheinLang) -> String {
        L11TextPair(zh: "报名截止 \(deadline.zh)", en: "Sign-up deadline \(deadline.en)").text(lang)
    }

    func priceText(lang: CheinLang) -> String {
        price > 0 ? L11Money.plain(price) : L11TextPair(zh: "免费", en: "Free").text(lang)
    }
}

struct L11Comment: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let time: CheinCopy
    let rating: Int
    let text: CheinCopy
}

struct L11Template: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let meta: CheinCopy
    /// Prototype picture path relative to `assets/` (`a.templates[].img`).
    var img: String = "fe-night.jpg"
}

struct L11Activity: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let status: CheinCopy
    let date: CheinCopy
    let dateShort: CheinCopy
    let category: CheinCopy
    let address: CheinCopy
    let meeting: CheinCopy
    let joined: Int
    let topic: String
    let host: CheinCopy
    let hostRole: CheinCopy
    let shop: Bool
    let about: CheinCopy
    let templates: [L11Template]
    let tickets: [L11Ticket]
    let rating: String
    let comments: [L11Comment]
    /// Prototype cover path relative to `assets/` (`a.img`).
    var img: String = "fe-night.jpg"
}

struct L11Participant: Identifiable, Equatable {
    var id: String
    var name: String
    var phone: String
}

struct L11Coupon: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    let off: Double
    let rate: Double?
    let minSpend: Double
    let until: CheinCopy
    let scope: CheinCopy
    let expired: Bool
    let nightOnly: Bool

    func valueText(lang: CheinLang) -> String {
        if let rate {
            let fold = Int((rate * 10).rounded())
            let percent = Int(((1 - rate) * 100).rounded())
            return L11TextPair(zh: "\(fold)折", en: "\(percent)% off").text(lang)
        }
        return L11Money.plain(off)
    }

    func ruleText(lang: CheinLang) -> String {
        if minSpend > 0 {
            return L11TextPair(zh: "满 \(Int(minSpend)) 可用", en: "Spend \(Int(minSpend))").text(lang)
        }
        return L11TextPair(zh: "无门槛", en: "No minimum").text(lang)
    }
}

enum L11Money {
    static func plain(_ value: Double) -> String {
        let cents = Int((value * 100).rounded())
        if cents % 100 == 0 {
            return "¥\(cents / 100)"
        }
        return String(format: "¥%.2f", Double(cents) / 100)
    }

    static func fixed(_ value: Double) -> String {
        String(format: "¥%.2f", (value * 100).rounded() / 100)
    }
}

/// A count as the module writes it (official-detail 参与 1,284): digits grouped by a comma in both languages.
enum L11Count {
    static func grouped(_ value: Int) -> String {
        value.formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US")))
    }
}

struct L11TextPair {
    var zh: String
    var en: String

    func text(_ lang: CheinLang) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }

    static func text(_ lang: CheinLang, zh: String, en: String) -> String {
        CheinCopy(zh: zh, en: en).text(lang)
    }
}

enum L11Fixtures {
    /// Review upload tiles, in the prototype's order (`activity.js` upTiles).
    static let reviewImages: [String] = [
        "fe-night.jpg", "city-camera.jpg", "flavor-tour.jpg", "shanghai-slice.jpg", "heat-escape.jpg",
        "treasure-hunter.jpg", "midlife-day.jpg", "home-bg.jpg", "avatar.jpg"
    ]

    static func reviewImage(_ index: Int) -> String {
        reviewImages[min(max(index, 0), reviewImages.count - 1)]
    }

    static let points = 320
    static let maxPerOrder = 5
    static let promoDiscount = 8.0

    // Review host only (CheinAppRoot previewPage): Release keeps the names and phone numbers out of the binary.
    #if DEBUG
    static let people: [L11Person] = [
        L11Person(id: "u1", name: CheinCopy(zh: "阿柚", en: "A-You")),
        L11Person(id: "u2", name: CheinCopy(zh: "林野", en: "Lin Ye")),
        L11Person(id: "u3", name: CheinCopy(zh: "小满", en: "Xiao Man")),
        L11Person(id: "u4", name: CheinCopy(zh: "北岛", en: "Bei Dao")),
        L11Person(id: "u5", name: CheinCopy(zh: "橘子", en: "Tangerine")),
        L11Person(id: "u6", name: CheinCopy(zh: "木木", en: "Mu Mu")),
        L11Person(id: "u7", name: CheinCopy(zh: "Kiki", en: "Kiki")),
        L11Person(id: "u8", name: CheinCopy(zh: "老周", en: "Lao Zhou"))
    ]

    static let participants: [L11Participant] = [
        L11Participant(id: "p1", name: "林野", phone: "13800000000"),
        L11Participant(id: "p2", name: "阿柚", phone: "13912345678"),
        L11Participant(id: "p3", name: "小满", phone: "13711112222")
    ]

    #else
    static let people: [L11Person] = []
    static let participants: [L11Participant] = []
    #endif

    static let coupons: [L11Coupon] = [
        L11Coupon(id: "c1", name: CheinCopy(zh: "满 60 减 10", en: "Spend 60, get 10 off"), off: 10, rate: nil, minSpend: 60, until: CheinCopy(zh: "12月31日到期", en: "Expires Dec 31"), scope: CheinCopy(zh: "全部活动可用", en: "Available for all events"), expired: false, nightOnly: false),
        L11Coupon(id: "c2", name: CheinCopy(zh: "新人立减 15", en: "New-user ¥15 off"), off: 15, rate: nil, minSpend: 0, until: CheinCopy(zh: "12月20日到期", en: "Expires Dec 20"), scope: CheinCopy(zh: "首单可用", en: "Usable on first order"), expired: false, nightOnly: false),
        L11Coupon(id: "c3", name: CheinCopy(zh: "夜行专享 8 折", en: "20% off for Night Walk"), off: 0, rate: 0.8, minSpend: 0, until: CheinCopy(zh: "12月15日到期", en: "Expires Dec 15"), scope: CheinCopy(zh: "仅限外滩夜行", en: "Bund Night Walk only"), expired: false, nightOnly: true),
        L11Coupon(id: "c4", name: CheinCopy(zh: "满 200 减 30", en: "Spend 200, get 30 off"), off: 30, rate: nil, minSpend: 200, until: CheinCopy(zh: "12月31日到期", en: "Expires Dec 31"), scope: CheinCopy(zh: "全部活动可用", en: "Available for all events"), expired: false, nightOnly: false),
        L11Coupon(id: "c5", name: CheinCopy(zh: "周末立减 5", en: "¥5 off on weekends"), off: 5, rate: nil, minSpend: 0, until: CheinCopy(zh: "已过期", en: "Expired"), scope: CheinCopy(zh: "全部活动可用", en: "Available for all events"), expired: true, nightOnly: false)
    ]

    static let night = L11Activity(
        id: "a1",
        name: CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"),
        status: CheinCopy(zh: "报名中", en: "Open for sign-ups"),
        date: CheinCopy(zh: "12月12日 周六 19:30 – 22:00", en: "Sat, Dec 12 19:30–22:00"),
        dateShort: CheinCopy(zh: "12月12日 19:30", en: "Dec 12 19:30"),
        category: CheinCopy(zh: "城市探索", en: "City exploration"),
        address: CheinCopy(zh: "外滩源 · 圆明园路 169 号", en: "Rockbund · 169 Yuanmingyuan Road"),
        meeting: CheinCopy(zh: "外滩源", en: "Rockbund"),
        joined: 18,
        topic: "t1",
        host: CheinCopy(zh: "阿柚", en: "A-You"),
        hostRole: CheinCopy(zh: "发起人 · 主理人", en: "Host · Club host"),
        shop: false,
        about: CheinCopy(
            zh: "从外滩源出发，沿着老码头一路向南。夜里的外滩有另一套线索：门牌、灯牌、江面上的倒影。\n跟着 5 个节点完成一次城市夜行，终点有热饮。",
            en: "Start at Bund Origin and head south along Old Dock. At night the Bund has its own clues: door plates, neon signs, reflections on the river.\nFollow 5 stops through a city night walk — hot drinks wait at the finish."
        ),
        templates: [
            L11Template(id: "t1", name: CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), meta: CheinCopy(zh: "5 个节点 · 约 2 小时", en: "5 stops · about 2h"), img: "fe-night.jpg"),
            L11Template(id: "t6", name: CheinCopy(zh: "城市相机", en: "City Camera"), meta: CheinCopy(zh: "拍照玩法 · 2 小时", en: "Photo game · 2 hours"), img: "city-camera.jpg")
        ],
        tickets: [
            L11Ticket(id: "std", name: CheinCopy(zh: "标准票", en: "Standard ticket"), price: 68, left: 6, date: CheinCopy(zh: "12月12日 19:30", en: "Dec 12 19:30"), deadline: CheinCopy(zh: "12月12日 18:00", en: "Dec 12 18:00"), detail: CheinCopy(zh: "含夜行线索卡一套、终点热饮一杯。", en: "Includes a set of night-walk clue cards and a hot drink at the finish."), people: [0, 1, 2]),
            L11Ticket(id: "duo", name: CheinCopy(zh: "双人票", en: "Duo ticket"), price: 128, left: 2, date: CheinCopy(zh: "12月12日 19:30", en: "Dec 12 19:30"), deadline: CheinCopy(zh: "12月12日 18:00", en: "Dec 12 18:00"), detail: CheinCopy(zh: "两人同行，含两套线索卡。", en: "For two, includes two sets of clue cards."), people: [3, 4], seats: 2),
            L11Ticket(id: "stu", name: CheinCopy(zh: "学生票", en: "Student ticket"), price: 48, left: 0, date: CheinCopy(zh: "12月12日 19:30", en: "Dec 12 19:30"), deadline: CheinCopy(zh: "12月12日 18:00", en: "Dec 12 18:00"), detail: CheinCopy(zh: "凭学生证入场核验。", en: "Student ID verified at entry."), people: [5, 6, 7]),
            L11Ticket(id: "early", name: CheinCopy(zh: "早鸟票", en: "Early bird ticket"), price: 58, left: 4, date: CheinCopy(zh: "12月5日 19:30", en: "Dec 5 19:30"), deadline: CheinCopy(zh: "12月5日 18:00", en: "Dec 5 18:00"), detail: CheinCopy(zh: "上一场的早鸟名额。", en: "Early-bird spots from the previous session."), people: [], passed: true)
        ],
        rating: "4.8",
        comments: [
            L11Comment(id: "m1", name: CheinCopy(zh: "小满", en: "Xiao Man"), time: CheinCopy(zh: "12月6日", en: "Dec 6"), rating: 5, text: CheinCopy(zh: "第三个线索在老码头，找了好久，终点的热可可很加分。", en: "The third clue was at the Old Dock; I searched forever, and the hot cocoa at the finish was a nice bonus.")),
            L11Comment(id: "m2", name: CheinCopy(zh: "北岛", en: "Bei Dao"), time: CheinCopy(zh: "11月29日", en: "Nov 29"), rating: 4, text: CheinCopy(zh: "路线节奏刚好，夜景很好拍。集合点稍微有点难找。", en: "Just the right pace, and great night shots. The meeting point was a bit hard to find."))
        ],
        img: "fe-night.jpg"
    )

    static let camera = L11Activity(
        id: "a2",
        name: CheinCopy(zh: "城市相机漫步", en: "City Camera walk"),
        status: CheinCopy(zh: "报名中", en: "Open for sign-ups"),
        date: CheinCopy(zh: "12月13日 周六 14:00 – 16:00", en: "Sat, Dec 13 14:00–16:00"),
        dateShort: CheinCopy(zh: "12月13日 14:00", en: "Dec 13 14:00"),
        category: CheinCopy(zh: "拍照玩法", en: "Photo game"),
        address: CheinCopy(zh: "武康路 · 武康大楼", en: "Wukang Road · Wukang Mansion"),
        meeting: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"),
        joined: 9,
        topic: "t6",
        host: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"),
        hostRole: CheinCopy(zh: "商家", en: "Merchant"),
        shop: true,
        about: CheinCopy(zh: "带上手机或胶片机，用一卷 24 张记住武康路。", en: "Bring your phone or a film camera and remember Wukang Road in a roll of 24 shots."),
        templates: [
            L11Template(id: "t6", name: CheinCopy(zh: "城市相机", en: "City Camera"), meta: CheinCopy(zh: "拍照玩法 · 2 小时", en: "Photo game · 2 hours"), img: "city-camera.jpg")
        ],
        tickets: [
            L11Ticket(id: "free", name: CheinCopy(zh: "免费体验票", en: "Free trial ticket"), price: 0, left: 12, date: CheinCopy(zh: "12月13日 14:00", en: "Dec 13 14:00"), deadline: CheinCopy(zh: "12月13日 12:00", en: "Dec 13 12:00"), detail: CheinCopy(zh: "无需付费，到场核验即可。", en: "Free. Just verify on site."), people: [1, 2])
        ],
        rating: "4.6",
        comments: [],
        img: "city-camera.jpg"
    )

    static let treasure = L11Activity(
        id: "a3",
        name: CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"),
        status: CheinCopy(zh: "报名中", en: "Open for sign-ups"),
        date: CheinCopy(zh: "12月14日 周日 10:00 – 13:00", en: "Sun, Dec 14 10:00–13:00"),
        dateShort: CheinCopy(zh: "12月14日 10:00", en: "Dec 14 10:00"),
        category: CheinCopy(zh: "城市定向", en: "City orienteering"),
        address: CheinCopy(zh: "豫园 · 九曲桥", en: "Yu Garden · Zigzag Bridge"),
        meeting: CheinCopy(zh: "九曲桥", en: "Zigzag Bridge"),
        joined: 31,
        topic: "t4",
        host: CheinCopy(zh: "寻味城市小队", en: "City Flavor Squad"),
        hostRole: CheinCopy(zh: "发起人 · 主理人", en: "Host · Club host"),
        shop: false,
        about: CheinCopy(zh: "在豫园周边找回失落的六件宝物。", en: "Find six lost treasures around Yu Garden."),
        templates: [
            L11Template(id: "t4", name: CheinCopy(zh: "反预制人生实验", en: "Anti-Prefab Life Experiment"), meta: CheinCopy(zh: "6 个节点 · 3 小时", en: "6 stops · 3 hours"), img: "treasure-hunter.jpg")
        ],
        tickets: [
            L11Ticket(id: "std", name: CheinCopy(zh: "标准票", en: "Standard ticket"), price: 88, left: 12, date: CheinCopy(zh: "12月14日 10:00", en: "Dec 14 10:00"), deadline: CheinCopy(zh: "12月14日 08:00", en: "Dec 14 08:00"), detail: CheinCopy(zh: "含宝物图鉴一本。", en: "Includes a treasure field guide."), people: [0, 3])
        ],
        rating: "4.9",
        comments: [
            L11Comment(id: "m3", name: CheinCopy(zh: "橘子", en: "Tangerine"), time: CheinCopy(zh: "12月1日", en: "Dec 1"), rating: 5, text: CheinCopy(zh: "谜题设计很用心。", en: "The puzzles were really thoughtfully designed."))
        ],
        img: "treasure-hunter.jpg"
    )

    static func activity(_ id: String) -> L11Activity {
        switch id {
        case "a2": return camera
        case "a3": return treasure
        default: return night
        }
    }
}

struct L11Quote {
    var ticket: L11Ticket
    var subtotal: Double
    var coupon: Double
    var promo: Double
    var pointsMoney: Double
    var pointsUsed: Int
    var total: Double

    var saved: Double { coupon + promo + pointsMoney }
}

enum L11Wait: String {
    case none, waiting, offered, left
}
