import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// 季节印章 shared pieces: copy (zh from the prototype, en from `proto/i18n.js`), the enamel pin,
// the dark radial ground, the thin progress bar, the chips row and the fair-play C sheet.

enum L04SeasonCopy {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let title = c("季节印章", "Seasonal stamps")
    static let fairRules = c("公平规则", "Fair play")
    static let fairLine = c("基础印章永远免费 · 彩色版只是纪念", "Base stamps are always free · colour versions are keepsakes")
    static let rule1 = c("基础印章永远免费", "Base stamps are always free")
    static let rule1Body = c("到站点打开定位，再扫站牌上的码。不用买东西，也不用排队。", "Turn on location at the station, then scan the code on the station plate. No purchase, no queue.")
    static let rule2 = c("商家彩色版只是纪念", "Merchant colour versions are keepsakes")
    static let rule2Body = c("在合作商家消费任意一单、到店核销后解锁。它不计入集齐，也不影响奖励。", "Unlocked by any purchase redeemed in store at a partner merchant. It doesn't count toward the set and doesn't change the reward.")
    static let rule3 = c("集齐只看基础印章", "Completing a set only needs base stamps")
    static let rule3Body = c("奖励免费领取，每人限 1 份，不能交易，只能转赠好友。", "Rewards are free, one per person, can't be traded — only gifted to a friend.")
    static let loadFailed = c("印章册没有读到", "Couldn't load the stamp books")
    static let emptyTitle = c("这座城市还没有季节印章", "No seasonal stamps in this city yet")
    static let emptyBody = c("新的印章册上线时会通知你", "We'll let you know when a new book opens")
    static let notifyMe = c("开启上新提醒", "Notify me")
    static let notifyOn = c("上新时会提醒你", "We'll notify you when it opens")
    static let thisSeason = c("本季限定", "This season only")
    static let pastSeason = c("往季", "Past season")
    static let guestLine = c("登录后记录你的进度。不登录也能看所有印章。", "Sign in to track your progress. You can browse every stamp without signing in.")
    static let login = c("登录", "Log in")
    static let recent = c("最近盖到", "Recently stamped")
    static let books = c("印章册", "Stamp books")
    static let all = c("全部", "All")
    static let limited = c("限时", "Limited")
    static let always = c("常驻", "Always here")
    static let ended = c("已结束", "Ended")
    static let complete = c("已集齐", "Complete")
    static let hasHidden = c("含隐藏款", "Has a hidden stamp")
    static let endedFoot = c("已结束的册子不会再开放，你盖过的基础印章一直留在册子里。", "Ended books don't reopen. The base stamps you collected stay in your book.")
    static let stamped = c("已盖", "Stamped")
    static let notYet = c("未盖", "Not yet")
    static let hidden = c("隐藏款", "Hidden")
    static let notOfTwelve = c("不计入 12 枚", "Not one of the 12")
    static let notFound = c("还没出现", "Not found yet")
    static let cluePrefix = c("线索：", "Clue: ")
    static let goldFoot = c("金色小点：这一站有合作商家的彩色版，到店消费任意一单并核销后解锁。彩色版只是纪念，不计入集齐。", "Gold dot: this stop has a partner merchant's colour version, unlocked with any purchase redeemed in the shop. The colour version is a keepsake and doesn't count toward completing the book.")
    static let guestProgress = c("登录后记录进度", "Sign in to track progress")
    static let completeWhite = c("已集齐 12 枚 · 白卡", "All 12 collected · White card")
    static let completeGold = c("集齐 12 枚 + 隐藏款 · 金卡", "All 12 + hidden · Gold card")
    static let endedNote = c("本季奖励已停止领取，你盖过的基础印章一直留着", "This season's reward has closed. The base stamps you collected stay in the book.")
    static let claimPin = c("免费领取限量编号珐琅徽章", "Claim your free numbered enamel pin")
    static let collectPin = c("集齐 12 枚 · 限量编号珐琅徽章", "Collect all 12 · limited numbered enamel pin")
    static let ready = c("可领取", "Ready")
    static let share = c("分享", "Share")
    static let shareImage = c("分享图片", "Share image")
    static let otherStamps = c("同一册的其他印章", "Other stamps in this book")
    static let merchantColour = c("商家彩色版", "Merchant colour")
    static let merchantNote = c("彩色版只是纪念，不计入集齐。基础印章永远免费。", "Colour versions are keepsakes and don't count toward the set. Base stamps are always free.")
    static let noMerchant = c("这一站没有商家彩色版", "No merchant colour version at this station")
    static let baseOnly = c("只有基础印章", "Base stamp only")
    static let merchantHow = c("在这家店消费任意一单，到店核销后解锁彩色版", "Any purchase here, redeemed in store, unlocks the colour version")
    static let viewShop = c("看看这家店", "View shop")
    static let base = c("基础版", "Base")
    static let notUnlocked = c("未解锁", "Locked")
    static let justNow = c("刚刚", "Just now")
    static let notStamped = c("还没盖", "Not stamped yet")
    static let viewOnMap = c("在地图上看", "View on map")
    static let gotIt = c("知道了", "Got it")
    static let clue = c("线索", "Clues")
    static let whatIfFound = c("找到它会怎样", "What happens when you find it")
    static let whatIfFoundBody = c("集齐 12 枚后，奖励从白卡升级为金卡。隐藏款也是免费的。", "Once you have all 12, your reward upgrades from White to Gold. The hidden stamp is free too.")
    static let goldUpgrade = c("升级为金卡", "Upgrade to the gold card")
    static let goldUpgradeBody = c("集齐 12 枚基础印章后，加上它奖励升级为金卡。隐藏款也是免费的。", "With all 12 base stamps, this one upgrades your reward to the gold card. The hidden stamp is free too.")
    static let nobodyKnows = c("还没人告诉你它长什么样", "Nobody can tell you what it looks like yet")
    static let silhouette = c("它只在特定的时候出现，找到以前只能看到剪影", "It only appears at certain times. Until you find it, you only see its silhouette")
    static let sampleNote = c("示例数据 · 季节印章接口还没上线，仅 Debug 评审版显示", "Sample data · the seasonal stamp API isn't live yet; shown in the Debug review build only")
    static let unavailableNote = c("季节印章还没开放", "Seasonal stamps aren't open yet")
    static let retry = c("重试", "Retry")
    static let shareTitleSuffix = c("城瘾 · 季节印章", "Chein · Seasonal stamps")
    static let shareHide = c("图片不显示起点和终点附近 150 米。", "Images hide 150 m around your start and end.")
    static let brand = c("城瘾 Chein", "Chein")
    static let mapApproval = c("审图号：GS(2025)1508号", "Map approval No. GS(2025)1508")

    static func pickup(_ book: CheinCopy) -> CheinCopy { book }
    static func toGo(_ n: Int, next: CheinCopy) -> CheinCopy {
        c("还差 \(n) 枚 · 下一站 \(next.zh)", "\(n) to go · next: \(next.en)")
    }
    static func nMore(_ n: Int) -> CheinCopy {
        c("再盖 \(n) 枚，免费领限量编号珐琅徽章", "\(n) more for a free limited numbered enamel pin")
    }
    static func stops(_ city: CheinCopy, _ total: Int) -> CheinCopy {
        c("\(city.zh)老城厢 \(total) 站", "\(city.en) Old Town · \(total) stops")
    }
    static func rewardStock(_ r: L04SeasonReward) -> CheinCopy {
        c("限量 \(r.total) 枚 · 还剩 \(r.left) 枚 · 到合作商家自取", "Limited to \(r.total) · \(r.left) left · pick up at a partner shop")
    }
    static func nth(_ book: CheinCopy, _ n: Int, _ total: Int) -> CheinCopy {
        c("\(book.zh) · 第 \(n) / \(total) 枚", "\(book.en) · No. \(n) of \(total)")
    }
    static func hiddenSub(_ book: CheinCopy) -> CheinCopy {
        c("\(book.zh) · 不计入 12 枚", "\(book.en) · not one of the 12")
    }
    static func earnedHow(_ station: CheinCopy, _ people: String) -> CheinCopy {
        c("\(station.zh) · 定位 + 扫站牌码 · 免费 · 全城 \(people) 人盖到", "\(station.en) · location + plate code · free · \(people) people have it")
    }
    static func goStamp(_ station: CheinCopy) -> CheinCopy {
        c("到\(station.zh)打开定位，扫站牌上的码。免费，不用买东西。", "At \(station.en), turn on location and scan the plate code. Free, no purchase needed.")
    }
    static func goTo(_ station: CheinCopy) -> CheinCopy { c("去\(station.zh)", "Go to \(station.en)") }
    static func unlocked(_ m: CheinCopy) -> CheinCopy { c("\(m.zh) · 已解锁", "\(m.en) · unlocked") }
    static func locked(_ m: CheinCopy) -> CheinCopy { c("\(m.zh) · 未解锁", "\(m.en) · locked") }
    static func unlockedAt(_ at: CheinCopy) -> CheinCopy { c("\(at.zh) 到店核销解锁", "Unlocked in store \(at.en)") }
    static func hiddenFound(_ at: CheinCopy, _ people: String) -> CheinCopy {
        c("\(at.zh) · 全城 \(people) 人找到", "\(at.en) · \(people) people found it")
    }
    static func hiddenWhere(_ people: String) -> CheinCopy {
        c("九曲桥 · 夜里下雪时出现 · 全城 \(people) 人找到", "Zigzag Bridge · appears on snowy nights · \(people) people found it")
    }
    static func markedOnMap(_ station: CheinCopy) -> CheinCopy { c("已在地图上标出\(station.zh)", "Marked on the map: \(station.en)") }
    static func alwaysPct(_ pct: Int) -> CheinCopy { c("常驻 · \(pct)%", "Always here · \(pct)%") }
}

// MARK: - Enamel pin

/// The mini-program's enamel-pin badge art (`badge-wall/index/enamel-pin.js`, rendered into `assets/badges/*.webp`
/// by the prototype's `build-badges.js`). Lit = the pin with a drop shadow; dim = the renderer's own line-art mode.
struct L04Pin: View {
    enum Kind: Equatable {
        /// Free base stamp (silver).
        case base
        /// Merchant colour version (gold in the merchant's colours); falls back to base when the stop has none.
        case merchant
        /// Not stamped yet: line-art silhouette.
        case empty
        /// Hidden variant: "?" line art before it is found, 幻彩 pin after.
        case hidden
        case hiddenFound
        /// Book cover pin, started / not started.
        case set(started: Bool)
        /// Numbered completion pin, white or gold card.
        case reward(gold: Bool)
    }

    var number: Int = 1
    var setID: String = "winter-old"
    var hasMerchant: Bool = false
    let kind: Kind
    let size: CGFloat

    var lit: Bool {
        switch kind {
        case .empty, .hidden: return false
        case .set(let started): return started
        default: return true
        }
    }

    var path: String { L04PinArt.path(kind, number: number, setID: setID, hasMerchant: hasMerchant) }

    private var glow: Color? {
        switch kind {
        case .merchant: return L04SeasonTone.gold.opacity(0.35)
        case .hiddenFound, .reward(gold: true): return L04SeasonTone.iris.opacity(0.45)
        default: return nil
        }
    }

    var body: some View {
        CheinPicture(path, mode: .fit)
            .frame(width: size, height: size)
            .opacity(lit ? 1 : 0.55)
            .shadow(color: glow ?? .clear, radius: size * 0.14)
            .shadow(color: CheinColor.settingsGround.opacity(lit ? 0.55 : 0), radius: size * 0.1, y: size * 0.06)
            .accessibilityHidden(true)
    }
}

/// Asset paths for the pins (`assets/badges`, copied from the prototype); plain functions, no view state.
enum L04PinArt {
    static let sets = ["winter-old", "xmas-bund", "bund-arch", "suzhou-creek", "wukang", "autumn-plane"]

    static func set(_ id: String, started: Bool) -> String {
        let key = sets.contains(id) ? id : "winter-old"
        return "badges/set-\(key)\(started ? "" : "-l").webp"
    }

    static func path(_ kind: L04Pin.Kind, number: Int, setID: String, hasMerchant: Bool) -> String {
        let n = min(max(number, 1), 12)
        switch kind {
        case .base: return "badges/stamp-\(n).webp"
        case .merchant: return hasMerchant ? "badges/stamp-\(n)-m.webp" : "badges/stamp-\(n).webp"
        case .empty: return "badges/stamp-\(n)-l.webp"
        case .hidden: return "badges/hidden-l.webp"
        case .hiddenFound: return "badges/hidden.webp"
        case .set(let started): return set(setID, started: started)
        case .reward(let gold): return gold ? "badges/reward-gold.webp" : "badges/reward-white.webp"
        }
    }
}

/// Seasonal accents from the prototype (`.bp-*` styles): seal red, merchant gold, 幻彩 iris.
enum L04SeasonTone {
    static let red = Color(red: 200 / 255, green: 16 / 255, blue: 46 / 255)
    static let redText = Color(red: 255 / 255, green: 138 / 255, blue: 138 / 255)
    static let gold = Color(red: 233 / 255, green: 197 / 255, blue: 106 / 255)
    static let iris = Color(red: 160 / 255, green: 190 / 255, blue: 255 / 255)
    static let paper = Color(red: 239 / 255, green: 230 / 255, blue: 210 / 255)
    static let paperInk = Color(red: 27 / 255, green: 23 / 255, blue: 18 / 255)
    static let paperMuted = Color(red: 138 / 255, green: 111 / 255, blue: 76 / 255)
}

/// Dark radial ground of the redesigned passport pages (`.bp-season` glow over black).
struct L04SeasonGround: View {
    var body: some View {
        ZStack {
            CheinColor.settingsGround
            RadialGradient(
                colors: [L04SeasonTone.red.opacity(0.22), .clear],
                center: UnitPoint(x: 0.5, y: 0.12),
                startRadius: 0,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

/// `.bp-prog`: 8 pt thin bar, seal red, fills in from the left.
struct L04SeasonBar: View {
    let value: Double
    var tint: Color = L04SeasonTone.red
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.textPrimary.opacity(0.1))
                Capsule().fill(tint)
                    .frame(width: geo.size.width * min(max(shown ? value : 0, 0), 1))
            }
        }
        .frame(height: CheinRadius.xs)
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(.easeOut(duration: 0.9)) { shown = true } }
        }
        .accessibilityHidden(true)
    }
}

/// The chip row (`.bp-chips`): title + count, selected = white pill.
struct L04SeasonChips: View {
    struct Item: Identifiable {
        let id: String
        let title: CheinCopy
        let count: Int
    }

    let items: [Item]
    @Binding var selection: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(items) { item in
                    L04Chip(title: item.title.text(lang) + " \(item.count)", isOn: selection == item.id) {
                        withAnimation(CheinMotion.glass) { selection = item.id }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

/// Small grey section title (`.bp-h2`).
struct L04SeasonHeading: View {
    let title: CheinCopy
    var trailing: CheinCopy? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            if let trailing {
                Text(trailing.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinSpace.titleToContent + 2)
        .padding(.bottom, CheinRadius.s)
        .accessibilityAddTraits(.isHeader)
    }
}

/// `.bp-fair`: the red-tinted fair-play line that opens the rules (C sheet).
struct L04SeasonFairLine: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L04Hit(haptic: .light, action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "checkmark")
                    .font(.chein(.footnote, weight: .bold))
                Text(L04SeasonCopy.fairLine.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .l04Wrap()
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .opacity(0.6)
            }
            .foregroundStyle(L04SeasonTone.redText)
            .padding(.horizontal, CheinRadius.m - 2)
            .padding(.vertical, CheinRadius.s - 2)
            .frame(minHeight: CheinHit.minimum)
            .background(L04SeasonTone.red.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m - 2))
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// 公平规则 — C sheet (`bp-rules`).
struct L04SeasonRulesSheet: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(L04SeasonCopy.fairRules.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side + 4)
                    .accessibilityAddTraits(.isHeader)
                row(L04Pin(kind: .base, size: 40), L04SeasonCopy.rule1, L04SeasonCopy.rule1Body)
                row(L04Pin(hasMerchant: true, kind: .merchant, size: 40), L04SeasonCopy.rule2, L04SeasonCopy.rule2Body)
                row(
                    Image(systemName: "gift")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(CheinPresentationStyle.buttonFill, in: CheinRadius.continuous(CheinRadius.s)),
                    L04SeasonCopy.rule3,
                    L04SeasonCopy.rule3Body
                )
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private func row<Icon: View>(_ icon: Icon, _ title: CheinCopy, _ body: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.m - 2) {
            icon
            VStack(alignment: .leading, spacing: 3) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(body.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The Debug-only sample marker (the seasonal stamp API is not live yet).
struct L04SeasonSampleNote: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(L04SeasonCopy.sampleNote.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.warning)
            .l04Wrap(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
    }
}

/// Top bar of the seasonal pages: back, inline title, one round trailing button.
struct L04SeasonNav: View {
    let title: CheinCopy
    var trailingSymbol: String? = nil
    var trailingLabel: CheinCopy? = nil
    var trailing: (() -> Void)? = nil
    let back: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            CheinBackButton(action: back)
            Spacer(minLength: 0)
            if let trailingSymbol, let trailing {
                L04Hit(haptic: .light, action: trailing) {
                    Image(systemName: trailingSymbol)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.surface.opacity(0.72), in: Circle())
                        .contentShape(Circle())
                }
                .accessibilityLabel(Text((trailingLabel ?? title).text(lang)))
            }
        }
        .overlay {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }
}

/// Unavailable / error / empty block for the seasonal pages.
struct L04SeasonStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap(.center)
            }
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), action: action)
                    .frame(maxWidth: 220)
                    .padding(.top, CheinRadius.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.sectionTop)
        .padding(.vertical, CheinSpace.sectionTop + 10)
    }
}

/// Skeleton (`.bp-sk`): a big round hero and a grid of round pins, pulsing.
struct L04SeasonSkeleton: View {
    var cells = 6
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 22) {
            Circle().fill(CheinColor.textPrimary.opacity(0.06)).frame(width: 170, height: 170)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 3), spacing: 22) {
                ForEach(0..<cells, id: \.self) { _ in
                    Circle().fill(CheinColor.textPrimary.opacity(0.06)).aspectRatio(1, contentMode: .fit)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinRadius.s)
        .opacity(dim ? 0.45 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityHidden(true)
    }
}
