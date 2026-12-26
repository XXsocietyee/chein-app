import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - shared metrics

enum L01HomeMetric {
    /// .screen.with-tab reserves the dock, .home-c pads the menu, and .home-search-ovw overlaps the art.
    static let tabReserve: CGFloat = 190
    static let heroBottom: CGFloat = 150
    static let feedOverlap: CGFloat = 106
    /// `.home-c` and `.home-search-head` side inset (22 pt).
    static let heroSide: CGFloat = CheinSpace.side + CheinRadius.xs * 0.75
    /// `.home-city` / glass chip visual height (34 pt) inside a 44 pt hit area.
    static let chipHeight: CGFloat = CheinHit.minimum - CheinRadius.xs - 2
    /// `.hm` row pitch: 24 px × 1.15 line + 12 px collapsed margin.
    static let rowPitch: CGFloat = 40
    /// Space above / below the text inside a 40 pt `.hm` row.
    static let rowInset: CGFloat = 6
}

// MARK: - city sheet (zz-citysheet.js)

enum L01HomeCity {
    static let storageKey = "l01.home.city"
    static let recentKey = "l01.home.recent"
    static let fallback = "上海市"
    static let recentFallback = "杭州市,苏州市"
    static let hot = ["上海市", "北京市", "杭州市", "成都市", "广州市", "深圳市"]
    private static let english: [String: String] = [
        "上海市": "Shanghai", "北京市": "Beijing", "杭州市": "Hangzhou", "成都市": "Chengdu",
        "广州市": "Guangzhou", "深圳市": "Shenzhen", "苏州市": "Suzhou",
        "重庆市": "Chongqing", "武汉市": "Wuhan", "西安市": "Xi’an", "南京市": "Nanjing",
        "天津市": "Tianjin", "长沙市": "Changsha", "郑州市": "Zhengzhou", "青岛市": "Qingdao",
        "厦门市": "Xiamen", "昆明市": "Kunming", "沈阳市": "Shenyang", "济南市": "Jinan", "合肥市": "Hefei"
    ]

    /// zh 选择城市 / en Choose a city: the home bar while no city is chosen or located.
    static let choose = CheinCopy(zh: "选择城市", en: "Choose a city")

    /// The same in the bar's button: "Choose a city" is wider than the button on a 375 pt screen and was cut. VoiceOver
    /// and the large preview keep the whole words.
    static let chooseShort = CheinCopy(zh: "选择城市", en: "City")

    /// The stored city in its full form (宁波 → 宁波市), or nil when nothing was stored: no city is invented.
    static func chosen(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        return name.hasSuffix("市") ? name : name + "市"
    }

    static func selected(_ raw: String) -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return fallback }
        return name.hasSuffix("市") ? name : name + "市"
    }

    static func short(_ key: String, _ lang: CheinLang) -> String {
        if lang == .en { return english[key] ?? key }
        return key.hasSuffix("市") ? String(key.dropLast()) : key
    }

    static func full(_ key: String, _ lang: CheinLang) -> String {
        lang == .en ? (english[key] ?? key) : key
    }
}

/// Small bottom sheet (`P.sheets.citySheet`, `fit: true`): Close leading and 切换城市 in the middle of the bar, current
/// location, recent and hot cities, then 全部城市 for the full A–Z page. As tall as its content (`cheinSheetBody`).
struct L01HomeCitySheet: View {
    @Environment(\.cheinLoginHost) private var loginHost
    @Binding var isPresented: Bool
    /// The located city (permission given already); shown as 当前定位 while the player has not chosen one.
    var located: String? = nil
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(L01HomeCity.storageKey) private var previewCity = L01HomeCity.fallback
    @AppStorage("homeIndex.manualCity") private var manualCity = ""
    /// Live: only a city the player chose (nil when none); the review host keeps its sample city.
    private var cityKey: String? { loginHost.isPreview ? previewCity : L01HomeCity.chosen(manualCity) }
    /// The first row: the review host's sample location, else the chosen city, else the located one. nil: no row.
    private var current: (key: String, located: Bool)? {
        if loginHost.isPreview { return (key: L01HomeCity.fallback, located: true) }
        if let cityKey { return (key: cityKey, located: false) }
        guard let place = located.flatMap(L01HomeCity.chosen) else { return nil }
        return (key: place, located: true)
    }
    @AppStorage(L01HomeCity.recentKey) private var recentRaw = L01HomeCity.recentFallback
    // Live recents are only cities the player really chose (written by `pick`); none means no 最近访问 section.
    @State private var picks = 0

    @AppStorage("homeIndex.recentCities") private var manualRecent = ""
    private var recent: [String] {
        Array((loginHost.isPreview ? recentRaw : manualRecent).split(separator: ",").map(String.init).filter { $0 != cityKey }.prefix(3))
    }

    /// `.cs-row`: three names in a row; fewer with large text, so a name never breaks inside a word.
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : (typeSize >= .xLarge ? 2 : 3)
        return Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs + 2), count: count)
    }

    var body: some View {
        CheinSheetRoot {
            cities
                .cheinSheetBody()
                .cheinSheetBar(CheinCopy(zh: "切换城市", en: "Switch city").text(lang)) { isPresented = false }
        }
        .cheinHaptic(.selection, trigger: picks)
    }

    private var cities: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let current {
                let chosen = cityKey == current.key || (!loginHost.isPreview && cityKey == nil)
                Button { pick(current.key) } label: {
                    HStack(spacing: CheinRadius.s) {
                        if current.located {
                            Image(systemName: "location.fill")
                                .font(.chein(.body, weight: .semibold))
                        } else {
                            L01APin(style: .body)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L01HomeCity.full(current.key, lang))
                                .font(.chein(.subhead, weight: .semibold))
                            L01Text(current.located ? CheinCopy(zh: "当前定位", en: "Current location") : CheinCopy(zh: "当前城市", en: "Selected city"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        Spacer(minLength: 0)
                        if chosen {
                            Image(systemName: "checkmark")
                                .font(.chein(.body, weight: .semibold))
                                .accessibilityHidden(true)
                        }
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.s + 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L01PressStyle(scale: 0.98))
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
            if !recent.isEmpty {
                heading(CheinCopy(zh: "最近访问", en: "Recent"))
                grid(recent)
                    .padding(.bottom, -Self.chipSlack)
            }
            heading(CheinCopy(zh: "热门城市", en: "Popular cities"))
            grid(L01HomeCity.hot)
            L01Button(title: CheinCopy(zh: "全部城市", en: "All cities"), kind: .secondary, haptic: .light) {
                isPresented = false
                DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                    session.open("city-picker")
                }
            }
            .padding(.top, CheinSpace.side + 2 - Self.chipSlack)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinRadius.s + 2)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    /// `.cs-chip` renders 36 pt high, 10 pt apart; the touch target is 44, so 4 pt of it lies above and below the capsule.
    private static let chipHeight: CGFloat = 36
    private static let chipSlack: CGFloat = 4

    private func heading(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs + 2 - Self.chipSlack)
            .padding(.horizontal, 2)
    }

    private func grid(_ keys: [String]) -> some View {
        LazyVGrid(columns: columns, spacing: CheinRadius.xs + 2 - 2 * Self.chipSlack) {
            ForEach(keys, id: \.self) { key in
                let on = key == cityKey
                Button { pick(key) } label: {
                    Text(L01HomeCity.short(key, lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(maxWidth: .infinity, minHeight: Self.chipHeight)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private func pick(_ key: String) {
        picks += 1
        var list = (loginHost.isPreview ? recentRaw : manualRecent).split(separator: ",").map(String.init).filter { $0 != key }
        list.insert(key, at: 0)
        let saved = list.prefix(4).joined(separator: ",")
        if loginHost.isPreview {
            recentRaw = saved
            previewCity = key
        } else {
            manualRecent = saved
            manualCity = L01HomeCity.short(key, .zh)
        }
        isPresented = false
        session.toast(CheinCopy(zh: "已切换到" + L01HomeCity.short(key, .zh), en: "Switched to " + L01HomeCity.short(key, .en)))
    }
}

// MARK: - shared pieces (also used by 漫游)

/// `.banner` (orange) / `.banner.err` (red): an icon if it has one, wrapping text, text action on the right.
struct L01HomeNotice: View {
    let text: CheinCopy
    var symbol: String? = "exclamationmark.triangle.fill"
    var tone: Color = CheinColor.warning
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.footnote, weight: .semibold))
                    .accessibilityHidden(true)
            }
            L01Text(text)
                .font(.chein(.footnote))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
            }
        }
        .foregroundStyle(tone)
        .padding(.leading, CheinRadius.s + 2)
        .padding(.trailing, CheinRadius.xs / 2)
        .frame(minHeight: CheinHit.minimum)
        .background(tone.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

/// `:active{opacity:.6}` press feedback used by `.hm` rows and text links.
struct L01HomeFadeStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Staggered rise for lists (`home-search-rise`, `§rise`): fades up once, 50 ms apart, capped at 5.
struct L01HomeRise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.push.delay(Double(min(index, 5)) * 0.05)) { shown = true }
            }
    }
}

/// `.sk` skeleton bar with the shimmer sweep.
struct L01HomeShimmer: View {
    var delay: Double = 0
    var radius: CGFloat = CheinRadius.s
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate + delay
            let phase = (sin(t * 2 * .pi / 1.2) + 1) / 2
            CheinRadius.continuous(radius)
                .fill(CheinColor.textPrimary.opacity(0.05 + 0.06 * phase))
        }
        .accessibilityHidden(true)
    }
}

/// A cover photo (`<img class="fill">` / `background-image:url(...)`): the item's own prototype picture,
/// aspect-filled and clipped.
struct L01HomePhoto: View {
    let path: String

    init(_ path: String) {
        self.path = path
    }

    var body: some View {
        CheinPicture(path)
    }
}

/// The 城瘾 hexagon mark with its C cut out (`P.icon('logo')`); fill with `eoFill`.
struct L01HomeLogo: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        path.move(to: p(12, 1.5))
        path.addLine(to: p(21, 6.8))
        path.addLine(to: p(21, 17.2))
        path.addLine(to: p(12, 22.5))
        path.addLine(to: p(3, 17.2))
        path.addLine(to: p(3, 6.8))
        path.closeSubpath()
        let center = p(12, 12)
        path.move(to: p(12, 6.4))
        path.addArc(center: center, radius: 5.6 * s, startAngle: .degrees(-90), endAngle: .degrees(18.8), clockwise: true)
        path.addLine(to: p(14.1, 13.8))
        path.addArc(center: center, radius: 2.7 * s, startAngle: .degrees(40.6), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}
