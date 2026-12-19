import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// 首页 feed (proto home-search/feed.js `home-feed`): six full-height snap pages
/// (推荐主题 · 附近活动 · 成为俱乐部 · 成为商家 · 发布你的城市主题 · 圣诞颂歌), then the 主题 / 活动 feed.
/// Overlays: splash ad, Christmas promo, home-city location consent, offline banner.
struct L02HomeFeed: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l02MerchantAccess) private var merchantAccess
    @Environment(\.cheinRootTab) private var rootTab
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
    @State private var recoID: String?
    @State private var recoProgress: CGFloat = 0
    @State private var xmasID: String?
    @State private var promoIn = false
    @State private var locateIn = false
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
    /// With the page otherwise loaded, a failed or empty section shows its own state box instead of a blank rail.
    @State private var liveFailed: Set<Int> = []

    private var live: String { mode.isEmpty ? state : mode }
    private var isLive: Bool { L02Live.data != nil }

    private var recoTopics: [L02Topic] { liveReco ?? L02Topics.reco }
    private var nearbyTopics: [L02Topic] { liveNearby ?? L02Topics.nearby }
    private var upcomingItems: [L02Upcoming] { liveUpcoming ?? L02UpcomingEvents.all }

    private var covered: Bool { live == "promo" || live == "splash" }

    var body: some View {
        ZStack(alignment: .top) {
            NativeHomeRecommendedPage(
                state: live,
                topics: recoTopics,
                nearby: nearbyTopics,
                loading: live == "loading",
                failed: live == "error",
                empty: live == "empty" || (isLive && recoTopics.isEmpty && live != "loading" && live != "error"),
                onRetry: { retry() },
                onSwitchCity: { citySheet = true },
                onSeeAll: { session.open(CheinLink.to("topic-list")) },
                onRefresh: { await pullRefresh() }
            )
            .allowsHitTesting(!covered)
            .accessibilityHidden(covered)
            overlays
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
        .l02Screen()
        .cheinHaptic(.light, trigger: pullTicks)
        .cheinHaptic(.success, trigger: settleTicks)
        .onAppear {
            if mode.isEmpty { mode = isLive ? "loading" : state }
            moreFailed = state == "load-more-error" && !isLive ? [0, 1] : []
            if recoID == nil { recoID = recoTopics.first?.id }
            if xmasID == nil { xmasID = "intro" }
            splashStart = Date()
        }
        .task { await loadLive() }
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
            recoID = liveReco?.first?.id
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
            session.say(CheinCopy(zh: "已刷新", en: "Up to date"), lang)
            settleTicks += 1
            return
        }
        session.say(CheinCopy(zh: "已刷新", en: "Up to date"), lang)
        try? await Task.sleep(nanoseconds: L02HFTime.ns(1.4))
        settleTicks += 1
        if live == "refreshing" || live == "error" {
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    // MARK: - nav (zz-discover adds 扫一扫 before 搜索; bell carries the unread badge)
    // Opened on its own, home-feed is a pushed page without the dock (feed.js comment), so it keeps the
    // framework's back chevron on the left: plain white over the black 推荐主题 page (owner 12-11 review 5).

    private var nav: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            if session.stack.count > 1 || CheinRoute.hasExit {
                CheinBackButton { session.pop() }
                    .accessibilityLabel(Text(L02Copy.back.text(lang)))
            }
            Spacer(minLength: 0)
            glassIcon("qrcode", CheinCopy(zh: "扫一扫", en: "Scan")) { session.open(CheinLink.to("scan-entry")) }
            glassIcon("magnifyingglass", L02Copy.search) { session.open(CheinLink.to("search")) }
            ZStack(alignment: .topTrailing) {
                glassIcon("bell", CheinCopy(zh: "通知", en: "Notifications")) { session.open(CheinLink.to("notifications")) }
                if session.unread > 0 {
                    Text("\(session.unread)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.cardGap * 0.3)
                        .frame(minWidth: L02HFMetric.badge, minHeight: L02HFMetric.badge)
                        .background(CheinColor.destructive, in: Capsule())
                        .offset(x: L02HFMetric.bar, y: -L02HFMetric.bar)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .offset(y: -L02HFMetric.leadIn)
        .padding(.horizontal, CheinSpace.side)
    }

    private func glassIcon(_ system: String, _ label: CheinCopy, _ action: @escaping () -> Void) -> some View {
        L02IconButton(system: system, label: label, action: action)
            .background(.ultraThinMaterial, in: Circle())
    }

    // MARK: - overlays

    @ViewBuilder
    private var overlays: some View {
        switch live {
        case "splash":
            splash
                .transition(.opacity)
        case "promo":
            promo
                .transition(.opacity)
        case "locate":
            if typeSize.isAccessibilitySize {
                ScrollView { locate }
            } else {
                locate
            }
        case "offline":
            VStack {
                Spacer()
                L02HFErrBanner(text: L02Copy.offline.text(lang))
                    .padding(.bottom, CheinSpace.rowHeight * 1.5 + L02HFMetric.leadIn)
            }
            .transition(.opacity)
        default:
            EmptyView()
        }
    }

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
                Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text("12.20 — 12.26")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinRadius.xs / 2)
                    .padding(.bottom, CheinSpace.rowHeight + CheinSpace.cardGap)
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

    private var promo: some View {
        ZStack {
            CheinColor.settingsGround.opacity(reduceTransparency ? 1 : 0.6)
                .opacity(promoIn ? 1 : 0)
                .ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                promoContent.fixedSize(horizontal: false, vertical: true)
                ScrollView { promoContent }
            }
        }
        .ignoresSafeArea(edges: typeSize.isAccessibilitySize ? [] : .vertical)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { promoIn = true }
        }
    }

    private var promoContent: some View {
        VStack(spacing: L02HFMetric.gutter) {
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
            VStack(alignment: .leading, spacing: 0) {
                Text("MERRY")
                Text("CHRISTMAS")
            }
            .font(.chein(.title1, weight: .black))
            .fontWidth(.condensed)
            .minimumScaleFactor(0.7)
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.vertical, CheinRadius.xs)
            .padding(.horizontal, L02HFMetric.gutter)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                Text("12.20 — 12.26")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.collectionInk)
                Text(CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk").text(lang))
                    .font(.chein(.title3, weight: .heavy))
                    .foregroundStyle(CheinColor.primaryText)
                    .l02Wrap()
                L02HFBusyPill(
                    title: CheinCopy(zh: "去看看", en: "Take a look").text(lang),
                    ink: CheinColor.textPrimary,
                    fill: CheinColor.collectionInk,
                    wide: true
                ) {
                    withAnimation(CheinMotion.glass) { mode = "normal" }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: L02HFTime.ns(0.1))
                        session.open(CheinLink.to("xmas-intro"))
                    }
                }
                .padding(.top, CheinSpace.cardGap * 0.6)
            }
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, L02HFMetric.gutter)
            .padding(.bottom, CheinRadius.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        }
        .background {
            ZStack {
                CheinColor.collectionInk
                L02HFDots(count: 14, colors: [CheinColor.primaryFill, CheinColor.warning, CheinColor.success])
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        // `.promo .card{width:300px}`
        .frame(maxWidth: CheinSpace.sectionTop * 10)
    }

    private var locate: some View {
        VStack {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
                Text(CheinCopy(zh: "首页城市定位", en: "Home city location").text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。", en: "Your precise location is sent to Chein to determine your home city, then updates automatically; it isn’t used to sort nearby results.").text(lang))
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
                    ) {
                        guard !locating else { return }
                        withAnimation(CheinMotion.push) { mode = "normal" }
                        session.say(CheinCopy(zh: "已使用默认城市：\(session.city.zh)", en: "Using default city: \(session.city.en)"), lang)
                    }
                    L02HFBusyPill(
                        title: CheinCopy(zh: "同意定位", en: "Allow location").text(lang),
                        wide: true,
                        busy: locating,
                        inset: CheinRadius.s
                    ) { allowLocation() }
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
            .offset(y: locateIn ? 0 : CheinSpace.side + 2)
            .opacity(locateIn ? 1 : 0)
            .onAppear {
                locateIn = false
                withAnimation(CheinMotion.pop) { locateIn = true }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinHit.minimum)
            Spacer()
        }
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

    // MARK: - page scaffolding

    @ViewBuilder
    private func pages(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        reco(proxy, height: height)
        nearby(proxy, height: height)
        story(
            index: 2,
            height: height,
            proxy: proxy,
            title: CheinCopy(zh: "成为俱乐部", en: "Start a club"),
            eyebrow: "CLUBS",
            lead: CheinCopy(zh: "把同好聚在一起。", en: "Bring like-minded people together."),
            body: CheinCopy(zh: "建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。", en: "Create a club to lead members on city themes and offline events. Member sign-ups, check-ins, and settlement all happen in Chein."),
            button: CheinCopy(zh: "创建俱乐部", en: "Create club"),
            page: "clubs",
            tint: CheinColor.accent,
            photo: L02Pic.club
        )
        if merchantAccess == .preview {
            story(
                index: 3,
                height: height,
                proxy: proxy,
                title: CheinCopy(zh: "成为商家", en: "Partner with Chein"),
                eyebrow: "MERCHANTS",
                lead: CheinCopy(zh: "让你的店成为城市据点。", en: "Make your store a city hub."),
                body: CheinCopy(zh: "玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。", en: "Players follow the route to your door to check in, stay, and spend. Once you join, your shop appears on nearby players’ maps and in themes."),
                button: CheinCopy(zh: "申请入驻", en: "Apply to join"),
                page: "merchant-intro",
                tint: CheinColor.warning,
                photo: L02Pic.shop
            )
        }
        publish(proxy, height: height)
        xmas(proxy, height: height)
    }

    /// One 874-pt page of the prototype: fixed height, clipped, snap-aligned by `L02HFSnap`.
    private func page<Content: View>(_ index: Int, height: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: .top) {
            content()
        }
        .frame(maxWidth: .infinity)
        .frame(height: max(height, 1))
        .clipped()
        .id(index)
    }

    /// Content pinned at `top` × page height (proto `position:absolute; top:x%`).
    private func atTop<Content: View>(_ height: CGFloat, _ top: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.top, height * top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Content filling the band between `top` and `bottom` × page height.
    private func band<Content: View>(_ height: CGFloat, top: CGFloat, bottom: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, height * top)
            .padding(.bottom, height * bottom)
    }

    /// Content pinned at `bottom` × page height.
    private func atBottom<Content: View>(_ height: CGFloat, _ bottom: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.bottom, height * bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func head(_ title: CheinCopy, _ eyebrow: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            if lang == .zh {
                Text(eyebrow)
                    .font(.chein(.body, weight: .bold))
                    .fontWidth(.condensed)
                    .foregroundStyle(CheinColor.textPrimary)
                    .textCase(.uppercase)
                    .l02Wrap()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L02HFMetric.gutter)
    }

    private func label(_ title: String, link: String, _ action: @escaping () -> Void) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .l02Wrap()
            Spacer(minLength: CheinSpace.side)
            Button(action: action) {
                HStack(spacing: CheinRadius.xs / 2) {
                    Text(link).l02Wrap()
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .bold))
                        .accessibilityHidden(true)
                }
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle())
        }
        .padding(.horizontal, L02HFMetric.gutter)
        .offset(y: -CheinRadius.s)
    }

    private func chevron(_ proxy: ScrollViewProxy, _ next: Int, height: CGFloat) -> some View {
        L02IconButton(system: "chevron.down", label: CheinCopy(zh: "下一屏", en: "Next screen")) {
            withAnimation(CheinMotion.push) { proxy.scrollTo(next, anchor: .top) }
        }
        .background(.ultraThinMaterial, in: Circle())
        .opacity(0.7)
        .l02Bob()
        .padding(.bottom, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func refreshPill(_ text: CheinCopy, height: CGFloat) -> some View {
        atTop(height, 0.31) {
            L02RefreshPill(text: text.text(lang))
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
        }
        .zIndex(5)
    }

    // MARK: - 推荐主题

    private func reco(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        page(0, height: height) {
            NativeHomeRecommendedPage(
                state: live,
                topics: recoTopics,
                nearby: nearbyTopics,
                loading: live == "loading",
                failed: live == "error",
                empty: live == "empty" || (isLive && recoTopics.isEmpty && live != "loading" && live != "error"),
                onRetry: { retry() },
                onSwitchCity: { citySheet = true },
                onSeeAll: { session.open(CheinLink.to("topic-list")) },
                onRefresh: { await pullRefresh() }
            )
        }
    }

    private func recoLegacy(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        page(0, height: height) {
            CheinColor.settingsGround
            atTop(height, 0.152) { head(CheinCopy(zh: "推荐主题", en: "Featured themes"), "EDITOR'S PICKS") }
            if live == "empty" {
                // In-flow `padding-top:150px` + `.state-box` margin 40 24 (no stbox veil): box top at 190 pt.
                atTop(height, L02HFMetric.emptyTop) {
                    L02HFStateCard(
                        symbol: "point.topleft.down.curvedto.point.bottomright.up",
                        title: CheinCopy(zh: "这个城市还没有推荐主题", en: "No recommended themes in this city yet").text(lang),
                        detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                        actionTitle: L02Copy.switchCity.text(lang),
                        veil: false
                    ) { citySheet = true }
                    .padding(.horizontal, L02HFMetric.boxMargin)
                }
            } else {
                atTop(height, 0.291) {
                    label(CheinCopy(zh: "主题 THEMES", en: "Themes").text(lang), link: L02Copy.all.text(lang)) {
                        session.open(CheinLink.to("topic-list"))
                    }
                }
                if live == "refreshing" {
                    refreshPill(CheinCopy(zh: "正在更新推荐主题…", en: "Updating recommended themes…"), height: height)
                }
                band(height, top: 0.34, bottom: 0.14) { recoBody }
                if live != "loading" && live != "error" && !(isLive && recoTopics.isEmpty) {
                    atBottom(height, 0.11) { progress }
                }
                chevron(proxy, 1, height: height)
            }
        }
    }

    @ViewBuilder
    private var recoBody: some View {
        if live == "loading" {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L02HFMetric.railGap) {
                    ForEach(0..<2, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.card)
                            .fill(CheinColor.surface)
                            .containerRelativeFrame(.horizontal) { width, _ in (width + L02HFMetric.gutter * 2) * L02HFMetric.recoShare }
                    }
                }
            }
            .contentMargins(.horizontal, L02HFMetric.gutter, for: .scrollContent)
            .scrollDisabled(true)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        } else if live == "error" {
            L02HFStateCard(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying
            ) { retry() }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else if isLive && recoTopics.isEmpty {
            liveRecoGap
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L02HFMetric.railGap) {
                    ForEach(Array(recoTopics.enumerated()), id: \.element.id) { index, topic in
                        Button { session.open(CheinLink.to("topic-detail"), item: topic.id) } label: {
                            recoCard(topic)
                        }
                        .buttonStyle(L02PressStyle())
                        .containerRelativeFrame(.horizontal) { width, _ in width * L02HFMetric.recoShare }
                        .background {
                            // The first card's position drives the progress thumb continuously (feed.js rail scroll listener).
                            if index == 0 {
                                GeometryReader { card in
                                    Color.clear.preference(
                                        key: L02HFRailKey.self,
                                        value: L02HFRail(x: card.frame(in: .named(L02HFMetric.recoSpace)).minX, width: card.size.width)
                                    )
                                }
                            }
                        }
                        .id(topic.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.trailing, L02HFMetric.gutter)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $recoID)
            .coordinateSpace(.named(L02HFMetric.recoSpace))
            .onPreferenceChange(L02HFRailKey.self) { rail in
                guard rail.width > 0 else { return }
                // HTML scroll-snap aligns the first card at x=0 after scrolling past its leading gutter.
                let last = CGFloat(max(recoTopics.count - 1, 0))
                let viewport = rail.width / L02HFMetric.recoShare
                let travel = rail.width * (last + 1) + last * L02HFMetric.railGap + 2 * L02HFMetric.gutter - viewport
                recoProgress = min(max((L02HFMetric.gutter - rail.x) / max(travel, 1), 0), 1) * last
            }
        }
    }

    private func recoCard(_ topic: L02Topic) -> some View {
        ZStack(alignment: .bottomLeading) {
            L02LivePicture(url: topic.cover, fallback: L02Pic.topic(topic.id))
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.4),
                    .init(color: CheinColor.settingsGround.opacity(0.82), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinSpace.cardGap * 0.375) {
                    if topic.beta {
                        smallTag(CheinCopy(zh: "Beta 试玩", en: "Beta play").text(lang), fill: CheinColor.warning, ink: CheinColor.primaryText)
                    }
                    smallTag(topic.tag.text(lang), fill: CheinColor.primaryFill, ink: CheinColor.primaryText)
                }
                Text(topic.title.text(lang))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinRadius.xs * 0.75)
                Text(topic.line.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.bottom, CheinSpace.side + 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
    }

    /// `.bar`: a 1/n thumb translated by scrollLeft / max × (n − 1) widths — it follows the finger, not the snap.
    /// Live, page loaded but this rail has no rows: the section's own error or empty box (feed.js reco states).
    @ViewBuilder
    private var liveRecoGap: some View {
        if liveFailed.contains(0) {
            L02HFStateCard(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "推荐主题加载失败", en: "Couldn't load recommended themes").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying
            ) { retry() }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else {
            L02HFStateCard(
                symbol: "point.topleft.down.curvedto.point.bottomright.up",
                title: CheinCopy(zh: "这个城市还没有推荐主题", en: "No recommended themes in this city yet").text(lang),
                detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                actionTitle: L02Copy.switchCity.text(lang)
            ) { citySheet = true }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        }
    }

    private var progress: some View {
        GeometryReader { geo in
            let count = CGFloat(max(recoTopics.count, 1))
            let width = geo.size.width / count
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.primaryFill.opacity(0.2))
                Capsule()
                    .fill(CheinColor.primaryFill)
                    .frame(width: width)
                    .offset(x: width * recoProgress)
            }
        }
        .frame(height: L02HFMetric.bar)
        .padding(.horizontal, L02HFMetric.gutter)
        .accessibilityHidden(true)
    }

    // MARK: - 附近活动

    private func nearby(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        page(1, height: height) {
            CheinColor.ground
            atTop(height, 0.152) { head(CheinCopy(zh: "附近活动", en: "Nearby events"), "NEARBY EVENTS") }
            atTop(height, 0.291) {
                label(L02Copy.themes.text(lang), link: CheinCopy(zh: "官方活动", en: "Official events").text(lang)) {
                    session.open(CheinLink.to("activity-list"))
                }
            }
            if live == "refreshing" {
                refreshPill(CheinCopy(zh: "正在更新附近活动…", en: "Updating nearby events…"), height: height)
            }
            band(height, top: 0.34, bottom: 0.14) { nearBody }
            chevron(proxy, 2, height: height)
        }
    }

    @ViewBuilder
    private var nearBody: some View {
        if live == "loading" {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: L02HFMetric.railGap) {
                    ForEach(0..<2, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.8) {
                            CheinRadius.continuous(CheinRadius.s)
                                .fill(CheinColor.surface)
                                .aspectRatio(L02HFMetric.eventAspect, contentMode: .fit)
                            CheinRadius.continuous(CheinRadius.xs / 2)
                                .fill(CheinColor.surface)
                                .frame(height: CheinSpace.cardGap + 2)
                                .padding(.trailing, CheinSpace.rowHeight)
                        }
                        .containerRelativeFrame(.horizontal) { width, _ in (width + L02HFMetric.gutter * 2) * L02HFMetric.eventShare }
                    }
                }
            }
            .contentMargins(.horizontal, L02HFMetric.gutter, for: .scrollContent)
            .scrollDisabled(true)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        } else if live == "error" {
            L02HFStateCard(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "附近活动加载失败", en: "Couldn't load nearby events").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying
            ) { retry() }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else if live == "empty" {
            L02HFStateCard(
                symbol: "mappin.and.ellipse",
                title: CheinCopy(zh: "附近暂时没有主题", en: "No themes nearby right now").text(lang),
                detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                actionTitle: L02Copy.switchCity.text(lang)
            ) { citySheet = true }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else if isLive && nearbyTopics.isEmpty && upcomingItems.isEmpty && (liveFailed.contains(1) || liveFailed.contains(2)) {
            // Live: both nearby reads came back with nothing and at least one failed.
            L02HFStateCard(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "附近活动加载失败", en: "Couldn't load nearby events").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying
            ) { retry() }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else if isLive && nearbyTopics.isEmpty && upcomingItems.isEmpty {
            L02HFStateCard(
                symbol: "mappin.and.ellipse",
                title: CheinCopy(zh: "附近暂时没有主题", en: "No themes nearby right now").text(lang),
                detail: CheinCopy(zh: "换个城市看看，或者去搜索", en: "Try another city, or search").text(lang),
                actionTitle: L02Copy.switchCity.text(lang)
            ) { citySheet = true }
            .padding(.horizontal, L02HFMetric.gutter)
            .frame(maxHeight: .infinity)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: L02HFMetric.railGap) {
                    ForEach(nearbyTopics) { topic in
                        nearCard(badge: topic.kind.text(lang), dist: topic.dist?.text(lang), title: topic.title.text(lang), page: "topic-detail", item: topic.id, photo: L02Pic.topic(topic.id), cover: topic.cover)
                    }
                    ForEach(upcomingItems) { item in
                        nearCard(badge: item.remaining.text(lang), dist: nil, title: item.name.text(lang), page: item.page, item: item.id, photo: L02Pic.activity(item.id) ?? L02Pic.license, cover: item.cover)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, L02HFMetric.gutter, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
        }
    }

    private func nearCard(badge: String, dist: String?, title: String, page: String, item: String, photo: String, cover: String? = nil) -> some View {
        Button { session.open(CheinLink.to(page), item: item) } label: {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap * 0.8) {
                CheinColor.surface
                    .aspectRatio(L02HFMetric.eventAspect, contentMode: .fit)
                    .overlay { L02LivePicture(url: cover, fallback: photo) }
                    .overlay(alignment: .topLeading) {
                        Text(badge)
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .lineLimit(1)
                            .padding(.horizontal, CheinSpace.cardGap * 0.7)
                            .padding(.vertical, CheinRadius.xs * 0.6)
                            .background(
                                CheinColor.primaryFill,
                                in: UnevenRoundedRectangle(
                                    cornerRadii: RectangleCornerRadii(
                                        topLeading: 0,
                                        bottomLeading: 0,
                                        bottomTrailing: CheinRadius.xs,
                                        topTrailing: CheinRadius.xs
                                    )
                                )
                            )
                            .padding(.top, CheinSpace.cardGap * 0.8)
                    }
                    .overlay(alignment: .topTrailing) {
                        if let dist {
                            Text(dist)
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .lineLimit(1)
                                .padding(.horizontal, CheinRadius.xs)
                                .padding(.vertical, CheinRadius.xs * 0.375)
                                .background(CheinColor.ground.opacity(0.5), in: Capsule())
                                .padding(.top, CheinSpace.cardGap * 0.8)
                                .padding(.trailing, CheinRadius.xs)
                        }
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .containerRelativeFrame(.horizontal) { width, _ in (width + L02HFMetric.gutter * 2) * L02HFMetric.eventShare }
        .accessibilityLabel(Text(title))
    }

    // MARK: - 成为俱乐部 / 成为商家

    private func story(
        index: Int,
        height: CGFloat,
        proxy: ScrollViewProxy,
        title: CheinCopy,
        eyebrow: String,
        lead: CheinCopy,
        body: CheinCopy,
        button: CheinCopy,
        page target: String,
        tint: Color,
        photo: String
    ) -> some View {
        page(index, height: height) {
            CheinPicture(photo)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.55), location: 0),
                    .init(color: CheinColor.ground.opacity(0.1), location: 0.4),
                    .init(color: CheinColor.ground.opacity(0.85), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            atTop(height, 0.152) { head(title, eyebrow) }
            atBottom(height, 0.16) {
                copyBlock(lead: lead, body: body, button: button) {
                    if target == "clubs", let rootTab { rootTab("clubs", nil, nil) }
                    else { session.open(CheinLink.to(target)) }
                }
            }
            chevron(proxy, index + 1, height: height)
        }
    }

    private func copyBlock(lead: CheinCopy?, body: CheinCopy, button: CheinCopy, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let lead {
                Text(lead.text(lang))
                    .font(.chein(.title1, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                    .padding(.bottom, CheinSpace.cardGap * 0.7)
            }
            Text(body.text(lang))
                .font(.chein(.subhead))
                .lineSpacing(CheinRadius.xs * 0.75)
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            L02HFBusyPill(title: button.text(lang), height: CheinSpace.cta, weight: .bold, inset: CheinSpace.sectionTop - 1, action: action)
                .padding(.top, CheinSpace.side + 3)
                .accessibilityLabel(Text(button.text(lang)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L02HFMetric.gutter)
    }

    // MARK: - 发布你的城市主题

    private func publish(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        page(merchantAccess.publishIndex, height: height) {
            CheinColor.ground
            L02HFDots(count: 26, colors: [CheinColor.sealInk, CheinColor.warning, CheinColor.success, CheinColor.accent, CheinColor.destructive])
            atTop(height, 0.152) { head(CheinCopy(zh: "发布你的城市主题", en: "Publish your city theme"), "PUBLISH YOUR CITY THEME") }
            atBottom(height, 0.16) {
                copyBlock(
                    lead: nil,
                    body: CheinCopy(zh: "在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。", en: "Pick a few places in a city and give each a game: puzzle, photo check-in, quiz, or hunt. String several games into a route, then write a story that belongs only there. That's your city theme."),
                    button: CheinCopy(zh: "去发布", en: "Post")
                ) {
                    // `data-tab="publish"`: the 发布 tab's root page is the template library (proto P.roots).
                    if let rootTab { rootTab("template", nil, nil) }
                    else { session.open(CheinLink.to("template")) }
                }
            }
            chevron(proxy, merchantAccess.publishIndex + 1, height: height)
        }
    }

    // MARK: - 圣诞颂歌

    private func xmas(_ proxy: ScrollViewProxy, height: CGFloat) -> some View {
        page(merchantAccess.publishIndex + 1, height: height) {
            RadialGradient(
                colors: [CheinColor.sealInk.opacity(0.4), CheinColor.sealInk.opacity(0.1), CheinColor.ground],
                center: .top,
                startRadius: 0,
                endRadius: max(height, 1) * 0.8
            )
            atTop(height, 0.152) { head(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"), "CHRISTMAS CAROL") }
            band(height, top: 0.27, bottom: 0.09) { xmasRail }
            atBottom(height, 0.05) { xmasDots }
            L02HFSnow()
                .zIndex(4)
        }
    }

    private var xmasRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: L02HFMetric.railGap) {
                Button { session.open(CheinLink.to("xmas-intro")) } label: {
                    xmasIntro
                }
                .buttonStyle(L02PressStyle())
                .containerRelativeFrame(.horizontal) { width, _ in (width + L02HFMetric.gutter * 2) * L02HFMetric.xmasShare }
                .accessibilityLabel(Text(CheinCopy(zh: "圣诞寻树，选一座城", en: "Christmas Tree Hunt: pick a city").text(lang)))
                .id("intro")
                ForEach(L02XmasCities.all) { city in
                    xmasCity(city)
                        .containerRelativeFrame(.horizontal) { width, _ in (width + L02HFMetric.gutter * 2) * L02HFMetric.xmasShare }
                        .id(city.id)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, L02HFMetric.gutter, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $xmasID)
    }

    private var xmasDots: some View {
        HStack(spacing: CheinRadius.xs * 0.625) {
            dot(on: xmasID == nil || xmasID == "intro")
            ForEach(L02XmasCities.all) { city in
                dot(on: xmasID == city.id)
            }
        }
        .animation(CheinMotion.push, value: xmasID)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func dot(on: Bool) -> some View {
        Capsule()
            .fill(on ? CheinColor.primaryFill : CheinColor.primaryFill.opacity(0.3))
            .frame(width: on ? CheinSpace.cardGap : CheinRadius.xs * 0.75, height: CheinRadius.xs * 0.75)
    }

    /// `.xc` intro card (black): a 360-pt Pac-Man strip on top, then `.ft` from top:360 with 12-pt top padding
    /// over `linear-gradient(transparent, #000 45%)` — the copy hangs from the strip, it is not bottom-aligned.
    private var xmasIntro: some View {
        GeometryReader { geo in
            let strip = min(L02HFMetric.pacStrip, geo.size.height * 0.7)
            VStack(alignment: .leading, spacing: 0) {
                L02HFPac()
                    .frame(maxWidth: .infinity)
                    .frame(height: strip)
                xmasIntroCopy
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: CheinColor.ground, location: 0.45)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .background(CheinColor.ground)
        .frame(maxHeight: .infinity)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.side, y: CheinSpace.cardGap * 0.8)
    }

    private var xmasIntroCopy: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(CheinCopy(zh: "选一座城，去找圣诞树", en: "Pick a city and go find Christmas trees").text(lang))
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
            Text(CheinCopy(zh: "\(L02XmasCities.all.count) 座城、\(L02XmasCities.trees) 棵树，一路走一路收集。往左滑选城。", en: "\(L02XmasCities.all.count) cities, \(L02XmasCities.trees) trees, collect as you walk. Swipe left to pick a city.").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, CheinRadius.xs * 0.75)
            Text(CheinCopy(zh: "改编自狄更斯《圣诞颂歌》（1843）", en: "Adapted from Dickens' A Christmas Carol (1843)").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .multilineTextAlignment(.leading)
                .l02Wrap()
                .padding(.top, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side + 1)
        .padding(.top, CheinSpace.cardGap * 0.75)
        .padding(.bottom, CheinSpace.side + 1)
    }

    private func xmasFooter<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(.horizontal, CheinSpace.side + 1)
        .padding(.bottom, CheinSpace.side + 1)
        .padding(.top, CheinSpace.rowHeight * 0.9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: CheinColor.ground.opacity(0.55), location: 0.38),
                    .init(color: CheinColor.ground.opacity(0.85), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func xmasCity(_ city: L02Xmas) -> some View {
        ZStack(alignment: .bottomLeading) {
            CheinPicture(L02Pic.xmas(city.id))
            Text("\(city.no) / \(L02XmasCities.all.count)")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs + 1)
                .padding(.vertical, CheinRadius.xs * 0.375)
                .background(CheinColor.ground.opacity(0.45), in: CheinRadius.continuous(CheinRadius.xs))
                .padding(CheinSpace.cardGap * 0.75)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .accessibilityHidden(true)
            xmasFooter {
                Text(city.name.text(lang))
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
                Text(city.blurb.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .l02Wrap()
                    .padding(.top, CheinRadius.xs * 0.75)
                HStack(spacing: CheinSpace.cardGap * 0.75) {
                    Text("\(city.trees) \(CheinCopy(zh: "棵树", en: "trees").text(lang))")
                    Text(city.best.text(lang))
                }
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, CheinRadius.xs)
                L02HFBusyPill(
                    title: CheinCopy(zh: "进入", en: "Enter").text(lang),
                    ink: CheinColor.sealInk,
                    text: .subhead,
                    weight: .heavy
                ) { session.open(CheinLink.to("xmas-hunt"), params: ["city": city.id]) }
                .padding(.top, CheinSpace.cardGap * 0.75)
                .accessibilityLabel(Text(CheinCopy(zh: "进入\(city.name.zh)", en: "Enter \(city.name.en)").text(lang)))
            }
        }
        .frame(maxHeight: .infinity)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.45), radius: CheinSpace.side, y: CheinSpace.cardGap * 0.8)
        .onTapGesture { session.open(CheinLink.to("xmas-hunt"), params: ["city": city.id]) }
    }

    // MARK: - 主题 / 活动 feed

    private var feed: some View {
        VStack(alignment: .leading, spacing: 0) {
            L02HFTabs(titles: [L02Copy.themes.text(lang), L02Copy.events.text(lang)], selection: $segment)
            Color.clear.frame(height: CheinSpace.cardGap + 2)
            pane(segment)
                .id(segment)
                .transition(.opacity)
        }
        .animation(CheinMotion.push, value: segment)
        .padding(.top, CheinSpace.side + 4)
        // `.feed` 40-pt bottom padding, plus the home indicator now that the scroll runs full-bleed.
        .padding(.bottom, CheinSpace.rowHeight * 0.65 + CheinSpace.sectionTop)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 9.7, alignment: .topLeading)
        .background(CheinColor.ground)
        .id(6)
    }

    @ViewBuilder
    private func pane(_ kind: Int) -> some View {
        let noun = kind == 0 ? L02Copy.themes : L02Copy.events
        if live == "loading" {
            VStack(spacing: CheinSpace.cardGap * 0.75) {
                ForEach(0..<2, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.m)
                        .fill(CheinColor.surface)
                        .frame(height: L02HFMetric.cover)
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.rowHeight * 1.8)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        } else if live == "error" {
            L02HFStateCard(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "\(noun.zh)列表加载失败", en: kind == 0 ? "Couldn't load themes" : "Couldn't load events").text(lang),
                detail: L02Copy.net.text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retrying,
                veil: false
            ) { retry() }
            .padding(.horizontal, L02HFMetric.boxMargin)
            .padding(.vertical, L02HFMetric.boxGap)
        } else if live == "empty" {
            L02HFStateCard(
                symbol: kind == 0 ? "point.topleft.down.curvedto.point.bottomright.up" : "calendar",
                title: CheinCopy(zh: "暂时没有\(noun.zh)", en: kind == 0 ? "No themes right now" : "No events right now").text(lang),
                veil: false
            )
            .padding(.horizontal, L02HFMetric.boxMargin)
            .padding(.vertical, L02HFMetric.boxGap)
        } else {
            let cards = isLive ? liveStream[kind] : (kind == 0 ? L02Feed.topics + extra : L02Feed.activities)
            LazyVStack(alignment: .leading, spacing: 0) {
                if isLive && cards.isEmpty && liveFailed.contains(3 + kind) {
                    L02HFStateCard(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "\(noun.zh)列表加载失败", en: kind == 0 ? "Couldn't load themes" : "Couldn't load events").text(lang),
                        detail: L02Copy.net.text(lang),
                        actionTitle: L02Copy.retry.text(lang),
                        busy: retrying,
                        veil: false
                    ) { retry() }
                    .padding(.horizontal, L02HFMetric.boxMargin)
                    .padding(.vertical, L02HFMetric.boxGap)
                } else if isLive && cards.isEmpty {
                    L02HFStateCard(
                        symbol: kind == 0 ? "point.topleft.down.curvedto.point.bottomright.up" : "calendar",
                        title: CheinCopy(zh: "暂时没有\(noun.zh)", en: kind == 0 ? "No themes right now" : "No events right now").text(lang),
                        veil: false
                    )
                    .padding(.horizontal, L02HFMetric.boxMargin)
                    .padding(.vertical, L02HFMetric.boxGap)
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
            L02HFErrBanner(
                text: CheinCopy(zh: "更多\(noun.zh)加载失败", en: kind == 0 ? "Couldn't load more themes" : "Couldn't load more events").text(lang),
                actionTitle: L02Copy.retry.text(lang),
                busy: retryingMore.contains(kind)
            ) { retryMore(kind) }
            .padding(.top, CheinRadius.xs / 2)
            .transition(.opacity)
        } else if isLive {
            if liveMore[kind] {
                endText(L02Copy.loadingMore)
                    .onAppear { Task { @MainActor in await loadLiveMore(kind) } }
            } else if !liveStream[kind].isEmpty {
                endText(L02Copy.noMoreDot)
            }
        } else if kind == 0, extra.isEmpty {
            endText(L02Copy.loadingMore)
                .onAppear { loadMore() }
        } else {
            endText(L02Copy.noMoreDot)
        }
    }

    private func endText(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .l02Wrap()
            .frame(maxWidth: .infinity)
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, CheinSpace.side + 4)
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

    /// H.feedItem: 200-pt cover card, then 价格 / 时间 / 地点 status rows; rises in with a 50 ms stagger.
    private func feedItem(_ card: L02FeedCard, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { session.open(CheinLink.to(card.page), item: card.id) } label: {
                feedCover(card)
            }
            .buttonStyle(L02PressStyle())
            VStack(spacing: 0) {
                statusRow(L02Copy.price, card.priceText(lang), bold: true, chevron: false) { session.open(CheinLink.to(card.page), item: card.id) }
                hairline
                statusRow(L02Copy.time, card.time.text(lang), bold: false, chevron: false) { session.open(CheinLink.to(card.page), item: card.id) }
                hairline
                statusRow(L02Copy.place, card.place.text(lang), bold: false, chevron: true, map: true) {
                    address = (card.name.text(lang), card.place.text(lang))
                }
            }
            .padding(.horizontal, CheinSpace.cardGap * 0.75)
            .padding(.top, CheinRadius.xs * 0.6)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent + 2)
        .modifier(L02HFRise(index: index))
    }

    private func feedCover(_ card: L02FeedCard) -> some View {
        ZStack(alignment: .bottomLeading) {
            L02LivePicture(url: card.cover, fallback: card.page == "activity-detail" ? (L02Pic.activity(card.id) ?? L02Pic.license) : L02Pic.topic(card.id))
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.3),
                    .init(color: CheinColor.ground.opacity(0.72), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 0) {
                Text(card.eyebrow.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(1)
                Text(card.name.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.top, CheinRadius.xs / 4)
                    .padding(.bottom, CheinRadius.xs * 0.75)
                HStack(spacing: CheinSpace.cardGap * 0.375) {
                    ForEach(card.tags, id: \.zh) { item in
                        smallTag(item.text(lang), fill: CheinColor.primaryFill.opacity(0.18), ink: CheinColor.textPrimary)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.cardGap * 0.875)
            .padding(.bottom, CheinSpace.cardGap * 0.75)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L02HFMetric.cover)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
    }

    private var hairline: some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(height: 1)
    }

    private func statusRow(_ key: CheinCopy, _ value: String, bold: Bool, chevron: Bool, map: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap * 0.75) {
                Text(key.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                Spacer(minLength: 0)
                Text(value)
                    .font(.chein(.footnote, weight: bold ? .bold : .regular))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .accessibilityLabel(Text(map
            ? CheinCopy(zh: "在地图中打开 \(value)", en: "Open in Maps \(value)").text(lang)
            : "\(key.text(lang)) \(value)"))
    }

    private func smallTag(_ title: String, fill: Color, ink: Color) -> some View {
        Text(title)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(ink)
            .lineLimit(1)
            .padding(.horizontal, CheinRadius.xs + 1)
            .padding(.vertical, CheinRadius.xs * 0.375)
            .background(fill, in: Capsule())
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

/// Prototype geometry (402 × 874 phone) expressed as fractions of the CheinDesign tokens.
fileprivate enum L02HFMetric {
    /// The 100-pt sticky nav precedes a −106-pt overlay margin in the standalone feed.
    static let leadIn = CheinRadius.s / 2
    /// `.state-box` margin: 40 pt above and below, 24 pt at the sides.
    static let boxMargin = CheinSpace.titleToContent
    static let boxGap = CheinSpace.sectionTop + 10
    /// Empty 推荐主题 box top: (150 + 40) / 874.
    static let emptyTop: CGFloat = 190.0 / 874.0
    /// 22-pt page gutter of `.head`, `.rail`, `.copy`.
    static let gutter = CheinSpace.side + CheinSpace.cardGap * 0.375
    /// 12-pt gap between rail cards.
    static let railGap = CheinSpace.cardGap * 0.75
    /// 3-pt progress bars.
    static let bar = CheinRadius.xs * 0.375
    /// 18-pt notification badge.
    static let badge = CheinSpace.cardGap + 2
    /// 10-pt confetti dot.
    static let dot = CheinRadius.xs * 1.25
    /// 200-pt feed cover.
    static let cover = CheinSpace.rowHeight * 3.2
    /// Nearby card: 219 × 307 on a 402-pt phone.
    static let eventShare: CGFloat = 219.0 / 402.0
    static let eventAspect: CGFloat = 219.0 / 307.0
    /// Coordinate space of the 推荐主题 rail.
    static let recoSpace = "l02hf.reco"
    /// Pac-Man strip on the intro card (`.pac` height 360).
    static let pacStrip = CheinSpace.rowHeight * 5.8
    /// Christmas cards: 309 of 402.
    static let xmasShare: CGFloat = 309.0 / 402.0
    /// 推荐主题 card: `.reco{width:355px}` of 402. Only the unsnapped skeleton keeps both side margins.
    static let recoShare: CGFloat = 355.0 / 402.0
}

// MARK: - scroll snap (proto `scroll-snap-type: y proximity` on the six full-height pages)

fileprivate struct L02HFSnap: ScrollTargetBehavior {
    let page: CGFloat
    let count: Int

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard page > 1 else { return }
        let y = target.rect.minY
        let nearest = (y / page).rounded()
        guard nearest >= 0, Int(nearest) < count else { return }
        let snapped = nearest * page
        if abs(snapped - y) < page * 0.35 {
            target.rect.origin.y = snapped
        }
    }
}

// MARK: - pieces

/// First 推荐主题 card's leading edge in the rail and its width.
fileprivate struct L02HFRail: Equatable {
    var x: CGFloat = 0
    var width: CGFloat = 0
}

fileprivate struct L02HFRailKey: PreferenceKey {
    static let defaultValue = L02HFRail()
    static func reduce(value: inout L02HFRail, nextValue: () -> L02HFRail) {
        value = nextValue()
    }
}

/// `P.ui.seg(['主题','活动'], 0, 'hfeed')` → `.cyt-fill`: a 44-pt row of equal-width 15-pt tabs over a 1-pt
/// rule; the 36 × 3 thumb sits on that rule (`bottom:-1px`) and slides with the overshooting
/// `cubic-bezier(.3,1.35,.5,1)` (CheinMotion.pop). Tabs speak the selection haptic (P.haptic on `[role=tab]`).
fileprivate struct L02HFTabs: View {
    let titles: [String]
    @Binding var selection: Int
    @Namespace private var thumb
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                tab(index, title)
            }
        }
        .background(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: 1)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .cheinHaptic(.selection, trigger: taps)
    }

    private func tab(_ index: Int, _ title: String) -> some View {
        let on = selection == index
        return Button {
            guard !on else { return }
            taps += 1
            withAnimation(CheinMotion.pop) { selection = index }
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: on ? .bold : .semibold))
                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .bottom) {
                    if on {
                        Capsule()
                            .fill(CheinColor.textPrimary)
                            .frame(width: CheinSpace.titleToContent * 1.5, height: L02HFMetric.bar)
                            .matchedGeometryEffect(id: "thumb", in: thumb)
                            .offset(y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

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

/// `P.ui.empty` / `P.ui.error` state box: centred icon disc, bold title, grey detail, white pill.
fileprivate struct L02HFStateCard: View {
    let symbol: String
    let title: String
    var detail: String?
    var actionTitle: String?
    var busy = false
    /// `.home-search-stbox .state-box` adds a 35 % black veil; the plain `.state-box` has none.
    var veil = true
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: CheinSpace.cardGap * 0.625) {
            Image(systemName: symbol)
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum + CheinSpace.cardGap * 0.75, height: CheinHit.minimum + CheinSpace.cardGap * 0.75)
                .background(CheinColor.surface, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l02Wrap()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .l02Wrap()
            }
            if let actionTitle, let action {
                // `.state-box .btn`: 44 pt, 0 22 padding, 17-pt semibold; busy retry ends on the success haptic.
                L02HFBusyPill(title: actionTitle, busy: busy, inset: L02HFMetric.gutter, action: action)
                    .padding(.top, CheinSpace.cardGap * 0.625)
            }
        }
        .padding(.vertical, CheinSpace.sectionTop + 6)
        .padding(.horizontal, CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .background(veil ? CheinColor.ground.opacity(0.35) : Color.clear, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.secondaryFill, lineWidth: 1)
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
                                .tint(CheinColor.sealInk)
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
        .background(CheinColor.sealInk.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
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

/// `.dots` confetti: dots at (i·37 %, i·53 %), popping 0.4→1 scale and 0.2→0.9 opacity, 2.4 s alternate.
fileprivate struct L02HFDots: View {
    let count: Int
    let colors: [Color]

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let span = L02HFTime.beat * 4.8
                for index in 0..<count {
                    let start = L02HFTime.beat * 0.6 * Double(index % 7)
                    var leg = ((now - start) / span).truncatingRemainder(dividingBy: 2)
                    if leg < 0 { leg += 2 }
                    let linear = leg <= 1 ? leg : 2 - leg
                    let eased = linear * linear * (3 - 2 * linear)
                    let side = L02HFMetric.dot * CGFloat(0.4 + 0.6 * eased)
                    let x = size.width * CGFloat((index * 37) % 100) / 100
                    let y = size.height * CGFloat((index * 53) % 100) / 100
                    context.opacity = (0.2 + 0.7 * eased) * 0.85
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)),
                        with: .color(colors[index % max(colors.count, 1)])
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.snow`: 26 flakes, 3–9 pt, falling linearly in 6–11 s with staggered phases.
fileprivate struct L02HFSnow: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<26 {
                    let side = CheinRadius.xs * (3 + CGFloat(index % 4) * 2) / 8
                    let span = L02HFTime.beat * Double(12 + (index % 6) * 2)
                    let lead = L02HFTime.beat * Double((index % 9) * 2)
                    let phase = ((now + lead).truncatingRemainder(dividingBy: span)) / span
                    let x = size.width * CGFloat((index * 41) % 100) / 100
                    let y = -side + CGFloat(phase) * (size.height + side * 2)
                    context.opacity = 0.4 + Double(index % 5) / 10
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)), with: .color(CheinColor.primaryFill))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.pac`: Pac-Man chomps (0.35 s, two steps) along nine dots, one dot per 420 ms; every fourth dot is a big green one.
fileprivate struct L02HFPac: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                let step = Int(now / (L02HFTime.beat * 0.84)) % 11
                let open = Int(now / (L02HFTime.beat * 0.35)) % 2 == 0
                let pitch = size.width * 30 / 309
                // dots at top:180 (8-pt) of the 360-pt strip, Pac-Man at top:172 (26-pt): centre ≈ 184
                let mid = size.height * 0.51
                for index in 0..<9 where index >= step {
                    let big = index % 4 == 3
                    let side = big ? CheinSpace.cardGap : CheinRadius.xs
                    let x = pitch * (0.8 + CGFloat(index))
                    let rect = CGRect(x: x, y: mid - side / 2, width: side, height: side)
                    context.fill(Path(ellipseIn: rect), with: .color(big ? CheinColor.success : CheinColor.warning))
                }
                let radius = (CheinSpace.titleToContent + 2) / 2
                let center = CGPoint(x: pitch * (4.0 / 30.0 + CGFloat(step)) + radius, y: mid)
                context.fill(
                    Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                    with: .color(CheinColor.warning)
                )
                let gape = open ? radius * 0.8 : radius * 0.08
                var mouth = Path()
                mouth.move(to: center)
                mouth.addLine(to: CGPoint(x: center.x + radius * 1.2, y: center.y - gape))
                mouth.addLine(to: CGPoint(x: center.x + radius * 1.2, y: center.y + gape))
                mouth.closeSubpath()
                context.fill(mouth, with: .color(CheinColor.ground))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
