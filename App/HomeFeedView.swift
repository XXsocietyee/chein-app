import SwiftUI
import UIKit

/// Embed in the caller's NavigationStack. The caller owns existing detail destinations.
@MainActor struct HomeFeedView: View {
    let reader: any HomeFeedReading
    var unavailableMessageKey: String? = nil
    /// Supply only from verified backend configuration, never language/device locale.
    var sourceTimeZone: TimeZone? = nil
    var viewerNickname: String? = nil
    var viewerAvatar: String? = nil
    var viewerIsMerchant: Bool = false
    var selectedCity: String? = nil
    var showsHeroBanners: Bool = false
    var continuationCards: [HomeIndexParityPresentation.ContinuationCard] = []
    var continuationReadAvailability: HomeContinuationReadAvailability = .available
    var onActionBanner: ((HomeIndexParityPresentation.ActionBanner) -> Void)? = nil
    var onContinuation: ((HomeIndexParityPresentation.ContinuationCard) -> Void)? = nil
    var onRetryContinuation: (() -> Void)? = nil
    /// Today-card inputs. The host supplies what it already holds; nothing here is fetched by the feed.
    var todayTicket: HomeTodayCandidate? = nil
    var todayClubEvent: HomeTodayCandidate? = nil
    var onOpenTodayTicket: (() -> Void)? = nil
    var onOpenTodayClubEvent: (() -> Void)? = nil
    var onStartRoam: (() -> Void)? = nil
    var onSelectCity: ((String?, Bool) -> Void)? = nil
    /// MP `onTapHomeCity`: locate the 首页 city from the device (signed-in hosts only).
    var onLocateCity: (() -> Void)? = nil
    /// Mini-program `locationPrompt`: set only while the host is asking for the home-city location consent. Nil hides the card.
    var cityLocationConsent: (agree: () -> Void, decline: () -> Void)? = nil
    var onOpenUnifiedSearch: ((UnifiedSearchExperience.PresentationMode) -> Void)? = nil
    /// 我的地盘 rail (City Monopoly, round-1 Q1): sits 24 pt under 编辑精选. Nil hides it.
    var cityRail: AnyView? = nil
    /// fix/1128c-ai-showcase: the AI guide / NPC hero card, at the head of the MP 编辑精选 block. Nil hides it.
    var aiShowcase: AnyView? = nil
    let onDestination: (HomeFeedDestination) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.timeZone) private var timeZone
    @Environment(\.cyHeroNamespace) private var heroNamespace
    @Environment(\.openURL) private var openURL
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var model = HomeFeedModel()
    @State private var kind: HomeFeedKind = .topics
    @State private var keyword = ""
    @State private var categoryID: Int?
    @State private var submittedKeyword = ""
    @State private var localSelectedCity: String? = nil
    @State private var localIsNationwide: Bool = false
    /// MP `_navUp`: the page has scrolled past 120 pt, so the tab bar is up.
    @State private var navUp = false
    private var hasHeroHeader: Bool { showsHeroBanners || viewerNickname != nil || selectedCity != nil || onActionBanner != nil }
    private var query: HomeFeedQuery { HomeFeedQuery(kind: kind, keyword: submittedKeyword, categoryID: categoryID) }
    var body: some View {
        let binding = model.bind(reader, available: unavailableMessageKey == nil)
        let permit = model.permit(reader)
        Group {
            if !reader.isConfigured || unavailableMessageKey != nil {
                // Configuration state (read not set up / not approved). Lookup uses the interface language, not the region locale,
                // so zh-Hans does not keep the English kit sentences.
                let resource = CYKitCopy(locale: locale).resourceLocale
                ContentUnavailableView {
                    Label {
                        Text(verbatim: appLocalized("homeFeed.unavailable", locale: resource))
                    } icon: {
                        // Not a network state: the read is not set up or not approved, so no Wi-Fi glyph.
                        Image(systemName: "exclamationmark.circle")
                    }
                } description: {
                    Text(verbatim: appLocalized(String.LocalizationValue(stringLiteral: unavailableMessageKey ?? "auth.notConfigured"), locale: resource))
                }
                    .accessibilityElement(children: .combine) // one static text, as the system placeholder was: UITests and VoiceOver read a single state
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityIdentifier("homeFeed.configurationUnavailable")
            } else if !model.matches(reader) {
                // k60-states → home (P42): the first read shows the page's own shapes under the live title, not a spinner.
                HomeFeedPageSkeleton()
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                // vf-home-search 12-11: MP pages/index 2026-12-08 redesign ("每块一屏"): a flat black page of full-screen
                // blocks — 首屏 hero, 推荐主题, 附近活动, 成为俱乐部, 成为商家, 发布你的城市主题 — then the 主题 / 活动 feed.
                // Each page is the window height (MP `scrollH = winH`); the layout inside follows index.wxss `hx-*`.
                GeometryReader { proxy in
                    let page = CGSize(width: proxy.size.width, height: proxy.size.height + proxy.safeAreaInsets.bottom)
                    ScrollView {
                        // pp3: MP `homeMenu` jumps to a section of the page (`_scrollToSection`), so the stack carries ids.
                        ScrollViewReader { scrollProxy in
                        VStack(alignment: .leading, spacing: 0) {
                            HomeMPScrollProbe()
                            if hasHeroHeader {
                                HomeFullBleedHeroHeader(
                                    page: page,
                                    selectedCity: localSelectedCity ?? selectedCity,
                                    isNationwide: localIsNationwide,
                                    avatarSource: viewerAvatar,
                                    onSelectCity: onSelectCity != nil ? { city, nationwide in
                                        localSelectedCity = city
                                        localIsNationwide = nationwide
                                        onSelectCity?(city, nationwide)
                                    } : nil,
                                    onLocateCity: onLocateCity,
                                    onStartExploring: startExploringAction,
                                    onOpenTickets: onOpenTodayTicket,
                                    jumps: heroJumps,
                                    onJump: { jump in
                                        if jump == .roam {
                                            startExploringAction?()
                                        } else {
                                            withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) {
                                                scrollProxy.scrollTo(jump.anchor, anchor: .top)
                                            }
                                        }
                                    },
                                    onSelectBanner: onActionBanner
                                )
                            }
                            // MP `v3-locprompt` (x-fix6 L2-1): a non-blocking card right under the hero.
                            if let consent = cityLocationConsent {
                                HomeCityLocationConsentCard(onAgree: consent.agree, onDecline: consent.decline)
                                    .padding(.horizontal, MPMetrics.rpx(32, width: page.width))
                                    .padding(.top, MPMetrics.rpx(32, width: page.width))
                            }
                            CYScreenOfflineWriteBanner(routes: ["/api/compliance/consents"])
                                .padding(.horizontal, CYDS.Space.pageX)
                            if showsRecoPage {
                                recoPage(page)
                                    .id(HomeFeedHeroJump.picks.anchor)
                            }
                            nearbyPage(page)
                                .id(HomeFeedHeroJump.nearby.anchor)
                            // pp3: MP `sec-club` / `sec-shop` / `sec-pub` sit between 附近活动 and the 主题 / 活动 feed. 圣诞颂歌
                            // (`sec-xmas`) stays out: 圣诞 is for the 圣诞寻树 topics only.
                            joinSections(page)
                            // Host extras the MP page does not draw (AI guide showcase 11-28, resume banner, 我的地盘 rail):
                            // after the full-screen blocks, so the MP page rhythm stays intact.
                            hostExtras
                            streamSection
                                .padding(.top, MPMetrics.rpx(64, width: page.width))
                        }
                        // MP `.v3-scroll-pad`: --cy-tabbar-h + --cy-space-6.
                        .padding(.bottom, CYDS.Size.tabBarClearance + MPMetrics.rpx(64, width: page.width))
                        }
                    }
                    .coordinateSpace(.named(HomeMPScrollProbe.space))
                    .onPreferenceChange(HomeMPScrollOffsetKey.self) { offset in
                        // MP `onMainScroll`: `_navUp = scrollTop > 120`.
                        let up = offset > 120
                        if up != navUp { navUp = up }
                    }
                    .overlay(alignment: .topLeading) {
                        // MP `.hx-logo`: the fixed white 64rpx mark at the capsule's top, 40rpx from the edge.
                        if hasHeroHeader {
                            MPAsset.BrandLogo.cyLogoMark
                                .resizable()
                                .renderingMode(.template)
                                .scaledToFit()
                                .foregroundStyle(HomeMPInk.onPhoto)
                                .frame(width: MPMetrics.rpx(64, width: page.width), height: MPMetrics.rpx(64, width: page.width))
                                .padding(.leading, MPMetrics.rpx(40, width: page.width))
                                .padding(.top, max(HomeFullBleedHeroHeader.topSafeAreaInset - 8, 20))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                }
                // MP `page { background: var(--cy-color-bg-page) }` / `.hx { background: #000 }`: flat black, no glow.
                .background(HomeMPInk.page)
                .ignoresSafeArea(edges: hasHeroHeader ? .top : [])
                .modifier(HomeFeedNavigationSearch(text: $keyword, enabled: !hasHeroHeader, usesDrawer: onOpenUnifiedSearch != nil))
                .onSubmit(of: .search) { submitFeedSearch() }
                .onChange(of: keyword) { _, value in if value.isEmpty { submittedKeyword = "" } }
                .onChange(of: query) { _, value in model.schedule(.query(value), reader: reader, permit: permit) }
                // System pull to refresh with haptic feedback. Loaded rails stay on screen and change in place.
                .cyRefreshable { await model.reload(reader: reader, query: query) }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.matches(reader))
        .modifier(HomeFeedTitleChrome(usesFullBleedHero: hasHeroHeader))
        .task(id: binding) { await model.resume(reader: reader, query: query, available: unavailableMessageKey == nil, expectedBinding: binding) }
        .onDisappear { model.suspend() }
        // MP `<tabBar raised="{{_navUp}}">`: the bar stays down on the first screen and rises once the page scrolls.
        // VoiceOver keeps it up so the tabs are always reachable.
        .preference(key: MPHomeTabBarLoweredKey.self, value: hasHeroHeader && !navUp && !voiceOverEnabled && model.matches(reader))
        .cyDomainScreen(.player)
    }
    /// Items that already own a hero source higher on the screen (Today card, then each earlier rail), so a namespace
    /// never holds two sources for one destination id.
    private func heroOwned(by section: String?) -> Set<HomeFeedDestination> {
        var owned = Set<HomeFeedDestination>()
        if let id = HomeTodayChoice.resolve(ticket: todayTicket, clubEvent: todayClubEvent, now: Date(), calendar: .current).activityID { owned.insert(.activity(id)) }
        for rail in HomeFeedSection.allCases {
            if rail.rawValue == section { break }
            if let items = model.sections[rail] { owned.formUnion(items.map(\.id)) }
        }
        return owned
    }
    /// MP `sec-reco` paints while 推荐主题 has cards, failed, or is still on its first read.
    private var showsRecoPage: Bool {
        let items = model.sections[.recommended]
        return items?.isEmpty == false || model.failedSections.contains(.recommended) || (items == nil && model.loading)
    }
    /// MP `sec-reco` (`hx-page`): head 推荐主题 / EDITOR'S PICKS, label 主题 THEMES, the 推荐主题 rail (at most five
    /// `hx-reco-card`), the progress bar and the chevron. First read = skeleton; failure without rows = 推荐主题加载失败 + 重试;
    /// a refresh with rows on screen shows 正在更新推荐主题….
    private func recoPage(_ page: CGSize) -> some View {
        let permit = model.permit(reader)
        let items = model.sections[.recommended]
        let cards = Array((items ?? []).prefix(5))
        let failed = model.failedSections.contains(.recommended)
        let bodyHeight = page.height * (1 - HomeMPLayout.bodyTop - HomeMPLayout.bodyBottom)
        return HomeMPPageFrame(page: page, head: "homeFeed.menu.picks", english: "EDITOR'S PICKS", showsLabel: true,
                               barCount: cards.isEmpty ? nil : cards.count) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if items == nil && model.loading {
                    HomeFeedRailSkeleton()
                        .padding(.horizontal, MPMetrics.rpx(32, width: page.width))
                } else if failed && cards.isEmpty {
                    retry(Text("homeFeed.mp.recoFailed"), id: HomeFeedSection.recommended.rawValue) {
                        model.schedule(.section(.recommended), reader: reader, permit: permit)
                    }
                    .padding(.horizontal, MPMetrics.rpx(32, width: page.width))
                }
                if model.loading, !cards.isEmpty {
                    Text("homeFeed.mp.recoUpdating")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, MPMetrics.rpx(42, width: page.width))
                        .accessibilityIdentifier("homeFeed.updating.recommended")
                }
                if !cards.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: MPMetrics.rpx(27, width: page.width)) {
                            ForEach(cards) { item in
                                railButton(item, section: .recommended) {
                                    HomeMPRecoCard(item: item, meta: recoMeta(item), width: page.width, height: bodyHeight)
                                }
                            }
                        }
                        .padding(.horizontal, MPMetrics.rpx(42, width: page.width))
                    }
                    .frame(height: bodyHeight)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("homeFeed.menu.picks"))
                    .accessibilityIdentifier("homeFeed.carousel.recommended")
                }
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: items != nil)
    }
    /// MP `sec-nearby` (always painted): head 附近活动 / NEARBY EVENTS, label 主题 THEMES, then one rail of the 附近活动
    /// cards followed by the 即将上线 cards (`hx-ev`). States in the MP order: skeleton while either list is on its
    /// first read, 附近活动加载失败 / 即将上线加载失败 with 重试, then 附近暂时没有主题 when both loaded empty.
    private func nearbyPage(_ page: CGSize) -> some View {
        let permit = model.permit(reader)
        let nearby = model.sections[.nearby] ?? []
        let upcoming = model.sections[.upcoming] ?? []
        let nearbyLoaded = model.sections[.nearby] != nil
        let upcomingLoaded = model.sections[.upcoming] != nil
        let nearbyFailed = model.failedSections.contains(.nearby)
        let upcomingFailed = model.failedSections.contains(.upcoming)
        let inset = MPMetrics.rpx(32, width: page.width)
        return HomeMPPageFrame(page: page, head: "homeFeed.nearbyActivities", english: "NEARBY EVENTS", showsLabel: true,
                               barCount: nil) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if model.loading && nearby.isEmpty && !nearbyLoaded {
                    HomeFeedRailSkeleton().padding(.horizontal, inset)
                } else if model.loading && nearby.isEmpty && upcoming.isEmpty && !upcomingLoaded {
                    HomeFeedRailSkeleton().padding(.horizontal, inset)
                } else if nearbyFailed && nearby.isEmpty {
                    retry(Text(LocalizedStringKey("mpfresh.home.sectionFailed.nearby"), tableName: "MpFresh"), id: HomeFeedSection.nearby.rawValue) {
                        model.schedule(.section(.nearby), reader: reader, permit: permit)
                    }
                    .padding(.horizontal, inset)
                } else if upcomingFailed && nearby.isEmpty && upcoming.isEmpty {
                    retry(Text(LocalizedStringKey("mpfresh.home.sectionFailed.upcoming"), tableName: "MpFresh"), id: HomeFeedSection.upcoming.rawValue) {
                        model.schedule(.section(.upcoming), reader: reader, permit: permit)
                    }
                    .padding(.horizontal, inset)
                } else if nearbyLoaded && nearby.isEmpty && upcoming.isEmpty {
                    CYEmptyState(systemImage: "mappin.and.ellipse", "homeFeed.nearby.empty",
                                 messageIdentifier: "homeFeed.nearby.empty")
                        .padding(.horizontal, inset)
                }
                if model.loading, !nearby.isEmpty {
                    Text("homeFeed.updating.nearby")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, MPMetrics.rpx(42, width: page.width))
                        .accessibilityIdentifier("homeFeed.updating.nearby")
                }
                if model.loading, !upcoming.isEmpty {
                    Text("homeFeed.updating.upcoming")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, MPMetrics.rpx(42, width: page.width))
                        .accessibilityIdentifier("homeFeed.updating.upcoming")
                }
                if !nearby.isEmpty || !upcoming.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: MPMetrics.rpx(46, width: page.width)) {
                            ForEach(nearby) { item in
                                railButton(item, section: .nearby) {
                                    HomeMPEventCard(item: item, tag: nearbyTag(item), distance: nearbyDistance(item),
                                                    fallback: .routeCityCover, width: page.width)
                                }
                            }
                            ForEach(upcoming) { item in
                                railButton(item, section: .upcoming) {
                                    HomeMPEventCard(item: item, tag: upcomingCountdown(item) ?? appLocalized("homeFeed.startingSoon", locale: locale),
                                                    distance: nil, fallback: .routeCityCover, width: page.width)
                                }
                            }
                        }
                        .padding(.horizontal, MPMetrics.rpx(42, width: page.width))
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("homeFeed.nearbyActivities"))
                    .accessibilityIdentifier("homeFeed.carousel.nearby")
                }
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: nearbyLoaded)
    }
    /// One rail card: the guarded open, the hero zoom source, MP press (0.97 + light haptic), and the rail's spoken label.
    private func railButton<Card: View>(_ item: HomeFeedItem, section: HomeFeedSection, @ViewBuilder card: () -> Card) -> some View {
        Button {
            CYHaptic.select()
            if model.canOpen(reader) { onDestination(item.id) }
        } label: {
            card()
                .cyHeroSourceInherited(item.id, isEnabled: heroNamespace != nil && !heroOwned(by: section.rawValue).contains(item.id))
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .pageTemplateGroupedCard(label: cardLabel(item, section: section.rawValue, isRail: true), traits: .isButton)
        .modifier(HomeFeedOpenPlaceInMaps(url: HomeFeedMapsLink.url(for: item.place), openURL: openURL))
        .accessibilityIdentifier("homeFeed.\(section.rawValue).\(item.accessibilityKey)")
    }
    /// MP `_buildRecoHero` `metaLine`: 「🔥 N 人已报名」 · time, else the short place.
    private func recoMeta(_ item: HomeFeedItem) -> String? {
        guard let meta = railMeta(item, section: HomeFeedSection.recommended.rawValue), !meta.isEmpty else { return nil }
        return item.signupCount == nil ? meta : "🔥 " + meta
    }
    /// MP `hx-ev-date` on 附近活动: `productType == 2 ? '自由探索' : '城市定向'`.
    private func nearbyTag(_ item: HomeFeedItem) -> String {
        appLocalized(item.productType == 2 ? "homeFeed.type.freeExplore" : "homeFeed.type.orienteering", locale: locale)
    }
    /// MP `hx-ev-dist` (`item.distance`), in the app language's units.
    private func nearbyDistance(_ item: HomeFeedItem) -> String? {
        guard let meters = item.distanceMeters else { return nil }
        return Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road).locale(locale))
    }
    /// Host-supplied blocks the MP page does not draw: the AI guide showcase (owner 11-28), the resume banner and the
    /// 我的地盘 rail. They sit after the MP full-screen blocks.
    @ViewBuilder private var hostExtras: some View {
        if aiShowcase != nil || !continuationCards.isEmpty || cityRail != nil {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                if let aiShowcase {
                    aiShowcase
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                if !continuationCards.isEmpty {
                    HomeResumeContinuationBanner(
                        cards: continuationCards,
                        onSelectCard: onContinuation,
                        onOpen: onDestination
                    )
                    .padding(.horizontal, CYDS.Space.pageX)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if let cityRail {
                    cityRail
                }
            }
            .padding(.top, CYDS.Space.x6)
        }
    }

    /// pp3: MP 开始探索 (`goRoam`, switchTab to 漫游). The host's roam hand-off wins; otherwise the root tab switch.
    private var startExploringAction: (() -> Void)? {
        if let onStartRoam { return onStartRoam }
        guard rootTabSwitch.isAvailable else { return nil }
        let tabSwitch = rootTabSwitch
        return { MainActor.assumeIsolated { tabSwitch(.roam) } }
    }
    /// pp3: MP 创建俱乐部 (`goClubs`, switchTab to the 俱乐部 list). Without the tab switch, the host's club banner route.
    private var clubSectionAction: (() -> Void)? {
        if rootTabSwitch.isAvailable {
            let tabSwitch = rootTabSwitch
            return { MainActor.assumeIsolated { tabSwitch(.club) } }
        }
        guard let onActionBanner,
              let banner = HomeIndexParityPresentation.playerActionBanners.first(where: { $0.id == "club_apply" }) else { return nil }
        return { onActionBanner(banner) }
    }
    /// pp3: MP 申请入驻 (`goMerchantApply`). Gated exactly as the 成为商家 banner: hidden in Release and without a host route.
    private var merchantSectionAction: (() -> Void)? {
        guard PlayerLaunch.merchantCenterEnabled, let onActionBanner,
              let banner = HomeIndexParityPresentation.playerActionBanners.first(where: { $0.id == "merchant_apply" }) else { return nil }
        return { onActionBanner(banner) }
    }
    /// pp3: MP 去发布 (`goPublish`, switchTab to the 发布 tab).
    private var publishSectionAction: (() -> Void)? {
        guard rootTabSwitch.isAvailable else { return nil }
        let tabSwitch = rootTabSwitch
        return { MainActor.assumeIsolated { tabSwitch(.publish) } }
    }
    /// MP `HOME_MENU`: 推荐主题 · 附近活动 · 成为俱乐部 · 成为商家 · Mistwalk. A jump whose section is not on the page is left out.
    private var heroJumps: [HomeFeedHeroJump] {
        var jumps: [HomeFeedHeroJump] = []
        if model.sections[.recommended]?.isEmpty == false || model.failedSections.contains(.recommended) { jumps.append(.picks) }
        jumps.append(.nearby)
        if clubSectionAction != nil { jumps.append(.club) }
        if merchantSectionAction != nil { jumps.append(.shop) }
        if startExploringAction != nil { jumps.append(.roam) }
        return jumps
    }
    /// MP `sec-club` → `sec-shop` → `sec-pub`: full-screen pages (`hx-photo` for the first two), copy from the MP and
    /// one white pill each. An action the host does not supply leaves its page out, never shown dead.
    @ViewBuilder private func joinSections(_ page: CGSize) -> some View {
        if let clubSectionAction {
            HomeMPPhotoPage(photo: HomeMPAsset.heroClub, title: "homeFeed.join.club.title", english: "CLUBS",
                            lead: "homeFeed.join.club.lead", bodyText: "homeFeed.join.club.body",
                            actionTitle: "club.create.checklist", identifier: "homeFeed.join.club", size: page,
                            action: clubSectionAction)
                .id(HomeFeedHeroJump.club.anchor)
        }
        if let merchantSectionAction {
            HomeMPPhotoPage(photo: HomeMPAsset.heroShop, title: "settings.becomeMerchant", english: "MERCHANTS",
                            lead: "homeFeed.join.shop.lead", bodyText: "homeFeed.join.shop.body",
                            actionTitle: "merchant.gate.apply", identifier: "homeFeed.join.shop", size: page,
                            action: merchantSectionAction)
                .id(HomeFeedHeroJump.shop.anchor)
        }
        if let publishSectionAction {
            HomeMPPhotoPage(photo: nil, title: "homeFeed.join.publish.title", english: "PUBLISH YOUR CITY THEME",
                            lead: nil, bodyText: "homeFeed.join.publish.body",
                            actionTitle: "myProject.cta.topic", identifier: "homeFeed.join.publish", size: page,
                            action: publishSectionAction)
        }
    }

    /// MP `sec-feed` (`v3-feed`): the 主题 / 活动 tabs (`page-tab`: padding 0 32rpx, 24rpx under), then the `v2-feed` list
    /// (padding 0 32rpx, 48rpx between items), its inline failure, 正在加载更多, the first-page skeleton, the empty title and
    /// · 没有更多了 ·. The 12-08 redesign dropped the wave-2 local search and chips above the tabs.
    @ViewBuilder private var streamSection: some View {
        let permit = model.permit(reader)
        let pageX = MPMetrics.rpx(32)
        VStack(alignment: .leading, spacing: 0) {
            // Source pages/index feed tabs are 主题 / 活动 (`cy-tabs variant=wide`): the system segmented picker.
            Picker(selection: $kind) {
                Text("homeFeed.topics").tag(HomeFeedKind.topics)
                Text("homeFeed.activities").tag(HomeFeedKind.activities)
            } label: {
                Text("homeFeed.content")
            }
            .cyAdaptiveSegmented()
            .accessibilityIdentifier("homeFeed.kind")
            .cyHaptic(.selection, trigger: kind)
            .accessibilityLabel(Text("homeFeed.content"))
            .padding(.horizontal, pageX)
            .padding(.bottom, MPMetrics.rpx(24))
            LazyVStack(alignment: .leading, spacing: MPMetrics.rpx(48)) {
                ForEach(model.pagination.items) { item in
                    row(item, section: "stream")
                }
            }
            .padding(.horizontal, pageX)
            if model.pageFailed {
                // MP `bottomTopicFailedPage > 1` / `bottomActivityFailedPage > 1` chooses 更多…加载失败.
                // Otherwise the first-page title, even when the previous rows are still on screen.
                // 重试 reads `failedPage` again. The failure line does not share the row with a skeleton, an empty title, or 正在加载更多.
                let laterPage = model.failedPage > 1
                let lane = kind == .topics ? "topics" : "activities"
                retry(Text(LocalizedStringKey("mpfresh.home.streamFailed." + lane + (laterPage ? ".more" : ".first")), tableName: "MpFresh"), id: "page") {
                    model.schedule(.retryFailedPage, reader: reader, permit: permit)
                }
                    .padding(.horizontal, pageX)
                    .padding(.top, model.pagination.items.isEmpty ? 0 : MPMetrics.rpx(48))
            } else if model.streamPlaceholder == .loading || (model.pagination.items.isEmpty && model.loadingPage) {
                // P42: the first page loads as the stream's own card shapes, not a centred spinner.
                HomeFeedStreamSkeleton()
                    .padding(.horizontal, pageX)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityIdentifier("homeFeed.stream.loading")
            } else if model.streamPlaceholder == .empty {
                // Source empty titles: 暂时没有主题 / 暂时没有活动. The keyword hint stays only after a search.
                ContentUnavailableView {
                    Label {
                        (kind == .topics ? Text("homeFeed.topicsEmpty") : Text("homeFeed.activitiesEmpty"))
                            .accessibilityIdentifier("homeFeed.empty")
                    } icon: {
                        // The magnifier only after a search; otherwise the symbol names what is missing (routes / events).
                        Image(systemName: !submittedKeyword.isEmpty ? "magnifyingglass" : (kind == .topics ? "map" : "calendar"))
                    }
                } description: {
                    // G8-pages home-search: MP `cy-empty` is the title alone (暂时没有主题 / 暂时没有活动), no action button.
                    if !submittedKeyword.isEmpty { Text("homeFeed.emptyHint") }
                }
                .padding(.horizontal, pageX)
            } else if model.loadingPage {
                homeFeedFooter(Text("homeFeed.loadingMore"), ink: CYDS.Tone.text3)
            }
            if model.streamPlaceholder != .loading && model.pagination.hasMore && !model.loadingPage && !model.pageFailed {
                // R7-PC-A1-6 (r1 PC-A-1-11): MP pages on reach-bottom. The sentinel row loads the next page when it
                // scrolls into view; a failed page keeps its retry row above.
                // MP `loading-more`: 正在加载更多 in words, not a bare spinner (P10).
                homeFeedFooter(Text("homeFeed.loadingMore"), ink: CYDS.Tone.text3)
                    .frame(minHeight: CYDS.Size.touch)
                    .onAppear { model.schedule(.page, reader: reader, permit: permit) }
                    .accessibilityLabel(Text("homeFeed.loadingMore"))
                    .accessibilityIdentifier("homeFeed.loadMore")
            } else if !model.pagination.hasMore && !model.loadingPage && !model.pageFailed && !model.pagination.items.isEmpty {
                homeFeedFooter(Text(verbatim: HomeIndexParityPresentation.noMoreFooterCopy(locale: locale)), ink: CYDS.Tone.text2)
                    .accessibilityIdentifier("homeFeed.noMoreFooter")
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.streamPlaceholder)
    }
    /// MP `.loading-more` / `.no-more`: centred 24rpx line, 28rpx above and below (tertiary / secondary ink).
    private func homeFeedFooter(_ text: Text, ink: Color) -> some View {
        text
            .cyText(.caption)
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, MPMetrics.rpx(28))
            .padding(.horizontal, MPMetrics.rpx(32))
    }
    /// Club label, first category and status in one secondary line; a repeated value shows once.
    static func recoCaption(_ item: HomeFeedItem) -> String {
        var parts: [String] = []
        for part in [item.clubLabel].compactMap({ $0 }) + recoChips(item) where !parts.contains(part) { parts.append(part) }
        return parts.joined(separator: " · ")
    }
    static func recoChips(_ item: HomeFeedItem) -> [String] {
        var chips: [String] = []
        if let first = item.categoryNames.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) { chips.append(first) }
        if let status = item.statusLabel?.trimmingCharacters(in: .whitespaces), !status.isEmpty { chips.append(status) }
        return chips
    }
    /// mp-home r3 — each rail's MP meta line (pages/index/index.wxml + index.js):
    /// 编辑精选 `metaLine` = 「N 人已报名」 · time, else the place; 附近活动 = time (the 进行中 chip replaces it) · distance;
    /// 即将上线 = `addressName || formattedDateTime`. MP rails show no price. Stream rows keep their own card.
    private func railMeta(_ item: HomeFeedItem, section: String) -> String? {
        let date = QuestifyCardText.date(item.startDate, sourceTimeZone: sourceTimeZone, locale: locale, displayTimeZone: timeZone)
        let place = item.place?.trimmingCharacters(in: .whitespacesAndNewlines)
        switch section {
        case HomeFeedSection.recommended.rawValue:
            var parts: [String] = []
            if let count = item.signupCount { parts.append(appLocalized("activity.pinned.going \(count)", locale: locale)) }
            if let date { parts.append(date) }
            if parts.isEmpty, let place, !place.isEmpty { return place }
            return parts.joined(separator: " · ")
        case HomeFeedSection.nearby.rawValue:
            var parts: [String] = []
            if !item.isLive(at: Date(), sourceTimeZone: sourceTimeZone), let date { parts.append(date) }
            if let meters = item.distanceMeters {
                let distance = Measurement(value: meters, unit: UnitLength.meters)
                parts.append(distance.formatted(.measurement(width: .abbreviated, usage: .road).locale(locale)))
            }
            return parts.joined(separator: " · ")
        case HomeFeedSection.upcoming.rawValue:
            if let place, !place.isEmpty { return place }
            return date ?? ""
        default:
            return nil
        }
    }
    /// Source 即将上线 countdown (hengyin 07608d68a, j1 F23): 还剩N天 / 还剩N小时 / 已开始. Unknown start shows nothing.
    private func upcomingCountdown(_ item: HomeFeedItem) -> String? {
        guard let start = HomeFeedDate.parse(item.startDate, sourceTimeZone: sourceTimeZone) else { return nil }
        let seconds = start.timeIntervalSinceNow
        if seconds <= 0 { return String(localized: LocalizedStringResource("mpfresh.home.countdown.started", table: "MpFresh", locale: locale)) }
        let days = Int(seconds / 86_400)
        if days >= 1 { return String(localized: LocalizedStringResource("mpfresh.home.countdown.days \(days)", table: "MpFresh", locale: locale)) }
        let hours = max(1, Int(seconds / 3_600))
        return String(localized: LocalizedStringResource("mpfresh.home.countdown.hours \(hours)", table: "MpFresh", locale: locale))
    }
    /// MP index.wxml default covers: 编辑精选 reco-hero.jpg (:105), 附近活动 / 即将上线 route_city_cover.png (:151/:188),
    /// the stream home-route-city-placeholder.jpg (:216/:253).
    static func fallbackCover(_ section: String) -> CYCarouselFallback {
        switch section {
        case HomeFeedSection.recommended.rawValue: return .recoHero
        case HomeFeedSection.nearby.rawValue, HomeFeedSection.upcoming.rawValue: return .routeCityCover
        default: return .homeRouteCityPlaceholder
        }
    }
    private func row(_ item: HomeFeedItem, section: String, style: CYImageCard.Style? = nil) -> some View {
        // R7-PC-A1-4 (MP index.wxml:219-239 `onAddressTap`): on a stream card the 地点 row is its own visible tap target
        // below the card button (a button nested in the card label cannot take the tap). Long-press / VoiceOver stay.
        let placeURL = style == nil ? HomeFeedMapsLink.url(for: item.place) : nil
        return VStack(alignment: .leading, spacing: 0) {
        Button {
            CYHaptic.select()
            if model.canOpen(reader) { onDestination(item.id) }
        } label: {
            Group {
                if let style {
                    HomeFeedShelfCard(item: item, sourceTimeZone: sourceTimeZone, style: style, fallback: Self.fallbackCover(section),
                                      showsFeaturedFacts: section == HomeFeedSection.recommended.rawValue, railMeta: railMeta(item, section: section))
                } else {
                    HomeFeedCard(item: item, sourceTimeZone: sourceTimeZone, showsPlace: placeURL == nil)
                }
            }
            // The tapped card grows into the detail (iOS 18 zoom; iOS 17 keeps the push + entrance). Only the first copy of an item
            // on screen is the source, so duplicates across rails and the stream never fight over one id.
            .cyHeroSourceInherited(item.id, isEnabled: heroNamespace != nil && !heroOwned(by: section == "stream" ? nil : section).contains(item.id))
        }
            // MP `hover-class="cy-pressed"`: 0.97 press on the whole item.
            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
            .pageTemplateGroupedCard(label: cardLabel(item, section: section, isRail: style != nil), traits: .isButton)
            .modifier(HomeFeedOpenPlaceInMaps(url: HomeFeedMapsLink.url(for: item.place), openURL: openURL))
            .accessibilityIdentifier("homeFeed.\(section).\(item.accessibilityKey)")
            if let placeURL, let place = item.place {
                HomeFeedPlaceLinkRow(place: place, url: placeURL, openURL: openURL)
                    .padding(.horizontal, MPMetrics.rpx(24))
                    .accessibilityIdentifier("homeFeed.\(section).\(item.accessibilityKey).place")
            }
        }
    }
    /// Rails speak what they show (name, then the rail's MP meta line); stream cards speak price, time and place.
    private func cardLabel(_ item: HomeFeedItem, section: String, isRail: Bool) -> Text {
        let featured = section == HomeFeedSection.recommended.rawValue
        guard isRail, let meta = railMeta(item, section: section) else { return feedCardLabel(item, includeFeaturedFacts: featured) }
        var label = Text(verbatim: item.name)
        if !meta.isEmpty { label = label + Text(verbatim: ", " + meta) }
        if featured {
            if item.isBeta { label = label + Text(verbatim: ", ") + Text("topic.source.betaBadge") }
            for tag in item.featuredCategoryTags { label = label + Text(verbatim: ", ") + Text(verbatim: tag) }
            if let status = item.featuredStatusText { label = label + Text(verbatim: ", ") + Text(verbatim: status) }
            if let club = item.featuredClubText { label = label + Text(verbatim: ", ") + Text(verbatim: club) }
        }
        return label
    }
    /// One label for the grouped feed card: name, then the price, time, and place lines already on the card.
    /// 编辑精选 also speaks Beta 试玩, the category tags, the status and the club when the list row has them.
    private func feedCardLabel(_ item: HomeFeedItem, includeFeaturedFacts: Bool = false) -> Text {
        let price = Text("activity.pinned.price \(HomeFeedMoney.streamPrice(item.amount, currencyCode: item.currencyCode, locale: locale))")
        let time: Text
        if let date = QuestifyCardText.date(item.startDate, sourceTimeZone: sourceTimeZone, locale: locale, displayTimeZone: timeZone) {
            time = Text(verbatim: date)
        } else {
            time = Text("homeFeed.openEnded")
        }
        let place = item.place?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var label = Text(verbatim: item.name) + Text(verbatim: ", ")
            + Text("homeFeed.status.price") + Text(verbatim: " ") + price + Text(verbatim: ", ")
            + Text("homeFeed.status.time") + Text(verbatim: " ") + time
        // A card with no place shows no 地点 row (MP `v2-status`), so VoiceOver does not speak one either.
        if !place.isEmpty, place != HomeFeedSurfaceState.unknownText {
            label = label + Text(verbatim: ", ") + Text("homeFeed.place") + Text(verbatim: " ") + PageTemplateVoiceOver.spoken(place, locale: locale)
        }
        if includeFeaturedFacts {
            if item.isBeta { label = label + Text(verbatim: ", ") + Text("topic.source.betaBadge") }
            for tag in item.featuredCategoryTags { label = label + Text(verbatim: ", ") + Text(verbatim: tag) }
            if let status = item.featuredStatusText { label = label + Text(verbatim: ", ") + Text(verbatim: status) }
            if let club = item.featuredClubText { label = label + Text(verbatim: ", ") + Text(verbatim: club) }
        }
        return label
    }

    /// ds-consistency r3 run 68: a failed rail / stream is the kit's section error (`CYInlineError`), the same look as
    /// every other section failure; MP cy-error copy and the `homeFeed.retry.<id>` button id unchanged.
    private func retry(_ message: Text, id: String, action: @escaping () -> Void) -> some View {
        CYInlineError(text: message, retryTitle: "homeFeed.retry", retryIdentifier: "homeFeed.retry.\(id)", onRetry: action)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func submitFeedSearch() {
        submittedKeyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension View {
    /// P-019: a 首页 section in the system List — no cell fill, no separators between shelf rows, the bold
    /// sentence-case header Apple uses for browse sections.
    @ViewBuilder func homeFeedShelfRows(insets: EdgeInsets? = nil) -> some View {
        let base = self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listSectionSeparator(.hidden)
            .headerProminence(.increased)
        if let insets { base.listRowInsets(insets) } else { base }
    }
}

/// Full-bleed Home hero hides the empty navigation bar so the greeting sits snugly right below the status bar;
/// fallback feeds without a hero keep `.cyRootHeader(.home)`.
private struct HomeFeedTitleChrome: ViewModifier {
    var usesFullBleedHero: Bool
    func body(content: Content) -> some View {
        if usesFullBleedHero {
            content
                .cyHeroRootChrome()
        } else {
            content
                .cyRootHeader(.home)
        }
    }
}

/// vf-home-search 12-11: MP `sec-hero` (pages/index 2026-12-08, `hx-page hx-hero`), one full window tall:
/// the hero poster under `hx-shade` (90°, black .6 → .15); `CHEIN` (76rpx condensed) and the 88rpx avatar at the capsule
/// line (status bar + 40 pt); the `HOME_MENU` list 60 pt below (88rpx rows, 50rpx zh + 38rpx condensed English);
/// 开始探索 / 我的票夹 (54rpx / 800 + condensed English, 80rpx apart) at 54.5 %; the city line at 81.7 %; the chevron at
/// 87.4 %. The MP plays short clips that cross-fade poster to poster; the app cross-fades the same posters (static under
/// Reduce Motion and VoiceOver). English UI shows the localized line only, so no line repeats itself.
@MainActor
private struct HomeFullBleedHeroHeader: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.homeMoreMenuContent) private var moreMenuContent
    @Environment(\.externalGameSession) private var externalGameSession
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @QuestifyReduceMotion private var reduceMotion

    let page: CGSize
    var selectedCity: String? = nil
    var isNationwide: Bool = false
    var avatarSource: String? = nil
    var onSelectCity: ((String?, Bool) -> Void)? = nil
    var onLocateCity: (() -> Void)? = nil
    var onStartExploring: (() -> Void)? = nil
    var onOpenTickets: (() -> Void)? = nil
    var jumps: [HomeFeedHeroJump] = []
    var onJump: (HomeFeedHeroJump) -> Void = { _ in }
    /// The host's banner route; used for 小游戏 only (the MP has no other banner on the 12-08 hero).
    var onSelectBanner: ((HomeIndexParityPresentation.ActionBanner) -> Void)? = nil

    @State private var posterIndex = 0

    /// 小游戏 stays a hero entry while the external-games switch is open (it was a banner slide before the redesign).
    private var miniGamesOpen: Bool {
        guard onSelectBanner != nil, let externalGameSession else { return false }
        return ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession.baseURL)
    }

    static var topSafeAreaInset: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.windows.first(where: \.isKeyWindow)?.safeAreaInsets.top
            ?? scene?.windows.first?.safeAreaInsets.top
            ?? 59
    }

    /// MP `heroActionsTop = capsule.top + capsule.height + 16`.
    private var actionsTop: CGFloat { Self.topSafeAreaInset + 40 }
    private var isChinese: Bool { CoreLoopCopy(locale: locale).isChinese }
    private func rpx(_ value: CGFloat) -> CGFloat { MPMetrics.rpx(value, width: page.width) }

    private var hasCity: Bool {
        onSelectCity != nil || isNationwide || !(selectedCity?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    var body: some View {
        let inset = rpx(HomeMPLayout.inset)
        ZStack(alignment: .topLeading) {
            HomeMPInk.page
            poster
            LinearGradient(colors: [HomeMPInk.heroShadeLeading, HomeMPInk.heroShadeTrailing], startPoint: .leading, endPoint: .trailing)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Text(verbatim: "CHEIN")
                .homeMPCondensed(.display)
                .foregroundStyle(HomeMPInk.onPhoto)
                .padding(.leading, inset)
                .padding(.top, actionsTop)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("homeIndex.hero.greeting")
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                avatarControl
            }
            .padding(.trailing, 16)
            .padding(.top, actionsTop)
            menu
                .padding(.leading, inset)
                .padding(.top, actionsTop + 60)
            ctas
                .padding(.leading, inset)
                .padding(.top, page.height * HomeMPLayout.ctasTop)
            if hasCity {
                cityControl
                    .padding(.leading, inset)
                    .padding(.top, page.height * HomeMPLayout.cityTop)
            }
            HomeMPChevron(width: page.width)
                .position(x: page.width / 2, y: page.height * HomeMPLayout.chevronTop)
        }
        .frame(width: page.width, height: page.height)
        .clipped()
        .task(id: reduceMotion || voiceOverEnabled) {
            // MP `_heroNext`: the clips cross-fade over 900 ms; a poster holds about one clip long.
            guard !reduceMotion, !voiceOverEnabled, HomeMPAsset.heroPosters.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                if Task.isCancelled { break }
                withAnimation(CYMotion.token(.smooth, reduceMotion: false)) { posterIndex = (posterIndex + 1) % HomeMPAsset.heroPosters.count }
            }
        }
    }

    private var poster: some View {
        ZStack {
            ForEach(Array(HomeMPAsset.heroPosters.enumerated()), id: \.offset) { index, image in
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: page.width, height: page.height)
                    .clipped()
                    .opacity(index == posterIndex ? 1 : 0)
            }
        }
        .frame(width: page.width, height: page.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// `.hx-menu`: one 88rpx row per entry (`hx-mi`), zh 50rpx / 700 and the condensed English 38rpx, 20rpx apart.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(jumps, id: \.self) { jump in
                Button {
                    CYHaptic.select()
                    onJump(jump)
                } label: {
                    menuRow(jump.titleKey, english: jump.english, verbatim: jump.verbatimTitle)
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityIdentifier("homeIndex.hero.menu.\(jump.rawValue)")
            }
            if miniGamesOpen, let onSelectBanner {
                let banner = HomeIndexParityPresentation.miniGamesBanner
                Button {
                    CYHaptic.select()
                    onSelectBanner(banner)
                } label: {
                    menuRow(nil, english: nil, verbatim: banner.title(locale: locale))
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityIdentifier("homeIndex.actionBanner.\(banner.id)")
            }
            if let moreMenuContent {
                Menu {
                    moreMenuContent
                } label: {
                    menuRow("homeFeed.moreWaysToPlay", english: nil, verbatim: nil)
                }
                .accessibilityIdentifier("homeIndex.actionBanner.menu")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeIndex.hero.menu")
    }

    private func menuRow(_ key: LocalizedStringKey?, english: String?, verbatim: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: rpx(20)) {
            if let key {
                Text(key).cyText(.pageTitle, weight: .bold)
            } else if let verbatim {
                Text(verbatim: verbatim).cyText(.pageTitle, weight: .bold)
            }
            if isChinese, let english, !english.isEmpty {
                Text(verbatim: english)
                    .homeMPCondensed(.sectionTitle)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(HomeMPInk.onPhoto)
        .frame(minHeight: max(rpx(88), CYDS.Size.touch), alignment: .leading)
        .contentShape(Rectangle())
    }

    /// `.hx-ctas`: 开始探索 START EXPLORING / 我的票夹 MY TICKETS, 80rpx apart. An action the host does not supply is left out.
    private var ctas: some View {
        VStack(alignment: .leading, spacing: rpx(80)) {
            if let onStartExploring {
                cta("member.card.startExplore", english: "START EXPLORING", identifier: "homeIndex.hero.startExploring", action: onStartExploring)
            }
            if let onOpenTickets {
                cta("homeFeed.hero.myTickets", english: "MY TICKETS", identifier: "homeIndex.hero.tickets", action: onOpenTickets)
            }
        }
    }

    private func cta(_ key: LocalizedStringKey, english: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            CYHaptic.select()
            action()
        } label: {
            VStack(alignment: .leading, spacing: rpx(4)) {
                Text(key)
                    .cyText(.pageTitle, weight: .heavy)
                if isChinese {
                    Text(verbatim: english)
                        .homeMPCondensed(.sectionTitle)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(HomeMPInk.onPhoto)
            .frame(minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .accessibilityIdentifier(identifier)
    }

    /// `.v3-avatar.hx-avatar`: 88rpx circle with a 4rpx `--cy-color-border-strong` ring; opens 我的 (MP `goUser`).
    @ViewBuilder private var avatarControl: some View {
        let avatar = HomeFullBleedHeroAvatar(source: avatarSource, size: rpx(88))
        if rootTabSwitch.isAvailable {
            Button {
                CYHaptic.select()
                rootTabSwitch(.mine)
            } label: { avatar }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityLabel(Text("homeFeed.mp.avatar.a11y"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("homeIndex.hero.avatar")
        } else {
            avatar
        }
    }

    /// `.hx-city`: `· {city}` in the 24rpx label size at 85 % white. Tapping opens the MP city dropdown (an anchored menu)
    /// with 使用当前位置 first when the host can locate.
    @ViewBuilder private var cityControl: some View {
        let label = cityText(HomeIndexParityPresentation.citySelectorLabel(selectedCity: selectedCity, isNationwide: isNationwide, locale: locale))
        if let onSelectCity {
            Menu {
                if let onLocateCity {
                    Button(action: onLocateCity) {
                        Label("homeIndex.hero.useCurrentLocation", systemImage: "location")
                    }
                    .accessibilityIdentifier("homeIndex.hero.city.locate")
                    Divider()
                }
                ForEach(HomeHeroCityNames.manualOptions, id: \.self) { city in
                    Button {
                        onSelectCity(city, false)
                    } label: {
                        if isCurrentCity(city) {
                            Label(cityText(city), systemImage: "checkmark")
                        } else {
                            Text(verbatim: cityText(city))
                        }
                    }
                }
            } label: {
                cityLine(label)
            }
            .accessibilityLabel(Text("official.city"))
            .accessibilityValue(Text(verbatim: label))
            .accessibilityIdentifier("homeIndex.hero.city")
        } else {
            cityLine(label)
                .accessibilityLabel(Text("official.city"))
                .accessibilityValue(Text(verbatim: label))
                .accessibilityIdentifier("homeIndex.hero.city")
        }
    }

    private func cityLine(_ label: String) -> some View {
        Text(verbatim: "· " + label)
            .cyText(.caption)
            .foregroundStyle(HomeMPInk.label)
            .frame(minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
    }

    private func isCurrentCity(_ city: String) -> Bool {
        guard !isNationwide, let selectedCity else { return false }
        let trimmed = selectedCity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return cityText(trimmed) == cityText(city)
    }

    private func cityText(_ name: String) -> String {
        let copy = CoreLoopCopy(locale: locale)
        guard copy.isChinese else {
            return HomeHeroCityNames.english[name.trimmingCharacters(in: .whitespacesAndNewlines)] ?? copy.tr(name)
        }
        return HomeHeroCityNames.chinese[name.trimmingCharacters(in: .whitespacesAndNewlines)] ?? name
    }
}

private struct HomeFullBleedHeroAvatar: View {
    let source: String?
    var size: CGFloat = CYDS.Size.glassIcon
    var body: some View {
        Group {
            if let url = QuestifyCardArtwork.safeURL(source) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { fallback }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(HomeMPInk.avatarRing, lineWidth: size * 4 / 88) }
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
    }
}

/// pp3: MP `HOME_MENU` entries in the hero. The first four scroll to their section; Mistwalk opens 漫游.
private enum HomeFeedHeroJump: String, CaseIterable, Hashable {
    case picks, nearby, club, shop, roam

    var anchor: String { "homeFeed.section.\(rawValue)" }

    /// MP `zh` (localized); nil for Mistwalk, a name.
    var titleKey: LocalizedStringKey? {
        switch self {
        case .picks: return "homeFeed.menu.picks"
        case .nearby: return "homeFeed.nearbyActivities"
        case .club: return "homeFeed.join.club.title"
        case .shop: return "settings.becomeMerchant"
        case .roam: return nil
        }
    }

    var verbatimTitle: String? { self == .roam ? "Mistwalk" : nil }

    /// MP `en`, shown beside the Chinese line only.
    var english: String? {
        switch self {
        case .picks: return "EDITOR'S PICKS"
        case .nearby: return "NEARBY"
        case .club: return "CLUBS"
        case .shop: return "MERCHANTS"
        case .roam: return nil
        }
    }
}

/// Keeps the system search only when the navigation bar is showing. The hero top bar owns search
/// when the bar is hidden, so the feed does not draw a second field.
private struct HomeFeedNavigationSearch: ViewModifier {
    @Binding var text: String
    var enabled: Bool
    var usesDrawer: Bool
    func body(content: Content) -> some View {
        if enabled {
            content.searchable(
                text: $text,
                placement: usesDrawer ? .navigationBarDrawer(displayMode: .automatic) : .automatic,
                prompt: Text("homeFeed.search")
            )
        } else {
            content
        }
    }
}

extension HomeFeedItem {
    var accessibilityKey: String {
        switch id { case .activity(let id): return "activity.\(id)"; case .topic(let id): return "topic.\(id)" }
    }
}

/// Kit image card for the rails: cover, title, then one meta line (date · place · price, em dash when unknown).
struct HomeFeedShelfCard: View {
    let item: HomeFeedItem
    var sourceTimeZone: TimeZone?
    var style: CYImageCard.Style
    /// Round 4 image parity: the MP default differs per rail (stream / 附近活动 / 即将上线 / 编辑精选).
    var fallback: CYCarouselFallback = .homeRouteCityPlaceholder
    /// 编辑精选 only. Nearby and upcoming leave this off.
    var showsFeaturedFacts: Bool = false
    /// mp-home r3: the rail's own MP meta line (`HomeFeedView.railMeta`). Nil keeps date · place · price.
    var railMeta: String? = nil
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        let date = QuestifyCardText.date(item.startDate, sourceTimeZone: sourceTimeZone, locale: locale, displayTimeZone: timeZone)
        // Currency + 起/From come from the shared price key; an unknown price is left out of the line
        // (MP `metaParts` only pushes known parts), never 0 and never a placeholder dash.
        let price: String? = HomeFeedMoney.display(item.amount, currencyCode: item.currencyCode, locale: locale)
            .map { appLocalized("activity.pinned.price \($0)", locale: locale) }
        let line = railMeta ?? [QuestifyCardText.metaLine(date: date, place: item.place), price].compactMap { $0 }.joined(separator: " · ")
        if showsFeaturedFacts, !dynamicTypeSize.isAccessibilitySize {
            HomeFeedEditorialPortraitCard(
                item: item,
                meta: line,
                imageURL: QuestifyCardArtwork.safeURL(item.imageURL),
                fallback: fallback.image,
                style: style
            )
        } else {
            let facts: AnyView? = showsFeaturedFacts && HomeFeedFeaturedFacts.hasAny(item)
                ? AnyView(HomeFeedFeaturedFacts(item: item, onArtwork: !dynamicTypeSize.isAccessibilitySize)) : nil
            let aspectRatio: CGFloat = showsFeaturedFacts ? 0.8 : 16.0 / 10.0
            HomeFeedShelfLockup(title: item.name, meta: line, imageURL: QuestifyCardArtwork.safeURL(item.imageURL),
                                fallback: fallback.image, style: style, aspectRatio: aspectRatio, facts: facts)
        }
    }
}

/// MP `mp-01-home` 1:1 4:5 editorial portrait card (`288×360`) for 编辑精选:
/// `CYDS.Radius.sheet` corners, `0.5pt` white specular hairline rim, `CYProgressiveCardBlur` bottom scrim,
/// top-left dark glass host/club pill, and bottom-left stacked category + live status pills above bold title & meta.
private struct HomeFeedEditorialPortraitCard: View {
    let item: HomeFeedItem
    let meta: String
    let imageURL: URL?
    let fallback: Image
    let style: CYImageCard.Style
    @Environment(\.locale) private var locale

    private var clubLabel: String {
        item.featuredClubText ?? appLocalized("homeFeed.featured.editorialClub", locale: locale)
    }

    private var categoryPills: [String] {
        if !item.featuredCategoryTags.isEmpty { return item.featuredCategoryTags }
        switch item.productType {
        case 1: return [appLocalized("homeFeed.type.orienteering", locale: locale)]
        case 2: return [appLocalized("homeFeed.type.freeExplore", locale: locale)]
        default: return []
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        ZStack {
            coverArtwork
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            CYProgressiveCardBlur(start: 0.42) {
                coverArtwork
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 360)
        .overlay(alignment: .topLeading) {
            hostClubPill
                .padding(CYDS.Space.x4)
        }
        .overlay(alignment: .bottomLeading) {
            bottomOverlay
                .padding(CYDS.Space.x4)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
        }
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .cyPressTracking()
    }

    private var hostClubPill: some View {
        HStack(spacing: CYDS.Space.x2) {
            Group {
                if item.featuredClubText != nil {
                    MPAsset.AvatarDefault.dProfile
                        .resizable()
                        .scaledToFill()
                } else {
                    MPAsset.BrandLogo.dLogo
                        .resizable()
                        .scaledToFit()
                        .padding(3)
                        .background(CYDS.Tone.card)
                }
            }
            .frame(width: 22, height: 22)
            .clipShape(Circle())
            .overlay {
                Circle().strokeBorder(CYDS.Tone.onMedia.opacity(0.24), lineWidth: CYDS.Size.hairline)
            }
            .accessibilityHidden(true)

            Text(verbatim: clubLabel)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(1)
        }
        .padding(.leading, CYDS.Space.x1)
        .padding(.trailing, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x1)
        .background(Capsule().fill(Color.black.opacity(0.55)))
        .cyGlass(in: Capsule())
        .overlay {
            Capsule().strokeBorder(CYDS.Tone.onMedia.opacity(0.12), lineWidth: CYDS.Size.hairline)
        }
        .accessibilityIdentifier("homeFeed.featured.club")
    }

    private var bottomOverlay: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if item.isBeta || !categoryPills.isEmpty || item.featuredStatusText != nil {
                badgeRow
            }
            Text(verbatim: item.name)
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(style == .shelf ? 2 : nil)
                .fixedSize(horizontal: false, vertical: true)
            if !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text.opacity(0.85))
                    .lineLimit(style == .shelf ? 1 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(PageTemplateVoiceOver.spoken(meta, locale: locale))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("homeFeed.featured.facts")
    }

    private var badgeRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            if item.isBeta {
                Text("topic.source.betaBadge")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    .padding(.horizontal, CYDS.Space.x2 + 2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(Capsule().fill(CYDS.Tone.bg.opacity(0.45)))
                    .overlay {
                        Capsule().strokeBorder(CYDS.Tone.text.opacity(0.28), lineWidth: 0.75)
                    }
            }
            ForEach(categoryPills, id: \.self) { category in
                Text(verbatim: category)
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                    .padding(.horizontal, CYDS.Space.x2 + 2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(Capsule().fill(CYDS.Tone.bg.opacity(0.45)))
                    .overlay {
                        Capsule().strokeBorder(CYDS.Tone.text.opacity(0.28), lineWidth: 0.75)
                    }
            }
            if let status = item.featuredStatusText {
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusDotColor(for: status))
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(verbatim: status)
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                }
                .padding(.horizontal, CYDS.Space.x2 + 2)
                .padding(.vertical, CYDS.Space.x1)
                .background(Capsule().fill(CYDS.Tone.bg.opacity(0.55)))
                .overlay {
                    Capsule().strokeBorder(CYDS.Tone.text.opacity(0.14), lineWidth: CYDS.Size.hairline)
                }
            }
        }
        .accessibilityIdentifier("homeFeed.featured.tags")
    }

    private func statusDotColor(for status: String) -> Color {
        if HomeIndexParityPresentation.liveStatusTokens.contains(where: { status.contains($0) })
            || status.localizedCaseInsensitiveContains("live") || status.localizedCaseInsensitiveContains("open") {
            return CYDS.Tone.success
        }
        return CYDS.Tone.warning
    }

    @ViewBuilder private var coverArtwork: some View {
        if let imageURL {
            PlayerFeedRemoteImage(url: imageURL, maxPixel: style == .shelf ? 960 : 1200,
                                  placeholder: { placeholder }, failure: { placeholder })
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Rectangle().fill(.fill.tertiary)
            .overlay { fallback.resizable().scaledToFill() }
            .clipped()
    }
}

/// G11 §3.3: progressive-blur photo card for home rails (`CYPhotoCard`). At accessibility sizes, stacks text below
/// the photo so nothing clips.
struct HomeFeedShelfLockup: View {
    let title: String
    let meta: String
    let imageURL: URL?
    let fallback: Image
    let style: CYImageCard.Style
    /// Width / height ratio: 附近活动 / 即将上线 use 16:10 (~220–231 pt tall).
    var aspectRatio: CGFloat = 16.0 / 10.0
    /// MP 编辑精选 club + tag row, drawn above the title (nil on the other rails).
    var facts: AnyView? = nil
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                stackedCard
            } else {
                progressiveBlurCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .cyPressTracking()
    }

    private var progressiveBlurCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return CYPhotoCard(aspectRatio: aspectRatio) {
            cover
        } caption: {
            if let facts { facts }
            Text(verbatim: title)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(style == .shelf ? 2 : nil)
                .fixedSize(horizontal: false, vertical: true)
            if !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                    .lineLimit(style == .shelf ? 2 : nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(PageTemplateVoiceOver.spoken(meta, locale: locale))
            }
        }
        .overlay {
            shape.strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
        }
    }

    private var stackedCard: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Color.clear
                .aspectRatio(aspectRatio, contentMode: .fit)
                .overlay { cover }
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
                }
                .accessibilityHidden(true)
            if let facts { facts }
            Text(verbatim: title)
                .cyText(.cardTitle)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(PageTemplateVoiceOver.spoken(meta, locale: locale))
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var cover: some View {
        if let imageURL {
            PlayerFeedRemoteImage(url: imageURL, maxPixel: style == .shelf ? 960 : 1200,
                                  placeholder: { placeholder }, failure: { placeholder })
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Rectangle().fill(.fill.tertiary)
            .overlay { fallback.resizable().scaledToFill() }
            .clipped()
    }
}

/// Beta 试玩, category, status and club already present on an 编辑精选 topic-list row.
/// Each line is omitted when that field is missing. No zero and no placeholder.
struct HomeFeedFeaturedFacts: View {
    let item: HomeFeedItem
    var onArtwork: Bool = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    static func hasAny(_ item: HomeFeedItem) -> Bool {
        item.isBeta || !item.featuredCategoryTags.isEmpty || item.featuredStatusText != nil || item.featuredClubText != nil
    }
    /// MP `v3-reco-tags` (index.wxml:111-118): Beta 试玩, the first category and the status share one tag row.
    private var tagLine: Text? {
        var parts: [Text] = []
        if item.isBeta {
            parts.append(Text("topic.source.betaBadge").fontWeight(.semibold).foregroundColor(onArtwork ? CYDS.Tone.onMedia : CYColor.brand))
        }
        for name in item.featuredCategoryTags { parts.append(Text(verbatim: name)) }
        if let status = item.featuredStatusText { parts.append(Text(verbatim: status)) }
        guard var line = parts.first else { return nil }
        for part in parts.dropFirst() { line = line + Text(verbatim: " · ") + part }
        return line
    }
    var body: some View {
        // mp-home r3: club (MP `v3-reco-club`) on its own line, then one tag row — two quiet lines, not four.
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            if let club = item.featuredClubText {
                Text(verbatim: club)
                    .font(.footnote)
                    .foregroundStyle(onArtwork ? AnyShapeStyle(CYDS.Tone.onMedia.opacity(0.85)) : AnyShapeStyle(.secondary))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .accessibilityIdentifier("homeFeed.featured.club")
            }
            if let tagLine {
                tagLine
                    .font(.footnote)
                    .foregroundStyle(onArtwork ? AnyShapeStyle(CYDS.Tone.onMedia.opacity(0.85)) : AnyShapeStyle(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("homeFeed.featured.tags")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("homeFeed.featured.facts")
    }
}

struct HomeFeedCard: View {
    let item: HomeFeedItem
    private let sourceTimeZone: TimeZone?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    /// False when the host draws the 地点 as its own tap target below the card (R7-PC-A1-4).
    private let showsPlace: Bool
    init(item: HomeFeedItem, sourceTimeZone: TimeZone? = nil, showsPlace: Bool = true) {
        self.item = item
        self.sourceTimeZone = sourceTimeZone
        self.showsPlace = showsPlace
    }
    /// MP utils/index/feed-card.js `feedTypeLabel`: productType 1 → 城市定向, 2 → 自由探索, otherwise no eyebrow.
    private var eyebrow: LocalizedStringKey? {
        switch item.productType {
        case 1: return "homeFeed.type.orienteering"
        case 2: return "homeFeed.type.freeExplore"
        default: return nil
        }
    }
    /// vf-home-search 12-11, MP `v2-fitem`: the `v2-fcard` cover (496rpx tall, 44rpx corners, 32rpx padding, a 70 %
    /// black scrim to .72) with the eyebrow (26rpx, 78 % white), the one-line title (44rpx / 800) and the white tags
    /// (20rpx / 600 on 20 % white), then the `v2-status` rows 价格 / 时间 / 地点 (22rpx vertical padding, 1rpx
    /// `--cy-color-border-subtle` between rows). A missing time is the source fallback 长期开放.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            streamCoverCard
            VStack(alignment: .leading, spacing: 0) {
                priceRow
                timeRow
                // MP `v2-status` 地点 is `addressName || address || ''`: no place, no value. Native hides the row then
                // instead of printing a "—" placeholder as data (OWNER GOAL P0).
                if showsPlace, placeValue != nil { placeRow }
            }
            .padding(.top, MPMetrics.rpx(4))
            .padding(.horizontal, MPMetrics.rpx(24))
            .padding(.top, MPMetrics.rpx(6))
            .accessibilityIdentifier("homeFeed.stream.status")
        }
    }

    private var streamCoverCard: some View {
        let shape = RoundedRectangle(cornerRadius: MPMetrics.rpx(44), style: .continuous)
        let cardHeight: CGFloat = dynamicTypeSize.isAccessibilitySize ? max(MPMetrics.rpx(496), 300) : MPMetrics.rpx(496)
        return ZStack(alignment: .bottomLeading) {
            streamCoverArtwork
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            LinearGradient(colors: [HomeMPInk.clear, HomeMPInk.feedScrim], startPoint: .top, endPoint: .bottom)
                .frame(height: cardHeight * 0.7)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 0) {
                if let eyebrow {
                    Text(eyebrow)
                        .cyText(.meta)
                        .foregroundStyle(HomeMPInk.eyebrow)
                        .lineLimit(1)
                }
                Group {
                    if item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("homeFeed.untitled")
                    } else {
                        Text(verbatim: item.name)
                    }
                }
                .cyText(.sheetTitle, weight: .heavy)
                .foregroundStyle(HomeMPInk.onPhoto)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                if !item.feedTags.isEmpty {
                    HStack(spacing: MPMetrics.rpx(8)) {
                        ForEach(item.feedTags, id: \.self) { tag in
                            Text(verbatim: tag)
                                .cyText(.micro, weight: .semibold)
                                .foregroundStyle(HomeMPInk.onPhoto)
                                .lineLimit(1)
                                .padding(.vertical, MPMetrics.rpx(6))
                                .padding(.horizontal, MPMetrics.rpx(16))
                                .background(HomeMPInk.tagFill, in: Capsule())
                        }
                    }
                    .padding(.top, MPMetrics.rpx(12))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("homeFeed.stream.tags")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(MPMetrics.rpx(32))
        }
        .frame(maxWidth: .infinity)
        .frame(height: cardHeight)
        .background(CYDS.Tone.card)
        .clipShape(shape)
        .contentShape(shape)
    }

    @ViewBuilder private var streamCoverArtwork: some View {
        if let url = QuestifyCardArtwork.safeURL(safeImageSource) {
            PlayerFeedRemoteImage(url: url, maxPixel: 1200,
                                  placeholder: { streamCoverPlaceholder },
                                  failure: { streamCoverPlaceholder })
        } else {
            streamCoverPlaceholder
        }
    }

    private var streamCoverPlaceholder: some View {
        MPAsset.BannerCover.homeRouteCityPlaceholder
            .resizable()
            .scaledToFill()
    }
    private var priceRow: some View {
        // MP `.v2-status-v.price`: `{money} 起`, 700.
        statusRow("homeFeed.status.price", emphasised: true, separated: true) {
            Text("activity.pinned.price \(HomeFeedMoney.streamPrice(item.amount, currencyCode: item.currencyCode, locale: locale))")
        }
    }
    private var timeRow: some View {
        statusRow("homeFeed.status.time", separated: placeValue != nil) {
            if let date = QuestifyCardText.date(item.startDate, sourceTimeZone: sourceTimeZone, locale: locale, displayTimeZone: timeZone) {
                Text(verbatim: date)
            } else {
                Text("homeFeed.openEnded")
            }
        }
    }
    private var placeValue: String? {
        guard let place = item.place?.trimmingCharacters(in: .whitespacesAndNewlines), !place.isEmpty,
              place != HomeFeedSurfaceState.unknownText else { return nil }
        return place
    }
    private var placeRow: some View {
        statusRow("homeFeed.place", separated: false) {
            Text(verbatim: placeValue ?? "")
        }
    }
    /// MP `.v2-status-row`: label 24rpx text-secondary, value 28rpx text-primary trailing, one line each.
    private func statusRow<Value: View>(_ label: LocalizedStringKey, emphasised: Bool = false, separated: Bool,
                                        @ViewBuilder value: () -> Value) -> some View {
        LabeledContent {
            value()
                .cyText(.bodyCompact, weight: emphasised ? .bold : nil)
                .monospacedDigit()
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.trailing)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        } label: {
            Text(label)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .padding(.vertical, MPMetrics.rpx(22))
        .overlay(alignment: .bottom) {
            if separated {
                Rectangle()
                    .fill(CYDS.Tone.hairline)
                    .frame(height: CYDS.Size.hairline)
            }
        }
        .accessibilityElement(children: .combine)
    }
    /// Only a safe https cover reaches the card; anything else shows the clean placeholder.
    private var safeImageSource: String? {
        if let url = QuestifyCardArtwork.safeURL(item.imageURL) { return url.absoluteString }
        return nil
    }
}


/// One thing the "Today" card can point at. Supplied by the host from data it already holds; the feed view never fetches it.
struct HomeTodayCandidate: Equatable {
    var id: String
    var title: String
    var start: Date?
    var place: String?
    var imageURL: URL?
    /// Set when the candidate is a real activity: the Today card then opens the activity detail and zooms into it.
    var activityID: Int? = nil
    /// Where a club event meets (P28): the card then shows a fixed map snippet under the facts.
    var meetingPoint: HomeTodayMeetingPoint? = nil
}

extension HomeTodayCandidate {
    /// Earliest not-yet-used ticket from the wallet read whose start is a real instant. A wall-clock start with no
    /// verified source zone parses to nil and is skipped: an unknown time is never "today", never a guess.
    static func nextTicket(from tickets: [TicketWalletTicket], now: Date) -> HomeTodayCandidate? {
        tickets.compactMap { ticket -> HomeTodayCandidate? in
            guard ticket.status == .ready || ticket.status == .pending, ticket.action == .detail,
                  let start = HomeFeedDate.parse(ticket.startDate, sourceTimeZone: nil),
                  start.timeIntervalSince(now) >= -3 * 3600, start.timeIntervalSince(now) <= 24 * 3600,
                  let title = ticket.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else { return nil }
            let place = ticket.addressName?.trimmingCharacters(in: .whitespacesAndNewlines)
            return HomeTodayCandidate(id: "ticket-\(ticket.id)", title: title, start: start, place: place?.isEmpty == false ? place : nil, imageURL: nil)
        }.min { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
    }
}

/// Which single thing Explore's first fold shows (ux-strategy W1-6): ticket within 24 h > club event today > "start a roam".
enum HomeTodayChoice: Equatable {
    case ticket(HomeTodayCandidate)
    case clubEvent(HomeTodayCandidate)
    case roam

    /// The activity a club-event Today card opens, when it is one. Tickets and the roam prompt never have one.
    var activityID: Int? {
        if case .clubEvent(let candidate) = self { return candidate.activityID }
        return nil
    }

    /// A ticket counts from 3 h before it starts (already underway) to 24 h ahead. A club event counts on the current calendar day.
    /// Candidates without a start date never win: an unknown time is not "today".
    static func resolve(ticket: HomeTodayCandidate?, clubEvent: HomeTodayCandidate?, now: Date, calendar: Calendar) -> HomeTodayChoice {
        if let ticket, let start = ticket.start {
            let delta = start.timeIntervalSince(now)
            if delta >= -3 * 3600 && delta <= 24 * 3600 { return .ticket(ticket) }
        }
        if let clubEvent, let start = clubEvent.start, calendar.isDate(start, inSameDayAs: now) { return .clubEvent(clubEvent) }
        return .roam
    }
}

/// Full-bleed Today card: the single focal point of the Explore fold. One headline, one meta line, one pill.
struct HomeTodayCard: View {
    let choice: HomeTodayChoice
    var onTicket: (() -> Void)?
    var onClubEvent: (() -> Void)?
    var onStartRoam: (() -> Void)?
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.homeTodayFixtureCover) private var fixtureCover
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Kept for DEBUG fixtures that still pass a model; the native card uses the system button press.
    var waveModel: CYPressWaveModel?

    /// k60 #787 pattern: Today card copy lives in the catalog (en + zh-Hans), not inline pairs.
    private func t(_ key: String.LocalizationValue) -> String { appLocalized(key, locale: locale) }

    private struct Content {
        var eyebrow: String
        var title: String
        var meta: String?
        var pill: String
        var symbol: String
        var imageURL: URL?
        var action: (() -> Void)?
        var id: String
        /// Design pass explore P1/P2: the ticket / club event start, so the card can lead with the live time-to-start.
        var start: Date? = nil
        /// P28 fact rows: time and place as separate icon rows (nil when unknown).
        var timeText: String? = nil
        var placeText: String? = nil
        var meetingPoint: HomeTodayMeetingPoint? = nil
    }

    private var content: Content {
        switch choice {
        case .ticket(let c):
            return Content(eyebrow: t("homeToday.eyebrow.ticket"), title: c.title, meta: meta(c),
                           pill: t("homeToday.action.showTicket"), symbol: "ticket", imageURL: c.imageURL, action: onTicket, id: "ticket", start: c.start,
                           timeText: timeText(c), placeText: placeText(c))
        case .clubEvent(let c):
            return Content(eyebrow: t("homeToday.eyebrow.clubEvent"), title: c.title, meta: meta(c),
                           pill: t("homeToday.action.seeEvent"), symbol: "person.3", imageURL: c.imageURL, action: onClubEvent, id: "clubEvent", start: c.start,
                           timeText: timeText(c), placeText: placeText(c), meetingPoint: c.meetingPoint)
        case .roam:
            return Content(eyebrow: t("homeToday.eyebrow.today"), title: t("homeToday.roam.title"),
                           meta: t("homeToday.roam.meta"),
                           pill: t("homeToday.roam.action"), symbol: "figure.walk", imageURL: nil, action: onStartRoam, id: "roam")
        }
    }

    /// time · place; an unknown time is left out (never a fake value or a placeholder dash).
    /// mp-home r3 (sweep wave-today-club): the eyebrow already says 今天, so a same-day start shows the time only.
    private func meta(_ c: HomeTodayCandidate) -> String? {
        let line = [timeText(c), placeText(c)].compactMap { $0 }.joined(separator: " · ")
        return line.isEmpty ? nil : line
    }

    private func timeText(_ c: HomeTodayCandidate) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return c.start.map { start -> String in
            let sameDay = calendar.isDate(start, inSameDayAs: Date())
            return start.formatted(Date.FormatStyle(date: sameDay ? .omitted : .abbreviated, time: .shortened, locale: locale, timeZone: timeZone))
        }
    }

    private func placeText(_ c: HomeTodayCandidate) -> String? {
        let place = c.place?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return place.isEmpty ? nil : place
    }

    /// Bundled fixture cover first (offline sweep), then a safe https cover; nil keeps the card text-only.
    @ViewBuilder
    private func cover(_ c: Content) -> some View {
        if let image = fixtureCover {
            Color.clear
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay { image.resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: CYRadius.md))
                .accessibilityHidden(true)
        } else if let url = c.imageURL, url.scheme?.lowercased() == "https" {
            Color.clear
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay {
                    PlayerFeedRemoteImage(url: url, maxPixel: 1200, placeholder: { Color.clear }, failure: { Color.clear })
                }
                .clipShape(.rect(cornerRadius: CYRadius.md))
                .accessibilityHidden(true)
        }
    }

    /// P28: one icon row per fact (time, place); the roam prompt keeps its one-line description.
    @ViewBuilder
    private func facts(_ c: Content) -> some View {
        if c.timeText != nil || c.placeText != nil {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                if let time = c.timeText {
                    Label(time, systemImage: "clock")
                }
                if let place = c.placeText {
                    Label(place, systemImage: "mappin.and.ellipse")
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        } else if let meta = c.meta {
            Text(verbatim: meta).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
        }
    }

    var body: some View {
        let c = content
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            // Optional cover as one plain header image.
            cover(c)
            Label(c.eyebrow, systemImage: c.symbol)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: c.title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // Design pass explore P1/P2: within a day of the start the card's one number is the ticking time-to-start.
            ExploreStartsInLine(start: c.start, end: nil, tint: CYColor.textPrimary, style: .cardTitle)
            facts(c)
            if let point = c.meetingPoint {
                HomeTodayMeetingPointMap(point: point, place: c.placeText)
                    .accessibilityIdentifier("homeFeed.today.meetingPoint")
                    .padding(.top, CYSpacing.xs)
            }
            if let action = c.action {
                Button(action: action) {
                    Text(verbatim: c.pill)
                }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .padding(.top, CYSpacing.xs)
                    .accessibilityIdentifier("homeFeed.today.action")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pageTemplateGroupedCard(label: todayLabel(c), traits: c.action == nil ? .isStaticText : .isButton)
        .accessibilityIdentifier("homeFeed.today.\(c.id)")
    }

    private func todayLabel(_ c: Content) -> Text {
        var label = Text(verbatim: c.eyebrow) + Text(verbatim: ", ") + Text(verbatim: c.title)
        if let meta = c.meta {
            label = label + Text(verbatim: ", ") + PageTemplateVoiceOver.spoken(meta, locale: locale)
        }
        label = label + Text(verbatim: ", ") + Text(verbatim: c.pill)
        return label
    }
}

#if DEBUG
#Preview("Today · ticket") {
    HomeTodayCard(choice: .ticket(HomeTodayFixtures.ticket), onTicket: {}).padding(CYSpacing.pageHorizontal).themeDomain(.player)
}
#Preview("Today · club event") {
    HomeTodayCard(choice: .clubEvent(HomeTodayFixtures.clubEvent), onClubEvent: {}).padding(CYSpacing.pageHorizontal).themeDomain(.player)
}
#Preview("Today · roam") {
    HomeTodayCard(choice: .roam, onStartRoam: {}).padding(CYSpacing.pageHorizontal).themeDomain(.player)
}
#Preview("Today · unknown time, roam") {
    HomeTodayCard(choice: HomeTodayChoice.resolve(ticket: HomeTodayFixtures.unknownTime, clubEvent: nil, now: HomeTodayFixtures.now, calendar: .current), onStartRoam: {})
        .padding(CYSpacing.pageHorizontal).themeDomain(.player)
}
#endif

/// MP 附近活动 `进行中` badge (R7-PC-A1-5).
struct HomeFeedLiveChip: View {
    var body: some View {
        Label("homeFeed.live", systemImage: "play.fill")
            .labelStyle(.titleAndIcon)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tint)
            .accessibilityIdentifier("homeFeed.liveChip")
    }
}

/// MP `onAddressTap` (open-address.js): the 地点 opens the place in Maps. The feed has no coordinates, so the address
/// is the query (R7-PC-A1-4).
enum HomeFeedMapsLink {
    static func url(for place: String?) -> URL? {
        guard let place = place?.trimmingCharacters(in: .whitespacesAndNewlines), !place.isEmpty,
              place != HomeFeedSurfaceState.unknownText else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: place)]
        return components?.url
    }
}

/// R7-PC-A1-4: the stream card's 地点 line as a visible button (MP `onAddressTap`, open-address.js), laid out like the
/// card's other status rows, with the place in the brand tint and a pin.
struct HomeFeedPlaceLinkRow: View {
    let place: String
    let url: URL
    let openURL: OpenURLAction
    var body: some View {
        // vf-home-search 12-11, MP `.v2-status-row.last.cy-addr-tap`: the same row as 价格 / 时间 (24rpx text-secondary
        // label, 28rpx text-primary value in one line), tapping opens the map (`onAddressTap`).
        Button { openURL(url) } label: {
            LabeledContent {
                Text(verbatim: place)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
            } label: {
                Text("homeFeed.place")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .padding(.vertical, MPMetrics.rpx(22))
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .accessibilityLabel(Text("accountCollection.coupon.openInMaps"))
        .accessibilityValue(Text(verbatim: place))
    }
}

/// Long-press 在地图中打开 (and the matching VoiceOver action) on a feed card with an address.
struct HomeFeedOpenPlaceInMaps: ViewModifier {
    let url: URL?
    let openURL: OpenURLAction
    func body(content: Content) -> some View {
        if let url {
            content
                .contextMenu {
                    Button("accountCollection.coupon.openInMaps", systemImage: "map") { openURL(url) }
                }
                .accessibilityAction(named: Text("accountCollection.coupon.openInMaps")) { openURL(url) }
        } else {
            content
        }
    }
}

/// Owner decision 9 (11-24): money reads with two decimals through the shared `MoneyDisplay` (¥12.50). Unknown or
/// negative stays nil (the card leaves the price out, never 0).
enum HomeFeedMoney {
    static func plain(_ value: Decimal?) -> String? {
        guard let value, value >= 0 else { return nil }
        return MoneyDisplay.plain(value)
    }
    /// US r2: the amount with its own currency symbol (`¥12.50` for CNY, `$12.50` for USD) in every locale.
    /// The list contracts carry no currency yet, so `currencyCode` is nil and the shared default (CNY) applies.
    static func display(_ value: Decimal?, currencyCode: String?, locale: Locale) -> String? {
        guard let value, value >= 0 else { return nil }
        return LocaleDisplay.money(value, currencyCode: currencyCode, locale: locale)
    }
    /// MP `index.wxml:228,265` `money.amount(item.minAmout)` + 起: an empty amount prints ¥0 (owner D-119 in
    /// `utils/wxs/money.wxs`, "金额也写 0"), never a dash, so the stream 价格 row always reads as a price.
    static func streamPrice(_ value: Decimal?, currencyCode: String?, locale: Locale) -> String {
        if let shown = display(value, currencyCode: currencyCode, locale: locale) { return shown }
        return LocaleDisplay.money(Decimal.zero, currencyCode: currencyCode, locale: locale)
    }
}

/// mp-home r3 (k60-states → home, P42): the whole-page first read draws the MP order as redacted shapes (banner,
/// greeting line, a rail title + two shelf cards, then the stream cards) instead of a centred spinner. One VoiceOver
/// element reads 正在加载… / Loading…; nothing shimmers (Reduce Motion safe).
struct HomeFeedPageSkeleton: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                RoundedRectangle(cornerRadius: CYRadius.hero, style: .continuous)
                    .fill(.fill.tertiary)
                    .aspectRatio(4.0 / 3.0, contentMode: .fit)
                Text(verbatim: "Placeholder greeting and city")
                    .font(.headline)
                Text(verbatim: "Placeholder rail title")
                    .font(.title3.weight(.semibold))
                HomeFeedRailSkeleton()
                HomeFeedStreamSkeleton()
            }
            .padding(.horizontal, CYSpacing.lg)
            .padding(.vertical, CYSpacing.md)
        }
        .scrollDisabled(true)
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("homeFeed.loading"))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("homeFeed.loading")
    }
}

/// mp-home r3 (k60-states → home, P42): a rail's first load shows two redacted shelf cards (cover, title, fact line)
/// at the shelf width, in place of a spinner row. Labelled 正在加载… for VoiceOver.
struct HomeFeedRailSkeleton: View {
    @ScaledMetric(relativeTo: .body) private var shelfWidth: CGFloat = 260
    var body: some View {
        HStack(alignment: .top, spacing: CYSpacing.md) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous)
                        .fill(.fill.tertiary)
                        .frame(height: 146)
                    Text(verbatim: "Placeholder card title")
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: "Placeholder place")
                        .font(.footnote)
                }
                .frame(width: shelfWidth, alignment: .leading)
            }
        }
        .padding(.horizontal, CYSpacing.lg)
        .padding(.vertical, CYSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("homeFeed.loading"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// mp-home r3 (P42; MP `pages/index` stream loading): two redacted stream cards (cover, title, price · time line)
/// in place of a centred spinner. The picker above stays live; nothing shimmers (Reduce Motion safe).
struct HomeFeedStreamSkeleton: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    RoundedRectangle(cornerRadius: CYRadius.hero, style: .continuous)
                        .fill(.fill.tertiary)
                        .frame(height: dynamicTypeSize.isAccessibilitySize ? 300 : 260)
                    Text(verbatim: "Placeholder topic name")
                        .font(.headline)
                    Text(verbatim: "Placeholder price and time line")
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("homeFeed.loading"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Compact OLED dark glass continuation banner (`继续上次游玩`) wired from `HomeIndexParityPresentation.ContinuationCard`.
/// Shown right below the featured rail ONLY when an active/resumable session exists, matching MP `pages/index` `v3-continue`.
@MainActor
private struct HomeResumeContinuationBanner: View {
    @Environment(\.locale) private var locale
    let cards: [HomeIndexParityPresentation.ContinuationCard]
    var onSelectCard: ((HomeIndexParityPresentation.ContinuationCard) -> Void)? = nil
    var onOpen: ((HomeFeedDestination) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ForEach(cards) { card in
                Button {
                    if let onSelectCard {
                        onSelectCard(card)
                    } else {
                        onOpen?(card.destination)
                    }
                } label: {
                    cardRow(card)
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityLabel(accessibilityText(for: card))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("homeIndex.continuation.\(card.id)")
            }
        }
        .accessibilityIdentifier("homeIndex.continuation.banner")
    }

    private func cardRow(_ card: HomeIndexParityPresentation.ContinuationCard) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let iconShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return HStack(alignment: .center, spacing: CYDS.Space.x3) {
            ZStack {
                iconShape.fill(CYDS.Tone.raised)
                Image(systemName: card.kind == .continueGame ? "figure.walk.motion" : "safari")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("homeFeed.continue.badge \(card.kind.badgeTitle(locale: locale))")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
                Text(verbatim: card.localizedTitle(locale: locale))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                if let subtitle = card.localizedSubtitle(locale: locale) {
                    Text(verbatim: subtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: CYDS.Space.x1) {
                Text("homeFeed.continue.action")
                    .cyText(.label)
                Image(systemName: "play.fill")
                    .cyText(.caption)
            }
            .foregroundStyle(CYDS.Tone.text)
            .accessibilityHidden(true)
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .cyGlass(in: cardShape)
        .overlay {
            cardShape.strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
        }
        .contentShape(cardShape)
    }

    private func accessibilityText(for card: HomeIndexParityPresentation.ContinuationCard) -> Text {
        Text(verbatim: appJoinedList([
            appLocalized("homeFeed.continue.a11y", locale: locale),
            card.kind.badgeTitle(locale: locale),
            card.localizedTitle(locale: locale),
            card.localizedSubtitle(locale: locale) ?? "",
        ], locale: locale))
    }
}

// MARK: - V17 Lane D: 3D Stacked Vertical Theme Entry Deck (03_uiuxjosh_theme_entry)

/// Display model for one theme card in `CYThemeEntryDeckView`.
struct CYThemeEntryDeckItem: Identifiable, Equatable {
    let id: String
    let destination: HomeFeedDestination?
    let title: String
    let subtitle: String
    let category: String
    let summary: String
    let meta: String?
    let imageURL: URL?
    let fallback: CYCarouselFallback

    static func from(_ item: HomeFeedItem, meta: String?, fallback: CYCarouselFallback, locale: Locale) -> CYThemeEntryDeckItem {
        let rawIntro = item.introduction?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let summary = rawIntro.isEmpty ? appLocalized("themeDeck.fallback.summary", locale: locale) : rawIntro
        let category = item.featuredCategoryTags.first ?? item.categoryNames.first ?? appLocalized("themeDeck.fallback.category", locale: locale)
        let subtitle = item.featuredClubText ?? item.place ?? "CITY PLAY"
        let trimmedMeta = meta?.trimmingCharacters(in: .whitespacesAndNewlines)
        return CYThemeEntryDeckItem(
            id: "live-\(item.accessibilityKey)",
            destination: item.id,
            title: item.name,
            subtitle: subtitle,
            category: category,
            summary: summary,
            meta: trimmedMeta?.isEmpty == false ? trimmedMeta : item.place,
            imageURL: QuestifyCardArtwork.safeURL(item.imageURL),
            fallback: fallback
        )
    }

    static func curatedFallback(locale: Locale) -> [CYThemeEntryDeckItem] { [
        CYThemeEntryDeckItem(
            id: "curated-night-archive",
            destination: nil,
            title: appLocalized("themeDeck.curated.nightArchive.title", locale: locale),
            subtitle: "NIGHT ARCHIVE",
            category: appLocalized("themeDeck.curated.nightArchive.category", locale: locale),
            summary: appLocalized("themeDeck.curated.nightArchive.summary", locale: locale),
            meta: appLocalized("themeDeck.curated.nightArchive.meta", locale: locale),
            imageURL: nil,
            fallback: .recoHero
        ),
        CYThemeEntryDeckItem(
            id: "curated-harbor-signal",
            destination: nil,
            title: appLocalized("themeDeck.curated.harborSignal.title", locale: locale),
            subtitle: "HARBOR SIGNAL",
            category: appLocalized("themeDeck.curated.harborSignal.category", locale: locale),
            summary: appLocalized("themeDeck.curated.harborSignal.summary", locale: locale),
            meta: appLocalized("themeDeck.curated.harborSignal.meta", locale: locale),
            imageURL: nil,
            fallback: .routeCityCover
        ),
        CYThemeEntryDeckItem(
            id: "curated-alley-chronicle",
            destination: nil,
            title: appLocalized("themeDeck.curated.alleyChronicle.title", locale: locale),
            subtitle: "ALLEY CHRONICLE",
            category: appLocalized("themeDeck.curated.alleyChronicle.category", locale: locale),
            summary: appLocalized("themeDeck.curated.alleyChronicle.summary", locale: locale),
            meta: appLocalized("themeDeck.curated.alleyChronicle.meta", locale: locale),
            imageURL: nil,
            fallback: .homeRouteCityPlaceholder
        )
    ] }
}

/// 1:1 `03_uiuxjosh_theme_entry.mp4` ("Welcome to saudi mobile app") in OLED Dark:
/// full-bleed atmospheric blurred backdrop synced to the active theme cover, centered editorial headline,
/// overlapping vertical fanned 3D deck of theme cover cards, and fluid matched-geometry expansion into a
/// full-screen editorial hero with a solid pure-white「进入主题」primary CTA pill.
@MainActor
struct CYThemeEntryDeckView: View {
    let items: [CYThemeEntryDeckItem]
    let onEnterTheme: (HomeFeedDestination?) -> Void

    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.locale) private var locale
    @Namespace private var deckNamespace

    @State private var focusedIndex: Int = 0
    @State private var expandedID: String? = nil
    @State private var dragOffsetY: CGFloat = 0

    private var safeItems: [CYThemeEntryDeckItem] {
        items.isEmpty ? CYThemeEntryDeckItem.curatedFallback(locale: locale) : items
    }

    private var clampedFocusIndex: Int {
        min(max(focusedIndex, 0), max(safeItems.count - 1, 0))
    }

    private var activeItem: CYThemeEntryDeckItem {
        if let expandedID, let match = safeItems.first(where: { $0.id == expandedID }) {
            return match
        }
        return safeItems[clampedFocusIndex]
    }

    var body: some View {
        ZStack {
            atmosphericBackdrop
            if let expandedID, let expanded = safeItems.first(where: { $0.id == expandedID }) {
                CYThemeEntryHeroExpandedView(
                    item: expanded,
                    namespace: deckNamespace,
                    onBackToDeck: collapseToDeck,
                    onEnter: { onEnterTheme(expanded.destination) }
                )
                .transition(.opacity)
            } else {
                deckStage
                    .transition(.opacity)
            }
        }
        .cyLiquidCanvas()
        .cyTransparentEdgeNav()
        .accessibilityIdentifier("themeEntryDeck.root")
    }

    private var atmosphericBackdrop: some View {
        ZStack {
            CYDS.Tone.bg
            CYThemeEntryArtwork(item: activeItem, maxPixel: 640)
                .id(activeItem.id)
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .blur(radius: reduceTransparency ? 0 : 48)
                .opacity(reduceTransparency ? 0.18 : 0.48)
                .transition(.opacity)
            LinearGradient(
                colors: [
                    CYDS.Tone.bg.opacity(0.32),
                    CYDS.Tone.bg.opacity(0.68),
                    CYDS.Tone.bg.opacity(0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: activeItem.id)
    }

    private var deckStage: some View {
        VStack(spacing: CYDS.Space.x5) {
            editorialHeader
                .padding(.top, CYDS.Space.x6)
                .padding(.horizontal, CYDS.Space.pageX)

            fannedDeckStack
                .padding(.horizontal, CYDS.Space.pageX)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if safeItems.count > 1 {
                deckDots
                    .padding(.bottom, CYDS.Space.x6)
            }
        }
    }

    private var editorialHeader: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text("themeDeck.headline")
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("themeEntryDeck.headline")
            Text("themeDeck.subheadline")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var fannedDeckStack: some View {
        let ordered = orderedDeckEntries()
        return GeometryReader { proxy in
            let cardHeight = min(max(proxy.size.height * 0.66, 300), 420)
            let fanStep = min(max((proxy.size.height - cardHeight) / CGFloat(max(ordered.count, 1)), 28), 54)
            ZStack(alignment: .top) {
                ForEach(ordered, id: \.item.id) { entry in
                    let isFront = entry.depth == 0
                    let depthCG = CGFloat(entry.depth)
                    let scale = max(0.84, 1.0 - depthCG * 0.045)
                    let yOffset = CGFloat(ordered.count - 1 - entry.depth) * fanStep + (isFront ? dragOffsetY * 0.35 : 0)
                    let tiltDegrees = reduceMotion ? 0 : -Double(entry.depth) * 3.5

                    CYThemeEntryDeckCard(
                        item: entry.item,
                        isFront: isFront,
                        height: cardHeight,
                        namespace: deckNamespace
                    ) {
                        expandCard(entry.item, sourceIndex: entry.sourceIndex)
                    }
                    .scaleEffect(scale, anchor: .top)
                    .rotation3DEffect(.degrees(tiltDegrees), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
                    .offset(y: yOffset)
                    .opacity(max(0.55, 1.0 - Double(entry.depth) * 0.14))
                    .zIndex(Double(ordered.count - entry.depth))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .contentShape(Rectangle())
            .gesture(deckDragGesture)
            .animation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion), value: clampedFocusIndex)
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: dragOffsetY)
        }
    }

    private var deckDragGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                dragOffsetY = max(-80, min(80, value.translation.height))
            }
            .onEnded { value in
                let threshold: CGFloat = 44
                if value.translation.height < -threshold || value.predictedEndTranslation.height < -120 {
                    cycleFocus(by: 1)
                } else if value.translation.height > threshold || value.predictedEndTranslation.height > 120 {
                    cycleFocus(by: -1)
                }
                withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                    dragOffsetY = 0
                }
            }
    }

    private var deckDots: some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(Array(safeItems.enumerated()), id: \.element.id) { index, _ in
                let active = index == clampedFocusIndex
                Capsule()
                    .fill(active ? CYDS.Tone.text : CYDS.Tone.text3)
                    .frame(width: active ? 20 : 6, height: 6)
            }
        }
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: clampedFocusIndex)
        .accessibilityHidden(true)
    }

    private struct OrderedEntry {
        let item: CYThemeEntryDeckItem
        let sourceIndex: Int
        let depth: Int
    }

    private func orderedDeckEntries() -> [OrderedEntry] {
        let count = safeItems.count
        let visibleCount = min(count, 4)
        var entries: [OrderedEntry] = []
        for depth in (0..<visibleCount).reversed() {
            let sourceIndex = (clampedFocusIndex + depth) % count
            entries.append(OrderedEntry(item: safeItems[sourceIndex], sourceIndex: sourceIndex, depth: depth))
        }
        return entries
    }

    private func cycleFocus(by delta: Int) {
        guard safeItems.count > 1 else { return }
        let count = safeItems.count
        let next = (clampedFocusIndex + delta + count) % count
        CYHaptic.snap()
        withAnimation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion)) {
            focusedIndex = next
        }
    }

    private func expandCard(_ item: CYThemeEntryDeckItem, sourceIndex: Int) {
        CYHaptic.select()
        withAnimation(CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion)) {
            focusedIndex = sourceIndex
            expandedID = item.id
            dragOffsetY = 0
        }
    }

    private func collapseToDeck() {
        CYHaptic.select()
        withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
            expandedID = nil
        }
    }
}

/// One stacked cover card inside `CYThemeEntryDeckView` with progressive blur, glass category tag, and bold title.
private struct CYThemeEntryDeckCard: View {
    @Environment(\.locale) private var locale
    let item: CYThemeEntryDeckItem
    let isFront: Bool
    let height: CGFloat
    let namespace: Namespace.ID
    let onTap: () -> Void

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        Button(action: onTap) {
            ZStack {
                CYThemeEntryArtwork(item: item, maxPixel: 960)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        CYProgressiveBlur(start: 0.36) {
                            CYThemeEntryArtwork(item: item, maxPixel: 960)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        categoryBadge
                            .padding(CYDS.Space.x4)
                    }
                    .overlay(alignment: .bottomLeading) {
                        cardCopy
                            .padding(CYDS.Space.x5)
                    }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipShape(cardShape)
            .contentShape(cardShape)
            .matchedGeometryEffect(id: "card-\(item.id)", in: namespace)
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .accessibilityLabel(Text(verbatim: appJoinedPair(item.title, item.category, locale: locale)))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("themeEntryDeck.card.\(item.id)")
    }

    private var categoryBadge: some View {
        HStack(spacing: CYDS.Space.x1) {
            Image(systemName: "sparkles")
                .cyText(.caption)
            Text(verbatim: item.category)
                .cyText(.caption)
        }
        .foregroundStyle(CYDS.Tone.text)
        .padding(.horizontal, CYDS.Space.x3)
        .frame(minHeight: CYDS.Size.chip)
        .cyGlass(in: Capsule())
    }

    private var cardCopy: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: item.subtitle)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text.opacity(0.75))
                .lineLimit(1)
            Text(verbatim: item.title)
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let meta = item.meta, !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text.opacity(0.82))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Full-screen editorial theme hero expanded smoothly from a tapped stacked deck card.
private struct CYThemeEntryHeroExpandedView: View {
    let item: CYThemeEntryDeckItem
    let namespace: Namespace.ID
    let onBackToDeck: () -> Void
    let onEnter: () -> Void

    var body: some View {
        let heroShape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        ZStack(alignment: .bottom) {
            CYThemeEntryArtwork(item: item, maxPixel: 1200)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    CYProgressiveBlur(start: 0.3) {
                        CYThemeEntryArtwork(item: item, maxPixel: 1200)
                    }
                }
                .overlay {
                    LinearGradient(
                        colors: [Color.clear, CYDS.Tone.bg.opacity(0.55), CYDS.Tone.bg.opacity(0.95)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                }
                .clipShape(heroShape)
                .matchedGeometryEffect(id: "card-\(item.id)", in: namespace)
                .ignoresSafeArea(edges: .bottom)

            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                topBar
                Spacer(minLength: 0)
                editorialBody
                Button {
                    CYHaptic.primaryPress()
                    onEnter()
                } label: {
                    Text("themeDeck.enter")
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("themeEntryDeck.enterButton")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x5)
            .padding(.bottom, CYDS.Space.x6)
        }
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.translation.height > 72 {
                        onBackToDeck()
                    }
                }
        )
        .accessibilityIdentifier("themeEntryDeck.expanded.\(item.id)")
    }

    private var topBar: some View {
        HStack {
            Button(action: onBackToDeck) {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "chevron.down")
                        .cyText(.caption)
                    Text("themeDeck.back")
                        .cyText(.label)
                }
                .foregroundStyle(CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.chip)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
            .accessibilityLabel(Text("themeDeck.back"))
            .accessibilityIdentifier("themeEntryDeck.backButton")
            Spacer(minLength: 0)
        }
    }

    private var editorialBody: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "sparkles")
                    .cyText(.caption)
                Text(verbatim: item.category)
                    .cyText(.caption)
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.chip)
            .cyGlass(in: Capsule())

            Text(verbatim: item.title)
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let meta = item.meta, !meta.isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }

            Text(verbatim: item.summary)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text.opacity(0.88))
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shared cover artwork loader for `CYThemeEntryDeckView` with bundled fallback.
private struct CYThemeEntryArtwork: View {
    let item: CYThemeEntryDeckItem
    let maxPixel: Int

    var body: some View {
        Group {
            if let imageURL = item.imageURL {
                PlayerFeedRemoteImage(
                    url: imageURL,
                    maxPixel: maxPixel,
                    placeholder: { fallback },
                    failure: { fallback }
                )
            } else {
                fallback
            }
        }
        .clipped()
    }

    private var fallback: some View {
        item.fallback.image
            .resizable()
            .scaledToFill()
    }
}
