import CheinAssets
import CheinDesign
import Combine
import SwiftUI

/// 首页 — `proto/pages/core/roots.js` (home) with the embedded `home-feed` from
/// `proto/pages/home-search/feed.js`, the city sheet from `home-search/zz-citysheet.js`, and the
/// English rules in `core/zz-en.js` (`.hm i` eyebrows are hidden in English).
struct HomePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(L01HomeCity.storageKey) private var cityKey = L01HomeCity.fallback
    @State private var citySheet = false
    @State private var taps = 0
    @State private var retries = 0

    private var showsFeed: Bool { state != "loading" && state != "error" }

    var body: some View {
        ScrollViewReader { proxy in
            L01Scroll {
                VStack(spacing: 0) {
                    hero
                    feedWrap(proxy)
                }
            }
        }
        .overlay(alignment: .top) { topEdge }
        .onPreferenceChange(L01FeedKey.self) { session.noteFeed($0) }
        .sheet(isPresented: $citySheet) {
            L01HomeCitySheet(isPresented: $citySheet)
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: retries)
    }

    // MARK: hero (.home-hero / .home-c)

    private var hero: some View {
        ZStack(alignment: .top) {
            Color.clear
                .containerRelativeFrame(.vertical)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                header
                Text(verbatim: "CHEIN")
                    .font(.chein(.largeTitle, weight: .bold).width(.condensed))
                    .tracking(1)
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, L01HomeMetric.heroSide)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel(Text(verbatim: "Chein"))
                heroBody
            }
            .padding(.horizontal, L01HomeMetric.heroSide)
            .padding(.top, CheinSpace.cardGap / 2)
            .padding(.bottom, CheinSpace.rowHeight * 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background {
            L01HomeHeroArt().ignoresSafeArea(edges: .top)
        }
    }

    private var header: some View {
        HStack(spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs + 2) {
                L01HomeLogo()
                    .fill(CheinColor.textPrimary, style: FillStyle(eoFill: true))
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)
                Button {
                    taps += 1
                    citySheet = true
                } label: {
                    HStack(spacing: CheinRadius.xs / 2) {
                        Image(systemName: "mappin")
                            .font(.chein(.caption, weight: .semibold))
                        Text(L01HomeCity.short(cityKey, lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: L01HomeMetric.chipHeight)
                    .background(.ultraThinMaterial, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "切换城市：\(cityKey)", en: "Switch city: \(L01HomeCity.short(cityKey, .en))").text(lang)))
            }
            Spacer(minLength: CheinSpace.side)
            Button {
                taps += 1
                session.open(state == "signed-out" ? "login" : "me")
            } label: {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.largeTitle))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(CheinColor.surface, in: Circle())
                    .overlay(Circle().stroke(CheinColor.textTertiary, lineWidth: 2))
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L01PressStyle(scale: 0.9))
            .accessibilityLabel(Text(CheinCopy(zh: "我的", en: "Profile").text(lang)))
        }
    }

    @ViewBuilder
    private var heroBody: some View {
        if state == "loading" {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                ForEach(0..<5, id: \.self) { i in
                    L01HomeShimmer(delay: Double(i) * 0.08)
                        .frame(height: 30)
                        .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                            (width - L01HomeMetric.heroSide * 2) * 0.6
                        }
                }
            }
            .padding(.top, CheinSpace.side + 4)
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载首页", en: "Loading home").text(lang)))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if state == "error" {
                    L01HomeNotice(
                        text: CheinCopy(zh: "首页内容加载失败", en: "Couldn't load home content"),
                        symbol: "exclamationmark.triangle.fill",
                        tone: CheinColor.destructive,
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        retries += 1
                        session.setState("home", "normal")
                    }
                    .padding(.vertical, CheinSpace.side + 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                ForEach(Array(L01Fixtures.homeMenu.enumerated()), id: \.offset) { index, item in
                    menuItem(item.title, item.eyebrow, big: false, index: index) { session.open(item.page) }
                }
                if state != "error" {
                    Color.clear.frame(height: 6).accessibilityHidden(true)
                    menuItem(CheinCopy(zh: "开始探索", en: "Start exploring"), "START EXPLORING", big: true, index: 5) {
                        session.open("roam")
                    }
                    if state == "signed-out" {
                        menuItem(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"), "SIGN IN", big: true, index: 6) {
                            session.open("login")
                        }
                    } else {
                        menuItem(CheinCopy(zh: "我的票夹", en: "My tickets"), "MY TICKETS", big: true, index: 6) {
                            session.open("ticket-wallet")
                        }
                    }
                }
            }
        }
    }

    /// `.hm`: zh title + condensed English eyebrow on one baseline; `.hm.big` stacks them.
    private func menuItem(_ title: CheinCopy, _ eyebrow: String, big: Bool, index: Int, action: @escaping () -> Void) -> some View {
        Button {
            taps += 1
            action()
        } label: {
            Group {
                if big {
                    VStack(alignment: .leading, spacing: 2) {
                        menuTitle(title, big: true)
                        menuEyebrow(eyebrow)
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs + 2) {
                        menuTitle(title, big: false)
                        menuEyebrow(eyebrow)
                    }
                }
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01HomeFadeStyle())
        .padding(.top, big ? CheinSpace.titleToContent - CheinRadius.xs : 0)
        .padding(.bottom, CheinRadius.xs)
        .modifier(L01HomeRise(index: index))
        .accessibilityLabel(Text(title.text(lang)))
    }

    private func menuTitle(_ title: CheinCopy, big: Bool) -> some View {
        L01Text(title)
            .font(.chein(big ? .title1 : .title2, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.leading)
    }

    @ViewBuilder
    private func menuEyebrow(_ eyebrow: String) -> some View {
        if lang == .zh {
            Text(verbatim: eyebrow)
                .font(.chein(.subhead, weight: .semibold).width(.condensed))
                .tracking(0.6)
                .foregroundStyle(CheinColor.textPrimary.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }

    // MARK: feed (.home-feedwrap)

    private func feedWrap(_ proxy: ScrollViewProxy) -> some View {
        Group {
            if showsFeed {
                L01HomeFeed { target in
                    taps += 1
                    if reduceMotion {
                        proxy.scrollTo(target, anchor: .top)
                    } else {
                        withAnimation(CheinMotion.push) { proxy.scrollTo(target, anchor: .top) }
                    }
                }
            } else {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.4 }
                    .accessibilityHidden(true)
            }
        }
        .background(CheinColor.settingsGround)
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: L01FeedKey.self, value: geo.frame(in: .named("l01scroll")).minY)
            }
        }
    }

    /// `.home-top`: the scroll edge (progressive blur + tint) that appears once the hero scrolls.
    private var topEdge: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(CheinColor.ground.opacity(0.45))
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: CheinColor.ground, location: 0),
                        .init(color: CheinColor.ground, location: 0.4),
                        .init(color: CheinColor.ground.opacity(0), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(height: CheinSpace.rowHeight)
            .ignoresSafeArea(edges: .top)
            .opacity(session.contentScrolled ? 1 : 0)
            .animation(CheinMotion.glass, value: session.contentScrolled)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - shared metrics

enum L01HomeMetric {
    /// `.home-c` and `.home-search-head` side inset (22 pt).
    static let heroSide: CGFloat = CheinSpace.side + CheinRadius.xs * 0.75
    /// `.home-city` / glass chip visual height (34 pt) inside a 44 pt hit area.
    static let chipHeight: CGFloat = CheinHit.minimum - CheinRadius.xs - 2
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
        "广州市": "Guangzhou", "深圳市": "Shenzhen", "苏州市": "Suzhou"
    ]

    static func short(_ key: String, _ lang: CheinLang) -> String {
        if lang == .en { return english[key] ?? key }
        return key.hasSuffix("市") ? String(key.dropLast()) : key
    }

    static func full(_ key: String, _ lang: CheinLang) -> String {
        lang == .en ? (english[key] ?? key) : key
    }
}

/// Small bottom sheet: current location, recent and hot cities, then 全部城市 for the full A–Z page.
struct L01HomeCitySheet: View {
    @Binding var isPresented: Bool
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @AppStorage(L01HomeCity.storageKey) private var cityKey = L01HomeCity.fallback
    @AppStorage(L01HomeCity.recentKey) private var recentRaw = L01HomeCity.recentFallback
    @State private var picks = 0

    private var recent: [String] {
        Array(recentRaw.split(separator: ",").map(String.init).filter { $0 != cityKey }.prefix(3))
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs + 2), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    L01Text(CheinCopy(zh: "切换城市", en: "Switch city"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    HStack {
                        CheinGlassClose { isPresented = false }
                        Spacer(minLength: 0)
                    }
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.bottom, CheinSpace.side)
                Button { pick(L01HomeCity.fallback) } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "location.fill")
                            .font(.chein(.body, weight: .semibold))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L01HomeCity.full(L01HomeCity.fallback, lang))
                                .font(.chein(.subhead, weight: .semibold))
                            L01Text(CheinCopy(zh: "当前定位", en: "Current location"))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        Spacer(minLength: 0)
                        if cityKey == L01HomeCity.fallback {
                            Image(systemName: "checkmark")
                                .font(.chein(.body, weight: .semibold))
                        }
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L01PressStyle(scale: 0.98))
                if !recent.isEmpty {
                    heading(CheinCopy(zh: "最近访问", en: "Recent"))
                    grid(recent)
                }
                heading(CheinCopy(zh: "热门城市", en: "Popular cities"))
                grid(L01HomeCity.hot)
                L01Button(title: CheinCopy(zh: "全部城市", en: "All cities"), kind: .secondary, haptic: .light) {
                    isPresented = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.sheetTravel) {
                        session.open("city-picker")
                    }
                }
                .padding(.top, CheinSpace.side + 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(.ultraThinMaterial)
        .cheinHaptic(.selection, trigger: picks)
    }

    private func heading(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.top, CheinSpace.side + 2)
            .padding(.bottom, CheinRadius.xs + 2)
            .padding(.horizontal, 2)
    }

    private func grid(_ keys: [String]) -> some View {
        LazyVGrid(columns: columns, spacing: CheinRadius.xs + 2) {
            ForEach(keys, id: \.self) { key in
                let on = key == cityKey
                Button { pick(key) } label: {
                    Text(L01HomeCity.short(key, lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private func pick(_ key: String) {
        picks += 1
        var list = recentRaw.split(separator: ",").map(String.init).filter { $0 != key }
        list.insert(key, at: 0)
        recentRaw = list.prefix(4).joined(separator: ",")
        cityKey = key
        isPresented = false
        session.toast(CheinCopy(zh: "已切换到" + L01HomeCity.short(key, .zh), en: "Switched to " + L01HomeCity.short(key, .en)))
    }
}

// MARK: - shared pieces (also used by 漫游)

/// `.banner` (orange) / `.banner.err` (red): icon, wrapping text, text action on the right.
struct L01HomeNotice: View {
    let text: CheinCopy
    var symbol: String = "exclamationmark.triangle.fill"
    var tone: Color = CheinColor.warning
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .accessibilityHidden(true)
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

/// Stand-in for a cover photo: a dusk-city wash built from the palette, varied by `seed`.
struct L01HomePhoto: View {
    let seed: Int

    /// The prototype's photo set (`proto/assets`), picked by seed like the prototype's fixtures.
    static let photos = ["fe-night.jpg", "shanghai-slice.jpg", "city-camera.jpg", "flavor-tour.jpg", "treasure-hunter.jpg", "heat-escape.jpg", "midlife-day.jpg", "club_apply_hero.jpg"]

    var body: some View {
        CheinPicture(Self.photos[abs(seed) % Self.photos.count])
    }

    private var gradientFallback: some View {
        let tones = [CheinColor.accent, CheinColor.sealInk, CheinColor.warning, CheinColor.success]
        let a = tones[abs(seed) % tones.count]
        let b = tones[(abs(seed) + 1 + abs(seed) / 4) % tones.count]
        let x = 0.2 + 0.15 * Double(abs(seed) % 5)
        return ZStack {
            CheinColor.surface
            LinearGradient(
                colors: [a.opacity(0.55), CheinColor.ground.opacity(0.25), b.opacity(0.4)],
                startPoint: seed.isMultiple(of: 2) ? .topLeading : .topTrailing,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [b.opacity(0.5), b.opacity(0)],
                center: UnitPoint(x: x, y: 0.32),
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 4
            )
            RadialGradient(
                colors: [CheinColor.textPrimary.opacity(0.16), CheinColor.textPrimary.opacity(0)],
                center: UnitPoint(x: 1 - x, y: 0.7),
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 2
            )
        }
        .accessibilityHidden(true)
    }
}

/// `.home-bg` (home-bg.jpg, saturate 1.1) under its 55% → 25% → 65% black wash.
private struct L01HomeHeroArt: View {
    var body: some View {
        ZStack {
            CheinPicture("home-bg.jpg")
            LinearGradient(
                stops: [
                    .init(color: CheinColor.settingsGround.opacity(0.55), location: 0),
                    .init(color: CheinColor.settingsGround.opacity(0.25), location: 0.45),
                    .init(color: CheinColor.settingsGround.opacity(0.65), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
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
