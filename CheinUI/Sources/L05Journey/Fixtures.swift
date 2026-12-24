import CheinDesign

/// Picture paths exactly as the prototype writes them after `assets/` (RJ.covers, RJ.memoji, RJ.A('cat-…')).
enum L05Pic {
    static let covers: [String] = [
        "fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "city-camera.jpg",
        "treasure-hunter.jpg", "midlife-day.jpg", "heat-escape.jpg", "home-bg.jpg"
    ]
    static let memojis: [String] = ["roam-journey/memoji-1.png", "roam-journey/memoji-2.png", "roam-journey/memoji-3.png"]

    /// `RJ.covers[i % RJ.covers.length]` (the prototype's `cityCover`).
    static func cover(_ index: Int) -> String {
        let count = covers.count
        return covers[((index % count) + count) % count]
    }

    static func memoji(_ index: Int) -> String {
        let count = memojis.count
        return memojis[((index % count) + count) % count]
    }

    /// `RJ.A('cat-' + key + '.png')`.
    static func category(_ key: String) -> String { "roam-journey/cat-\(key).png" }
}

struct L05Person {
    let name: CheinCopy
    let score: Int
    let isMe: Bool
    /// Index into `RJ.memoji` (PEOPLE[n][2]).
    var memoji: Int = 0

    var picture: String { L05Pic.memoji(memoji) }
}

enum L05Roster {
    static let people: [L05Person] = [
        L05Person(name: CheinCopy(zh: "阿柚", en: "Ayou"), score: 980, isMe: false, memoji: 0),
        L05Person(name: CheinCopy(zh: "小北", en: "Xiao Bei"), score: 940, isMe: false, memoji: 1),
        L05Person(name: CheinCopy(zh: "探索者", en: "Explorer"), score: 905, isMe: true, memoji: 2),
        L05Person(name: CheinCopy(zh: "Momo", en: "Momo"), score: 870, isMe: false, memoji: 0),
        L05Person(name: CheinCopy(zh: "老周", en: "Lao Zhou"), score: 820, isMe: false, memoji: 1),
        L05Person(name: CheinCopy(zh: "Kiki", en: "Kiki"), score: 790, isMe: false, memoji: 2),
        L05Person(name: CheinCopy(zh: "大熊", en: "Big Bear"), score: 760, isMe: false, memoji: 0)
    ]

    static var first: L05Person { people[0] }
    static var second: L05Person { people[1] }
    static var third: L05Person { people[2] }
}

struct L05Node {
    let name: CheinCopy
    let kind: CheinCopy
    let score: Int
    let photo: Bool
    let tone: Int
    /// The seal carved for the stop (`R4.sealRow` glyph) and the time it was sealed.
    var glyph: String = ""
    var time: String = ""

    /// The two photographed stops use `RJ.covers[i]`.
    var picture: String? { photo ? L05Pic.cover(tone) : nil }
}

enum L05ReportData {
    static let nodes: [L05Node] = [
        L05Node(name: CheinCopy(zh: "老码头", en: "Old Dock"), kind: CheinCopy(zh: "解谜", en: "Puzzle"), score: 180, photo: true, tone: 0, glyph: "码", time: "19:32"),
        L05Node(name: CheinCopy(zh: "外滩源", en: "Rockbund"), kind: CheinCopy(zh: "拍照", en: "Take photo"), score: 150, photo: true, tone: 1, glyph: "源", time: "19:58"),
        L05Node(name: CheinCopy(zh: "老门柱", en: "Old gatepost"), kind: CheinCopy(zh: "观察", en: "Observe"), score: 120, photo: false, tone: 2, glyph: "门", time: "20:11"),
        L05Node(name: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), kind: CheinCopy(zh: "到店", en: "In store"), score: 160, photo: false, tone: 3, glyph: "咖", time: "20:40"),
        L05Node(name: CheinCopy(zh: "巷口豆浆", en: "Soy milk at the alley entrance"), kind: CheinCopy(zh: "解谜", en: "Puzzle"), score: 145, photo: false, tone: 0, glyph: "豆", time: "20:58"),
        L05Node(name: CheinCopy(zh: "十六铺", en: "Shiliupu"), kind: CheinCopy(zh: "终点", en: "Finish"), score: 150, photo: false, tone: 1, glyph: "铺", time: "21:14")
    ]

    /// R4 moment: kicker over the serif title (`R4.moment`).
    static let kicker = CheinCopy(zh: "外滩夜行 · 圣诞颂歌 · 12月10日", en: "Bund Night Walk · A Christmas Carol · Dec 10")
    static let allSealed = CheinCopy(zh: "六站全印", en: "All six sealed")
    static let stopInProgress = CheinCopy(zh: "第 4 站 · 进行中", en: "Stop 4 · in progress")
    static let clearedOn = CheinCopy(zh: "已通关 · 12月10日", en: "Cleared · Dec 10")
    static let players = 128

    static let event = CheinCopy(zh: "外滩夜行 · 12月10日", en: "Bund Night Walk · Dec 10")
    static let theme = CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol")
    static let meetTime = CheinCopy(zh: "12月12日 19:30", en: "Dec 12 19:30")
    static let backpack = CheinCopy(zh: "2 件道具 · 1 张券", en: "2 items · 1 coupon")
    static let hintCost = CheinCopy(zh: "−30 分", en: "−30 pts")
}

struct L05Memory {
    let day: CheinCopy?
    let place: CheinCopy
    let time: String
    let note: CheinCopy?
    let tone: Int
    let photo: Bool

    /// `RJ.covers[0]` for 老码头, `RJ.covers[2]` for 河畔咖啡.
    var picture: String? { photo ? L05Pic.cover(tone) : nil }
}

enum L05Memories {
    static let beats: [L05Memory] = [
        L05Memory(day: CheinCopy(zh: "12月10日", en: "Dec 10"), place: CheinCopy(zh: "老码头", en: "Old Dock"), time: "19:32", note: CheinCopy(zh: "第一条线索藏在缆桩下。", en: "The first clue is hidden beneath the bollard."), tone: 0, photo: true),
        L05Memory(day: nil, place: CheinCopy(zh: "外滩源", en: "Rockbund"), time: "19:58", note: CheinCopy(zh: "拍到了钟楼亮灯。", en: "Captured the clock tower lit up."), tone: 1, photo: false),
        L05Memory(day: nil, place: CheinCopy(zh: "河畔咖啡", en: "Riverside Coffee"), time: "20:40", note: nil, tone: 2, photo: true)
    ]
}

struct L05Badge {
    let group: CheinCopy
    let name: CheinCopy
    let meta: CheinCopy
    let glyph: String
    let tone: Int
    let detail: CheinCopy
    let condition: CheinCopy
    let rarity: CheinCopy
    let locked: Bool
}

enum L05Badges {
    static let city = CheinCopy(zh: "城市纪念章", en: "City commemorative stamp")
    static let feat = CheinCopy(zh: "成就", en: "Achievements")
    static let shop = CheinCopy(zh: "探店", en: "Shop exploring")
    static let cityRarity = CheinCopy(zh: "城市纪念章", en: "City commemorative stamp")
    static let featRarity = CheinCopy(zh: "成就徽章", en: "Achievement badges")
    static let shopRarity = CheinCopy(zh: "探店勋章", en: "Shop explorer badges")
    static let reward = CheinCopy(zh: "城市节点点亮奖励", en: "City node lighting rewards")

    static let all: [L05Badge] = [
        L05Badge(group: city, name: CheinCopy(zh: "外滩源", en: "Rockbund"), meta: CheinCopy(zh: "12月10日", en: "Dec 10"), glyph: "外", tone: 0, detail: reward, condition: CheinCopy(zh: "到达外滩源并完成地点挑战", en: "Reach Rockbund and finish the location challenge"), rarity: cityRarity, locked: false),
        L05Badge(group: city, name: CheinCopy(zh: "老门柱", en: "Old gatepost"), meta: CheinCopy(zh: "12月10日", en: "Dec 10"), glyph: "门", tone: 1, detail: reward, condition: CheinCopy(zh: "在老门柱投一张城市签", en: "Cast a city fortune at the old gatepost"), rarity: cityRarity, locked: false),
        L05Badge(group: city, name: CheinCopy(zh: "苏州河", en: "Suzhou Creek"), meta: CheinCopy(zh: "尚未点亮", en: "Not lit yet"), glyph: "河", tone: 2, detail: reward, condition: CheinCopy(zh: "沿苏州河走完 3 公里", en: "Walk 3 km along Suzhou Creek"), rarity: cityRarity, locked: true),
        L05Badge(group: feat, name: CheinCopy(zh: "开始在场", en: "Start Being Here"), meta: CheinCopy(zh: "已点亮", en: "Lit up"), glyph: "★", tone: 3, detail: CheinCopy(zh: "第一次在城市里留下足迹", en: "Left your first footprints in the city"), condition: CheinCopy(zh: "完成第一次漫游", en: "Complete your first Roam"), rarity: featRarity, locked: false),
        L05Badge(group: feat, name: CheinCopy(zh: "老城慢行者", en: "Old town stroller"), meta: CheinCopy(zh: "12月10日", en: "Dec 10"), glyph: "慢", tone: 0, detail: CheinCopy(zh: "慢慢走，才看得见城市", en: "Walk slowly to really see the city"), condition: CheinCopy(zh: "一次漫游超过 3 公里", en: "Go over 3 km in one roam"), rarity: featRarity, locked: false),
        L05Badge(group: feat, name: CheinCopy(zh: "夜行者", en: "Night walker"), meta: CheinCopy(zh: "天黑后漫游一次", en: "Roam once after dark"), glyph: "夜", tone: 1, detail: CheinCopy(zh: "", en: ""), condition: CheinCopy(zh: "在 19:00 之后开始一次漫游", en: "Start a Roam after 19:00"), rarity: featRarity, locked: true),
        L05Badge(group: shop, name: CheinCopy(zh: "三家店", en: "Three shops"), meta: CheinCopy(zh: "11月15日", en: "Nov 15"), glyph: "店", tone: 2, detail: CheinCopy(zh: "一次漫游探三家店", en: "Explore three shops in one roam"), condition: CheinCopy(zh: "一次漫游内到店互动 3 家", en: "Interact with 3 shops in one roam"), rarity: shopRarity, locked: false),
        L05Badge(group: shop, name: CheinCopy(zh: "老主顾", en: "Regular customer"), meta: CheinCopy(zh: "同一家店去 3 次", en: "Visit the same shop 3 times"), glyph: "熟", tone: 3, detail: CheinCopy(zh: "", en: ""), condition: CheinCopy(zh: "在同一家店完成 3 次互动", en: "Complete 3 interactions at the same shop"), rarity: shopRarity, locked: true)
    ]

    static var litCount: Int { all.filter { !$0.locked }.count }

    /// The live wall once p3-badge-wall loaded it, else the samples (sheet and 3D page read by index).
    static var current: [L05Badge] { L05JourneyLiveCache.badges.isEmpty ? all : L05JourneyLiveCache.badges }
    static var groups: [CheinCopy] {
        var seen: [String] = []
        var result: [CheinCopy] = []
        for badge in all where !seen.contains(badge.group.zh) {
            seen.append(badge.group.zh)
            result.append(badge.group)
        }
        return result
    }
}

struct L05Stamp: Identifiable {
    let id: String
    let place: CheinCopy
    let date: String
    let tone: Int
    /// Live stamp picture (`https://…`); nil for prototype samples.
    var remote: String? = nil

    /// `RJ.stamps[i].src` = `RJ.covers[i]`, or the live picture.
    var picture: String { remote ?? L05Pic.cover(Int(id.dropFirst(2)) ?? 0) }
}

enum L05Stamps {
    static let all: [L05Stamp] = [
        L05Stamp(id: "st0", place: CheinCopy(zh: "芙城公园 · 老门柱", en: "Fucheng Park · Old gatepost"), date: "12.10", tone: 0),
        L05Stamp(id: "st1", place: CheinCopy(zh: "外滩源", en: "Rockbund"), date: "12.10", tone: 1),
        L05Stamp(id: "st2", place: CheinCopy(zh: "苏州河", en: "Suzhou Creek"), date: "12.06", tone: 2),
        L05Stamp(id: "st3", place: CheinCopy(zh: "巷口豆浆", en: "Soy milk at the alley entrance"), date: "11.29", tone: 3),
        L05Stamp(id: "st4", place: CheinCopy(zh: "武康路", en: "Wukang Rd"), date: "11.20", tone: 0),
        L05Stamp(id: "st5", place: CheinCopy(zh: "豫园", en: "Yu Garden"), date: "11.15", tone: 1),
        L05Stamp(id: "st6", place: CheinCopy(zh: "北外滩", en: "North Bund"), date: "11.02", tone: 2)
    ]
}

struct L05Object: Identifiable {
    let id: String
    let title: CheinCopy
    let category: CheinCopy
    let key: String
    let place: CheinCopy
    let symbol: String
    let tone: Int
    let generating: Bool
    /// Live card picture (`https://…`); nil for prototype samples.
    var remote: String? = nil

    /// `RJ.A('cat-<key>.png')`, or the live card picture.
    var picture: String { remote ?? L05Pic.category(key) }
}

struct L05Category: Identifiable {
    var id: String { key }
    let name: CheinCopy
    let key: String
    let symbol: String

    var picture: String { L05Pic.category(key) }
}

enum L05Objects {
    static let all: [L05Object] = [
        L05Object(id: "o1", title: CheinCopy(zh: "外滩夜行票根", en: "Bund Night Walk ticket stub"), category: CheinCopy(zh: "其他", en: "Other"), key: "other", place: CheinCopy(zh: "外滩源", en: "Rockbund"), symbol: "ticket", tone: 0, generating: false),
        L05Object(id: "o2", title: CheinCopy(zh: "豆浆杯", en: "Soy milk cup"), category: CheinCopy(zh: "食物", en: "Food"), key: "food", place: CheinCopy(zh: "巷口豆浆", en: "Soy milk at the alley entrance"), symbol: "cup.and.saucer", tone: 1, generating: false),
        L05Object(id: "o3", title: CheinCopy(zh: "旧书一本", en: "An old book"), category: CheinCopy(zh: "书籍", en: "Books"), key: "books", place: CheinCopy(zh: "苏州河书店", en: "Suzhou Creek Bookstore"), symbol: "book", tone: 2, generating: true),
        L05Object(id: "o4", title: CheinCopy(zh: "帆布包", en: "Canvas bag"), category: CheinCopy(zh: "包袋", en: "Bags"), key: "bags", place: CheinCopy(zh: "武康路", en: "Wukang Rd"), symbol: "bag", tone: 3, generating: false),
        L05Object(id: "o5", title: CheinCopy(zh: "胶片相机", en: "Film camera"), category: CheinCopy(zh: "电子", en: "Electronic"), key: "electronics", place: CheinCopy(zh: "弄堂照相馆", en: "Alley Photo Studio"), symbol: "camera", tone: 0, generating: false),
        L05Object(id: "o6", title: CheinCopy(zh: "围巾", en: "Scarf"), category: CheinCopy(zh: "服饰", en: "Apparel"), key: "clothing", place: CheinCopy(zh: "北外滩", en: "North Bund"), symbol: "tshirt", tone: 1, generating: false),
        L05Object(id: "o7", title: CheinCopy(zh: "小熊挂件", en: "Little bear charm"), category: CheinCopy(zh: "玩具", en: "Toy"), key: "toys", place: CheinCopy(zh: "豫园", en: "Yu Garden"), symbol: "teddybear", tone: 2, generating: false)
    ]

    /// A live card once p3-object-cards loaded it, else a sample.
    static func find(_ id: String) -> L05Object? {
        L05JourneyLiveCache.objects.first { $0.id == id } ?? all.first { $0.id == id }
    }

    static let categories: [L05Category] = [
        L05Category(name: CheinCopy(zh: "全部", en: "All"), key: "all", symbol: "square.grid.2x2"),
        L05Category(name: CheinCopy(zh: "食物", en: "Food"), key: "food", symbol: "fork.knife"),
        L05Category(name: CheinCopy(zh: "书籍", en: "Books"), key: "books", symbol: "book"),
        L05Category(name: CheinCopy(zh: "包袋", en: "Bags"), key: "bags", symbol: "bag"),
        L05Category(name: CheinCopy(zh: "服饰", en: "Apparel"), key: "clothing", symbol: "tshirt"),
        L05Category(name: CheinCopy(zh: "电子", en: "Electronic"), key: "electronics", symbol: "camera"),
        L05Category(name: CheinCopy(zh: "日用", en: "Daily essentials"), key: "daily", symbol: "cup.and.saucer"),
        L05Category(name: CheinCopy(zh: "玩具", en: "Toy"), key: "toys", symbol: "teddybear"),
        L05Category(name: CheinCopy(zh: "其他", en: "Other"), key: "other", symbol: "tag")
    ]
}
