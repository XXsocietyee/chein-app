import CheinDesign
import CheinRoute
import Foundation

// Lane L21 — scan-to-collectible (proto `pages/scan-collectible/*.js`, owner bet 2, 12-18).
//
// Data source: the app's data layer has no collectible route yet (no `api/collectible/*` reader in Core, no
// `L21CollectData` provider in App/CheinData). So a live session never shows the prototype's items: every page
// renders `CheinUnavailable` (owner rule: no sample data outside #Preview and the offline review host). The
// samples below exist only in Debug builds and only while `CheinData.showsSample(page)` says so (previews,
// CheinHost, unit tests). Owner decision 54: making a collectible stays in the mini-program for v1, so the
// merchant pages are review-only until the backend lands.

enum L21Rarity: String, Hashable, Sendable {
    case common, limited, hidden

    var label: CheinCopy {
        switch self {
        case .common: CheinCopy(zh: "常驻", en: "Always")
        case .limited: CheinCopy(zh: "限时", en: "Limited")
        case .hidden: CheinCopy(zh: "隐藏款", en: "Hidden")
        }
    }
}

/// One collectible of the city collection (`SC.ITEMS`).
struct L21Item: Identifiable, Hashable, Sendable {
    let id: String
    /// Sticker art in `Stickers/` (rendered from the prototype's flat SVG stand-ins).
    let art: String
    let name: CheinCopy
    let shop: CheinCopy
    let address: CheinCopy
    let district: CheinCopy
    let rarity: L21Rarity
    var window: CheinCopy? = nil
    let story: CheinCopy
    var hint: CheinCopy? = nil
    /// When the player collected it; nil = not found yet.
    var found: CheinCopy? = nil
    /// Collector number.
    var number: Int? = nil

    var isFound: Bool { found != nil }
}

enum L21Live {
    /// Prototype content may show only in Debug review surfaces; a live session has no collectible reader.
    static func samples(_ page: String) -> Bool { CheinData.showsSample(page) }
}

enum L21Sample {
    static let shopPicture = "home-search/shop.jpg"
    static let projectPicture = "fe-night.jpg"
    static let cameraPicture = "midlife-day.jpg"

    static func item(_ id: String?) -> L21Item? {
        items.first { $0.id == id } ?? items.first
    }

    static var found: [L21Item] { items.filter(\.isFound) }

    static let districts: [CheinCopy] = [
        CheinCopy(zh: "全部", en: "All"), CheinCopy(zh: "黄浦", en: "Huangpu"), CheinCopy(zh: "静安", en: "Jing'an"),
        CheinCopy(zh: "徐汇", en: "Xuhui"), CheinCopy(zh: "长宁", en: "Changning"), CheinCopy(zh: "虹口", en: "Hongkou")
    ]

    #if DEBUG
    private static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let items: [L21Item] = [
        L21Item(id: "c1", art: "kettle", name: c("河畔铜壶", "Riverside Kettle"), shop: c("河畔咖啡", "Riverside Coffee"),
                address: c("静安区南苏州路 1247 号", "1247 S Suzhou Rd, Jing'an"), district: c("静安", "Jing'an"), rarity: .common,
                story: c("老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。", "The owner found this pour-over kettle at a flea stall by Suzhou Creek; the first pot every day is made with it."),
                found: c("12月18日 15:42", "Dec 18 15:42"), number: 23),
        L21Item(id: "c2", art: "lantern", name: c("走马灯", "Revolving Lantern"), shop: c("豫园灯铺", "Yuyuan Lantern Shop"),
                address: c("黄浦区福佑路 168 号", "168 Fuyou Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .limited,
                window: c("12月1日 – 12月15日", "Dec 1 – Dec 15"),
                story: c("灯铺第三代手艺，转起来是一整条老城厢。", "Third-generation craft: as it turns, the whole old town goes by."),
                found: c("12月10日 19:05", "Dec 10 19:05"), number: 58),
        L21Item(id: "c3", art: "teapot", name: c("青花茶壶", "Blue Willow Teapot"), shop: c("湖心亭茶楼", "Huxinting Teahouse"),
                address: c("黄浦区豫园路 257 号", "257 Yuyuan Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .common,
                story: c("九曲桥上那座茶楼，柜台后面摆了四十年的一把壶。", "The teahouse on the Zigzag Bridge has kept this pot behind the counter for forty years."),
                found: c("12月10日 17:20", "Dec 10 17:20"), number: 211),
        L21Item(id: "c4", art: "lion", name: c("门口石狮", "Doorway Lion"), shop: c("和平饭店", "Peace Hotel"),
                address: c("黄浦区南京东路 20 号", "20 E Nanjing Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .common,
                story: c("左边这只脚下踩着绣球，摸它的人多，头顶已经发亮。", "The left one rests a paw on a ball; so many hands have touched it that its head shines."),
                found: c("12月6日 21:12", "Dec 6 21:12"), number: 340),
        L21Item(id: "c5", art: "vinyl", name: c("第一张黑胶", "The First Record"), shop: c("武康路唱片行", "Wukang Rd Records"),
                address: c("徐汇区武康路 99 号", "99 Wukang Rd, Xuhui"), district: c("徐汇", "Xuhui"), rarity: .common,
                story: c("店里卖出的第一张唱片，老板后来又花三倍价钱买了回来。", "The first record the shop sold; the owner later bought it back for three times the price."),
                found: c("11月29日 14:30", "Nov 29 14:30"), number: 87),
        L21Item(id: "c6", art: "steamer", name: c("头笼小笼", "First Steamer"), shop: c("佳家汤包", "Jiajia Tangbao"),
                address: c("黄浦区黄河路 90 号", "90 Huanghe Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .common,
                story: c("早上六点开第一笼，排队的人比蒸汽还早。", "The first basket opens at six; the queue is there before the steam."),
                found: c("11月20日 07:15", "Nov 20 07:15"), number: 402),
        L21Item(id: "c7", art: "mooncake", name: c("月饼木模", "Mooncake Mould"), shop: c("杏花楼", "Xinghualou"),
                address: c("黄浦区福州路 343 号", "343 Fuzhou Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .limited,
                window: c("9月1日 – 10月8日", "Sep 1 – Oct 8"),
                story: c("1928 年刻的梨木模子，中秋前后才拿出来。", "A pear-wood mould carved in 1928, brought out only around Mid-Autumn."),
                found: c("10月3日 16:40", "Oct 3 16:40"), number: 19),
        L21Item(id: "c8", art: "umbrella", name: c("油纸伞", "Oil-paper Umbrella"), shop: c("田子坊伞铺", "Tianzifang Umbrellas"),
                address: c("黄浦区泰康路 210 弄", "Lane 210 Taikang Rd, Huangpu"), district: c("黄浦", "Huangpu"), rarity: .common,
                story: c("桐油要刷七遍，下雨天店门口挂满一排。", "Seven coats of tung oil; on rainy days a row hangs at the door.")),
        L21Item(id: "c9", art: "kettleGold", name: c("夜光铜壶", "Night Kettle"), shop: c("河畔咖啡", "Riverside Coffee"),
                address: c("静安区南苏州路 1247 号", "1247 S Suzhou Rd, Jing'an"), district: c("静安", "Jing'an"), rarity: .hidden,
                story: c("打烊前最后一壶，铜壶在灯下会发金光。", "The last pot before closing; under the lamp the copper glows gold."),
                hint: c("有人在晚上 8 点以后的河畔咖啡见过它", "Someone saw it at Riverside Coffee after 8 pm")),
        L21Item(id: "c10", art: "lantern", name: c("兔子灯", "Rabbit Lantern"), shop: c("多伦路灯笼铺", "Duolun Rd Lanterns"),
                address: c("虹口区多伦路 201 号", "201 Duolun Rd, Hongkou"), district: c("虹口", "Hongkou"), rarity: .limited,
                window: c("1月20日 – 2月12日", "Jan 20 – Feb 12"),
                story: c("元宵前后才挂出来的兔子灯。", "A rabbit lantern hung only around the Lantern Festival.")),
        L21Item(id: "c11", art: "teapot", name: c("老虎灶铜壶", "Tiger-stove Kettle"), shop: c("长乐茶馆", "Changle Teahouse"),
                address: c("长宁区愚园路 1088 号", "1088 Yuyuan Rd, Changning"), district: c("长宁", "Changning"), rarity: .common,
                story: c("老虎灶时代留下来的一把开水壶。", "A hot-water kettle left from the tiger-stove days.")),
        L21Item(id: "c12", art: "vinyl", name: c("夜场唱片", "Late-night Record"), shop: c("武康路唱片行", "Wukang Rd Records"),
                address: c("徐汇区武康路 99 号", "99 Wukang Rd, Xuhui"), district: c("徐汇", "Xuhui"), rarity: .hidden,
                story: c("只有周五夜场才会放的那张碟。", "The record that only plays on Friday nights."),
                hint: c("周五晚上的唱片行会换一张碟", "On Friday nights the shop changes the record"))
    ]
    #else
    static let items: [L21Item] = []
    #endif
}
