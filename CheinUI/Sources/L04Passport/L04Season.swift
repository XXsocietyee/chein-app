import CheinDesign
import CheinRoute
import Foundation

// 季节印章 (proto bets-passport/_shared.js `BP.set`, `BP.sets`): passport-sets, stamp-set, stamp-earn, set-reward.
//
// Data source: season stamps are not served in v1 (owner decision 52 — "Season stamps stay Debug-only; v1 passport
// from existing data"), and the app's data layer has no season-set reader (`L04PassportData` serves the roam
// passport, history and recaps only). So a live session renders `CheinUnavailable` on these pages; the 冬季·老城
// samples below are compiled into Debug builds only and shown only while `CheinData.showsSample(page)` allows it
// (previews, CheinHost, unit tests).

enum L04SeasonLive {
    static func samples(_ page: String) -> Bool { CheinData.showsSample(page) }
}

struct L04SeasonMerchant: Hashable, Sendable {
    let name: String
    /// When the colour version was unlocked; nil = not yet.
    var got: String? = nil
}

struct L04SeasonStamp: Hashable, Sendable, Identifiable {
    var id: Int { index }
    /// 1-based position in the book (badge art `stamp-<index>`).
    let index: Int
    let glyph: String
    let name: String
    let station: String
    var got: String?
    let people: String
    var merchant: L04SeasonMerchant? = nil

    var date: String? { got.map { String($0.split(separator: " ").first ?? Substring($0)) } }
}

struct L04SeasonBook: Hashable, Sendable, Identifiable {
    enum Kind: String, Sendable { case limited, always, ended }
    let id: String
    let name: String
    let got: Int
    let total: Int
    let kind: Kind
    let when: String
    let glyph: String
    var hidden = false
    var done = false
}

struct L04SeasonShop: Hashable, Sendable, Identifiable {
    var id: String { name }
    let name: String
    let address: String
    let hours: String
    let distance: String
    let left: Int
}

/// Badge art in `Badges/` (rendered with the mini-program's enamel-pin renderer; proto assets/badges/SOURCES.md).
enum L04BadgeArt {
    enum Kind { case base, merchant, empty, hidden, hiddenFound, set, setLine, reward, rewardGold }

    private static let setFiles = ["园": "winter-old", "颂": "xmas-bund", "滩": "bund-arch", "河": "suzhou-creek", "武": "wukang", "梧": "autumn-plane"]

    static func file(glyph: String, kind: Kind, index: Int? = nil, hasMerchant: Bool = false) -> String? {
        switch kind {
        case .hidden: return "hidden-l"
        case .hiddenFound: return "hidden"
        case .reward: return "reward-white"
        case .rewardGold: return "reward-gold"
        case .set, .setLine:
            guard let name = setFiles[glyph] else { return nil }
            return "set-\(name)" + (kind == .setLine ? "-l" : "")
        case .base, .merchant, .empty:
            guard let index else { return nil }
            if kind == .merchant { return hasMerchant ? "stamp-\(index)-m" : "stamp-\(index)" }
            if kind == .empty { return "stamp-\(index)-l" }
            return "stamp-\(index)"
        }
    }

    static func lit(_ kind: Kind) -> Bool {
        switch kind {
        case .empty, .hidden, .setLine: false
        default: true
        }
    }
}

enum L04SeasonSample {
    static let name = "冬季·老城"
    static let city = "上海"
    static let total = 12
    static let from = "12月1日"
    static let to = "2月28日"
    static let rewardTotal = 500
    static let rewardLeft = 123
    static let rewardNumber = 378

    #if DEBUG
    static let stamps: [L04SeasonStamp] = [
        L04SeasonStamp(index: 1, glyph: "园", name: "豫园", station: "豫园站", got: "12月10日 15:42", people: "2,318", merchant: L04SeasonMerchant(name: "绿波廊", got: "12月14日")),
        L04SeasonStamp(index: 2, glyph: "庙", name: "城隍庙", station: "城隍庙站", got: "12月10日 16:05", people: "2,904", merchant: L04SeasonMerchant(name: "南翔馒头店")),
        L04SeasonStamp(index: 3, glyph: "门", name: "老西门", station: "老西门站", got: "12月11日 19:20", people: "1,207"),
        L04SeasonStamp(index: 4, glyph: "文", name: "文庙", station: "文庙站", got: "12月11日 19:48", people: "986", merchant: L04SeasonMerchant(name: "文庙旧书市", got: "12月11日")),
        L04SeasonStamp(index: 5, glyph: "渡", name: "董家渡", station: "董家渡站", got: "12月13日 10:12", people: "642"),
        L04SeasonStamp(index: 6, glyph: "铺", name: "十六铺", station: "十六铺码头站", got: "12月13日 11:30", people: "1,530", merchant: L04SeasonMerchant(name: "老码头咖啡")),
        L04SeasonStamp(index: 7, glyph: "浜", name: "方浜中路", station: "方浜中路站", got: "12月14日 14:02", people: "1,118"),
        L04SeasonStamp(index: 8, glyph: "南", name: "小南门", station: "小南门站", got: "12月14日 15:10", people: "701"),
        L04SeasonStamp(index: 9, glyph: "阁", name: "大境阁", station: "大境阁站", got: "12月16日 18:44", people: "455", merchant: L04SeasonMerchant(name: "大境茶室")),
        L04SeasonStamp(index: 10, glyph: "香", name: "露香园", station: "露香园站", got: nil, people: "389"),
        L04SeasonStamp(index: 11, glyph: "乔", name: "乔家路", station: "乔家路站", got: nil, people: "512", merchant: L04SeasonMerchant(name: "乔家栅点心")),
        L04SeasonStamp(index: 12, glyph: "书", name: "书隐楼", station: "书隐楼站", got: nil, people: "274")
    ]

    static let books: [L04SeasonBook] = [
        L04SeasonBook(id: "winter-old", name: "冬季·老城", got: 9, total: 12, kind: .limited, when: "12月1日 – 2月28日 · 还剩 72 天", glyph: "园", hidden: true),
        L04SeasonBook(id: "xmas-bund", name: "圣诞颂歌·外滩", got: 4, total: 6, kind: .limited, when: "12月12日 – 12月26日 · 还剩 8 天", glyph: "颂"),
        L04SeasonBook(id: "bund-arch", name: "外滩万国建筑", got: 8, total: 8, kind: .always, when: "常驻 · 已集齐", glyph: "滩", hidden: true, done: true),
        L04SeasonBook(id: "suzhou-creek", name: "苏州河十八湾", got: 3, total: 18, kind: .always, when: "常驻", glyph: "河"),
        L04SeasonBook(id: "wukang", name: "武康路", got: 0, total: 10, kind: .always, when: "常驻", glyph: "武"),
        L04SeasonBook(id: "autumn-plane", name: "秋季·梧桐", got: 7, total: 10, kind: .ended, when: "已结束 · 11月30日", glyph: "梧")
    ]

    static let shops: [L04SeasonShop] = [
        L04SeasonShop(name: "城隍庙文创店", address: "方浜中路 249 号", hours: "10:00 – 21:00", distance: "320 米", left: 41),
        L04SeasonShop(name: "老码头咖啡", address: "中山南路 505 弄 2 号", hours: "09:00 – 22:00", distance: "1.1 公里", left: 52),
        L04SeasonShop(name: "文庙旧书市", address: "文庙路 215 号", hours: "周日 07:30 – 16:00", distance: "1.4 公里", left: 30)
    ]
    #else
    static let stamps: [L04SeasonStamp] = []
    static let books: [L04SeasonBook] = []
    static let shops: [L04SeasonShop] = []
    #endif

    static let hiddenGlyph = "雪"
    static let hiddenName = "夜雪·九曲桥"
    static let hiddenHint = "下雪的夜里，去九曲桥走一走"
    static let hiddenPeople = "37"

    static var glyphs: [String] { stamps.map(\.glyph) }
    static var gotCount: Int { stamps.filter { $0.got != nil }.count }

    /// The next stop to stamp (露香园 in the samples).
    static var next: L04SeasonStamp? { stamps.first { $0.got == nil } }
}
