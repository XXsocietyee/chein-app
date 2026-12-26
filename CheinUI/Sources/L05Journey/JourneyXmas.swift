import SwiftUI
import CheinRoute
import CheinDesign

// journey-xmas (选一座城) and journey-xmas-city (城市路线) — proto/pages/roam-journey/journey.js.

struct JourneyXmasPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinPushedPage) private var cheinPushedPage
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset: CGFloat = 0
    @State private var risen = false
    /// Live per-city counts (nil = prototype samples).
    @State private var liveCities: [String: L05JourneyXmasCity]?
    /// The live routes did not read (暂时无法查看圣诞路线).
    @State private var unavailable = false
    /// This build has no route list to ask (no 重试 could help).
    @State private var closed = false
    /// Live: the read of a tapped city's topic. One at a time; leaving the page stops it.
    @State private var opening: Task<Void, Never>?

    /// Live, before the first answer: nobody knows yet whether a hunt topic is published, so no city can be opened.
    private var reading: Bool { L05JourneyLive.data != nil && liveCities == nil }

    /// Hero block: `position:absolute; height:320px` from the top of the screen.
    private var heroHeight: CGFloat { CheinSpace.rowHeight * 5 + CheinRadius.xs + CheinRadius.xs / 4 }
    /// `.nav.clear` turns `hero-past` once the page scrolls 200 pt.
    private var past: Bool { offset < -L05XmsGap.heroPast }
    private var ownBar: CGFloat {
        L05XmsNav.ownBar(systemBack: L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage))
    }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            ZStack(alignment: .top) {
                CheinColor.ground.ignoresSafeArea()
                ScrollView {
                    ZStack(alignment: .top) {
                        hero
                            .frame(height: heroHeight)
                            .frame(maxWidth: .infinity)
                        L05XmsSnow()
                            .frame(height: geo.size.height + top)
                            .frame(maxWidth: .infinity)
                        Group {
                            if closed {
                                L05Unavailable()
                                    .frame(maxWidth: .infinity)
                            } else if unavailable {
                                unavailableBox
                            } else if reading {
                                L05InvSkeleton(kind: .list)
                            } else {
                                content
                            }
                        }
                        .padding(.top, top + ownBar)
                    }
                    .background(
                        GeometryReader { proxy in
                            Color.clear.preference(key: L05XmsOffsetKey.self, value: proxy.frame(in: .named("xmas")).minY)
                        }
                    )
                }
                .coordinateSpace(name: "xmas")
                // City counts come from the server: pull to read them again (the grid stays while reading).
                .refreshable { await load() }
                .onPreferenceChange(L05XmsOffsetKey.self) { offset = $0 }
                .ignoresSafeArea(edges: .top)
                L05XmsNav(title: CheinCopy(zh: "圣诞寻树", en: "Christmas Tree Hunt"), past: past, top: top) { l05.back() }
                    .ignoresSafeArea(edges: .top)
            }
        }
        .onAppear {
            withAnimation(reduce ? nil : CheinMotion.pop) { risen = true }
        }
        .task { await load() }
        .onDisappear {
            opening?.cancel()
            opening = nil
        }
    }

    /// Live: a city opens its topic at once (mini-program `openCity`). The city page stays for a city without a
    /// published topic, for a failed read (it has 重试) and for samples.
    private func openCity(_ id: String) {
        guard opening == nil else { return }
        l05.chooseCity(id)
        guard let hunt = CheinData.resolve(L05XmasHuntData.self) else {
            l05.open(CheinLink.to("journey-xmas-city"))
            return
        }
        opening = Task { @MainActor in
            let answer = await hunt.l05XmasCity(id: id)
            guard !Task.isCancelled else { return }
            opening = nil
            var topic: String?
            if case .loaded(let city) = answer { topic = L05XmasWays.topic(of: city) }
            l05.open(topic ?? CheinLink.to("journey-xmas-city"))
        }
    }

    /// Live: the routes are published (the first route's topic reads), with per-city counts and cards on this device.
    private func load() async {
        guard let data = L05JourneyLive.data else { return }
        let answer = await data.l05Xmas()
        // Left the page while reading (a city was opened): a stopped read is no failure. It reads again on the way back.
        guard !Task.isCancelled else { return }
        switch answer {
        case .loaded(let value):
            var byID: [String: L05JourneyXmasCity] = [:]
            for city in value.cities { byID[city.id] = city }
            liveCities = byID
            unavailable = false
            closed = false
        case .empty:
            // The server publishes no hunt topic: the season is over. An old link opens 首页, not a dead page.
            L05XmasSeason.leave(rootTab: rootTab, l05: l05)
        case .failed(let message) where message == L05JourneyLive.unavailable:
            closed = liveCities == nil
        case .failed:
            // A failed read is not "season over": 暂时无法查看圣诞路线 with 重试. A failed pull to refresh keeps the
            // grid on screen and says so once.
            if liveCities == nil { unavailable = true } else { l05.notice(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
        case .loading:
            break
        }
    }

    private var unavailableBox: some View {
        L05Status(
            symbol: "map",
            title: CheinCopy(zh: "暂时无法查看圣诞路线", en: "Christmas routes unavailable"),
            actionTitle: CheinCopy(zh: "重试", en: "Retry"),
            boxed: true
        ) {
            // Back to loading while the retry reads; the button is gone until the answer.
            unavailable = false
            Task { await load() }
        }
        .frame(maxWidth: .infinity)
    }

    private var hero: some View {
        ZStack {
            Group {
                if state == "cover-failed" {
                    ZStack {
                        CheinColor.ground
                        CheinColor.accent.opacity(0.24)
                    }
                } else {
                    L05XmsCover(index: 0)
                }
            }
            .opacity(0.55)
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: L05XmsGap.six) {
                L05Text(copy: CheinCopy(zh: "选一座城", en: "Pick a city"), style: .title2, weight: .heavy)
                    .accessibilityAddTraits(.isHeader)
                L05Text(
                    copy: CheinCopy(zh: "每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。", en: "Each city has several routes and starting points. Most trees are free to view. Paid ones are marked."),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L05XmsGap.six)
            .padding(.bottom, CheinSpace.side)
            LazyVGrid(
                // One wide card per row at the accessibility sizes: two columns cut the names.
                columns: typeSize.isAccessibilitySize
                    ? [GridItem(.flexible())]
                    : [GridItem(.flexible(), spacing: L05XmsGap.ten), GridItem(.flexible())],
                spacing: L05XmsGap.ten
            ) {
                ForEach(Array(L05Xmas.cities.enumerated()), id: \.element.id) { index, city in
                    cityCard(city, index: index)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
            L05Text(
                copy: CheinCopy(zh: "本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。", en: "This story is adapted from Charles Dickens' A Christmas Carol (1843)."),
                style: .caption,
                color: CheinColor.textTertiary,
                align: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop + L05XmsGap.ten)
        }
    }

    private func cityCard(_ city: L05City, index: Int) -> some View {
        let knit = index % 5 == 4
        let shown = reduce || risen
        return L05XmsTap(scale: 0.96) {
            openCity(city.id)
        } label: {
            Color.clear
                .aspectRatio(typeSize.isAccessibilitySize ? 1.25 : 1 / 0.92, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    if knit {
                        L05XmsKnit()
                    } else {
                        L05XmsCover(index: index)
                    }
                }
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: CheinColor.primaryText.opacity(0), location: 0.4),
                            .init(color: CheinColor.primaryText.opacity(0.8), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: L05XmsGap.hair) {
                        L05Text(copy: city.name, style: .title3, weight: .bold)
                        L05Text(copy: countCopy(city), style: .caption, color: CheinColor.textSecondary)
                    }
                    .padding(.leading, CheinRadius.s)
                    .padding(.trailing, CheinRadius.xs)
                    .padding(.bottom, CheinRadius.xs)
                }
                .overlay(alignment: .topTrailing) {
                    if litCount(city, index: index) > 0 {
                        Text(CheinCopy(zh: "已点亮 \(litCount(city, index: index))", en: "\(litCount(city, index: index)) lit").text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .fixedSize()
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, L05XmsGap.three)
                            .background(CheinColor.warning.opacity(0.9), in: Capsule())
                            .padding(L05XmsGap.ten)
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.pop.delay(Double(index) * 0.05), value: risen)
        .accessibilityLabel(Text(cityLabel(city, index: index)))
    }

    /// The card's spoken name: city, trees and routes, and the 已点亮 count the card shows.
    private func cityLabel(_ city: L05City, index: Int) -> String {
        let base = lang == .en ? "\(city.name.en), \(countCopy(city).en)" : "\(city.name.zh)，\(countCopy(city).zh)"
        let lit = litCount(city, index: index)
        guard lit > 0 else { return base }
        return lang == .en ? "\(base), \(lit) lit" : "\(base)，已点亮 \(lit)"
    }

    /// Prototype: 2 on the first card; live: cards collected on this device for the city.
    private func litCount(_ city: L05City, index: Int) -> Int {
        guard let liveCities else { return CheinData.samplesAllowed && index == 0 ? 2 : 0 }
        return liveCities[city.id]?.lit ?? 0
    }

    private func countCopy(_ city: L05City) -> CheinCopy {
        let trees = liveCities?[city.id]?.trees ?? city.trees.count
        let routes = liveCities?[city.id]?.routes ?? city.routes.count
        return CheinCopy(
            zh: "\(trees) 棵树 · \(routes) 条路线",
            en: "\(trees) \(trees == 1 ? "tree" : "trees") · \(routes) \(routes == 1 ? "route" : "routes")"
        )
    }
}

/// Season over (`l05Xmas()` answers `.empty`): go to 首页 instead of drawing the page.
@MainActor enum L05XmasSeason {
    static func leave(rootTab: (@MainActor @Sendable (String, String?, CheinCopy?) -> Void)?, l05: L05Bridge) {
        if let rootTab { rootTab("home", nil, nil) } else { l05.swap(CheinLink.to("home")) }
    }
}

/// QA-211: the prototype "2 lit" on the city page and collection sheet is preview-only; Release shows 0
/// (there is no live per-tree record yet).
private var l05XmasSampleLit: Int { CheinData.samplesAllowed ? 2 : 0 }

struct JourneyXmasCityPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinPushedPage) private var cheinPushedPage
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    @State private var routeIndex = 0
    @State private var book = false
    @State private var ask: L05Ask?
    @State private var toast: CheinCopy?
    @State private var toastTick = 0
    @State private var paneTick = 0
    @State private var paneHeight: CGFloat = 0
    /// The route letter and the stop number grow with their text (same sizes at the default text size).
    @ScaledMetric(relativeTo: .footnote) private var letterSide: CGFloat = CheinRadius.l
    @ScaledMetric(relativeTo: .caption) private var stopSide: CGFloat = CheinSpace.titleToContent
    /// Live: the trees lit in this city, from the same read as the city grid (nil until it answers).
    @State private var liveLit: Int?

    /// Live: the city as the catalogue has it, with the published topic of each route (nil until it answers).
    @State private var liveCity: L05City?
    /// Live: the city did not read (暂时无法查看圣诞路线 with 重试).
    @State private var cityFailed = false
    /// Live: the route topic whose run the player paused.
    @State private var unfinished: String?

    private var hunt: (any L05XmasHuntData)? { CheinData.resolve(L05XmasHuntData.self) }
    /// Live, before the city answers: the sample routes are other routes than the catalogue's, so none is drawn.
    private var reading: Bool { hunt != nil && liveCity == nil }
    private var city: L05City { liveCity ?? L05Xmas.city(l05.cityID) ?? L05Xmas.cities[0] }
    /// 选择这条路线 and the flip card. Live: only for a route whose topic is published; it opens that topic's page.
    /// Outside samples `xmas-hunt` hands back to journey-xmas (`L19Games/Catalog.swift` ~78), so it is never opened there.
    private var huntOpen: Bool { hunt == nil ? CheinData.samplesAllowed : L05XmasWays.topic(route) != nil }
    /// Samples: the hunt opens on this city (`xmas-hunt` reads `city`; without it the hunt fell back to 上海).
    private var huntLink: String { L05XmasWays.topic(route) ?? CheinLink.to("xmas-hunt") + "?city=\(city.id)" }
    /// The route of the paused run, only while this city has it.
    private var unfinishedRoute: L05Route? {
        guard let unfinished else { return nil }
        return city.routes.first { $0.topicID == unfinished }
    }
    private var accountEpoch: Int { L05JourneyLive.data?.l05AccountEpoch ?? 0 }
    private var picked: Bool { state == "picked" || state == "chosen" }
    private var route: L05Route { city.routes[min(max(routeIndex, 0), max(city.routes.count - 1, 0))] }

    private var ownBar: CGFloat {
        L05XmsNav.ownBar(systemBack: L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage))
    }

    private var navCopy: CheinCopy {
        CheinCopy(zh: "\(city.name.zh) · 圣诞寻树", en: "\(city.name.en) · Christmas Tree Hunt")
    }

    /// Picked pane meta: `走路 x 公里 · 约 … · n 棵树` (no paid count here, unlike the list rows).
    private var walkLine: String {
        let count = route.stops.count
        if lang == .en {
            return "Walk \(route.kilometers) km · about \(L05Format.hours(route.minutes, lang)) · \(count) \(count == 1 ? "tree" : "trees")"
        }
        return "走路 \(route.kilometers) 公里 · 约 \(L05Format.hours(route.minutes, lang)) · \(count) 棵树"
    }

    var body: some View {
        Group {
            if state == "notfound" {
                L05Screen(title: CheinCopy(zh: "", en: ""), showsLargeTitle: false) {
                    if sessionPage != nil {
                        ScrollView {
                            missingCity
                            L05LinkButton(title: CheinCopy(zh: "重新选择城市", en: "Choose another city")) {
                                l05.open(CheinLink.to("journey-xmas"))
                            }
                        }
                    } else {
                        missingCity
                    }
                }
            } else {
                mapScreen
            }
        }
        .overlay {
            if book {
                L05SheetHost(full: true, token: "book", onDismiss: { book = false }) {
                    L05AlbTallSheet(title: CheinCopy(zh: "\(city.name.zh) · 圣诞树图鉴", en: "\(city.name.en) · Christmas tree collection")) {
                        L05XmsBookSheet(city: city, lit: litCount, perTree: L05JourneyLive.data == nil, say: say)
                    }
                }
            }
        }
        .l05PopAsk($ask)
        .l05Toast($toast)
        .onChange(of: state) { _, _ in paneTick += 1 }
        // The paused run belongs to the account that was read for.
        .onChange(of: accountEpoch) { _, _ in unfinished = nil }
        // Again for another account, and on the way back from a topic or a play.
        .task(id: accountEpoch) {
            await checkSeason()
            await loadCity()
        }
    }

    /// Live: the city page opens only while the hunt is published; season over → 首页. The routes themselves are the
    /// app's catalogue, so a failed read keeps the page as it is.
    private func checkSeason() async {
        guard let data = L05JourneyLive.data else { return }
        switch await data.l05Xmas() {
        case .empty:
            L05XmasSeason.leave(rootTab: rootTab, l05: l05)
        case .loaded(let value):
            // Release writes no Christmas card, so 0 is "not known", not "none lit", also after a finished route: until
            // the server sends a true count no number is drawn.
            liveLit = value.cities.first(where: { $0.id == city.id }).flatMap { $0.lit > 0 ? $0.lit : nil }
        case .failed, .loading:
            break
        }
    }

    /// Live: the catalogue's city, then the paused run. A read again that fails keeps what is shown.
    private func loadCity() async {
        guard let hunt, !Task.isCancelled else { return }
        let answer = await hunt.l05XmasCity(id: l05.cityID)
        guard !Task.isCancelled else { return }
        let topics: [String]
        switch answer {
        case .loaded(let value) where !value.routes.isEmpty:
            liveCity = value
            cityFailed = false
            topics = value.routes.compactMap(\.topicID)
        case .loaded, .empty:
            state = "notfound"
            return
        case .failed:
            cityFailed = liveCity == nil
            return
        case .loading:
            return
        }
        let paused = await hunt.l05XmasUnfinished(topicIDs: topics)
        guard !Task.isCancelled else { return }
        unfinished = paused
    }

    /// The lit count the 图鉴 may show: samples in previews, the live count once read, else none (no number drawn).
    private var litCount: Int? {
        L05JourneyLive.data == nil ? l05XmasSampleLit : liveLit
    }

    private var missingCity: some View {
        L05Status(
            symbol: "mappin.and.ellipse",
            title: CheinCopy(zh: "没有这座城", en: "No such city"),
            actionTitle: CheinCopy(zh: "返回", en: "Back")
        ) { l05.back() }
    }

    // MARK: map screen

    private var mapScreen: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let screen = geo.size.height + top + geo.safeAreaInsets.bottom
            ZStack(alignment: .top) {
                L05XmsMap(
                    routeCount: reading ? 0 : min(city.routes.count, 4),
                    selected: picked ? routeIndex : nil,
                    failed: state == "nomap",
                    topInset: top + ownBar,
                    // The pane now runs to the screen's bottom edge and its measured height holds the home-indicator inset.
                    bottomInset: min(max(paneHeight, CheinSpace.hit), screen * 0.62) + CheinRadius.xs * 2,
                    pick: pick
                )
                .ignoresSafeArea()
                L05XmsRise {
                    pane(maxHeight: screen * 0.62, bottom: geo.safeAreaInsets.bottom)
                }
                .id(paneTick)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                // Pictures 27: `.§xsheet` reaches the bottom edge of the screen; its content keeps clear of the
                // home indicator through the pane's own bottom padding.
                .ignoresSafeArea(edges: .bottom)
                L05XmsNav(title: navCopy, past: false, showsTitle: false, top: top) { l05.back() }
                    .ignoresSafeArea(edges: .top)
                if state == "chosen" && huntOpen {
                    flip
                        .ignoresSafeArea()
                }
            }
        }
        .background(L05XmsTheme.map)
        // The flip card covers the page: the edge swipe must not pop the page under it (lane-back-1224).
        .cheinSystemSwipeBack(state == "chosen" && huntOpen ? false : nil)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(navCopy.text(lang)))
    }

    /// `.§xsheet`: floating navy glass, radius 32, padding 16, max 62 % tall, scrolls when taller.
    private func pane(maxHeight: CGFloat, bottom: CGFloat) -> some View {
        let shape = CheinRadius.continuous(L05XmsGap.pill)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if picked {
                    detail
                } else {
                    overview
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .padding(.bottom, bottom)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: L05XmsHeightKey.self, value: proxy.size.height)
                }
            )
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .onPreferenceChange(L05XmsHeightKey.self) { paneHeight = $0 }
        .frame(height: min(max(paneHeight, CheinSpace.hit), maxHeight))
        .background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                // §xsheet: rgba(20,26,44,.86), the theme's navy glass.
                shape.fill(L05XmsTheme.sheet.opacity(0.86))
            }
        }
        .clipShape(shape)
        .overlay {
            shape.stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5)
        }
    }

    // MARK: overview (normal / resume / nomap)

    @ViewBuilder
    private var overview: some View {
        if reading {
            if cityFailed {
                L05Status(
                    symbol: "map",
                    title: CheinCopy(zh: "暂时无法查看圣诞路线", en: "Christmas routes unavailable"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) {
                    cityFailed = false
                    Task { await loadCity() }
                }
                .frame(maxWidth: .infinity)
            } else {
                L05InvSkeleton(kind: .list)
            }
        } else {
            routeList
        }
    }

    @ViewBuilder
    private var routeList: some View {
        if let paused = unfinishedRoute {
            liveResumeRow(paused)
                .padding(.bottom, CheinRadius.s)
        } else if state == "resume" && hunt == nil && huntOpen {
            resumeRow
                .padding(.bottom, CheinRadius.s)
        }
        L05Text(copy: city.blurb, style: .subhead, weight: .bold)
        L05Text(copy: city.best, style: .caption, color: CheinColor.textSecondary)
            .padding(.top, L05XmsGap.tiny)
            .padding(.bottom, CheinRadius.s)
        ForEach(Array(city.routes.enumerated()), id: \.offset) { index, item in
            routeRow(item, index: index)
                .padding(.bottom, CheinRadius.xs)
        }
        // Under each other at the accessibility sizes: 图鉴 takes most of the line, the hint broke into letters.
        let foot = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: L05XmsGap.ten))
            : AnyLayout(HStackLayout(alignment: .center, spacing: L05XmsGap.ten))
        foot {
            L05XmsTap(scale: 0.96) { book = true } label: {
                VStack(spacing: 0) {
                    if let litCount {
                        Text("\(litCount) / \(city.trees.count)")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    L05Text(copy: CheinCopy(zh: "图鉴", en: "Collection"), style: .caption, color: CheinColor.textPrimary)
                }
                .padding(.horizontal, L05XmsGap.fourteen)
                .padding(.vertical, L05XmsGap.tiny)
                .frame(minWidth: CheinSpace.hit, minHeight: CheinSpace.hit)
                .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
            }
            .accessibilityLabel(Text(litCount.map { lit in
                lang == .en ? "Collection, \(lit) of \(city.trees.count) lit" : "图鉴，已点亮 \(lit) / \(city.trees.count)"
            } ?? (lang == .en ? "Collection" : "图鉴")))
            // Pictures 27: the approved overview's hint beside 图鉴.
            L05Text(copy: CheinCopy(zh: "点地图上的路线，或下面的一条", en: "Tap a route on the map, or one below"), style: .caption, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, L05XmsGap.six)
    }

    private var resumeRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                resumeText(resumeCopy)
                resumeButtons
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                resumeText(resumeCopy)
                resumeButtons
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, L05XmsGap.ten - L05XmsGap.tiny)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
    }

    /// Live: the route of the paused run and 继续. The server names no tree, and 重新开始 belongs to the play itself.
    private func liveResumeRow(_ route: L05Route) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                resumeText(route.name)
                liveResumeButton(route)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                resumeText(route.name)
                liveResumeButton(route)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, L05XmsGap.ten - L05XmsGap.tiny)
        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
    }

    private func liveResumeButton(_ route: L05Route) -> some View {
        L05XmsSmallButton(title: CheinCopy(zh: "继续", en: "Resume"), primary: true, haptic: .medium) {
            if let play = L05XmasWays.play(route) { l05.open(play) }
        }
    }

    private func resumeText(_ copy: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L05XmsGap.hair) {
            L05Text(copy: CheinCopy(zh: "上次走到", en: "Last reached"), style: .caption, color: CheinColor.textTertiary)
            L05Text(copy: copy, style: .footnote, weight: .bold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resumeButtons: some View {
        HStack(spacing: CheinRadius.xs) {
            L05XmsSmallButton(title: CheinCopy(zh: "重新开始", en: "Start over")) {
                ask = L05Ask(
                    title: CheinCopy(zh: "重新开始？", en: "Start over?"),
                    message: CheinCopy(zh: "上次的进度会清空", en: "Your last progress will be cleared"),
                    confirm: CheinCopy(zh: "重新开始", en: "Start over"),
                    destructive: true
                ) { state = "normal" }
            }
            L05XmsSmallButton(title: CheinCopy(zh: "继续", en: "Resume"), primary: true, haptic: .medium) {
                l05.open(huntLink)
            }
        }
    }

    private var resumeCopy: CheinCopy {
        let first = city.routes[0]
        let tree = city.trees[first.stops[min(1, first.stops.count - 1)]]
        return CheinCopy(zh: "\(first.name.zh) · \(tree.name.zh)", en: "\(first.name.en) · \(tree.name.en)")
    }

    /// `.§xr`: letter dot, name, meta (with paid count), fit line; 4 pt route-colour edge.
    private func routeRow(_ item: L05Route, index: Int) -> some View {
        L05XmsTap(scale: 0.98) { pick(index) } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                letterDot(index)
                VStack(alignment: .leading, spacing: 0) {
                    L05Text(copy: item.name, style: .subhead, weight: .semibold)
                    Text(L05Format.routeLine(item, lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    L05XmsHintText(copy: item.fit)
                        .padding(.top, L05XmsGap.hair)
                }
                Spacer(minLength: 0)
            }
            .padding(CheinRadius.s)
            .padding(.leading, L05XmsGap.tiny)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit, alignment: .leading)
            .background(CheinColor.textPrimary.opacity(0.06))
            .overlay(alignment: .leading) {
                L05XmsSwatch(index: index)
                    .frame(width: L05XmsGap.tiny)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .accessibilityLabel(Text(routeLabel(item, index: index)))
    }

    /// The row's spoken name: letter and name, then the facts and the fit line it shows.
    private func routeLabel(_ item: L05Route, index: Int) -> String {
        let head = lang == .en
            ? "Route \(L05XmsLetter.of(index)): \(item.name.en)"
            : "路线 \(L05XmsLetter.of(index))：\(item.name.zh)"
        let parts = [head, L05Format.routeLine(item, lang), item.fit.text(lang)].filter { !$0.isEmpty }
        return parts.joined(separator: lang == .en ? ", " : "，")
    }

    private func letterDot(_ index: Int) -> some View {
        Text(L05XmsLetter.of(index))
            .font(.chein(.footnote, weight: .bold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(width: letterSide, height: letterSide)
            .background(L05XmsSwatch(index: index).clipShape(Circle()))
    }

    // MARK: picked / chosen

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                letterDot(routeIndex)
                VStack(alignment: .leading, spacing: 0) {
                    L05Text(copy: route.name, style: .body, weight: .bold)
                    Text(walkLine)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, CheinRadius.xs)
            L05Text(copy: CheinCopy(zh: "从 \(route.from.zh) 出发", en: "Start from \(route.from.en)"), style: .footnote)
                .padding(.bottom, CheinRadius.xs)
            ForEach(Array(facts.enumerated()), id: \.offset) { _, item in
                fact(item.0, paid: item.1)
                    .padding(.bottom, L05XmsGap.six)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(route.stops.enumerated()), id: \.offset) { index, treeIndex in
                    stopRow(index: index, tree: city.trees[treeIndex], last: index == route.stops.count - 1)
                }
            }
            .padding(.top, CheinRadius.s - L05XmsGap.six)
            Group {
                if huntOpen {
                    let pair = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: L05XmsGap.ten))
                        : AnyLayout(L05XmsRatioRow(ratios: [1, 1.6], spacing: L05XmsGap.ten))
                    pair {
                        CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                            state = "normal"
                        }
                        CheinButton(CheinCopy(zh: "选择这条路线", en: "Choose this route").text(lang)) {
                            state = "chosen"
                        }
                    }
                } else {
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                        state = "normal"
                    }
                }
            }
            .padding(.top, CheinRadius.xs)
        }
        .accessibilityElement(children: .contain)
    }

    private var facts: [(CheinCopy, Bool)] {
        var list: [(CheinCopy, Bool)] = []
        if route.story > 0 {
            list.append((CheinCopy(
                zh: "故事约 \(L05Format.hours(route.story, .zh)) · 可中途暂停",
                en: "Story about \(L05Format.hours(route.story, .en)) · pause any time"
            ), false))
        }
        if route.rests > 0 {
            list.append((CheinCopy(
                zh: "\(route.rests) 处可歇脚",
                en: "\(route.rests) \(route.rests == 1 ? "rest stop" : "rest stops")"
            ), false))
        }
        list.append((CheinCopy(zh: "建议：\(city.best.zh)", en: "Tip: \(city.best.en)"), false))
        if !route.paid.isEmpty {
            list.append((CheinCopy(
                zh: "收费：" + route.paid.map(\.zh).joined(separator: "；"),
                en: "Fee: " + route.paid.map(\.en).joined(separator: "; ")
            ), true))
        }
        return list
    }

    /// `.§fact` / `.§fact.paid`.
    private func fact(_ copy: CheinCopy, paid: Bool) -> some View {
        L05Text(copy: copy, style: .caption, color: paid ? CheinColor.warning : CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, L05XmsGap.ten)
            .padding(.vertical, L05XmsGap.six)
            .background(
                paid ? CheinColor.warning.opacity(0.12) : CheinColor.textPrimary.opacity(0.05),
                in: CheinRadius.continuous(CheinRadius.xs)
            )
    }

    /// `.§xstop`: numbered dot with a 2 pt connector down to the next stop (none after the last).
    private func stopRow(index: Int, tree: L05Tree, last: Bool) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Text("\(index + 1)")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: stopSide, height: stopSide)
                .background(L05XmsSwatch(index: routeIndex).clipShape(Circle()))
            VStack(alignment: .leading, spacing: 0) {
                L05Text(copy: tree.name, style: .footnote, weight: .bold)
                Text(stopLine(tree))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, L05XmsGap.fourteen)
        .background(alignment: .topLeading) {
            if !last {
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(0.15))
                    .frame(width: L05XmsGap.hair)
                    .frame(maxHeight: .infinity)
                    .padding(.top, stopSide)
                    .padding(.leading, (stopSide - L05XmsGap.hair) / 2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func stopLine(_ tree: L05Tree) -> String {
        let address = L05Format.prefix(tree.address, lang)
        if tree.paid {
            return lang == .en ? "\(address) · Ticket required" : "\(address) · 需购票"
        }
        return address
    }

    /// `.§flip`: 40 % black scrim (instant) + unfolding sweater card; any tap pushes xmas-hunt.
    private var flip: some View {
        L05XmsTap(scale: 1, haptic: .medium) { depart() } label: {
            ZStack {
                CheinColor.primaryText.opacity(0.4)
                L05XmsFlipCard(
                    title: route.name,
                    line: CheinCopy(
                        zh: "\(city.name.zh) · \(route.stops.count) 棵树 · 一个狄更斯的圣诞故事",
                        en: "\(city.name.en) · \(route.stops.count) \(route.stops.count == 1 ? "tree" : "trees") · A Dickens Christmas story"
                    )
                )
                .id("\(city.id)-\(routeIndex)-\(paneTick)")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(CheinCopy(zh: "出发", en: "Go").text(lang)))
    }

    // MARK: actions

    /// 出发. Live, the card is gone when the player comes back from the topic: the picked route stays.
    private func depart() {
        let link = huntLink
        if hunt != nil { state = "picked" }
        l05.open(link)
    }

    private func pick(_ index: Int) {
        guard !reading else { return }
        routeIndex = index
        if state == "picked" {
            paneTick += 1
        } else {
            state = "picked"
        }
    }

    private func say(_ copy: CheinCopy) {
        toastTick += 1
        let tick = toastTick
        toast = copy
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if toastTick == tick { toast = nil }
        }
    }
}

/// Full sheet `book`: 城 · 圣诞树图鉴, 2 / n lit, 3-column grid (lit / unlit / 需购票), per-tree toasts, 好.
fileprivate struct L05XmsBookSheet: View {
    let city: L05City
    /// Trees lit in this city; nil: no number is known, none is drawn.
    let lit: Int?
    /// Which tree is lit is known only for samples. Live knows the count, not the trees: no per-tree state, no tap.
    let perTree: Bool
    var say: (CheinCopy) -> Void
    @Environment(\.l05DismissSheet) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let lit {
                    L05Text(
                        copy: CheinCopy(zh: "\(lit) / \(city.trees.count) 棵已点亮", en: "\(lit) / \(city.trees.count) trees lit"),
                        style: .footnote,
                        color: CheinColor.textSecondary,
                        align: .center
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, CheinRadius.s)
                }
                LazyVGrid(
                    // One tree a row at the accessibility sizes: a third of the width breaks the names inside words.
                    columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: typeSize.isAccessibilitySize ? 1 : 3),
                    spacing: CheinRadius.xs
                ) {
                    ForEach(Array(city.trees.enumerated()), id: \.offset) { index, tree in
                        cell(tree, index: index)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
        }
        .scrollIndicators(.hidden)
        .l05AlbSheetFoot {
            CheinButton(CheinCopy(zh: "好", en: "OK").text(lang)) { dismiss() }
        }
    }

    @ViewBuilder private func cell(_ tree: L05Tree, index: Int) -> some View {
        if perTree {
            let isLit = index < (self.lit ?? 0)
            let status: CheinCopy = isLit
                ? CheinCopy(zh: "已点亮", en: "Lit up")
                : (tree.paid ? CheinCopy(zh: "需购票", en: "Ticket required") : CheinCopy(zh: "未点亮", en: "Not lit"))
            L05XmsTap(scale: 0.96) {
                // Prototype `run()`: a data-toast inside a sheet closes the sheet, then the toast reports the tree.
                dismiss()
                say(CheinCopy(
                    zh: "\(tree.name.zh) · \(isLit ? "已点亮" : "还没去过")",
                    en: "\(tree.name.en) · \(isLit ? "Lit up" : "Haven't been")"
                ))
            } label: {
                card(tree, index: index, lit: isLit, status: status)
            }
            .accessibilityLabel(Text("\(tree.name.text(lang)), \(status.text(lang))"))
        } else {
            // Live: the tree in colour with its name; 需购票 is the catalogue's own fact, a lit state is not known.
            let status: CheinCopy? = tree.paid ? CheinCopy(zh: "需购票", en: "Ticket required") : nil
            card(tree, index: index, lit: true, status: status)
                .accessibilityElement(children: .combine)
        }
    }

    private func card(_ tree: L05Tree, index: Int, lit: Bool, status: CheinCopy?) -> some View {
        VStack(spacing: 0) {
            Color.clear
                .aspectRatio(typeSize.isAccessibilitySize ? 2 : 1, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    ZStack {
                        if index % 4 == 3 {
                            L05XmsKnit()
                        } else {
                            L05XmsCover(index: index + 1)
                        }
                    }
                    .grayscale(lit ? 0 : 1)
                    .overlay {
                        if !lit {
                            CheinColor.primaryText.opacity(0.6)
                        }
                    }
                }
                .clipped()
            L05Text(copy: tree.name, style: .caption, weight: .bold, align: .center)
                .padding(.horizontal, L05XmsGap.tiny)
                .padding(.top, L05XmsGap.tiny)
            if let status {
                L05Text(copy: status, style: .caption, color: CheinColor.textTertiary, align: .center)
                    .padding(.horizontal, L05XmsGap.tiny)
            }
        }
        .padding(.bottom, L05XmsGap.six)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(CheinColor.textPrimary.opacity(0.06))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .contentShape(CheinRadius.continuous(CheinRadius.s))
    }
}
