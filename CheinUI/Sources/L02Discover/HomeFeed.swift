import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// 首页 feed / 发现 (proto/integrated-1218 home-search/zzz-a1-1219f.js `home-feed`, Direction A 朱印):
/// 推荐主题 perforated-stamp rail · 附近 72 pt list · 季节限定 card + cities · 发起 three rows · 发现 segmented feed
/// of image-over-text cards. System bar (发现, 扫一扫 / 搜索 / 通知), system scroll and pull-to-refresh.
/// Covers: splash ad and the Christmas promo (full-screen covers), home-city location consent, offline banner.
struct L02HomeFeed: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l02MerchantAccess) private var merchantAccess
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.l02Pushed) private var pushed
    @Environment(\.cheinPushedPage) private var hostPushed
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode = ""
    @State private var segment = 0
    @State private var extra: [L02FeedCard] = []
    @State private var moreFailed: Set<Int> = []
    @State private var retryingMore: Set<Int> = []
    @State private var loadingMore = false
    @State private var address: (String, String)?
    @State private var citySheet = false
    @State private var splashStart = Date()
    @State private var promoIn = false
    @State private var locating = false
    @State private var retrying = false
    @State private var pullTicks = 0
    @State private var settleTicks = 0
    // Live data (nil: prototype sample data).
    @State private var liveReco: [L02Topic]?
    @State private var liveNearby: [L02Topic]?
    @State private var liveUpcoming: [L02Upcoming]?
    @State private var liveStream: [[L02FeedCard]] = [[], []]
    @State private var liveNext: [Int] = [1, 1]
    @State private var liveMore: [Bool] = [false, false]
    /// Live reads that failed on the last load: 0 推荐主题, 1 附近活动, 2 即将开始, 3 主题 stream, 4 活动 stream.
    /// With the page otherwise loaded, a failed or empty section shows its own state instead of a blank rail.
    @State private var liveFailed: Set<Int> = []

    private var live: String { mode.isEmpty ? state : mode }
    private var isLive: Bool { L02Live.data != nil }

    private var recoTopics: [L02Topic] { liveReco ?? L02Topics.reco }
    private var nearbyTopics: [L02Topic] { liveNearby ?? L02Topics.nearby }
    private var upcomingItems: [L02Upcoming] { liveUpcoming ?? L02UpcomingEvents.all }

    private var covered: Bool { live == "promo" || live == "splash" }
    private var loading: Bool { live == "loading" }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                page
                    .padding(.bottom, CheinSpace.sectionTop)
            }
            .refreshable { await pullRefresh() }
            .accessibilityHidden(covered)
            if live == "locate" {
                if typeSize.isAccessibilitySize {
                    ScrollView { locate }
                } else {
                    locate
                }
            }
            if let address {
                L02AddressPanel(name: address.0, address: address.1, onClose: { self.address = nil }) { outcome in
                    self.address = nil
                    session.say(outcome, lang)
                }
            }
            if citySheet {
                L02MCCitySheet(onClose: { citySheet = false })
                    .zIndex(1)
            }
        }
        .navigationTitle(CheinCopy(zh: "发现", en: "Discover").text(lang))
        .l02TitleMode(large: false)
        .toolbar {
            if !pushed && !hostPushed && (session.stack.count > 1 || CheinRoute.hasExit) {
                ToolbarItem(placement: .l02Lead) { CheinBackButton { session.pop() } }
            }
            ToolbarItem(placement: .l02Trail) { navTrailing }
                // The bell badge sits past the bell's corner: the shared iOS 26 glass capsule clipped it.
                .l02OwnGlass()
        }
        .modifier(L02HFCover(isPresented: coverBinding("splash")) { splash })
        .modifier(L02HFCover(isPresented: coverBinding("promo")) { promo })
        .l02PaperScreen()
        .cheinHaptic(.light, trigger: pullTicks)
        .cheinHaptic(.success, trigger: settleTicks)
        .onAppear {
            if mode.isEmpty { mode = isLive ? "loading" : state }
            moreFailed = state == "load-more-error" && !isLive ? [0, 1] : []
            splashStart = Date()
        }
        .task { await loadLive() }
    }

    /// Splash and promo are full-screen covers (`cover.full`); dismissing either returns to the feed.
    private func coverBinding(_ which: String) -> Binding<Bool> {
        Binding(
            get: { live == which },
            set: { shown in if !shown && live == which { mode = "normal" } }
        )
    }

    // MARK: - live data (首页 rails + 主题 / 活动 stream, the reads the old home made)

    private func loadLive() async {
        guard let data = L02Live.data else { return }
        let firstRead = liveReco == nil && liveStream[0].isEmpty && liveStream[1].isEmpty
        if firstRead { mode = "loading" }
        async let reco = data.l02HomeSection(.recommended)
        async let near = data.l02HomeSection(.nearby)
        async let soon = data.l02HomeSection(.upcoming)
        async let topics = data.l02FeedPage(kind: .topic, page: 1)
        async let events = data.l02FeedPage(kind: .activity, page: 1)
        let loads: [CheinLoad<[L02LiveCard]>] = [await reco, await near, await soon]
        let pages: [CheinLoad<L02LivePage>] = [await topics, await events]
        guard !Task.isCancelled else { return }
        var failures = 0
        var rows = 0
        for load in loads {
            if case .failed = load { failures += 1 }
            rows += L02Live.value(load)?.count ?? 0
        }
        for load in pages {
            if case .failed = load { failures += 1 }
            rows += L02Live.value(load)?.cards.count ?? 0
        }
        withAnimation(CheinMotion.push) {
            liveReco = (L02Live.value(loads[0]) ?? []).map { L02Live.topic($0) }
            liveNearby = (L02Live.value(loads[1]) ?? []).map { L02Live.topic($0) }
            liveUpcoming = (L02Live.value(loads[2]) ?? []).map { L02Live.upcoming($0) }
            for kind in 0..<2 {
                let page = L02Live.value(pages[kind])
                liveStream[kind] = (page?.cards ?? []).map { L02Live.feedCard($0) }
                liveNext[kind] = (page?.page ?? 0) + 1
                liveMore[kind] = page?.hasMore ?? false
            }
            moreFailed = []
            var failed: Set<Int> = []
            for index in 0..<loads.count {
                if case .failed = loads[index] { failed.insert(index) }
            }
            for index in 0..<pages.count {
                if case .failed = pages[index] { failed.insert(3 + index) }
            }
            liveFailed = failed
            if failures == loads.count + pages.count {
                mode = "error"
            } else if rows == 0 {
                mode = failures > 0 ? "error" : "empty"
            } else {
                mode = "normal"
            }
        }
    }

    private func loadLiveMore(_ kind: Int) async {
        guard let data = L02Live.data, liveMore[kind], !loadingMore else { return }
        loadingMore = true
        let result = await data.l02FeedPage(kind: kind == 0 ? .topic : .activity, page: liveNext[kind])
        loadingMore = false
        retryingMore.remove(kind)
        switch result {
        case .loaded(let page):
            let seen = Set(liveStream[kind].map(\.id))
            withAnimation(CheinMotion.push) {
                liveStream[kind] += page.cards.filter { !seen.contains($0.id) }.map { L02Live.feedCard($0) }
                liveNext[kind] = page.page + 1
                liveMore[kind] = page.hasMore
                moreFailed.remove(kind)
            }
        case .empty:
            liveMore[kind] = false
        case .failed:
            withAnimation(CheinMotion.push) { _ = moreFailed.insert(kind) }
        case .loading:
            break
        }
    }

    // MARK: - pull to refresh (proto core/zz-flow.js: light at the threshold, 已刷新 toast, success when the ring settles)

    private func pullRefresh() async {
        pullTicks += 1
        if isLive {
            if live == "normal" { mode = "refreshing" }
            await loadLive()
            // u3-allin-1226: 已刷新 and the success tap only when every read answered; a failed read shows its own
            // error box or section retry row instead of a toast that says it worked.
            if liveFailed.isEmpty && mode != "error" {
                session.say(CheinCopy(zh: "已刷新", en: "Up to date"), lang)
                settleTicks += 1
            }
            return
        }
        session.say(CheinCopy(zh: "已刷新", en: "Up to date"), lang)
        try? await Task.sleep(nanoseconds: L02HFTime.ns(1.4))
        settleTicks += 1
        if live == "refreshing" || live == "error" {
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    // MARK: - nav (zz-discover adds 扫一扫 before 搜索; the bell carries the unread badge)

    private var navTrailing: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            L02SNGlassButton(system: "qrcode.viewfinder", label: CheinCopy(zh: "扫一扫", en: "Scan")) { session.open(CheinLink.to("scan-entry")) }
            L02SNGlassButton(system: "magnifyingglass", label: L02Copy.search) { session.open(CheinLink.to("search")) }
            L02SNGlassButton(
                system: "bell",
                label: session.unread > 0
                    ? CheinCopy(zh: "通知，\(session.unread) 条未读", en: "Notifications, \(session.unread) unread")
                    : CheinCopy(zh: "通知", en: "Notifications")
            ) { session.open(CheinLink.to("notifications")) }
            .overlay(alignment: .topTrailing) {
                if session.unread > 0 {
                    Text(verbatim: session.unread > 99 ? "99+" : "\(session.unread)")
                        .font(.chein(.caption, weight: .bold))
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 5)
                        .frame(minWidth: L02HFMetric.badge, minHeight: L02HFMetric.badge)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .offset(x: 4, y: -4)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }
    // MARK: - splash (`.a1-splash`: three ads, progress bars, 跳过, date + serif title)

    private var splash: some View {
        TimelineView(.animation) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(splashStart))
            let ad = min(2, Int(elapsed / L02HFTime.adSeconds))
            splashFace(ad: ad, elapsed: elapsed)
        }
        .ignoresSafeArea()
    }

    private func splashFace(ad: Int, elapsed: Double) -> some View {
        ZStack(alignment: .topLeading) {
            splashWash(ad)
                .id(ad)
                .transition(.opacity)
                .accessibilityLabel(Text(CheinCopy(zh: "开屏广告", en: "Splash ad").text(lang)))
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.55), CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinRadius.xs / 2) {
                    ForEach(0..<3, id: \.self) { index in
                        splashBar(fill: splashFill(index, elapsed))
                    }
                }
                .padding(.top, CheinSpace.rowHeight)
                .accessibilityHidden(true)
                HStack {
                    Spacer()
                    Button {
                        withAnimation(CheinMotion.glass) { mode = "normal" }
                    } label: {
                        Text(CheinCopy(zh: "跳过", en: "Skip").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(L02PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "跳过开屏", en: "Skip splash screen").text(lang)))
                }
                .padding(.top, CheinSpace.cardGap * 0.75)
                Spacer()
                // `.a1-splash .tx`: 13 pt date, then the 34 pt serif title, 72 pt above the bottom.
                Text(L02HFCopy.xmasDates.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                Text(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol").text(lang))
                    .font(.cheinSeal(size: 34))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .padding(.top, 6)
                    .padding(.bottom, 72)
            }
            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
        }
        .animation(CheinMotion.glass, value: ad)
    }

    private func splashFill(_ index: Int, _ elapsed: Double) -> CGFloat {
        let local = (elapsed - Double(index) * L02HFTime.adSeconds) / L02HFTime.adSeconds
        return CGFloat(min(1, max(0, local)))
    }

    private func splashBar(fill: CGFloat) -> some View {
        Capsule()
            .fill(CheinColor.primaryFill.opacity(0.3))
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(CheinColor.primaryFill)
                    .scaleEffect(x: max(fill, 0.001), anchor: .leading)
            }
            .frame(height: L02HFMetric.bar)
            .clipShape(Capsule())
    }

    /// feed.js splash: three ads rotate every 3 s (fe-night · fog · friends).
    private func splashWash(_ ad: Int) -> some View {
        CheinPicture(L02Pic.splashAds[min(max(ad, 0), L02Pic.splashAds.count - 1)])
    }

    /// `.a1-promo`: 300 pt card — 220 pt picture, 颂 seal hanging over the body, date, title, 去看看; ✕ below.
    private var promo: some View {
        ZStack {
            Color.black.opacity(reduceTransparency ? 0.8 : 0.55)
                .opacity(promoIn ? 1 : 0)
                .ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                promoContent.fixedSize(horizontal: false, vertical: true)
                ScrollView { promoContent }
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { promoIn = true }
        }
        .onDisappear { promoIn = false }
    }

    private var promoContent: some View {
        VStack(spacing: 18) {
            promoCard
                .scaleEffect(promoIn || reduceMotion ? 1 : 0.9)
                .offset(y: promoIn || reduceMotion ? 0 : CheinSpace.rowHeight * 0.65)
            CheinGlassClose { withAnimation(CheinMotion.glass) { mode = "normal" } }
                .accessibilityLabel(Text(L02Copy.close.text(lang)))
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .opacity(promoIn ? 1 : 0)
    }

    private var promoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPicture(L02Pic.splashAds[0])
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(L02HFCopy.xmasDates.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinSealTone.ink2)
                Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinSealTone.ink)
                    .l02Wrap()
                    .padding(.top, 4)
                    .padding(.bottom, 14)
                CheinSealPrimaryButton(CheinCopy(zh: "去看看", en: "Take a look").text(lang)) {
                    withAnimation(CheinMotion.glass) { mode = "normal" }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: L02HFTime.ns(0.4))
                        session.open(CheinLink.to("xmas-intro"))
                    }
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .overlay(alignment: .topTrailing) {
                CheinSeal("颂", size: 44, rotation: -6)
                    .offset(x: -18, y: -22)
            }
        }
        .background(CheinSealTone.card)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .frame(maxWidth: 300)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol").text(lang)))
    }
    private var locate: some View {
        L02HomeCityConsentCard(busy: locating, onDecline: {
            guard !locating else { return }
            withAnimation(CheinMotion.push) { mode = "normal" }
            session.say(CheinCopy(zh: "已使用默认城市：\(session.city.zh)", en: "Using default city: \(session.city.en)"), lang)
        }, onAgree: { allowLocation() })
    }

    /// `data-busy` (900 ms, success haptic) → state normal, then `data-hs-after` toast at 950 ms.
    private func allowLocation() {
        guard !locating else { return }
        locating = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02HFTime.ns(1.8))
            locating = false
            settleTicks += 1
            withAnimation(CheinMotion.push) { mode = "normal" }
            try? await Task.sleep(nanoseconds: L02HFTime.ns(0.1))
            session.say(CheinCopy(zh: "已定位到上海市", en: "Located in Shanghai"), lang)
        }
    }

    /// P.ui.error retry: busy 900 ms, success haptic, state → normal.
    private func retry() {
        guard !retrying else { return }
        retrying = true
        if isLive {
            Task { @MainActor in
                await loadLive()
                retrying = false
                settleTicks += 1
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02HFTime.ns(1.8))
            retrying = false
            settleTicks += 1
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    // MARK: - page (A1 sections, top to bottom)

    @ViewBuilder
    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            if live == "refreshing" {
                L02RefreshPill(text: CheinCopy(zh: "更新中…", en: "Updating…").text(lang))
                    .padding(.top, CheinRadius.xs)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
            if live == "offline" {
                L02HFErrBanner(text: L02Copy.offline.text(lang))
                    .padding(.top, CheinRadius.xs)
                    .transition(.opacity)
            }
            if live == "error" {
                G1CUnavailable(
                    symbol: "wifi.slash",
                    title: CheinCopy(zh: "首页内容加载失败", en: "Couldn't load the home page").text(lang),
                    detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again").text(lang),
                    actionTitle: L02Copy.retry.text(lang),
                    busy: retrying
                ) { retry() }
            } else if live == "empty" && isLive {
                // u3-allin-1226: the live feed is read without a city (`l02HomeSection` / `l02FeedPage` take none), so
                // neither the city nor 切换城市, which only said 已切换 and showed the same page (topic-list does the same).
                G1CUnavailable(
                    symbol: L02HFSymbol.route,
                    title: CheinCopy(zh: "还没有主题", en: "No themes yet").text(lang)
                )
            } else if live == "empty" {
                G1CUnavailable(
                    symbol: L02HFSymbol.route,
                    title: CheinCopy(zh: "\(session.city.short(.zh))还没有主题", en: "No themes in \(session.city.short(.en)) yet").text(lang),
                    actionTitle: L02Copy.switchCity.text(lang)
                ) { citySheet = true }
            } else {
                recoSection
                nearSection
                if !loading {
                    if !isLive || L02HFSeason.showing(Date()) { seasonSection }
                    makeSection
                }
                feedSection
            }
        }
        .animation(CheinMotion.push, value: live)
    }

    private func section<Content: View>(_ title: CheinCopy, top: CGFloat = CheinSealMetric.section, more: CheinCopy? = nil, action: (() -> Void)? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinSealSectionHeader(title.text(lang), more: more?.text(lang), action: action)
                .padding(.bottom, 12)
            content()
        }
        .padding(.top, top)
    }

    // MARK: - 推荐主题 (`.a1-rail` of `.a1-tcard`: 228 × 270 stamp, dot, title, meta)

    private var recoSection: some View {
        section(CheinCopy(zh: "推荐主题", en: "Featured themes"), top: CheinRadius.xs, more: L02Copy.all, action: {
            session.open(CheinLink.to("topic-list"))
        }) {
            if loading {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(0..<2, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: 10) {
                            G1CSkeletonBlock(height: L02HFMetric.stampHeight, radius: 4, width: L02HFMetric.stampWidth)
                            G1CSkeletonBlock(height: 16, radius: 4, width: L02HFMetric.stampWidth * 0.6)
                        }
                    }
                }
                .padding(.horizontal, CheinSealMetric.side)
                // minWidth 0: the two 228 pt stamps are wider than the screen; without it the row widened the
                // whole page and pushed every section off the leading edge (home-feed@loading).
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            } else if isLive && recoTopics.isEmpty {
                if liveFailed.contains(0) {
                    G1CUnavailable(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load featured themes").text(lang),
                        actionTitle: L02Copy.retry.text(lang),
                        busy: retrying
                    ) { retry() }
                } else {
                    // Live only: the rail is read without a city, so no 切换城市 (it would change nothing).
                    G1CUnavailable(
                        symbol: L02HFSymbol.route,
                        title: CheinCopy(zh: "还没有推荐主题", en: "No featured themes yet").text(lang)
                    )
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(recoTopics) { topic in recoCard(topic) }
                    }
                    .scrollTargetLayout()
                    .padding(.top, 4)
                    .padding(.bottom, 8)
                }
                .contentMargins(.horizontal, CheinSealMetric.side, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }

    private func recoCard(_ topic: L02Topic) -> some View {
        Button { session.open(CheinLink.to("topic-detail"), item: topic.id) } label: {
            VStack(alignment: .leading, spacing: 0) {
                CheinStamp(width: L02HFMetric.stampWidth, height: L02HFMetric.stampHeight) {
                    L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id), title: topic.title.text(lang))
                }
                .padding(.bottom, 12)
                CheinSealDot(
                    topic.beta ? CheinCopy(zh: "Beta 试玩", en: "Beta play").text(lang) : topic.tag.text(lang),
                    tone: topic.beta ? CheinSealTone.warn : CheinSealTone.accent
                )
                .padding(.bottom, 4)
                Text(topic.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinSealTone.ink)
                    .lineLimit(1)
                Text(topic.line.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinSealTone.ink2)
                    .lineLimit(1)
                    .padding(.top, 2)
            }
            .frame(width: L02HFMetric.stampWidth, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text("\(topic.title.text(lang))，\(topic.line.text(lang))"))
    }

    // MARK: - 附近 (`.a1-list` of 72 pt rows; more → 官方活动)

    private var nearSection: some View {
        section(CheinCopy(zh: "附近", en: "Nearby"), more: CheinCopy(zh: "官方活动", en: "Official events"), action: {
            session.open(CheinLink.to("activity-list"))
        }) {
            if loading {
                // Reference home-feed@loading: the 附近 card keeps three rows (thumb + two lines).
                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 12) {
                            G1CSkeletonBlock(height: 44, radius: 8, width: 44)
                            VStack(alignment: .leading, spacing: 6) {
                                G1CSkeletonBlock(height: 12, radius: 4, width: 140)
                                G1CSkeletonBlock(height: 10, radius: 4, width: 90)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: CheinSealMetric.row)
                    }
                }
                .background(CheinColor.surface.opacity(0.5), in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSealMetric.side)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            } else if isLive && nearbyTopics.isEmpty && upcomingItems.isEmpty {
                if liveFailed.contains(1) || liveFailed.contains(2) {
                    G1CUnavailable(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "附近活动加载失败", en: "Couldn't load nearby events").text(lang),
                        actionTitle: L02Copy.retry.text(lang),
                        busy: retrying
                    ) { retry() }
                } else {
                    // Live only: the rail is read without a city, so no 切换城市 (it would change nothing).
                    G1CUnavailable(
                        symbol: "mappin.and.ellipse",
                        title: CheinCopy(zh: "附近暂时没有主题", en: "No themes nearby right now").text(lang)
                    )
                }
            } else {
                CheinSealList(nearRows)
            }
        }
    }

    private var nearRows: [CheinSealRowModel] {
        let topics = nearbyTopics.map { topic in
            CheinSealRowModel(
                id: "near." + topic.id,
                lead: .picture(AnyView(L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id)))),
                title: topic.title.text(lang),
                subtitle: AnyView(Text(topic.kind.text(lang))),
                value: topic.dist.map { $0.text(lang).replacingOccurrences(of: "km", with: " km") }
            ) { session.open(CheinLink.to("topic-detail"), item: topic.id) }
        }
        let soon = upcomingItems.map { item in
            CheinSealRowModel(
                id: "soon." + item.id,
                lead: .picture(AnyView(L02LivePicture(url: item.cover, fallback: L02Pic.activity(item.id) ?? L02Pic.license))),
                title: item.name.text(lang),
                subtitle: AnyView(CheinSealDot(item.remaining.text(lang), tone: CheinSealTone.warn))
            ) { session.open(CheinLink.to(item.page), item: item.id) }
        }
        return topics + soon
    }

    // MARK: - 季节限定 (`.a1-season` 300 pt card + `.a1-cities` rail)

    private var seasonSection: some View {
        section(CheinCopy(zh: "季节限定", en: "Seasonal")) {
            VStack(alignment: .leading, spacing: 0) {
                Button { session.open(CheinLink.to("xmas-intro")) } label: {
                    seasonCard
                }
                .buttonStyle(CheinSealPressStyle())
                .padding(.horizontal, CheinSealMetric.side)
                .accessibilityLabel(Text(CheinCopy(zh: "圣诞颂歌，\(L02HFCopy.xmasDates.zh)", en: "Christmas Carol, \(L02HFCopy.xmasDates.en)").text(lang)))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(L02XmasCities.all) { city in cityChip(city) }
                    }
                    .padding(.top, 14)
                    .padding(.bottom, 2)
                }
                .contentMargins(.horizontal, CheinSealMetric.side, for: .scrollContent)
            }
        }
    }

    private var seasonCard: some View {
        ZStack(alignment: .bottomLeading) {
            CheinSealTone.ground
            CheinPicture(L02Pic.xmas("gz"))
                .opacity(0.82)
                .accessibilityHidden(true)
            LinearGradient(
                stops: [
                    .init(color: CheinSealTone.ground.opacity(0), location: 0.35),
                    .init(color: CheinSealTone.ground.opacity(0.9), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                Text(L02HFCopy.xmasDates.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinSealTone.ink2)
                Text(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol").text(lang))
                    .font(.cheinSeal(size: 32))
                    .foregroundStyle(CheinSealTone.ink)
                    .l02Wrap()
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                Text(CheinCopy(
                    zh: "\(L02XmasCities.all.count) 座城 · \(L02XmasCities.trees) 棵树",
                    en: "\(L02XmasCities.all.count) cities · \(L02XmasCities.trees) trees"
                ).text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinSealTone.ink2)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .topTrailing) {
            CheinSeal("颂", size: 46, rotation: -7)
                .padding(18)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: CheinSealMetric.hero, style: .continuous))
    }

    /// `.a1-city2`: 56 pt card chip, 40 pt picture, city name and tree count.
    private func cityChip(_ city: L02Xmas) -> some View {
        let name = city.name.text(lang).components(separatedBy: " · ").first ?? city.name.text(lang)
        return Button { session.open(CheinLink.to("xmas-hunt"), params: ["city": city.id]) } label: {
            HStack(spacing: 10) {
                CheinPicture(L02Pic.xmas(city.id))
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinSealTone.ink)
                        .lineLimit(1)
                    Text(CheinCopy(zh: "\(city.trees) 棵树", en: "\(city.trees) trees").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinSealTone.ink2)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .frame(minHeight: 56)
            .background(CheinSealTone.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "进入\(name)，\(city.trees) 棵树", en: "Enter \(name), \(city.trees) trees").text(lang)))
    }

    // MARK: - 发起 (three tiled rows: 发布 · 俱乐部 · 商家)

    private var makeSection: some View {
        section(CheinCopy(zh: "发起", en: "Start something")) {
            CheinSealList(makeRows)
        }
    }

    private var makeRows: [CheinSealRowModel] {
        var rows: [CheinSealRowModel] = [
            CheinSealRowModel(
                id: "make.publish",
                lead: .icon("doc.badge.plus", tint: CheinSealTone.seal),
                title: CheinCopy(zh: "发布城市主题", en: "Publish a city theme").text(lang),
                subtitle: AnyView(Text(CheinCopy(zh: "地点 + 玩法 + 故事", en: "Places + games + a story").text(lang)))
            ) {
                // `{ tab: 'publish' }`: the 发布 tab's root page is the template library (proto P.roots).
                if let rootTab { rootTab("template", nil, nil) } else { session.open(CheinLink.to("template")) }
            }
        ]
        // u3-allin2-1226: live, 创建俱乐部 follows the club-hosting gate of Settings and the Clubs ＋ menu; samples keep it.
        let clubOpen: Bool = L02Live.data?.l02ClubHostingOpen ?? true
        if clubOpen {
            rows.append(CheinSealRowModel(
                id: "make.club",
                lead: .icon("person.2.fill", tint: CheinSealTone.tileJade),
                title: CheinCopy(zh: "创建俱乐部", en: "Start a club").text(lang),
                subtitle: AnyView(Text(CheinCopy(zh: "带同好走城市", en: "Walk the city with your people").text(lang)))
            ) { session.open(CheinLink.to("club-apply")) })
        }
        if merchantAccess == .preview {
            rows.append(CheinSealRowModel(
                id: "make.merchant",
                lead: .icon("storefront.fill", tint: CheinSealTone.tileGold),
                title: CheinCopy(zh: "成为商家", en: "Become a merchant").text(lang),
                subtitle: AnyView(Text(CheinCopy(zh: "让你的店成为一站", en: "Make your shop a stop").text(lang)))
            ) { session.open(CheinLink.to("merchant-intro")) })
        }
        return rows
    }

    // MARK: - 发现 (segmented 主题 / 活动 + `.a1-fcard` stream)

    private var feedSection: some View {
        section(CheinCopy(zh: "发现", en: "Discover")) {
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperSegmented([L02Copy.themes.text(lang), L02Copy.events.text(lang)], selection: $segment)
                    .padding(.horizontal, CheinSealMetric.side)
                Color.clear.frame(height: 20).accessibilityHidden(true)
                pane(segment)
                    .id(segment)
                    .transition(.opacity)
            }
            .animation(CheinMotion.push, value: segment)
        }
    }

    @ViewBuilder
    private func pane(_ kind: Int) -> some View {
        let noun = kind == 0 ? L02Copy.themes : L02Copy.events
        if loading {
            VStack(alignment: .leading, spacing: 28) {
                ForEach(0..<2, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 12) {
                        G1CSkeletonBlock(height: L02HFMetric.cover)
                        G1CSkeletonBlock(height: 18, radius: 4, width: CheinSpace.rowHeight * 3)
                    }
                }
            }
            .padding(.horizontal, CheinSealMetric.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        } else {
            let cards = isLive ? liveStream[kind] : (kind == 0 ? L02Feed.topics + extra : L02Feed.activities)
            LazyVStack(alignment: .leading, spacing: 0) {
                if isLive && cards.isEmpty && liveFailed.contains(3 + kind) {
                    G1CUnavailable(
                        symbol: "wifi.slash",
                        // ui-3 12-24 11:07: the theme rail's failure is 推荐主题加载失败, as topic-list.
                        title: (kind == 0 ? CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load featured themes")
                                          : CheinCopy(zh: "\(noun.zh)加载失败", en: "Couldn't load events")).text(lang),
                        actionTitle: L02Copy.retry.text(lang),
                        busy: retrying
                    ) { retry() }
                } else if isLive && cards.isEmpty {
                    G1CUnavailable(
                        symbol: kind == 0 ? L02HFSymbol.route : "calendar",
                        title: CheinCopy(zh: "暂时没有\(noun.zh)", en: kind == 0 ? "No themes right now" : "No events right now").text(lang)
                    )
                }
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    feedItem(card, index: isLive ? index % 20 : (index < L02Feed.topics.count || kind == 1 ? index : index - L02Feed.topics.count))
                }
                footer(kind)
            }
        }
    }

    @ViewBuilder
    private func footer(_ kind: Int) -> some View {
        let noun = kind == 0 ? L02Copy.themes : L02Copy.events
        if moreFailed.contains(kind) {
            // `A1.list([{ icon: 'wifioff', title: 更多…没有加载出来, sub: 点按重试, dense }])`.
            CheinSealList([
                CheinSealRowModel(
                    id: "more.retry.\(kind)",
                    lead: .icon(retryingMore.contains(kind) ? "arrow.clockwise" : "wifi.slash", tint: CheinPaper.warnTint),
                    title: CheinCopy(zh: "更多\(noun.zh)加载失败", en: kind == 0 ? "Couldn't load more themes" : "Couldn't load more events").text(lang),
                    subtitle: AnyView(Text((retryingMore.contains(kind) ? CheinCopy(zh: "正在加载", en: "Loading") : CheinCopy(zh: "点按重试", en: "Tap to retry")).text(lang))),
                    dense: true
                ) { retryMore(kind) }
            ])
            .padding(.bottom, 28)
            .transition(.opacity)
        } else if isLive {
            if liveMore[kind] {
                loadingRow
                    .onAppear { Task { @MainActor in await loadLiveMore(kind) } }
            } else if !liveStream[kind].isEmpty {
                endText
            }
        } else if kind == 0, extra.isEmpty {
            loadingRow
                .onAppear { loadMore() }
        } else {
            endText
        }
    }

    /// `.a1-loadrow`: spinner + 正在加载.
    private var loadingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(CheinSealTone.ink2)
            Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinSealTone.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 28)
        .accessibilityElement(children: .combine)
    }

    /// `.a1-endrow`: 没有更多了.
    private var endText: some View {
        Text(CheinCopy(zh: "没有更多了", en: "No more").text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinSealTone.ink3)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .padding(.bottom, 28)
    }
    /// IntersectionObserver on the end marker → append the next page once after 700 ms.
    private func loadMore() {
        guard extra.isEmpty, !loadingMore, !moreFailed.contains(0) else { return }
        loadingMore = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02HFTime.ns(1.4))
            withAnimation(CheinMotion.push) { extra = L02Feed.moreTopics }
            loadingMore = false
        }
    }

    /// 重试 in the load-more banner: spinner for 800 ms, append (themes), banner → · 没有更多了 ·.
    private func retryMore(_ kind: Int) {
        guard !retryingMore.contains(kind) else { return }
        retryingMore.insert(kind)
        if isLive {
            Task { @MainActor in await loadLiveMore(kind) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L02HFTime.ns(1.6))
            withAnimation(CheinMotion.push) {
                if kind == 0 { extra = L02Feed.moreTopics }
                moreFailed.remove(kind)
            }
            retryingMore.remove(kind)
        }
    }


    /// `.a1-fcard`: 210 pt picture (20 pt radius), then eyebrow, 20 pt title and 价格 · 时间 · 地点; rises in.
    private func feedItem(_ card: L02FeedCard, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { session.open(CheinLink.to(card.page), item: card.id) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        CheinSealTone.raised
                        L02LivePicture(url: card.cover, fallback: card.page == "activity-detail" ? (L02Pic.activity(card.id) ?? L02Pic.license) : L02Pic.topic(card.id))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: L02HFMetric.cover)
                    .clipShape(RoundedRectangle(cornerRadius: CheinSealMetric.group, style: .continuous))
                    Text(card.eyebrow.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinSealTone.accent)
                        .lineLimit(1)
                        .padding(.top, 14)
                        .padding(.horizontal, 2)
                    Text(card.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinSealTone.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .padding(.top, 2)
                        .padding(.horizontal, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CheinSealPressStyle())
            .accessibilityLabel(Text(card.spokenText(lang)))
            HStack(spacing: 6) {
                if let price = card.priceText(lang) {
                    Text(price)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinSealTone.ink)
                        .accessibilityHidden(true)
                    Text(verbatim: "·").accessibilityHidden(true)
                }
                Text(card.time.text(lang)).lineLimit(1).accessibilityHidden(true)
                Text(verbatim: "·").accessibilityHidden(true)
                // The place opens the address panel (map / copy), as the old 地点 row did.
                Button { address = (card.name.text(lang), card.place.text(lang)) } label: {
                    Text(card.place.text(lang))
                        .lineLimit(1)
                        .frame(minHeight: CheinHit.minimum - 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CheinSealPressStyle(fade: true))
                .accessibilityLabel(Text(CheinCopy(zh: "在地图中打开 \(card.place.zh)", en: "Open in Maps \(card.place.en)").text(lang)))
            }
            .font(.chein(.subhead))
            .foregroundStyle(CheinSealTone.ink2)
            .padding(.top, 2)
            .padding(.horizontal, 2)
        }
        .padding(.horizontal, CheinSealMetric.side)
        .padding(.bottom, 28)
        .modifier(L02HFRise(index: index))
    }
}

/// Copy used in more than one place on this page.
fileprivate enum L02HFCopy {
    static let xmasDates = CheinCopy(zh: "12月20日 – 12月26日", en: "Dec 20 – Dec 26")
}

/// u3-allin2-1226: 季节限定 has no server source. The mini-program ends its own Christmas screen on a fixed day
/// (utils/index/home-xmas.js `isXmasOn`, local day); here the card prints 12月20日 – 12月26日, so live it is drawn
/// through 2026-12-26 on the phone's calendar and never after, so it never advertises a finished event.
enum L02HFSeason {
    static let lastDay = DateComponents(year: 2026, month: 12, day: 26)

    static func showing(_ now: Date, calendar: Calendar = .current) -> Bool {
        guard let last: Date = calendar.date(from: lastDay),
              let end: Date = calendar.date(byAdding: .day, value: 1, to: last) else { return false }
        return now < end
    }
}

fileprivate enum L02HFSymbol {
    /// The prototype's `route` glyph.
    static let route = "point.topleft.down.curvedto.point.bottomright.up"
}

/// Splash / promo: `fullScreenCover` on iOS with the page showing through (promo's dim is drawn inside);
/// an overlay elsewhere (macOS package tests).
fileprivate struct L02HFCover<Cover: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder var cover: () -> Cover

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) {
            cover().presentationBackground(.clear)
        }
        #else
        content.overlay { if isPresented { cover() } }
        #endif
    }
}

// MARK: - tokens derived for this page

/// Prototype timings expressed in L02Timing beats (one beat = 1/8 of the undo window).
fileprivate enum L02HFTime {
    static var beat: Double { Double(L02Timing.beat) / 1_000_000_000 }
    /// Splash ads rotate every 3 s (proto `setInterval(…, 3000)`).
    static var adSeconds: Double { beat * 6 }
    static func ns(_ beats: Double) -> UInt64 { UInt64(Double(L02Timing.beat) * beats) }
}

/// Prototype geometry (402 × 874 phone, zzz-a1-1219f.js CSS).
fileprivate enum L02HFMetric {
    /// 22-pt gutter of the state boxes and busy pills.
    static let gutter = CheinSpace.side + CheinSpace.cardGap * 0.375
    /// 3-pt splash progress bars.
    static let bar = CheinRadius.xs * 0.375
    /// 18-pt notification badge.
    static let badge: CGFloat = 18
    /// `.a1-fcard .im` 210-pt feed picture.
    static let cover: CGFloat = 210
    /// `.a1-tcard` stamp: 228 × 270.
    static let stampWidth: CGFloat = 228
    static let stampHeight: CGFloat = 270
}

/// The home-city location consent card (首页城市定位 · 暂不定位 · 同意定位), drawn by home-feed and, live, by
/// city-picker before 当前定位 (all-in 6 reasons) in the same look.
struct L02HomeCityConsentCard: View {
    var busy: Bool
    let onDecline: () -> Void
    let onAgree: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shown = false

    var body: some View {
        VStack {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                Text(CheinCopy(zh: "首页城市定位", en: "Home city location").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "用一次当前位置确定首页城市，位置只在本机匹配，不会上传，也不用于附近排序。", en: "Uses your current location once to set your home city. It is matched on this iPhone, never uploaded, and not used to sort nearby results.").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                let actions = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
                    : AnyLayout(HStackLayout(spacing: CheinSpace.cardGap * 0.6))
                actions {
                    L02HFBusyPill(
                        title: CheinCopy(zh: "暂不定位", en: "Not now (location)").text(lang),
                        ink: CheinColor.textPrimary,
                        fill: CheinColor.secondaryFill,
                        wide: true,
                        text: .footnote,
                        inset: CheinRadius.s
                    ) { onDecline() }
                    L02HFBusyPill(
                        title: CheinCopy(zh: "同意定位", en: "Allow location").text(lang),
                        wide: true,
                        busy: busy,
                        inset: CheinRadius.s
                    ) { onAgree() }
                }
                .padding(.top, CheinRadius.xs * 0.75)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay {
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.secondaryFill, lineWidth: 1)
            }
            .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinSpace.side + 4, y: CheinSpace.side + 4)
            .offset(y: shown ? 0 : CheinSpace.side + 2)
            .opacity(shown ? 1 : 0)
            .onAppear {
                shown = false
                withAnimation(CheinMotion.pop) { shown = true }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinHit.minimum)
            Spacer()
        }
    }
}

// MARK: - pieces

/// `.btn` / `.wbtn` / `.xbtn` carry no tap haptic in the prototype (P.haptic only fires for tabs, likes,
/// danger buttons and the success at the end of a busy action), so `haptic` is opt-in.
/// While busy the label gives way to the spinner, as `.btn.busy` does.
fileprivate struct L02HFBusyPill: View {
    let title: String
    var ink: Color = CheinColor.primaryText
    var fill: Color = CheinColor.primaryFill
    var wide = false
    var busy = false
    var height: CGFloat = CheinHit.minimum
    var text: CheinTextStyle = .body
    var weight: Font.Weight = .semibold
    var inset: CGFloat = CheinSpace.titleToContent + 1
    var haptic: CheinHaptic?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(text, weight: weight))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, inset)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: height)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle())
        .modifier(L02HFTapHaptic(haptic: haptic, taps: taps))
        .animation(CheinMotion.glass, value: busy)
        .accessibilityLabel(Text(title))
    }
}

fileprivate struct L02HFTapHaptic: ViewModifier {
    let haptic: CheinHaptic?
    let taps: Int

    @ViewBuilder
    func body(content: Content) -> some View {
        if let haptic {
            content.cheinHaptic(haptic, trigger: taps)
        } else {
            content
        }
    }
}


/// `.banner.err` — red-tinted row with wifi-off glyph, optional 重试 that turns into a spinner.
fileprivate struct L02HFErrBanner: View {
    let text: String
    var actionTitle: String?
    var busy = false
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead, weight: .semibold))
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote))
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button {
                    guard !busy else { return }
                    action()
                } label: {
                    ZStack {
                        Text(actionTitle)
                            .font(.chein(.footnote, weight: .bold))
                            .opacity(busy ? 0 : 1)
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                                .tint(CheinColor.textPrimary)
                        }
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle())
            }
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, CheinSpace.cardGap * 0.875)
        .padding(.vertical, actionTitle == nil ? CheinSpace.cardGap * 0.75 : 0)
        .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.fitem` entrance: rise 18 pt + fade with a min(i, 5) × 50 ms stagger.
fileprivate struct L02HFRise: ViewModifier {
    let index: Int
    @State private var settled = false

    func body(content: Content) -> some View {
        content
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinSpace.side + 2)
            .onAppear {
                guard !settled else { return }
                withAnimation(CheinMotion.push.delay(L02HFTime.beat * 0.1 * Double(min(index, 5)))) { settled = true }
            }
    }
}

