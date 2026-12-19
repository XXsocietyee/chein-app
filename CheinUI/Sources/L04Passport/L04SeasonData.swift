import CheinDesign
import CheinRoute
import Foundation

// 季节印章 · seasonal stamps (prototype `proto/pages/bets-passport/passport.js` + `_shared.js`, owner review 12-19).
//
// The backend has no seasonal stamp-book endpoints yet (searched XXsocietyee/chengyin: only `/api/roam/stamp/*`
// for the city-stamp photo exchange, `/api/roam/passport/{history,record,summary}` and `/api/badge/wall-v2`).
// So the pages read this protocol: the app registers nothing for it today, Release shows the prototype's
// unavailable state, and the Debug review build (`CheinFeature.v4Review1219`) shows the prototype sample, marked
// as a sample. Missing endpoints are listed in handoff/NATIVE-V4-PASSPORT.md. No server writes are invented:
// stamping and claiming only change local sample state, and are unavailable in a live session.

/// Live data for the seasonal stamp pages. Nothing registers it yet (no backend endpoints).
@MainActor public protocol L04SeasonData: AnyObject {
    /// False for guests: the pages show their `signed-out` state (every book as a silhouette).
    var l04SeasonSignedIn: Bool { get }
    /// passport-sets: the season header, recently stamped row and every book in this city.
    func l04SeasonShelf() async -> CheinLoad<L04SeasonShelf>
    /// stamp-set / set-reward: one book with its stamps, hidden variant, reward and pickup shops.
    func l04SeasonBook(id: String) async -> CheinLoad<L04SeasonBook>
}

public enum L04SeasonKind: String, Sendable, CaseIterable {
    case limited, always, ended
}

/// One book on the shelf (`BP.sets`).
public struct L04SeasonSetSummary: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: CheinCopy
    public var got: Int
    public var total: Int
    public var kind: L04SeasonKind
    /// "还剩 72 天" / "11月30日结束" line under the pin.
    public var when: CheinCopy
    public var hasHidden: Bool
    public var done: Bool { total > 0 && got >= total }

    public init(id: String, name: CheinCopy, got: Int, total: Int, kind: L04SeasonKind, when: CheinCopy, hasHidden: Bool) {
        self.id = id
        self.name = name
        self.got = got
        self.total = total
        self.kind = kind
        self.when = when
        self.hasHidden = hasHidden
    }
}

public struct L04SeasonMerchant: Sendable, Equatable {
    public var name: CheinCopy
    /// When the colour version was unlocked (in-store redemption), nil while locked.
    public var unlockedAt: CheinCopy?

    public init(name: CheinCopy, unlockedAt: CheinCopy? = nil) {
        self.name = name
        self.unlockedAt = unlockedAt
    }
}

/// One stamp of a book (`BP.set.stamps[]`). `number` is its place in the book (1-based) and picks its pin art.
public struct L04SeasonStamp: Sendable, Equatable, Identifiable {
    public var id: String { "\(number)" }
    public var number: Int
    public var name: CheinCopy
    public var station: CheinCopy
    /// Earned time ("12月10日 15:42"), nil when not stamped yet.
    public var gotAt: CheinCopy?
    /// "2,318" people city-wide who have it.
    public var people: String
    public var merchant: L04SeasonMerchant?

    public var earned: Bool { gotAt != nil }
    public var merchantUnlocked: Bool { earned && merchant?.unlockedAt != nil }

    public init(number: Int, name: CheinCopy, station: CheinCopy, gotAt: CheinCopy?, people: String, merchant: L04SeasonMerchant?) {
        self.number = number
        self.name = name
        self.station = station
        self.gotAt = gotAt
        self.people = people
        self.merchant = merchant
    }
}

public struct L04SeasonHidden: Sendable, Equatable {
    public var name: CheinCopy
    public var hint: CheinCopy
    public var people: String
    /// When you found it, nil while it is still a "?" silhouette.
    public var foundAt: CheinCopy?

    public init(name: CheinCopy, hint: CheinCopy, people: String, foundAt: CheinCopy?) {
        self.name = name
        self.hint = hint
        self.people = people
        self.foundAt = foundAt
    }
}

public struct L04SeasonReward: Sendable, Equatable {
    public var total: Int
    public var left: Int
    /// The number held for this player (#378).
    public var number: Int

    public init(total: Int, left: Int, number: Int) {
        self.total = total
        self.left = left
        self.number = number
    }
}

public struct L04SeasonShop: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: CheinCopy
    public var address: CheinCopy
    public var hours: CheinCopy
    public var distance: String
    public var left: Int

    public init(id: String, name: CheinCopy, address: CheinCopy, hours: CheinCopy, distance: String, left: Int) {
        self.id = id
        self.name = name
        self.address = address
        self.hours = hours
        self.distance = distance
        self.left = left
    }
}

/// One book in full (`BP.set`).
public struct L04SeasonBook: Sendable, Equatable {
    public var id: String
    public var name: CheinCopy
    public var city: CheinCopy
    public var kind: L04SeasonKind
    /// "12月1日 – 2月28日"
    public var dates: CheinCopy
    /// "还剩 72 天" / "已结束"
    public var left: CheinCopy
    public var stamps: [L04SeasonStamp]
    public var hidden: L04SeasonHidden?
    public var reward: L04SeasonReward?
    public var shops: [L04SeasonShop]

    public var total: Int { stamps.count }
    public var got: Int { stamps.filter(\.earned).count }
    public var complete: Bool { total > 0 && got >= total }
    public var hiddenFound: Bool { hidden?.foundAt != nil }
    /// The first stamp not yet earned (the "下一站").
    public var next: L04SeasonStamp? { stamps.first { !$0.earned } }

    public init(id: String, name: CheinCopy, city: CheinCopy, kind: L04SeasonKind, dates: CheinCopy, left: CheinCopy,
                stamps: [L04SeasonStamp], hidden: L04SeasonHidden?, reward: L04SeasonReward?, shops: [L04SeasonShop]) {
        self.id = id
        self.name = name
        self.city = city
        self.kind = kind
        self.dates = dates
        self.left = left
        self.stamps = stamps
        self.hidden = hidden
        self.reward = reward
        self.shops = shops
    }
}

public struct L04SeasonShelf: Sendable, Equatable {
    public var city: CheinCopy
    /// The book of this season (season header).
    public var current: L04SeasonBook?
    public var sets: [L04SeasonSetSummary]

    /// Most recently stamped first, at most five (`.bp-recent`).
    public var recent: [L04SeasonStamp] {
        guard let current else { return [] }
        return Array(current.stamps.filter(\.earned).suffix(5).reversed())
    }

    public init(city: CheinCopy, current: L04SeasonBook?, sets: [L04SeasonSetSummary]) {
        self.city = city
        self.current = current
        self.sets = sets
    }
}

/// Where the seasonal pages read from.
enum L04SeasonSource {
    case live(L04SeasonData)
    /// Debug review build only: the prototype sample.
    case sample
    /// Release, or no backend: the prototype's unavailable state.
    case unavailable

    @MainActor static var current: L04SeasonSource {
        if let provider = CheinData.resolve(L04SeasonData.self) { return .live(provider) }
        return CheinFeature.v4Review1219 ? .sample : .unavailable
    }
}

/// The prototype sample (`BP.set`, `BP.sets`). Debug review build only — Release never reaches it.
enum L04SeasonSample {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let shelfSets: [L04SeasonSetSummary] = [
        L04SeasonSetSummary(id: "winter-old", name: c("冬季·老城", "Winter · Old Town"), got: 9, total: 12, kind: .limited, when: c("还剩 72 天", "72 days left"), hasHidden: true),
        L04SeasonSetSummary(id: "xmas-bund", name: c("圣诞颂歌·外滩", "Christmas Carol · Bund"), got: 4, total: 6, kind: .limited, when: c("还剩 8 天", "8 days left"), hasHidden: false),
        L04SeasonSetSummary(id: "bund-arch", name: c("外滩万国建筑", "Bund Architecture"), got: 8, total: 8, kind: .always, when: c("已集齐", "Complete"), hasHidden: true),
        L04SeasonSetSummary(id: "suzhou-creek", name: c("苏州河十八湾", "Suzhou Creek's 18 Bends"), got: 3, total: 18, kind: .always, when: c("常驻 · 17%", "Always here · 17%"), hasHidden: false),
        L04SeasonSetSummary(id: "wukang", name: c("武康路", "Wukang Rd"), got: 0, total: 10, kind: .always, when: c("常驻 · 还没开始", "Always here · not started"), hasHidden: false),
        L04SeasonSetSummary(id: "autumn-plane", name: c("秋季·梧桐", "Autumn · Plane Trees"), got: 7, total: 10, kind: .ended, when: c("11月30日", "Nov 30"), hasHidden: false)
    ]

    static var book: L04SeasonBook {
        let m = { (zh: String, en: String, at: CheinCopy?) in L04SeasonMerchant(name: c(zh, en), unlockedAt: at) }
        let stamps: [L04SeasonStamp] = [
            L04SeasonStamp(number: 1, name: c("豫园", "Yu Garden"), station: c("豫园站", "Yu Garden station"), gotAt: c("12月10日 15:42", "Dec 10 15:42"), people: "2,318", merchant: m("绿波廊", "Lubolang", c("12月14日", "Dec 14"))),
            L04SeasonStamp(number: 2, name: c("城隍庙", "City God Temple"), station: c("城隍庙站", "City God Temple station"), gotAt: c("12月10日 16:05", "Dec 10 16:05"), people: "2,904", merchant: m("南翔馒头店", "Nanxiang Bun Shop", nil)),
            L04SeasonStamp(number: 3, name: c("老西门", "Laoximen"), station: c("老西门站", "Laoximen station"), gotAt: c("12月11日 19:20", "Dec 11 19:20"), people: "1,207", merchant: nil),
            L04SeasonStamp(number: 4, name: c("文庙", "Confucian Temple"), station: c("文庙站", "Confucian Temple station"), gotAt: c("12月11日 19:48", "Dec 11 19:48"), people: "986", merchant: m("文庙旧书市", "Confucian Temple Book Market", c("12月11日", "Dec 11"))),
            L04SeasonStamp(number: 5, name: c("董家渡", "Dongjiadu"), station: c("董家渡站", "Dongjiadu station"), gotAt: c("12月13日 10:12", "Dec 13 10:12"), people: "642", merchant: nil),
            L04SeasonStamp(number: 6, name: c("十六铺", "Shiliupu"), station: c("十六铺码头站", "Shiliupu Wharf station"), gotAt: c("12月13日 11:30", "Dec 13 11:30"), people: "1,530", merchant: m("老码头咖啡", "Old Dock Coffee", nil)),
            L04SeasonStamp(number: 7, name: c("方浜中路", "Fangbang Rd"), station: c("方浜中路站", "Fangbang Rd station"), gotAt: c("12月14日 14:02", "Dec 14 14:02"), people: "1,118", merchant: nil),
            L04SeasonStamp(number: 8, name: c("小南门", "Xiaonanmen"), station: c("小南门站", "Xiaonanmen station"), gotAt: c("12月14日 15:10", "Dec 14 15:10"), people: "701", merchant: nil),
            L04SeasonStamp(number: 9, name: c("大境阁", "Dajing Pavilion"), station: c("大境阁站", "Dajing Pavilion station"), gotAt: c("12月16日 18:44", "Dec 16 18:44"), people: "455", merchant: m("大境茶室", "Dajing Tea Room", nil)),
            L04SeasonStamp(number: 10, name: c("露香园", "Luxiang Garden"), station: c("露香园站", "Luxiang Garden station"), gotAt: nil, people: "389", merchant: nil),
            L04SeasonStamp(number: 11, name: c("乔家路", "Qiaojia Rd"), station: c("乔家路站", "Qiaojia Rd station"), gotAt: nil, people: "512", merchant: m("乔家栅点心", "Qiaojiazha Pastries", nil)),
            L04SeasonStamp(number: 12, name: c("书隐楼", "Shuyin Hall"), station: c("书隐楼站", "Shuyin Hall station"), gotAt: nil, people: "274", merchant: nil)
        ]
        return L04SeasonBook(
            id: "winter-old",
            name: c("冬季·老城", "Winter · Old Town"),
            city: c("上海", "Shanghai"),
            kind: .limited,
            dates: c("12月1日 – 2月28日", "Dec 1 – Feb 28"),
            left: c("还剩 72 天", "72 days left"),
            stamps: stamps,
            hidden: L04SeasonHidden(name: c("夜雪·九曲桥", "Night Snow · Zigzag Bridge"), hint: c("下雪的夜里，去九曲桥走一走", "On a snowy night, take a walk on the Zigzag Bridge"), people: "37", foundAt: nil),
            reward: L04SeasonReward(total: 500, left: 123, number: 378),
            shops: [
                L04SeasonShop(id: "s1", name: c("城隍庙文创店", "City God Temple Gift Shop"), address: c("方浜中路 249 号", "249 Fangbang Rd"), hours: c("10:00 – 21:00", "10:00 – 21:00"), distance: "320 m", left: 41),
                L04SeasonShop(id: "s2", name: c("老码头咖啡", "Old Dock Coffee"), address: c("中山南路 505 弄 2 号", "2, Lane 505, S. Zhongshan Rd"), hours: c("09:00 – 22:00", "09:00 – 22:00"), distance: "1.1 km", left: 52),
                L04SeasonShop(id: "s3", name: c("文庙旧书市", "Confucian Temple Book Market"), address: c("文庙路 215 号", "215 Wenmiao Rd"), hours: c("周日 07:30 – 16:00", "Sun 07:30 – 16:00"), distance: "1.4 km", left: 30)
            ]
        )
    }

    /// The prototype states that change the book: `complete`, `complete-hidden`, `ended`.
    static func book(state: String) -> L04SeasonBook {
        var b = book
        if state == "complete" || state == "complete-hidden" || state == "sheet-hidden-found" {
            if state != "sheet-hidden-found" {
                for i in b.stamps.indices where !b.stamps[i].earned { b.stamps[i].gotAt = c("12月18日 16:20", "Dec 18 16:20") }
            }
            if state != "complete" { b.hidden?.foundAt = c("12月18日 21:06", "Dec 18 21:06") }
        }
        if state == "ended" {
            b.kind = .ended
            b.left = c("已结束", "Ended")
            b.dates = c("11月30日结束", "Ended Nov 30")
        }
        return b
    }

    static var shelf: L04SeasonShelf {
        L04SeasonShelf(city: c("上海", "Shanghai"), current: book, sets: shelfSets)
    }
}
