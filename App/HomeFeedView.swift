import CheinRoute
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
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var model = HomeFeedModel()
    @State private var kind: HomeFeedKind = .topics
    @State private var keyword = ""
    @State private var categoryID: Int?
    @State private var submittedKeyword = ""
    /// MP wave2 首页 chips: a local filter over the loaded 主题 rows (no request).
    @State private var topicChip: HomeTopicChip = .all
    /// MP wave2 首页 local search (≤ 32 characters): filters the loaded 主题 rows, no request.
    @State private var topicQuery = ""
    @State private var localSelectedCity: String? = nil
    @State private var localIsNationwide: Bool = false
    @State private var showsThemeEntryDeck = false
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
                ScrollView {
                    // pp3: MP `homeMenu` jumps to a section of the page (`_scrollToSection`), so the stack carries ids.
                    ScrollViewReader { scrollProxy in
                    VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                        // MP pages/index/index.wxml order: full-bleed edge-to-edge hero banner behind status bar with
                        // floating top greeting + avatar and bottom dots, then location card, 编辑精选, 附近活动, 即将上线,
                        // and the 主题 / 活动 stream.
                        VStack(alignment: .leading, spacing: 0) {
                            if hasHeroHeader {
                                HomeFullBleedHeroHeader(
                                    nickname: viewerNickname,
                                    selectedCity: localSelectedCity ?? selectedCity,
                                    valueLine: HomeFeedMoney.valueLine((model.sections[.recommended] ?? []).prefix(10).map(\.amount)),
                                    isNationwide: localIsNationwide,
                                    isMerchantViewer: viewerIsMerchant,
                                    avatarSource: viewerAvatar,
                                    onSelectCity: onSelectCity != nil ? { city, nationwide in
                                        localSelectedCity = city
                                        localIsNationwide = nationwide
                                        onSelectCity?(city, nationwide)
                                    } : nil,
                                    onLocateCity: onLocateCity
                                ) { banner in
                                    // R7-PC-A1-2: a host that routes banners opens the activity list; without one, show the 活动 stream.
                                    if let onActionBanner { onActionBanner(banner) } else if banner.id == "activity_list" { kind = .activities }
                                }
                            }
                            if let consent = cityLocationConsent {
                                HomeCityLocationConsentCard(onAgree: consent.agree, onDecline: consent.decline)
                                    .padding(.horizontal, CYDS.Space.pageX)
                                    .padding(.top, CYDS.Space.x4)
                            }
                            CYScreenOfflineWriteBanner(routes: ["/api/compliance/consents"])
                                .padding(.horizontal, CYDS.Space.pageX)
                            // pp3: MP `sec-hero` `hx-ctas` (开始探索 / 我的票夹) and `hx-menu` (section jumps) under the hero.
                            if hasHeroHeader {
                                HomeFeedHeroQuickActions(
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
                                    }
                                )
                                .padding(.top, CYDS.Space.x4)
                            }
                        }
                        // Mini-program order: 编辑精选, 附近活动, 即将上线, then 主题 / 活动. The AI showcase heads the
                        // 编辑精选 (featured) block, as the owner asked on 11-28; it adds no MP section in between.
                        // Each failed read keeps its own sentence (编辑精选加载失败 / 附近活动加载失败 / 即将上线加载失败 /
                        // 主题列表加载失败). A page where every read failed still paints those lines.
                        if let aiShowcase {
                            aiShowcase
                                .padding(.horizontal, CYDS.Space.pageX)
                                .cyPageArrival(Self.arrivalPage, index: 0)
                        }
                        feedSection(.recommended)
                            .id(HomeFeedHeroJump.picks.anchor)
                        // MP pages/index/index.wxml `v3-continue`: compact OLED dark glass resume banner right below
                        // the featured rail ONLY when an active/resumable session exists (zero height when empty).
                        if !continuationCards.isEmpty {
                            HomeResumeContinuationBanner(
                                cards: continuationCards,
                                onSelectCard: onContinuation,
                                onOpen: onDestination
                            )
                            .padding(.horizontal, CYDS.Space.pageX)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                            .cyPageArrival(Self.arrivalPage, index: 2)
                        }
                        if let cityRail {
                            cityRail
                                .cyPageArrival(Self.arrivalPage, index: 3)
                        }
                        feedSection(.nearby)
                            .id(HomeFeedHeroJump.nearby.anchor)
                        feedSection(.upcoming)
                        // pp3: MP `sec-club` / `sec-shop` / `sec-pub` sit between 附近活动 and the 主题 / 活动 feed. 圣诞颂歌
                        // (`sec-xmas`) stays out: 圣诞 is for the 圣诞寻树 topics only.
                        joinSections
                        streamSection
                    }
                    .padding(.bottom, CYDS.Size.tabBarClearance + CYDS.Space.x6)
                    }
                }
                .cyLiquidCanvas()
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
        .cySheet(isPresented: $showsThemeEntryDeck) {
            CYThemeEntryDeckView(items: themeEntryDeckItems) { destination in
                showsThemeEntryDeck = false
                if let destination, model.canOpen(reader) {
                    onDestination(destination)
                }
            }
            .cySheet(detents: [.large])
            .cyDomainScreen(.player)
        }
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
    /// Mini-program `sec-reco` / `sec-nearby` / `sec-upcoming`: a titled horizontal rail each, with its own
    /// loading and failure state. A rail that loaded with nothing in it disappears with its title.
    /// A failed read with no rows stays on screen as that rail's failure sentence (not a skeleton, and not
    /// the gone-because-empty treatment). A refresh that fails keeps the rows already on screen.
    @ViewBuilder private func feedSection(_ section: HomeFeedSection) -> some View {
        let permit = model.permit(reader)
        let items = model.sections[section]
        let failed = model.failedSections.contains(section)
        let hasRows = items?.isEmpty == false
        // pp3: MP `sec-nearby` always paints; with 附近活动 and 即将上线 both loaded empty it reads 附近暂时没有主题.
        let nearbyEmpty = section == .nearby && items?.isEmpty == true && model.sections[.upcoming]?.isEmpty == true
            && !model.failedSections.contains(.upcoming)
        let hidesEmpty = !failed && !nearbyEmpty && (items?.isEmpty ?? !model.loading)
        if !hidesEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                sectionHeader(section, items: items)
                    .padding(.horizontal, CYDS.Space.pageX)
                if failed && !hasRows {
                    // Source names the failed rail: 编辑精选加载失败 / 附近活动加载失败 / 即将上线加载失败.
                    // Only when nothing is on screen. Rows from the last successful read stay put.
                    retry(Text(LocalizedStringKey("mpfresh.home.sectionFailed." + section.rawValue), tableName: "MpFresh"), id: section.rawValue) { model.schedule(.section(section), reader: reader, permit: permit) }
                        .padding(.horizontal, CYDS.Space.pageX)
                } else if let items, hasRows {
                    if dynamicTypeSize.isAccessibilitySize {
                        // AX sizes: one full-width row per item, so nothing is clipped sideways.
                        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                            ForEach(items) { item in row(item, section: section.rawValue, style: .hero) }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                    } else {
                        // Edge-to-edge horizontal shelf with progressive-blur CYPhotoCard cards.
                        carouselRail(items, section: section)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                } else if model.loading {
                    HomeFeedRailSkeleton()
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if nearbyEmpty {
                    CYEmptyState(systemImage: "mappin.and.ellipse", "homeFeed.nearby.empty",
                                 messageIdentifier: "homeFeed.nearby.empty")
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                // Mini-program `正在更新…` while a rail that already has rows refreshes.
                if model.loading, hasRows, section != .recommended {
                    Group {
                        switch section {
                        case .recommended: Text("homeFeed.updating.recommended")
                        case .nearby: Text("homeFeed.updating.nearby")
                        case .upcoming: Text("homeFeed.updating.upcoming")
                        }
                    }
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("homeFeed.updating.\(section.rawValue)")
                }
            }
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: items != nil)
            .cyPageArrival(Self.arrivalPage, index: Self.arrivalIndex(section))
        }
    }
    /// cloud-1205 page-motion: the home blocks rise in once per session, in page order (AI showcase 0, 编辑精选 1,
    /// resume banner 2, city rail 3, 附近活动 4, 即将上线 5, 主题 / 活动 6). The full-bleed header does not move.
    private static let arrivalPage = "home"
    private static func arrivalIndex(_ section: HomeFeedSection) -> Int {
        switch section {
        case .recommended: return 1
        case .nearby: return 4
        case .upcoming: return 5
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
    /// MP `sec-club` → `sec-shop` → `sec-pub`: one photo card each, copy from the MP, one secondary action.
    @ViewBuilder private var joinSections: some View {
        if let clubSectionAction {
            HomeFeedJoinCard(cover: MPAsset.BannerCover.homeBannerClub, title: "homeFeed.join.club.title",
                             lead: "homeFeed.join.club.lead", bodyText: "homeFeed.join.club.body",
                             actionTitle: "club.create.checklist", identifier: "homeFeed.join.club", action: clubSectionAction)
                .padding(.horizontal, CYDS.Space.pageX)
                .id(HomeFeedHeroJump.club.anchor)
        }
        if let merchantSectionAction {
            HomeFeedJoinCard(cover: MPAsset.BannerCover.homeBannerMerchant, title: "settings.becomeMerchant",
                             lead: "homeFeed.join.shop.lead", bodyText: "homeFeed.join.shop.body",
                             actionTitle: "merchant.gate.apply", identifier: "homeFeed.join.shop", action: merchantSectionAction)
                .padding(.horizontal, CYDS.Space.pageX)
                .id(HomeFeedHeroJump.shop.anchor)
        }
        if let publishSectionAction {
            HomeFeedJoinCard(cover: nil, title: "homeFeed.join.publish.title",
                             lead: nil, bodyText: "homeFeed.join.publish.body",
                             actionTitle: "myProject.cta.topic", identifier: "homeFeed.join.publish", action: publishSectionAction)
                .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    @ViewBuilder private func sectionHeader(_ section: HomeFeedSection, items: [HomeFeedItem]?) -> some View {
        switch section {
        case .recommended:
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("homeFeed.editorsPicks")
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    if let items, !items.isEmpty, model.loading {
                        Text("homeFeed.updating.recommended")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("homeFeed.updating.recommended")
                    }
                }
                Spacer(minLength: 0)
                Button {
                    CYHaptic.select()
                    showsThemeEntryDeck = true
                } label: {
                    HStack(spacing: CYDS.Space.x1) {
                        Image(systemName: "square.stack.3d.up.fill")
                            .cyText(.caption)
                        Text("homeFeed.themeDeck.trigger")
                            .cyText(.label)
                    }
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minHeight: CYDS.Size.chip)
                    .cyGlass(in: Capsule())
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityLabel(Text("homeFeed.themeDeck.trigger"))
                .accessibilityIdentifier("homeFeed.themeEntryDeck.trigger")
            }
        case .nearby:
            Text("homeFeed.nearbyActivities")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
        case .upcoming:
            Text("homeFeed.upcoming")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
        }
    }
    /// The stream rows after the 首页 chip (topics only; activities are never filtered).
    private var visibleStreamItems: [HomeFeedItem] {
        guard kind == .topics, topicChip != .all || !topicQuery.isEmpty else { return model.pagination.items }
        return model.pagination.items.filter { item in
            if case .topic(let topic) = item { return topicChip.matches(topic, query: topicQuery) }
            return true
        }
    }
    /// 主题 / 活动: local search, topic chips, system segmented picker, stream cards, paging sentinel and end line.
    @ViewBuilder private var streamSection: some View {
        let permit = model.permit(reader)
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            // G8-pages home-search: MP `sec-feed` order is `v3-disc` (search field, then the chip rail) above the
            // 主题 / 活动 tabs, always on the page (index.wxml:206-221). MP wave2 local search is ≤ 32 characters and
            // the filter only narrows the loaded 主题 rows.
            CYFormSearchRow(prompt: Text("homeFeed.localSearch.prompt"),
                            text: Binding(get: { topicQuery }, set: { topicQuery = String($0.prefix(32)) }),
                            identifier: "homeFeed.localSearch")
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.control)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.sm) {
                    ForEach(HomeTopicChip.allCases, id: \.self) { chip in
                        CYFilterChip(LocalizedStringKey("homeFeed.chip." + chip.rawValue), systemImage: CYChipIcons.homeTopic(chip.rawValue), isSelected: topicChip == chip) { topicChip = chip }
                            .accessibilityIdentifier("homeFeed.chip.\(chip.rawValue)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            // Source pages/index feed tabs are 主题 / 活动: a system segmented picker.
            Picker(selection: $kind) {
                Text("homeFeed.topics").tag(HomeFeedKind.topics)
                Text("homeFeed.activities").tag(HomeFeedKind.activities)
            } label: {
                Text("homeFeed.content")
            }
            .cyAdaptiveSegmented()
            .accessibilityIdentifier("homeFeed.kind")
            .cyHaptic(.selection, trigger: topicChip)
            .cyHaptic(.selection, trigger: kind)
            .accessibilityLabel(Text("homeFeed.content"))
            .padding(.horizontal, CYDS.Space.pageX)
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x5) {
                ForEach(visibleStreamItems) { item in
                    row(item, section: "stream")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            if kind == .topics, topicChip != .all || !topicQuery.isEmpty, visibleStreamItems.isEmpty, !model.pagination.items.isEmpty {
                // MP wave2: 没有匹配的路线 when the chip filters every loaded route out.
                ContentUnavailableView { Label { Text("homeFeed.noMatchingRoutes") } icon: { Image(systemName: "line.3.horizontal.decrease.circle") } }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("homeFeed.noMatchingRoutes")
            }
            if model.pageFailed {
                // MP `bottomTopicFailedPage > 1` / `bottomActivityFailedPage > 1` chooses 更多…加载失败.
                // Otherwise the first-page title, even when the previous rows are still on screen.
                // 重试 reads `failedPage` again. The failure line does not share the row with a skeleton, an empty title, or 正在加载更多.
                let laterPage = model.failedPage > 1
                let lane = kind == .topics ? "topics" : "activities"
                retry(Text(LocalizedStringKey("mpfresh.home.streamFailed." + lane + (laterPage ? ".more" : ".first")), tableName: "MpFresh"), id: "page") {
                    model.schedule(.retryFailedPage, reader: reader, permit: permit)
                }
                    .padding(.horizontal, CYDS.Space.pageX)
            } else if model.streamPlaceholder == .loading || (model.pagination.items.isEmpty && model.loadingPage) {
                // P42: the first page loads as the stream's own card shapes, not a centred spinner.
                HomeFeedStreamSkeleton()
                    .padding(.horizontal, CYDS.Space.pageX)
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
                .padding(.horizontal, CYDS.Space.pageX)
            } else if model.loadingPage {
                ProgressView("homeFeed.loadingMore")
                    .frame(maxWidth: .infinity)
            }
            if model.streamPlaceholder != .loading && model.pagination.hasMore && !model.loadingPage && !model.pageFailed {
                // R7-PC-A1-6 (r1 PC-A-1-11): MP pages on reach-bottom. The sentinel row loads the next page when it
                // scrolls into view; a failed page keeps its retry row above.
                // MP `loading-more`: 正在加载更多 in words, not a bare spinner (P10).
                ProgressView("homeFeed.loadingMore")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .onAppear { model.schedule(.page, reader: reader, permit: permit) }
                    .accessibilityLabel(Text("homeFeed.loadingMore"))
                    .accessibilityIdentifier("homeFeed.loadMore")
            } else if !model.pagination.hasMore && !model.loadingPage && !model.pageFailed && !model.pagination.items.isEmpty {
                Text(verbatim: HomeIndexParityPresentation.noMoreFooterCopy(locale: locale))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("homeFeed.noMoreFooter")
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.streamPlaceholder)
        .cyPageArrival(Self.arrivalPage, index: 6)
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
    /// Horizontal shelf over the already-loaded section items. Open goes through the same guarded destination as the
    /// nearby cards. 即将上线 keeps the source countdown (还剩N天 / 还剩N小时 / 已开始) under each card.
    private func carouselRail(_ items: [HomeFeedItem], section: HomeFeedSection) -> some View {
        // MP _buildRecoHero: 编辑精选 shows at most 5 cards; 附近活动 / 即将上线 show the rows the list returned (4).
        let capped = section == .recommended ? Array(items.prefix(5)) : items
        let usesFullWidth = section == .nearby || capped.count <= 1
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: CYSpacing.md) {
                ForEach(capped) { item in
                    let cardColumn = VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        row(item, section: section.rawValue, style: .shelf)
                        // R7-PC-A1-3: MP index.wxml:107-120 club / Beta / category / status are the card's featured facts
                        // (`HomeFeedFeaturedFacts`); mp-home r3 drops the second caption line that repeated them.
                        // R7-PC-A1-5: MP 附近活动 `进行中` badge, as a tinted label under the card.
                        if section == .nearby, item.isLive(at: Date(), sourceTimeZone: sourceTimeZone) { HomeFeedLiveChip() }
                        if section == .upcoming, let start = HomeFeedDate.parse(item.startDate, sourceTimeZone: sourceTimeZone),
                           start > Date(), start.timeIntervalSinceNow < 3_600 {
                            // Design pass explore P2: inside the last hour the MP 还剩N小时 becomes a ticking 距开始 mm:ss.
                            ExploreStartsInLine(start: start, end: nil, style: .meta)
                                .accessibilityIdentifier("homeFeed.upcoming.live.\(item.accessibilityKey)")
                        } else if section == .upcoming {
                            // MP `item.rating || item.remainingTime || '即将开始'`: no start date reads 即将开始.
                            Group {
                                if let countdown = upcomingCountdown(item) { Text(verbatim: countdown) } else { Text("homeFeed.startingSoon") }
                            }
                                .cyText(.meta)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("homeFeed.upcoming.countdown.\(item.accessibilityKey)")
                        }
                    }
                    if section == .recommended {
                        // MP 推荐主题 / 编辑精选: 4:5 editorial portrait card (288×360) so the next card peeks on the trailing edge.
                        cardColumn
                            .frame(width: 288)
                            .cyScrollReveal()
                    } else {
                        cardColumn
                            .containerRelativeFrame(.horizontal) { width, _ in
                                let fullContentWidth = max(280, width - CYDS.Space.pageX * 2)
                                return usesFullWidth ? fullContentWidth : min(fullContentWidth, floor(width * 0.86))
                            }
                            // OWNER RULE 3 level B quiet motion: cards ease in from 0.96 / 0.6 at the rail edges; static under Reduce Motion.
                            .cyScrollReveal()
                    }
                }
            }
            .scrollTargetLayout()
        }
        // The shelf row is edge to edge; its first card lines up with the section title.
        .contentMargins(.horizontal, CYDS.Space.pageX, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(section == .recommended ? Text("carousel.editorsPicks") : (section == .nearby ? Text("homeFeed.nearbyActivities") : Text("carousel.upcoming")))
        .accessibilityIdentifier("homeFeed.carousel.\(section.rawValue)")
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
        return VStack(alignment: .leading, spacing: CYSpacing.xs) {
        Button { if model.canOpen(reader) { onDestination(item.id) } } label: {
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
            .buttonStyle(.plain)
            .pageTemplateGroupedCard(label: cardLabel(item, section: section, isRail: style != nil), traits: .isButton)
            .modifier(HomeFeedOpenPlaceInMaps(url: HomeFeedMapsLink.url(for: item.place), openURL: openURL))
            .accessibilityIdentifier("homeFeed.\(section).\(item.accessibilityKey)")
            if let placeURL, let place = item.place {
                HomeFeedPlaceLinkRow(place: place, url: placeURL, openURL: openURL)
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
        if item.showsPrice { label = label + Text("homeFeed.status.price") + Text(verbatim: " ") + price + Text(verbatim: ", ") }
        label = label + Text("homeFeed.status.time") + Text(verbatim: " ") + time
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
    private var themeEntryDeckItems: [CYThemeEntryDeckItem] {
        let recommended = model.sections[.recommended] ?? []
        let source: [HomeFeedItem]
        if !recommended.isEmpty {
            source = Array(recommended.prefix(5))
        } else {
            let topics = model.pagination.items.filter { if case .topic = $0 { return true }; return false }
            source = Array(topics.prefix(5))
        }
        guard !source.isEmpty else { return CYThemeEntryDeckItem.curatedFallback(locale: locale) }
        let fallbacks: [CYCarouselFallback] = [.recoHero, .routeCityCover, .homeRouteCityPlaceholder]
        return source.enumerated().map { index, item in
            let meta = railMeta(item, section: HomeFeedSection.recommended.rawValue)
            return CYThemeEntryDeckItem.from(item, meta: meta, fallback: fallbacks[index % fallbacks.count], locale: locale)
        }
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

/// Edge-to-edge full-bleed Home hero matching MP `pages/index/index.wxml` `sec-hero`:
/// 0 pt horizontal margins bleeding behind the status bar, floating greeting + avatar at top,
/// progressive blur + smooth bottom melt into `CYDS.Tone.bg`, and page dots at the bottom.
@MainActor
private struct HomeFullBleedHeroHeader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.externalGameSession) private var externalGameSession
    @Environment(\.homeMoreMenuContent) private var moreMenuContent
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    var nickname: String? = nil
    var selectedCity: String? = nil
    /// r17-L24 c8 P1-1: 城市剧情定向 · 边走边解谜 · ¥X 起 (lowest real recommended price; no price when unknown).
    var valueLine: String? = nil
    var isNationwide: Bool = false
    var isMerchantViewer: Bool = false
    var avatarSource: String? = nil
    var onSelectCity: ((String?, Bool) -> Void)? = nil
    var onLocateCity: (() -> Void)? = nil
    var onSelectBanner: ((HomeIndexParityPresentation.ActionBanner) -> Void)? = nil

    @State private var currentBannerID: String?

    private var actionBanners: [HomeIndexParityPresentation.ActionBanner] {
        guard let externalGameSession, ExternalGameSessionRead.externalGamesOpen(baseURL: externalGameSession.baseURL)
        else { return HomeIndexParityPresentation.playerActionBanners }
        return HomeIndexParityPresentation.playerActionBanners + [HomeIndexParityPresentation.miniGamesBanner]
    }

    private var hasCity: Bool {
        onSelectCity != nil || isNationwide || !(selectedCity?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    private var hasNickname: Bool {
        nickname?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    private var topSafeAreaInset: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.windows.first(where: \.isKeyWindow)?.safeAreaInsets.top
            ?? scene?.windows.first?.safeAreaInsets.top
            ?? 59
    }

    private var topHeaderInset: CGFloat { topSafeAreaInset + CYDS.Space.x2 }
    private var heroHeight: CGFloat { topHeaderInset + (typeSize.isAccessibilitySize ? 360 : 300) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ZStack {
                heroBannerCarousel
                    .overlay(alignment: .top) { floatingTopHeader }
                    .overlay(alignment: .bottom) {
                        if actionBanners.count > 1 { bannerDots }
                    }
            }
            // r17-L24 c8 P1-1: the value line sits under the hero (the greeting floats over the banner on this line).
            if let valueLine, !valueLine.isEmpty {
                Text(verbatim: valueLine)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("homeIndex.hero.valueLine")
            }
            if let moreMenuContent {
                Menu {
                    moreMenuContent
                } label: {
                    HStack(spacing: CYDS.Space.x2) {
                        Text(LocalizedStringResource("homeFeed.moreWaysToPlay", defaultValue: "More ways to play"))
                            .cyWrapText()
                        Image(systemName: "chevron.down")
                            .cyText(.caption)
                    }
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minHeight: CYDS.Size.touch)
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("homeIndex.actionBanner.menu")
            }
        }
    }

    private var heroBannerCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(actionBanners) { banner in
                    Button {
                        onSelectBanner?(banner)
                    } label: {
                        HomeFullBleedBannerSlide(
                            id: banner.id,
                            title: banner.title(locale: locale),
                            height: heroHeight,
                            topArtworkInset: topHeaderInset + 56
                        )
                    }
                    .buttonStyle(.plain)
                    .containerRelativeFrame(.horizontal)
                    .id(banner.id)
                    .accessibilityLabel(Text(verbatim: banner.title(locale: locale)))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("homeIndex.actionBanner.\(banner.id)")
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $currentBannerID)
        .accessibilityIdentifier("homeIndex.actionBanner.carousel")
        .onAppear { if currentBannerID == nil { currentBannerID = actionBanners.first?.id } }
        .task(id: "\(actionBanners.count)|\(currentBannerID ?? "")") {
            guard !reduceMotion, !voiceOverEnabled, actionBanners.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(5500))
                if Task.isCancelled { break }
                withAnimation(CYMotion.token(.smooth, reduceMotion: reduceMotion)) { currentBannerID = nextBannerID() }
            }
        }
    }

    private var floatingTopHeader: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            greetingBlock
            Spacer(minLength: 0)
            avatarControl
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, topHeaderInset)
    }

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: HomeIndexParityPresentation.greetingText(nickname: nickname, locale: locale))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("homeIndex.hero.greeting")
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))) {
                if hasNickname {
                    if isMerchantViewer {
                        Label("account.role.merchant", systemImage: "storefront.fill")
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("homeIndex.hero.role")
                    } else {
                        Label("homeFeed.player", systemImage: "person.fill")
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("homeIndex.hero.role")
                    }
                }
                if hasCity { cityControl }
            }
            .cyText(.meta)
        }
    }

    @ViewBuilder private var avatarControl: some View {
        if rootTabSwitch.isAvailable {
            Button { rootTabSwitch(.mine) } label: { HomeFullBleedHeroAvatar(source: avatarSource) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(LocalizedStringKey(RootTab.mine.titleKey)))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("homeIndex.hero.avatar")
        } else {
            HomeFullBleedHeroAvatar(source: avatarSource)
        }
    }

    @ViewBuilder private var cityControl: some View {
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
                HStack(spacing: CYDS.Space.x1) {
                    Label {
                        Text(verbatim: cityText(HomeIndexParityPresentation.citySelectorLabel(selectedCity: selectedCity, isNationwide: isNationwide, locale: locale)))
                    } icon: {
                        Image(systemName: "location.fill")
                    }
                    Image(systemName: "chevron.down")
                        .cyText(.caption)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CYDS.Tone.text2)
                .frame(minHeight: CYDS.Size.touch)
            }
            .accessibilityLabel(Text("official.city"))
            .accessibilityValue(Text(verbatim: cityText(HomeIndexParityPresentation.citySelectorLabel(selectedCity: selectedCity, isNationwide: isNationwide, locale: locale))))
            .accessibilityIdentifier("homeIndex.hero.city")
        } else {
            Label {
                Text(verbatim: cityText(HomeIndexParityPresentation.citySelectorLabel(selectedCity: selectedCity, isNationwide: isNationwide, locale: locale)))
            } icon: {
                Image(systemName: "location.fill")
            }
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("homeIndex.hero.city")
        }
    }

    private var bannerDots: some View {
        HStack(spacing: 6) {
            ForEach(actionBanners) { banner in
                Capsule()
                    .fill(isCurrentBanner(banner.id) ? CYDS.Tone.text : CYDS.Tone.text3)
                    .frame(width: isCurrentBanner(banner.id) ? 16 : 6, height: 6)
            }
        }
        .padding(.bottom, CYDS.Space.x3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func nextBannerID() -> String? {
        let ids = actionBanners.map(\.id)
        guard !ids.isEmpty else { return nil }
        let index = ids.firstIndex(of: currentBannerID ?? "") ?? 0
        return ids[(index + 1) % ids.count]
    }

    private func isCurrentBanner(_ id: String) -> Bool {
        (currentBannerID ?? actionBanners.first?.id) == id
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

private struct HomeFullBleedBannerSlide: View {
    let id: String
    let title: String
    let height: CGFloat
    let topArtworkInset: CGFloat

    var body: some View {
        CYFullBleedHero(height: height, blurStart: 0.52) {
            ZStack {
                CYDS.Tone.bg
                posterArtwork
                    .padding(.horizontal, CYDS.Space.x8)
                    .padding(.top, topArtworkInset)
                    .padding(.bottom, CYDS.Space.x8)
            }
        } caption: {
            Text(verbatim: title)
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, CYDS.Space.x4)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var posterArtwork: some View {
        switch id {
        case "activity_list": MPAsset.BannerCover.homeBannerFriends.resizable().scaledToFit()
        case "club_apply": MPAsset.BannerCover.homeBannerClub.resizable().scaledToFit()
        case "merchant_apply": MPAsset.BannerCover.homeBannerMerchant.resizable().scaledToFit()
        default: Image(systemName: "arrow.up.right").cyText(.display).foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
        }
    }
}

private struct HomeFullBleedHeroAvatar: View {
    let source: String?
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
        .frame(width: CYDS.Size.glassIcon, height: CYDS.Size.glassIcon)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(CYDS.Tone.hairline, lineWidth: 1) }
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
    }
}

/// pp3: MP `HOME_MENU` entries under the hero. The first four scroll to their section; Mistwalk opens 漫游.
private enum HomeFeedHeroJump: String, CaseIterable, Hashable {
    case picks, nearby, club, shop, roam

    var anchor: String { "homeFeed.section.\(rawValue)" }

    @ViewBuilder var title: some View {
        switch self {
        case .picks: Text("homeFeed.menu.picks")
        case .nearby: Text("homeFeed.nearbyActivities")
        case .club: Text("homeFeed.join.club.title")
        case .shop: Text("settings.becomeMerchant")
        case .roam: Text(verbatim: "Mistwalk")
        }
    }
}

/// pp3: MP `sec-hero` `hx-ctas` (开始探索 · 我的票夹) and `hx-menu` (section jumps), drawn as one primary + one secondary
/// capsule and a row of glass capsules. An action the host does not supply is left out, never shown dead.
private struct HomeFeedHeroQuickActions: View {
    var onStartExploring: (() -> Void)?
    var onOpenTickets: (() -> Void)?
    var jumps: [HomeFeedHeroJump]
    var onJump: (HomeFeedHeroJump) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            if onStartExploring != nil || onOpenTickets != nil {
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x3))) {
                    if let onStartExploring {
                        Button {
                            CYHaptic.select()
                            onStartExploring()
                        } label: {
                            Text("member.card.startExplore")
                        }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("homeIndex.hero.startExploring")
                    }
                    if let onOpenTickets {
                        Button {
                            CYHaptic.select()
                            onOpenTickets()
                        } label: {
                            Text("homeFeed.hero.myTickets")
                        }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("homeIndex.hero.tickets")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            if !jumps.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(jumps, id: \.self) { jump in
                            Button {
                                CYHaptic.select()
                                onJump(jump)
                            } label: {
                                jump.title
                                    .cyText(.label)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .frame(minHeight: CYDS.Size.chip)
                                    .cyGlass(in: Capsule())
                            }
                            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                            .accessibilityIdentifier("homeIndex.hero.menu.\(jump.rawValue)")
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("homeIndex.hero.menu")
            }
        }
    }
}

/// pp3: MP `sec-club` / `sec-shop` / `sec-pub`: the poster, the section title, the lead line, the body copy and one
/// secondary capsule action, inside one Liquid Dark card (the title sits under the art, so no blur band is needed).
private struct HomeFeedJoinCard: View {
    let cover: Image?
    let title: LocalizedStringKey
    let lead: LocalizedStringKey?
    let bodyText: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    let identifier: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let cover {
                cover
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 160)
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)
            }
            Text(title)
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                Text(lead)
                    .cyText(.bodyMedium, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
            Text(bodyText)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                CYHaptic.select()
                action()
            } label: {
                Text(actionTitle)
            }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier(identifier + ".action")
        }
        .padding(CYDS.Space.x5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYLiquid.cardRadius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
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
    /// `CheinRoutePrice` for this row: an activity is an event, a topic is a route.
    var showsPrice: Bool {
        switch id {
        case .activity: return CheinRoutePrice.shows(amount ?? 0, isEvent: true)
        case .topic: return CheinRoutePrice.shows(amount ?? 0)
        }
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
        let price: String? = HomeFeedMoney.display(item.showsPrice ? item.amount : nil, currencyCode: item.currencyCode, locale: locale)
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
    private var typeSymbol: String {
        switch item { case .activity: return "figure.walk"; case .topic: return "map" }
    }
    /// MP utils/index/feed-card.js `feedTypeLabel`: productType 1 → 城市定向, 2 → 自由探索, otherwise no eyebrow.
    private var eyebrow: LocalizedStringKey? {
        switch item.productType {
        case 1: return "homeFeed.type.orienteering"
        case 2: return "homeFeed.type.freeExplore"
        default: return nil
        }
    }
    /// Mini-program `v2-fcard` + `v2-status`: progressive-blur photo cover and title, then 价格 / 时间 / 地点.
    /// A missing price or place is an em dash. A missing time is the source fallback 长期开放.
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // Unified Home card treatment: CYDS.Radius.card, CYDS.Space.x4 internal padding,
            // CYProgressiveCardBlur bottom scrim, and 0.5pt specular hairline rim.
            streamCoverCard
            // MP wave2 stats line under the title: {time} · {km} · {tier} · ★{rating}.
            if case .topic(let topic) = item, let stats = topic.feedFacts.statsLine {
                Text(verbatim: stats).cyText(.meta).foregroundStyle(CYDS.Tone.text2).monospacedDigit()
                    .accessibilityIdentifier("homeFeed.stream.stats")
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                priceRow
                timeRow
                // MP `v2-status` 地点 is `addressName || address || ''`: no place, no value. Native hides the row then
                // instead of printing a "—" placeholder as data (OWNER GOAL P0).
                if showsPlace, placeValue != nil { placeRow }
            }
            .accessibilityIdentifier("homeFeed.stream.status")
        }
    }

    private var streamCoverCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let cardHeight: CGFloat = dynamicTypeSize.isAccessibilitySize ? 300 : 250
        return ZStack {
            streamCoverArtwork
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            CYProgressiveCardBlur(start: 0.44) {
                streamCoverArtwork
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: cardHeight)
        .overlay(alignment: .topLeading) {
            if let eyebrow {
                Text(eyebrow)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onMedia)
                    .lineLimit(1)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(Capsule().fill(Color.black.opacity(0.50)))
                    .cyGlass(in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(CYDS.Tone.onMedia.opacity(0.14), lineWidth: CYDS.Size.hairline)
                    }
                    .padding(CYDS.Space.x4)
            }
        }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if !item.feedTags.isEmpty {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(item.feedTags, id: \.self) { tag in
                            Text(verbatim: tag)
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text.opacity(0.92))
                                .lineLimit(1)
                                .padding(.horizontal, CYDS.Space.x2 + 2)
                                .padding(.vertical, CYDS.Space.x1)
                                .background(Capsule().fill(CYDS.Tone.bg.opacity(0.48)))
                                .overlay {
                                    Capsule().strokeBorder(CYDS.Tone.text.opacity(0.18), lineWidth: CYDS.Size.hairline)
                                }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("homeFeed.stream.tags")
                }
                if item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("homeFeed.untitled")
                        .cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(verbatim: item.name)
                        .cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(CYDS.Tone.text.opacity(0.10), lineWidth: CYDS.Size.hairline)
        }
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
    @ViewBuilder private var priceRow: some View {
        if item.showsPrice {
            statusRow("homeFeed.status.price", tabular: true) {
                Text("activity.pinned.price \(HomeFeedMoney.streamPrice(item.amount, currencyCode: item.currencyCode, locale: locale))")
            }
        }
    }
    private var timeRow: some View {
        statusRow("homeFeed.status.time") {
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
        statusRow("homeFeed.place") {
            Text(verbatim: placeValue ?? "")
        }
    }
    private func statusRow<Value: View>(_ label: LocalizedStringKey, tabular: Bool = false, @ViewBuilder value: () -> Value) -> some View {
        // System label/value row; Dynamic Type stacks it on its own.
        LabeledContent {
            value()
                .monospacedDigit()
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        } label: {
            Text(label).foregroundStyle(.secondary)
        }
        .font(.subheadline)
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
        Button { openURL(url) } label: {
            LabeledContent {
                Label(place, systemImage: "mappin.and.ellipse")
                    .foregroundStyle(.tint)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text("homeFeed.place").foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
    /// Home hero value line. While purchases are off on iOS no price reaches the line, so it never reads "¥X 起".
    static func valueLine(_ amounts: [Decimal?], purchasesEnabled: Bool = MPCommerceGate.purchasesEnabled) -> String {
        let prices = purchasesEnabled ? amounts.map { $0.map { NSDecimalNumber(decimal: $0).doubleValue } } : []
        return GrowthLines.homeValueLine(prices: prices)
    }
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
