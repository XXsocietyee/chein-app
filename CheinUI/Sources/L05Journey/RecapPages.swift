import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// game-recap (本局回顾: six story pages, direction A 朱印) and crew-diary (本周城市日记: Retro weekly album + Pikmin
// Bloom weekday bar) — proto bets-passport/recaps.js.
//
// Data source: no recap-story or weekly-diary route exists in the app's data layer (`L05JourneyData` serves
// promo, Christmas, badges, stamps and objects only), and owner decision 58 says not to start the weekly crew diary.
// Live sessions therefore render `CheinUnavailable`; the samples here are Debug-only and shown only while
// `CheinData.showsSample(page)` allows (previews, CheinHost).
//
// Native behaviour: the story is a system paged `TabView` the player drives (swipe, or tap the left / right third);
// the prototype's 5-second auto-advance is not carried over — no timed carousel the user can't grab (UI standard §3).

enum L05Recap {
    static func samples(_ page: String) -> Bool { CheinData.showsSample(page) }

    static let photos = [
        "fe-night.jpg", "gameplay/xm-sh-rockbund.jpg", "shanghai-slice.jpg", "gameplay/xm-sh.jpg", "flavor-tour.jpg",
        "city-camera.jpg", "gameplay/xm-sh-peninsula.jpg", "midlife-day.jpg", "treasure-hunter.jpg"
    ]

    /// 外白渡桥 … 乍浦路桥: name, seal glyph, time.
    static let stations: [(String, String, String)] = [
        ("外白渡桥", "渡", "19:32"), ("礼查饭店", "礼", "19:44"), ("上海大厦", "厦", "19:58"),
        ("邮政大楼", "邮", "20:15"), ("四行仓库", "仓", "20:31"), ("乍浦路桥", "乍", "20:46")
    ]

    static let tilts: [Double] = [-6, 4, -3, 7, -4, 5]

    /// The route in the prototype's 400 × 300 box, and the six stops on it.
    static let route: [CGPoint] = [
        CGPoint(x: 40, y: 250), CGPoint(x: 70, y: 214), CGPoint(x: 96, y: 196), CGPoint(x: 120, y: 160), CGPoint(x: 150, y: 150),
        CGPoint(x: 182, y: 128), CGPoint(x: 210, y: 132), CGPoint(x: 238, y: 104), CGPoint(x: 262, y: 96), CGPoint(x: 292, y: 120),
        CGPoint(x: 318, y: 112), CGPoint(x: 340, y: 84), CGPoint(x: 362, y: 60)
    ]
    static let stops: [CGPoint] = [
        CGPoint(x: 70, y: 214), CGPoint(x: 120, y: 160), CGPoint(x: 182, y: 128), CGPoint(x: 238, y: 104), CGPoint(x: 292, y: 120), CGPoint(x: 362, y: 60)
    ]

    static let bookGlyphs = ["园", "庙", "门", "文", "渡", "铺", "浜", "南", "阁", "香", "弄", "书"]

    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    static func badge(_ name: String) -> UIImage? {
        if let hit = cache.object(forKey: name as NSString) { return hit }
        guard let url = Bundle.module.url(forResource: name, withExtension: "webp", subdirectory: "RecapBadges")
            ?? Bundle.module.url(forResource: name, withExtension: "webp"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
    #endif
}

/// The enamel-pin badge for one of the recap's stamps (bundled art), falling back to the ink seal.
struct L05RecapBadge: View {
    let file: String
    let glyph: String
    let size: CGFloat

    var body: some View {
        Group {
            #if canImport(UIKit)
            if let image = L05Recap.badge(file) {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                CheinSeal(glyph, size: size * 0.8)
            }
            #else
            CheinSeal(glyph, size: size * 0.8)
            #endif
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.35), radius: size * 0.06, y: size * 0.04)
        .accessibilityHidden(true)
    }
}

/// Places each subview centred on a point of a fixed design box, scaled to the proposed width (no GeometryReader).
struct L05BoxLayout: Layout {
    let box: CGSize
    let points: [CGPoint]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? box.width
        return CGSize(width: width, height: width * box.height / box.width)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let scale = bounds.width / box.width
        for (index, subview) in subviews.enumerated() where points.indices.contains(index) {
            let point = CGPoint(x: bounds.minX + points[index].x * scale, y: bounds.minY + points[index].y * scale)
            subview.place(at: point, anchor: .center, proposal: .unspecified)
        }
    }
}

/// The walked route as a line in the design box.
struct L05RouteShape: Shape {
    let box: CGSize
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / box.width
        var path = Path()
        for (index, point) in points.enumerated() {
            let mapped = CGPoint(x: rect.minX + point.x * scale, y: rect.minY + point.y * scale)
            if index == 0 { path.move(to: mapped) } else { path.addLine(to: mapped) }
        }
        return path
    }
}

// MARK: - game-recap

struct GameRecapPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private static let order = ["normal", "stations", "stamps", "photos", "numbers", "persona"]

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L05Recap.samples("game-recap") }

    private var page: Binding<Int> {
        Binding(
            get: { Self.order.firstIndex(of: state) ?? 0 },
            set: { state = Self.order[max(0, min(Self.order.count - 1, $0))] }
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            if samples {
                TabView(selection: page) {
                    ForEach(Self.order.indices, id: \.self) { index in
                        slide(index)
                            .tag(index)
                    }
                }
                .modifier(L05PagedStyle())
                .ignoresSafeArea(edges: .bottom)
                VStack(spacing: 12) {
                    bars
                    topBar
                }
                .padding(.top, 6)
            } else {
                VStack {
                    Spacer().frame(height: 80)
                    CheinUnavailable()
                    Spacer()
                }
            }
        }
        .preferredColorScheme(.dark)
        .cheinHaptic(.selection, trigger: state)
    }

    private var bars: some View {
        HStack(spacing: 4) {
            ForEach(Self.order.indices, id: \.self) { index in
                Capsule()
                    .fill(CheinColor.textPrimary.opacity(index <= page.wrappedValue ? 1 : 0.22))
                    .frame(height: 3)
            }
        }
        .padding(.horizontal, 12)
        .accessibilityElement()
        .accessibilityLabel(Text(t("第 \(page.wrappedValue + 1) / \(Self.order.count) 页", "Page \(page.wrappedValue + 1) of \(Self.order.count)")))
    }

    /// Close is the cover's own glass button (leading); title centred, share trailing.
    private var topBar: some View {
        HStack {
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Spacer()
            Text(t("本局回顾", "Game recap")).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            Spacer()
            L05RecapShare(title: t("外滩夜行计划", "Bund Night Walk"), subtitle: t("本局回顾", "Game recap"))
        }
        .padding(.horizontal, 12)
    }

    @ViewBuilder private func slide(_ index: Int) -> some View {
        ZStack {
            switch index {
            case 0: mapSlide
            case 1: stationsSlide
            case 2: stampsSlide
            case 3: photosSlide
            case 4: numbersSlide
            default: personaSlide
            }
            // Tap the left / right third to go back / on (the middle is the slide's own content).
            HStack(spacing: 0) {
                Button { page.wrappedValue -= 1 } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .frame(maxWidth: 90)
                    .accessibilityLabel(Text(t("上一页", "Previous")))
                    .disabled(index == 0)
                Spacer()
                Button { page.wrappedValue += 1 } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .frame(maxWidth: 90)
                    .accessibilityLabel(Text(t("下一页", "Next")))
                    .disabled(index == Self.order.count - 1)
            }
            .padding(.top, 120)
            .padding(.bottom, 200)
        }
    }

    private func kicker(_ text: String) -> some View {
        Text(text).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.accent)
    }

    private func moment(_ text: String) -> some View {
        Text(text)
            .font(.cheinSerif(34, relativeTo: .largeTitle))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.top, 6)
            .l05RecapWrap()
            .accessibilityAddTraits(.isHeader)
    }

    private func slideFrame<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 20)
            .padding(.top, 104)
            .padding(.bottom, 36)
    }

    private func stats(_ items: [(String, String, String)]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(items[index].0).font(.cheinSealNumber(size: 32)).foregroundStyle(CheinColor.textPrimary)
                        if !items[index].1.isEmpty {
                            Text(items[index].1).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    Text(items[index].2).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, 20)
    }

    private var mapSlide: some View {
        ZStack(alignment: .bottomTrailing) {
            CheinPicture("gameplay/map-9914601-dark.jpg")
                .opacity(0.42)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: CheinColor.ground, location: 0), .init(color: CheinColor.ground.opacity(0), location: 0.32),
                        .init(color: CheinColor.ground.opacity(0), location: 0.52), .init(color: CheinColor.ground, location: 0.8)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea()
            slideFrame {
                kicker(t("完成 · 12月18日", "Finished · Dec 18"))
                moment(t("外滩夜行计划", "Bund Night Walk"))
                ZStack {
                    L05RouteShape(box: CGSize(width: 400, height: 300), points: L05Recap.route)
                        .stroke(CheinColor.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    L05BoxLayout(box: CGSize(width: 400, height: 300), points: L05Recap.stops) {
                        ForEach(L05Recap.stations.indices, id: \.self) { index in
                            CheinSeal(L05Recap.stations[index].1, size: 26, rotation: L05Recap.tilts[index])
                        }
                    }
                }
                .aspectRatio(4 / 3, contentMode: .fit)
                .padding(.horizontal, -10)
                .padding(.top, 18)
                .accessibilityElement()
                .accessibilityLabel(Text(t("路线：6 站", "Route: 6 stops")))
                stats([("3.2", t("公里", "km"), t("距离", "Distance")), ("1:14", "", t("用时", "Time")), ("6/6", "", t("站点", "Stops"))])
            }
            if lang == .zh {
                Text(verbatim: "审图号：GS(2025)1508号")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.5))
                    .padding(14)
            }
        }
    }

    private var stationsSlide: some View {
        slideFrame {
            kicker(t("站点", "Stops"))
            moment(t("6 站，一站没落下", "Six stops, none missed"))
            VStack(spacing: 0) {
                ForEach(L05Recap.stations.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 58) }
                    HStack(spacing: 14) {
                        CheinSeal(L05Recap.stations[index].1, size: 30)
                        Text(L05Recap.stations[index].0).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(L05Recap.stations[index].2).font(.chein(.subhead)).monospacedDigit().foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.top, 24)
        }
    }

    private var stampsSlide: some View {
        slideFrame {
            kicker(t("印章", "Stamps"))
            moment(t("这一局盖了 3 枚", "Three stamps this game"))
            HStack(spacing: 12) {
                L05RecapBadge(file: "stamp-5", glyph: "渡", size: 104)
                L05RecapBadge(file: "stamp-6", glyph: "铺", size: 104)
                L05RecapBadge(file: "stamp-1-m", glyph: "园", size: 104)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 44)
            .padding(.bottom, 30)
            Button { openStampBook() } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(t("冬季·老城", "Winter · Old Town")).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        Spacer()
                        Text(t("9 / 12 · 还差 3 枚", "9 / 12 · 3 to go")).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                    }
                    HStack(spacing: 5) {
                        ForEach(L05Recap.bookGlyphs.indices, id: \.self) { index in
                            CheinSeal(L05Recap.bookGlyphs[index], size: 18, off: index >= 9)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.cheinCard)
            .accessibilityElement(children: .combine)
        }
    }

    private var photosSlide: some View {
        slideFrame {
            kicker(t("照片", "Photos"))
            moment(t("4 个瞬间", "4 moments"))
            HStack(alignment: .top, spacing: 8) {
                VStack(spacing: 8) {
                    photo(L05Recap.photos[0])
                    photo(L05Recap.photos[2])
                }
                VStack(spacing: 8) {
                    photo(L05Recap.photos[1])
                    photo(L05Recap.photos[3])
                }
                .padding(.top, 28)
            }
            .padding(.top, 22)
        }
    }

    private func photo(_ path: String) -> some View {
        CheinPicture(path)
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var numbersSlide: some View {
        slideFrame {
            kicker(t("数据", "Numbers"))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "3.2").font(.cheinSealNumber(size: 104)).foregroundStyle(CheinColor.textPrimary).minimumScaleFactor(0.5).lineLimit(1)
                Text(t("公里", "km")).font(.chein(.title1, weight: .bold)).foregroundStyle(CheinColor.textSecondary)
            }
            .padding(.top, 20)
            .accessibilityElement(children: .combine)
            stats([("1:14", "", t("用时", "Time")), ("-9", t("分钟", "min"), t("比平均快", "faster than average")), ("+0.8", "%", t("迷雾散开", "fog lifted"))])
            Text(t("上海已点亮 12.4%", "Shanghai 12.4% lit")).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).padding(.top, 10)
        }
    }

    private var personaSlide: some View {
        slideFrame {
            HStack(spacing: 6) {
                ForEach(L05Recap.stations.indices, id: \.self) { index in
                    CheinSeal(L05Recap.stations[index].1, size: 40, rotation: L05Recap.tilts[index])
                }
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(CheinColor.d20Light)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(verbatim: "18")
                            .font(.cheinSeal(size: 20))
                            .foregroundStyle(CheinColor.d20Ink)
                    }
                    .rotationEffect(.degrees(-8))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 30)
            .accessibilityElement()
            .accessibilityLabel(Text(t("6 站全部盖印 · 12月18日", "All 6 stops stamped · Dec 18")))
            kicker(t("你的城市人格", "Your city persona")).padding(.top, 40)
            moment(t("弄堂考古家", "Lane archaeologist"))
            Text(t("6 站里 4 站绕了小路", "Side lanes at 4 of 6 stops")).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).padding(.top, 10)
            Spacer(minLength: 24)
            VStack(spacing: 10) {
                CheinCapsuleButton(t("完成", "Done")) { finish() }
                HStack(spacing: 10) {
                    CheinCapsuleButton(t("再看一遍", "Watch again"), kind: .secondary, haptic: .light) { page.wrappedValue = 0 }
                    L05RecapShareButton(title: t("外滩夜行计划", "Bund Night Walk"), subtitle: t("本局回顾 · 弄堂考古家", "Game recap · Lane archaeologist"))
                }
            }
        }
    }

    private func finish() {
        dismiss()
        l05.back()
    }

    private func openStampBook() {
        dismiss()
        l05.open("stamp-set")
    }
}

private struct L05PagedStyle: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.tabViewStyle(.page(indexDisplayMode: .never))
        #else
        content
        #endif
    }
}

extension View {
    func l05RecapWrap() -> some View { fixedSize(horizontal: false, vertical: true) }
}

/// The plain 3:4 share card for a recap page (system share sheet; nothing rewards sharing).
struct L05RecapPoster: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinSeal("城", size: 64).frame(maxWidth: .infinity).padding(.top, 40)
            Spacer(minLength: 0)
            Text(subtitle).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            Text(title).font(.cheinSerif(24, relativeTo: .title2)).foregroundStyle(CheinColor.textPrimary).padding(.top, 2)
            Text(verbatim: "城瘾 Chein").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).padding(.top, 14)
        }
        .padding(20)
        .frame(width: 270, height: 360)
        .background(CheinColor.surface)
        .environment(\.colorScheme, .dark)
    }

    @MainActor
    func image() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        guard let cg = renderer.cgImage else { return nil }
        return Image(decorative: cg, scale: 3)
    }
}

struct L05RecapShare: View {
    let title: String
    let subtitle: String
    @State var image: Image?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(title, image: image)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "分享", en: "Share").text(lang)))
        .onAppear { if image == nil { image = L05RecapPoster(title: title, subtitle: subtitle).image() } }
    }
}

struct L05RecapShareButton: View {
    let title: String
    let subtitle: String
    @State var image: Image?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview(title, image: image)) {
                    Label(CheinCopy(zh: "分享这一页", en: "Share this page").text(lang), systemImage: "square.and.arrow.up")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.buttonHeight)
                        .background(CheinColor.raised, in: Capsule())
                }
                .buttonStyle(.cheinPill)
            } else {
                CheinCapsuleButton(CheinCopy(zh: "分享这一页", en: "Share this page").text(lang), kind: .secondary, action: {}).disabled(true)
            }
        }
        .onAppear { if image == nil { image = L05RecapPoster(title: title, subtitle: subtitle).image() } }
    }
}

/// game-recap reached as a route: the cover is the page; closing it pops this frame.
struct GameRecapCover: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @State var presented = false
    @State var launched = false
    @State var leaving = false

    var body: some View {
        CheinColor.ground
            .ignoresSafeArea()
            .onAppear {
                guard !launched else { return }
                launched = true
                presented = true
            }
            .cheinCover(isPresented: $presented, onDismiss: { if !leaving { l05.back() } }) {
                // Leaving the story for another page replaces this frame, so the dismissal does not pop it.
                GameRecapPage(state: $state)
                    .environment(\.l05, L05Bridge(
                        open: { raw in
                            leaving = true
                            l05.swap(raw)
                        },
                        back: {}, swap: { _ in }, cityID: l05.cityID, badgeIndex: l05.badgeIndex,
                        chooseCity: { _ in }, chooseBadge: { _ in }, notice: { l05.notice($0) }, isRoot: false
                    ))
            }
    }
}

// MARK: - crew-diary

struct CrewDiaryPage: View {
    @Binding var state: String
    @State var group: Int
    @State var day = 5
    @State var consentOpen = false
    @State var sharing = true
    @State var confirmDelete = false
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    init(state: Binding<String>) {
        _state = state
        _group = State(initialValue: state.wrappedValue == "friends" ? 1 : 0)
        _sharing = State(initialValue: state.wrappedValue != "not-sharing")
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L05Recap.samples("crew-diary") }
    private var empty: Bool { state == "empty" }
    private var club: Bool { group == 0 }

    typealias Entry = (String, String, String, Int)

    /// Entries per weekday: who, where, what, photo index.
    private static let clubEntries: [Int: [Entry]] = [
        1: [("林夕", "老西门", "盖到「门」", 2)],
        2: [("阿哲", "文庙旧书市", "解锁「文」商家彩色版", 4), ("我", "文庙", "盖到「文」", 5)],
        4: [("小满", "十六铺", "拍了 3 张照片", 1)],
        5: [("我", "外白渡桥", "一起完成「外滩夜行计划」", 0), ("林夕", "外白渡桥", "一起完成「外滩夜行计划」", 6), ("阿哲", "四行仓库", "盖到「仓」", 3), ("周周", "乍浦路桥", "第一次参加夜行", 7)],
        6: [("小满", "豫园", "盖到「园」", 8)]
    ]
    private static let crewEntries: [Int: [Entry]] = [
        2: [("桃子", "武康路", "盖到「武」", 2)],
        5: [("我", "大境阁", "盖到「阁」", 5), ("阿哲", "大境阁", "盖到「阁」", 4), ("老K", "小南门", "盖到「南」", 1)]
    ]
    private static let clubPeople: [(String, String)] = [
        ("林夕", "roam-journey/memoji-1.png"), ("阿哲", "roam-journey/memoji-2.png"), ("小满", "roam-journey/memoji-3.png"), ("我", "avatar.jpg"), ("周周", "")
    ]
    private static let crewPeople: [(String, String)] = [("我", "avatar.jpg"), ("阿哲", "roam-journey/memoji-2.png"), ("桃子", ""), ("老K", "")]

    private var entries: [Int: [Entry]] { club ? Self.clubEntries : Self.crewEntries }
    private var people: [(String, String)] { club ? Self.clubPeople : Self.crewPeople }

    private var stats: [(String, String, String)] {
        let values: [(String, String, String)] = club
            ? [("+2.4", "%", t("迷雾", "Fog")), ("9", "", t("新印章", "New stamps")), ("41.6", "", t("公里", "km")), ("3", "", t("次同行", "Walks together"))]
            : [("+0.9", "%", t("迷雾", "Fog")), ("4", "", t("新印章", "New stamps")), ("12.3", "", t("公里", "km")), ("1", "", t("次同行", "Walks together"))]
        return empty ? values.map { ("0", $0.1, $0.2) } : values
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "本周城市日记", en: "This week's city diary")) {
            ScrollView {
                if !samples {
                    CheinUnavailable()
                } else {
                    content
                }
            }
        }
        .toolbar {
            if samples {
                ToolbarItem(placement: .primaryAction) {
                    L05RecapShare(title: t("本周城市日记", "This week's city diary"), subtitle: t("12月14日 – 12月20日", "Dec 14 – Dec 20"))
                }
            }
        }
        .cheinSheet(isPresented: $consentOpen) {
            L05FootprintConsent(sharing: $sharing, confirmDelete: $confirmDelete) { l05.notice($0) }
        }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case "loading":
            VStack(alignment: .leading, spacing: 16) {
                subtitle
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous).fill(CheinColor.surface).frame(height: 140)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(t("正在加载", "Loading")))
        case "signed-out":
            VStack(spacing: 12) {
                Image(systemName: "person.crop.circle").font(.chein(.title1)).foregroundStyle(CheinColor.textSecondary).accessibilityHidden(true)
                Text(t("登录后查看城市日记", "Sign in to see the city diary")).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Text(t("登录城瘾，同步你的票夹、俱乐部和城市印记", "Log in to Chein to sync your Tickets wallet, clubs, and city stamps"))
                    .font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                CheinCapsuleButton(t("登录", "Sign in"), haptic: .light) { l05.open("login") }
                    .padding(.horizontal, CheinSpace.side)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 60)
        default:
            diary
        }
    }

    private var subtitle: some View {
        Text(t("12月14日 – 12月20日 · 第 51 周", "Dec 14 – Dec 20 · week 51"))
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
    }

    private var diary: some View {
        VStack(alignment: .leading, spacing: 0) {
            subtitle.padding(.horizontal, CheinSpace.side)
            CheinSegmentedChoice(t("小组", "Group"), selection: $group, options: [(0, t("外滩夜行俱乐部", "Bund Night Walk Club")), (1, t("周末小队", "Weekend crew"))])
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 16)
            card
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 16)
            if !sharing {
                L05DiaryRow(symbol: "lock", title: t("你的足迹未显示", "Your footprints are hidden"), subtitle: t("足迹分享已关闭", "Footprint sharing is off")) { consentOpen = true }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 12)
            }
            week
                .padding(.top, 18)
            dayList
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 12)
            if !empty {
                CheinSealSectionHeader(t("这周的照片", "This week's photos"), more: t("\(club ? 9 : 4) 张", "\(club ? 9 : 4)")) { l05.notice(CheinCopy(zh: "已打开相册", en: "Album opened")) }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 30)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                    ForEach(Array(L05Recap.photos.prefix(club ? 9 : 4)), id: \.self) { path in
                        CheinPicture(path).aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 12)
            }
            L05DiaryRow(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: t("我的足迹分享", "My footprint sharing"),
                        value: sharing ? t("开", "On") : t("关", "Off")) { consentOpen = true }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 28)
            Text(t("每周日 21:00 更新", "Updated Sundays at 21:00"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side + 6)
                .padding(.top, 8)
                .padding(.bottom, 60)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                if empty {
                    Image(systemName: "camera").font(.chein(.title1)).foregroundStyle(CheinColor.textTertiary).frame(maxWidth: .infinity).accessibilityHidden(true)
                } else {
                    ForEach(Array(L05Recap.photos[(club ? 0 : 4)..<(club ? 5 : 8)]), id: \.self) { path in
                        CheinPicture(path)
                    }
                }
            }
            .frame(height: 168)
            .frame(maxWidth: .infinity)
            .background(CheinColor.raised)
            .clipped()
            Button { l05.open(club ? "club-detail" : "my-teams") } label: {
                HStack(spacing: 8) {
                    HStack(spacing: -8) {
                        ForEach(people.indices, id: \.self) { index in L05Avatar(name: people[index].0, picture: people[index].1, size: 30) }
                    }
                    (Text(club ? t("外滩夜行俱乐部", "Bund Night Walk Club") : t("周末小队", "Weekend crew")).font(.chein(.subhead, weight: .semibold))
                     + Text(verbatim: " · ").font(.chein(.subhead))
                     + Text(t("\(club ? 23 : 4) 人", "\(club ? 23 : 4) people")).font(.chein(.subhead)))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            HStack(alignment: .top, spacing: 0) {
                ForEach(stats.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(stats[index].0).font(.cheinSealNumber(size: 24)).foregroundStyle(CheinColor.textPrimary)
                            if !stats[index].1.isEmpty { Text(stats[index].1).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary) }
                        }
                        Text(stats[index].2).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(CheinColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }

    private var weekdays: [String] {
        lang == .en ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"] : ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
    }

    private var week: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { index in
                let has = !empty && !(entries[index] ?? []).isEmpty
                Button { day = index } label: {
                    VStack(spacing: 4) {
                        Text(weekdays[index]).font(.chein(.caption))
                        Text("\(14 + index)").font(.chein(.title3, weight: .semibold)).monospacedDigit()
                        Circle().fill(has ? CheinColor.accent : .clear).frame(width: 5, height: 5)
                    }
                    .foregroundStyle(day == index ? CheinColor.primaryText : CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(day == index ? CheinColor.primaryFill : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cheinPill)
                .accessibilityAddTraits(day == index ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: day)
    }

    @ViewBuilder private var dayList: some View {
        let rows = empty ? [] : (entries[day] ?? []).filter { sharing || $0.0 != "我" }
        if empty {
            VStack(spacing: 12) {
                CheinSeal("游", size: 56, off: true)
                Text(t("这周还没人出门", "Nobody went out this week")).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                CheinCapsuleButton(club ? t("看看俱乐部活动", "See club events") : t("约小队出门", "Plan a walk with the crew"), kind: .secondary, haptic: .light) {
                    l05.open(club ? "club-detail" : "team-create")
                }
                // Reference crew-diary@empty: an auto-width secondary pill under a grey seal.
                .fixedSize()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else if rows.isEmpty {
            Text(t("这一天没人出门", "Nobody went out that day"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
        } else {
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 74) }
                    entry(rows[index])
                }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
    }

    private func entry(_ row: Entry) -> some View {
        let picture = people.first { $0.0 == row.0 }?.1 ?? ""
        return Button { l05.open(row.0 == "我" ? "user-profile-self" : "user-profile") } label: {
            HStack(spacing: 12) {
                L05Avatar(name: row.0, picture: picture, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.0 + " · " + row.1).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(row.2).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CheinPicture(L05Recap.photos[row.3 % L05Recap.photos.count])
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinRow)
        .accessibilityElement(children: .combine)
    }
}

/// A round avatar: the picture, or the first character on a warm tile.
struct L05Avatar: View {
    let name: String
    let picture: String
    let size: CGFloat

    var body: some View {
        Group {
            if picture.isEmpty {
                Text(String(name.prefix(1)))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: size, height: size)
                    .background(CheinColor.strong)
            } else {
                CheinPicture(picture).frame(width: size, height: size)
            }
        }
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2))
        .accessibilityLabel(Text(name))
    }
}

/// One inset row (`r5.list`): icon tile, title, subtitle or value, chevron.
struct L05DiaryRow: View {
    let symbol: String
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 30, height: 30)
                    .background(CheinColor.strong, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                    if let subtitle { Text(subtitle).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value { Text(value).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary) }
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
    }
}

/// `bp-consent`: footprint sharing is its own consent (PIPL: location history is sensitive) and can be deleted.
struct L05FootprintConsent: View {
    @Binding var sharing: Bool
    @Binding var confirmDelete: Bool
    let notice: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(t("我的足迹分享", "My footprint sharing"))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                CheinToggleField(t("分享我的足迹", "Share my footprints"), subtitle: t("同组成员能看到你这周去过的站点和照片", "Your group sees the stops and photos from your week"), isOn: $sharing)
                Text(t("只显示站点和你选的照片，不显示实时位置，也不显示起点和终点附近 150 米。随时可以关掉。", "Only stops and photos you choose — never your live location or the 150 m around where you start and end. Turn it off any time."))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l05RecapWrap()
                if lang == .zh {
                    Text("依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l05RecapWrap()
                }
                CheinCapsuleButton(t("删除我的位置记录", "Delete my location records"), kind: .destructive, haptic: .warning) { confirmDelete = true }
                    .padding(.top, 8)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 28)
            .padding(.bottom, 14)
        }
        .background(CheinColor.sheet.ignoresSafeArea())
        .onChange(of: sharing) { _, on in
            notice(on ? CheinCopy(zh: "已开启足迹分享", en: "Footprint sharing on") : CheinCopy(zh: "已关闭足迹分享，你的足迹不再出现在日记里", en: "Footprint sharing off — your footprints no longer appear in the diary"))
        }
        .cheinAlert(t("删除我的位置记录？", "Delete my location records?"),
                    message: t("会删除你所有的行走轨迹和足迹记录，已盖的印章会保留。删除后不能恢复。", "This deletes all your walking tracks and footprints; your stamps stay. It can't be undone."),
                    isPresented: $confirmDelete,
                    actions: [CheinPopupAction(t("删除", "Delete"), role: .destructive) { notice(CheinCopy(zh: "位置记录已删除", en: "Location records deleted")) }])
    }
}

#if DEBUG
private struct L05RecapPreview: View {
    let page: String
    @State var state: String
    var body: some View {
        NavigationStack {
            if page == "game-recap" { GameRecapPage(state: $state) } else { CrewDiaryPage(state: $state) }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("game-recap normal") { L05RecapPreview(page: "game-recap", state: "normal") }
#Preview("game-recap stations") { L05RecapPreview(page: "game-recap", state: "stations") }
#Preview("game-recap stamps") { L05RecapPreview(page: "game-recap", state: "stamps") }
#Preview("game-recap photos") { L05RecapPreview(page: "game-recap", state: "photos") }
#Preview("game-recap numbers") { L05RecapPreview(page: "game-recap", state: "numbers") }
#Preview("game-recap persona") { L05RecapPreview(page: "game-recap", state: "persona") }
#Preview("crew-diary normal") { L05RecapPreview(page: "crew-diary", state: "normal") }
#Preview("crew-diary friends") { L05RecapPreview(page: "crew-diary", state: "friends") }
#Preview("crew-diary empty") { L05RecapPreview(page: "crew-diary", state: "empty") }
#Preview("crew-diary not-sharing") { L05RecapPreview(page: "crew-diary", state: "not-sharing") }
#Preview("crew-diary loading") { L05RecapPreview(page: "crew-diary", state: "loading") }
#Preview("crew-diary signed-out") { L05RecapPreview(page: "crew-diary", state: "signed-out") }
#endif

/// 收集册 › 季节印章 · 新: the season book entry row (proto passport.js `bp-entry`).
struct L05SeasonEntry: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                L05RecapBadge(file: "set-winter-old", glyph: "园", size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("季节印章 · 新", "Season stamps · new")).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.accent)
                    Text(t("冬季·老城", "Winter · Old Town")).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(t("12月1日 – 2月28日 · 还剩 72 天", "Dec 1 – Feb 28 · 72 days left")).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .combine)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 12)
    }
}
