import SwiftUI

/// Embed in the root's NavigationStack or present through DiscoveryHomeView.
@MainActor
struct DiscoveryTemplateBrowserView: View {
    /// R9-PC-A-N1: the MP bell icon follows Dynamic Type.
    let reader: any DiscoveryReading
    let authoringFactory: ((DiscoveryPlayTemplate) -> TemplateAuthoringCoordinator)?
    let authoringRevision: UInt64
    let authoringCompletion: TemplateAuthoringCompletionContext?
    let imageReader: (any RetainedPublicImageReading)?
    /// Mini-program merchant scope; staff without project management only browse.
    let templateTabScope: TemplateTabScope
    /// True when merchant access failed to load (show retry banner rather than asserting readonly).
    let merchantAccessError: Bool
    let onRetryMerchantAccess: (() -> Void)?
    /// Mini-program template tab: the "+" opens the publish menu. Hidden for staff who only browse.
    let publishDestination: (() -> AnyView)?
    /// Round 4 (MP template/index.wxml:16 `tpl-bell` → `subpackageB/pages/im/list/index`): the bell opens the IM inbox.
    let inboxDestination: (() -> AnyView)?
    /// mp-r3-publish: the shelf is the 发布 tab itself (MP `pages/template/index` is a tab page), so it takes the
    /// large root title instead of the pushed inline 模板 title.
    let isTabRoot: Bool
    @State private var tab = Shelf.topics
    @State private var topicTag: String?
    @State private var gameTag: String?
    @State private var showsAllTags = false
    @State private var activeTopicCarouselIndex: Int = 0
    @State private var activeGameCarouselIndex: Int = 0
    @StateObject private var topics = PublicTemplateCatalogVisitOwner()
    @State private var topicSelection: PublicTemplateCatalogSelection?
    @StateObject private var shelfGames = DiscoveryLoader<[DiscoveryPlayTemplate]>()
    @State private var toastMessage: String?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private enum Shelf: String, CaseIterable { case topics, games }

    /// MP shelf/index.js `shelfNoun` (1121 N6): players see 主题 / 玩法; the merchant creator view keeps 主题模板 / 玩法模板.
    private var isPlayerShelf: Bool { templateTabScope == .consumer }
    private var emptyTopicsKey: LocalizedStringKey { isPlayerShelf ? "discovery.player.emptyTopics" : "discovery.emptyTopics" }
    private var emptyGamesKey: LocalizedStringKey { isPlayerShelf ? "discovery.player.emptyGames" : "discovery.emptyGames" }
    private var topicsFailedKey: LocalizedStringKey { isPlayerShelf ? "discovery.player.topicsFailed" : "discovery.topicsFailed" }
    private var gamesFailedKey: LocalizedStringKey { isPlayerShelf ? "discovery.player.gamesFailed" : "discovery.gamesFailed" }

    /// `searchDestination` stays so existing callers still compile. MP `goSearch` has one entrance, so this shelf
    /// does not open that closure as a second screen.
    init(reader: any DiscoveryReading, authoringFactory: ((DiscoveryPlayTemplate) -> TemplateAuthoringCoordinator)? = nil, authoringRevision: UInt64 = 0, imageReader: (any RetainedPublicImageReading)? = nil, authoringCompletion: TemplateAuthoringCompletionContext? = nil, templateTabScope: TemplateTabScope = .consumer, merchantAccessError: Bool = false, onRetryMerchantAccess: (() -> Void)? = nil, publishDestination: (() -> AnyView)? = nil, startOnGames: Bool = false, searchDestination _: (() -> AnyView)? = nil, inboxDestination: (() -> AnyView)? = nil, isTabRoot: Bool = false) {
        self.isTabRoot = isTabRoot
        _tab = State(initialValue: startOnGames ? .games : .topics)
        self.inboxDestination = inboxDestination
        self.publishDestination = publishDestination
        self.reader = reader; self.authoringFactory = authoringFactory; self.authoringRevision = authoringRevision
        self.imageReader = imageReader; self.authoringCompletion = authoringCompletion
        self.templateTabScope = templateTabScope
        self.merchantAccessError = merchantAccessError
        self.onRetryMerchantAccess = onRetryMerchantAccess
    }

    var body: some View {
        Group {
            if !reader.isConfigured {
                CYEmptyState(systemImage: "network.slash", "discovery.unavailable", detail: "auth.notConfigured",
                             messageIdentifier: "discovery.unavailable")
            } else {
                // MP shelf/index.wxml: featured rail, then tags. A tag replaces the shelves with that category.
                // 全部主题 is a 3-row rail; named topic shelves are cover rails.
                ZStack(alignment: .top) {
                    ambientBackdrop
                    ScrollView {
                        // vf 12-11: MP shelf blocks carry their own top padding (`.sh-top` 8rpx, rails 24rpx, tags 20rpx,
                        // `.sh5` 44rpx), so the stack adds none.
                        VStack(alignment: .leading, spacing: 0) {
                            merchantAccessBanner
                            shelfTopRow
                            if tab == .topics { topicShelf }
                            else { gameShelf }
                        }
                        .padding(.top, VFTP.rpx(8))
                        .padding(.bottom, isTabRoot ? CYDS.Size.tabBarClearance : CYDS.Space.x6)
                    }
                    .refreshable { await reloadCurrent() }
                }
                .cyLiquidCanvas()
                // Next-round item 2: the 主题 / 玩法 segment, shelf tag chips, and featured carousel give selection haptics.
                .cyHaptic(.selection, trigger: tab)
                .cyHaptic(.selection, trigger: topicTag)
                .cyHaptic(.selection, trigger: gameTag)
                .cyHaptic(.selection, trigger: activeTopicCarouselIndex)
                .cyHaptic(.selection, trigger: activeGameCarouselIndex)
            }
        }
        // K40 (P1-26 / H-10): a session shelf, including one hosted in a sheet, pushes the copied draft into the editor.
        .modifier(SessionShelfTopicEditor(reader: reader))
        // PC-A-2-3: pushed / sheet-hosted page, inline title; the 发布 tab root takes the large root title.
        .modifier(DiscoveryTemplateShelfTitle(isTabRoot: isTabRoot))
        .cyToast(verbatimMessage: $toastMessage)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // R7-PC-A2-8 MP-first: pages/template/index.wxml:39 shows the 发布 + only when
                // `isMerchant && canManageMerchantProjects`; players never see it.
                if let publishDestination, templateTabScope == .merchant(canManageProjects: true) {
                    NavigationLink { publishDestination().cyPushedChrome() } label: {
                        Label("discovery.templateTab.publish", systemImage: "plus")
                    }.pageTemplateControl(label: Text("discovery.templateTab.publish"), traits: .isButton)
                        .accessibilityIdentifier("discovery.templateTab.publish")
                }
            }
            // MP template/index.wxml:15-17 (2026-12-02): the bell sits top-left on the tab root, 模板 centred.
            ToolbarItem(placement: isTabRoot ? .topBarLeading : .topBarTrailing) {
                if let inboxDestination {
                    NavigationLink { inboxDestination().cyPushedChrome() } label: {
                        Label("discovery.templateTab.inbox", systemImage: "bell")
                    }
                    .accessibilityLabel(Text("discovery.templateTab.inbox"))
                    .accessibilityIdentifier("discovery.templateTab.inbox")
                }
            }
        }
        .task(id: tab) {
            guard reader.isConfigured, tab == .games, shelfGames.value == nil else { return }
            await loadShelfGames()
        }
        .cySheet(isPresented: $showsAllTags) { Group {
            DiscoveryShelfCategorySheet(groups: allTagGroups, selected: tab == .topics ? topicTag : gameTag) { key in
                if tab == .topics { topicTag = key } else { gameTag = key }
                showsAllTags = false
            }
        }.cySheet() }
        .onAppear {
            if let visit = topics.appear(reader: reader), tab == .topics, topicSelection == nil {
                Task { await topics.load(reader: reader, visit: visit) }
            }
        }
        .onDisappear { topics.disappear() }
        .onChange(of: tab) { _, next in
            if next == .topics { scheduleTopicReload() }
            else { topics.cancelPending() }
        }
        .onReceive(reader.discoveryPresentationChanges) { _ in
            // AppSession publishes before mutating its identity.
            Task { @MainActor in
                await Task.yield()
                if topics.synchronize(reader: reader) {
                    topicSelection = nil
                    if tab == .topics { scheduleTopicReload() }
                }
            }
        }
        .navigationDestination(isPresented: topicDetailBinding) {
            if let selected = topicSelection,
               selected.identity == reader.discoveryPresentationIdentity {
                // R7-PC-A7-1, MP shelf/index.js:421-430: a topic row opens topic-preview (the deck); 查看详情 pushes the detail.
                DiscoveryTopicTemplateDeckHost(coordinator: selected.coordinator, readonly: false,
                                               makeDetail: { reader.publicTopicTemplateCoordinator(id: selected.templateID) }).id(selected.id)
            } else { Text("social.changed") }
        }
    }

    private var topicDetailBinding: Binding<Bool> {
        let selectedID = topicSelection?.id
        return Binding(get: { topicSelection != nil }, set: { presented in
            guard !presented, let selectedID, topicSelection?.id == selectedID else { return }
            topicSelection = nil
            topics.uncover()
            // A retained parent may not receive another onAppear.
            if tab == .topics { scheduleTopicReload() }
        })
    }
    private func scheduleTopicReload() {
        let visit = topics.visit
        Task { await topics.load(reader: reader, visit: visit) }
    }

    /// Session readers attach the template lanes `GlobalSearchView` already reads. Anyone else still gets that page,
    /// with an unconfigured session so opening it does not post.
    @ViewBuilder private var templateShelfSearch: some View {
        if let session = reader as? AppSession {
            SessionGlobalSearchView()
                .environmentObject(session)
                .environment(\.globalTemplateSearch, .session(session))
        } else {
            TemplateShelfSearchWithoutSession()
        }
    }

    /// Merchant staff read-only / access-retry note (MP `merchant-readonly-note`).
    @ViewBuilder private var merchantAccessBanner: some View {
        if merchantAccessError || (templateTabScope == .merchant(canManageProjects: nil) && onRetryMerchantAccess != nil) {
            CYGroupedSectionCard {
                if let onRetryMerchantAccess {
                    Button(action: onRetryMerchantAccess) {
                        Label {
                            Text("discovery.templateTab.accessRetry")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                        } icon: {
                            Image(systemName: "arrow.clockwise").foregroundStyle(CYColor.warningText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discovery.templateTab.retryAccess")
                } else {
                    Label {
                        Text("discovery.templateTab.accessRetry")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.warningText)
                    }
                    .accessibilityIdentifier("discovery.templateTab.retryAccess")
                }
            }
        } else if templateTabScope == .merchant(canManageProjects: false) {
            CYGroupedSectionCard {
                Label {
                    Text("discovery.templateTab.staffReadOnly")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("discovery.templateTab.staffReadOnly")
                } icon: {
                    Image(systemName: "lock.fill").foregroundStyle(CYColor.warningText).accessibilityHidden(true)
                }
                .accessibilityAddTraits(.isStaticText)
            }
            .pageTemplateReadingOrder(40)
        }
    }

    /// MP shelf `.sh-top` (8rpx top, 32rpx sides, 28rpx gap): the 主题 / 玩法 tabs, then the one search capsule
    /// (搜索主题与玩法) on the same row, which opens the shared search page (MP `goSearch` → pages/search2). When the
    /// whole placeholder does not fit beside the tabs (long English, large text) the capsule drops under them instead
    /// of truncating.
    private var shelfTopRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: VFTP.rpx(28)) {
                shelfTabs.fixedSize(horizontal: true, vertical: false)
                shelfSearchCapsule
            }
            VStack(alignment: .leading, spacing: VFTP.rpx(8)) {
                shelfTabs
                shelfSearchCapsule
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var shelfTabs: some View {
        CYTextTabBar(
            [
                CYTabBarItem(Shelf.topics, "discovery.topics"),
                CYTabBarItem(Shelf.games, "discovery.games")
            ],
            selection: $tab
        )
        .accessibilityIdentifier("discovery.shelf")
        .pageTemplateReadingOrder(30)
    }

    /// MP `.sh-search`: an 88rpx touch row holding the visible 68rpx pill (fill white .08, 24rpx sides, 16rpx gap,
    /// 32rpx glyph at .6, 24rpx placeholder at white .45).
    private var shelfSearchCapsule: some View {
        NavigationLink { templateShelfSearch.cyPushedChrome() } label: {
            HStack(spacing: VFTP.rpx(16)) {
                Image(systemName: "magnifyingglass")
                    .cyText(.meta, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text)
                    .opacity(0.6)
                    .accessibilityHidden(true)
                Group { if isPlayerShelf { Text("discovery.player.searchAll") } else { Text("discovery.searchAll") } }
                    .cyText(.meta)
                    .foregroundStyle(Self.shelfFg3)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, VFTP.rpx(24))
            .padding(.vertical, VFTP.rpx(8))
            .frame(maxWidth: .infinity, minHeight: VFTP.rpx(68), alignment: .leading)
            .background(Self.shelfFill, in: Capsule())
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(isPlayerShelf ? Text("discovery.player.searchAll") : Text("discovery.searchAll"))
        .accessibilityIdentifier("discovery.globalSearch")
        .pageTemplateReadingOrder(35)
    }

    /// MP shelf colour variables (`.shelf`, prototype v21): `--sh-fg2` white .55, `--sh-fg3` white .45,
    /// `--sh-fill` white .08.
    fileprivate static var shelfFg2: Color { CYDS.Tone.text.opacity(0.55) }
    fileprivate static var shelfFg3: Color { CYDS.Tone.text.opacity(0.45) }
    fileprivate static var shelfFill: Color { CYDS.Tone.text.opacity(0.08) }

    /// MP shelf/index.wxml topic block: featured rail, then 全部 + tags. A tag opens that category only.
    @ViewBuilder private var topicShelf: some View {
        if let error = topics.error {
            CYGroupedSectionCard { shelfIssue(error, failedTitle: topicsFailedKey) { Task { await loadTopics() } } }
                .padding(.top, VFTP.rpx(24))
        }
        if topics.isLoading {
            DiscoveryTemplateSyncingRow(hasLoadedRows: topics.value != nil)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, VFTP.rpx(24))
        }
        if let rows = topics.value {
            let catalog = SearchDiscoveryFilterParity.visibleTopics(rows)
            if catalog.isEmpty {
                emptyTopics.padding(.horizontal, CYDS.Space.pageX).padding(.top, VFTP.rpx(24))
            } else {
                // MP shelf/index.wxml: the featured rail, then 全部 + tags + 全部分类; a tag swaps the shelves for its category.
                // Search is the one capsule above (owner 2026-10-22: it opens the shared search page, never an in-page field).
                let tags = SearchDiscoveryFilterParity.topicTags(in: catalog, selected: topicTag)
                let shown = SearchDiscoveryFilterParity.topics(catalog, matching: tags.selection)
                let featured = TemplateShelfArt.featuredTopics(catalog)
                if !featured.isEmpty { featuredTopicRail(featured) }
                shelfChipRow(SearchDiscoveryFilterParity.topicTags(in: rows, selected: topicTag), field: "shelf.topic") { topicTag = $0 }
                    .pageTemplateReadingOrder(20)
                if let selection = tags.selection {
                    // MP applyTopicCat: the tag replaces the shelves. Matching rows only.
                    let tag = tags.row.first(where: { $0.key == selection }) ?? tags.groups.flatMap(\.tags).first(where: { $0.key == selection })
                    let name = tag.map { locale.pick($0.zh, $0.en) } ?? selection
                    if shown.isEmpty {
                        shelfNoResults
                    } else {
                        topicCategoryPage(title: name, systemImage: Self.chipIcon(for: selection), rows: shown, prop: Self.tagProp(selection))
                    }
                } else {
                    // MP buildTopics: 全部主题 is columns of 3; the named shelves are horizontal cover cards.
                    topicSection("discovery.shelf.allTopics", rows: catalog, rail: .rows)
                    topicSection("discovery.shelf.withinTwoHours", rows: catalog.filter { ($0.totalTime ?? 0) > 0 && ($0.totalTime ?? 0) <= 7200 }, rail: .covers, shelfKey: "shelf2h")
                    topicSection("discovery.shelf.scifi", rows: SearchDiscoveryFilterParity.topics(catalog, matching: "scifi"), rail: .covers, shelfKey: "shelfScifi")
                    topicSection("discovery.shelf.cityMemory", rows: SearchDiscoveryFilterParity.topics(catalog, matching: "nostalgia"), rail: .covers, shelfKey: "shelfMemory")
                    topicSection("discovery.shelf.solo", rows: SearchDiscoveryFilterParity.topics(catalog, matching: "solo"), rail: .covers, shelfKey: "shelfSolo")
                }
            }
        }
    }

    /// MP category page with no rows: one outlined empty state (there is no in-page search to clear).
    private var shelfNoResults: some View {
        CYEmptyState(systemImage: "magnifyingglass", "discovery.noResults")
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, VFTP.rpx(32))
    }

    /// MP `cy-empty` 还没有主题 / 还没有可复用的主题模板, with the existing reload.
    private var emptyTopics: some View {
        CYEmptyState(systemImage: "map", emptyTopicsKey, actionTitle: "discovery.emptyRefresh",
                     actionIdentifier: "discovery.emptyRefresh", action: { Task { await loadTopics() } })
    }

    /// Every tag group of the current shelf, for the 全部分类 sheet (same source as the filter menu).
    private var allTagGroups: [DiscoveryShelfTagGroup] {
        tab == .topics
            ? SearchDiscoveryFilterParity.topicTags(in: topics.value ?? [], selected: topicTag).groups
            : SearchDiscoveryFilterParity.gameTags(in: shelfGames.value ?? [], selected: gameTag).groups
    }

    /// MP shelf game block: featured rail, then tags. A tag opens that category. Shelves are 3-row rails.
    @ViewBuilder private var gameShelf: some View {
        if let error = shelfGames.error, shelfGames.value == nil {
            CYGroupedSectionCard { shelfIssue(error, failedTitle: gamesFailedKey) { Task { await loadShelfGames() } } }
                .padding(.top, VFTP.rpx(24))
        } else if let rows = shelfGames.value {
            let shelf = SearchDiscoveryFilterParity.shelfGames(rows)
            if shelf.isEmpty {
                emptyGames.padding(.horizontal, CYDS.Space.pageX).padding(.top, VFTP.rpx(24))
            } else {
                let tags = SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag)
                let featured = TemplateShelfArt.featuredGameTitles.compactMap { title in
                    shelf.first { $0.title.trimmingCharacters(in: .whitespacesAndNewlines) == title }
                }
                if !featured.isEmpty { featuredGameRail(featured) }
                shelfChipRow(SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag), field: "shelf.game") { gameTag = $0 }
                    .pageTemplateReadingOrder(20)
                if let selection = tags.selection {
                    let matched = SearchDiscoveryFilterParity.games(rows, matching: selection)
                    let tag = shelfTag(tags, key: selection)
                    let name = tag.map { locale.pick($0.zh, $0.en) } ?? selection
                    if matched.isEmpty {
                        shelfNoResults
                    } else {
                        gameCategoryPage(title: name, systemImage: Self.chipIcon(for: selection), rows: matched, prop: Self.tagProp(selection))
                    }
                } else {
                    gameSection("discovery.shelf.group.shop", rows: SearchDiscoveryFilterParity.games(rows, matching: "shop"), shelfKey: "shop")
                    gameSection("discovery.shelf.group.team", rows: SearchDiscoveryFilterParity.games(rows, matching: "team"), shelfKey: "team")
                    gameSection("discovery.shelf.group.city", rows: SearchDiscoveryFilterParity.games(rows, matching: "city"), shelfKey: "city")
                }
            }
        } else {
            loadingRow.padding(.horizontal, CYDS.Space.pageX).padding(.top, VFTP.rpx(24))
        }
    }

    private var emptyGames: some View {
        CYEmptyState(systemImage: "sparkles.rectangle.stack", emptyGamesKey, actionTitle: "discovery.emptyRefresh",
                     actionIdentifier: "discovery.emptyRefresh", action: { Task { await loadShelfGames() } })
    }

    private var loadingRow: some View {
        CYSkeleton(variant: .card, label: "discovery.loading")
            .accessibilityIdentifier("discovery.games.loading")
    }

    /// R7-PC-A2-4: MP `openTopic` — a preview-only row says 暂未开放 instead of opening.
    private func openTopic(_ item: DiscoveryTopicTemplate) {
        if item.previewOnly {
            toastMessage = appLocalized("searchMap.template.previewOnly", locale: locale)
            return
        }
        guard topicSelection == nil, topics.canOpen(reader: reader),
              topics.value?.contains(where: { $0.id == item.id }) == true else { return }
        topicSelection = .init(identity: reader.discoveryPresentationIdentity,
            coordinator: reader.publicTopicTemplateCoordinator(id: item.id), templateID: item.id)
        topics.cover()
    }
    /// Bundled cover art fallback alternating by index so offline or empty-cover templates never show blank grey placeholders.
    private static func fallbackCoverArt(index: Int) -> Image {
        index.isMultiple(of: 2) ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover
    }

    private struct AmbientBackdropArtwork: Equatable {
        let id: String
        let art: Image?
        let fallbackArt: Image
        let imageSource: String?

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.id == rhs.id && lhs.imageSource == rhs.imageSource
        }
    }

    /// Resolves the active featured carousel (or top visible item) artwork to drive the full-bleed ambient top backdrop.
    private var activeAmbientArtwork: AmbientBackdropArtwork? {
        if tab == .topics {
            guard let rows = topics.value else { return nil }
            let catalog = SearchDiscoveryFilterParity.visibleTopics(rows)
            guard !catalog.isEmpty else { return nil }
            let tags = SearchDiscoveryFilterParity.topicTags(in: catalog, selected: topicTag)
            if tags.selection == nil {
                let featured = TemplateShelfArt.featuredTopics(catalog)
                if !featured.isEmpty {
                    let clamped = min(max(activeTopicCarouselIndex, 0), featured.count - 1)
                    let item = featured[clamped]
                    return AmbientBackdropArtwork(
                        id: "topic.featured.\(item.id)",
                        art: TemplateShelfArt.topicCover(item.name),
                        fallbackArt: Self.fallbackCoverArt(index: clamped),
                        imageSource: item.imgUrl
                    )
                }
            } else if let selection = tags.selection {
                let matched = SearchDiscoveryFilterParity.topics(catalog, matching: selection)
                if let first = matched.first ?? catalog.first {
                    return AmbientBackdropArtwork(
                        id: "topic.filter.\(first.id)",
                        art: TemplateShelfArt.topicCover(first.name),
                        fallbackArt: Self.fallbackCoverArt(index: 0),
                        imageSource: first.imgUrl
                    )
                }
            }
            return nil
        } else {
            guard let rows = shelfGames.value else { return nil }
            let shelf = SearchDiscoveryFilterParity.shelfGames(rows)
            guard !shelf.isEmpty else { return nil }
            let selection = SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag).selection
            if selection == nil {
                let featured = TemplateShelfArt.featuredGameTitles.compactMap { title in
                    shelf.first { $0.title.trimmingCharacters(in: .whitespacesAndNewlines) == title }
                }
                if !featured.isEmpty {
                    let clamped = min(max(activeGameCarouselIndex, 0), featured.count - 1)
                    let item = featured[clamped]
                    return AmbientBackdropArtwork(
                        id: "game.featured.\(item.id)",
                        art: TemplateShelfArt.gameCover(item.title),
                        fallbackArt: Self.fallbackCoverArt(index: clamped),
                        imageSource: item.imgUrl
                    )
                }
            } else if let selection {
                let matched = SearchDiscoveryFilterParity.games(rows, matching: selection)
                if let first = matched.first ?? shelf.first {
                    return AmbientBackdropArtwork(
                        id: "game.filter.\(first.id)",
                        art: TemplateShelfArt.gameCover(first.title),
                        fallbackArt: Self.fallbackCoverArt(index: 0),
                        imageSource: first.imgUrl
                    )
                }
            }
            return nil
        }
    }

    /// Apple Games iOS 26 dynamic ambient top backdrop: full-bleed blurred artwork synced to the featured carousel,
    /// smoothly crossfading and melting cleanly into OLED `CYDS.Tone.bg`.
    /// vf 12-11: MP `.sh-glow` (top -400rpx, 1340rpx tall) is lit on the 主题 tab only (`onRailScroll` reads the
    /// featured topic's glow; the 玩法 tab sets none), so the 玩法 shelf keeps the flat page colour.
    @ViewBuilder private var ambientBackdrop: some View {
        if tab == .topics, let active = activeAmbientArtwork {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: VFTP.rpx(940))
                .overlay {
                    DiscoveryShelfHeaderImage(
                        art: active.art,
                        fallbackArt: active.fallbackArt,
                        imageSource: active.imageSource
                    )
                    .id(active.id)
                    .scaleEffect(1.18)
                    .blur(radius: 54)
                    .saturation(1.35)
                    .opacity(reduceTransparency ? 0.24 : 0.5)
                    .transition(.opacity)
                }
                .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: Color.black.opacity(0.86), location: 0.44),
                        .init(color: Color.black.opacity(0.32), location: 0.76),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: active.id)
        }
    }

    /// MP `featTopics` rail (shelf/index.wxml:21-36): landscape 622×368rpx cards, 20rpx apart, paging with the next card
    /// peeking, padding 24rpx 32rpx 8rpx; then the `.sh-dots` row (12rpx dots, the current one 32rpx wide).
    @ViewBuilder private func featuredTopicRail(_ rows: [DiscoveryTopicTemplate]) -> some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: VFTP.rpx(20)) {
                    ForEach(rows.indices, id: \.self) { index in
                        let item = rows[index]
                        Button { openTopic(item) } label: {
                            DiscoveryShelfFeatureTile(
                                art: TemplateShelfArt.topicCover(item.name),
                                fallbackArt: Self.fallbackCoverArt(index: index),
                                imageSource: item.imgUrl,
                                title: item.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: item.name),
                                meta: topicMeta(item),
                                eyebrow: topicType(item),
                                eyebrowTint: topicTint(item)
                            )
                        }
                        .buttonStyle(.cyPressable)
                        .allowsHitTesting(topics.canOpen(reader: reader))
                        .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
                        .accessibilityIdentifier("discovery.topic.featured.\(item.id)")
                    }
                }
                .scrollTargetLayout()
                .padding(.top, VFTP.rpx(24))
                .padding(.bottom, VFTP.rpx(8))
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: topicCarouselPosition)
            .safeAreaPadding(.horizontal, CYDS.Space.pageX)
            shelfPageDots(count: rows.count, active: activeTopicCarouselIndex)
        }
        .accessibilityIdentifier("discovery.featuredTopics")
    }

    /// The featured rails' scroll positions, kept in the existing carousel indices (they drive the glow and haptics).
    private var topicCarouselPosition: Binding<Int?> {
        Binding(get: { activeTopicCarouselIndex }, set: { next in
            if let next { activeTopicCarouselIndex = next }
        })
    }
    private var gameCarouselPosition: Binding<Int?> {
        Binding(get: { activeGameCarouselIndex }, set: { next in
            if let next { activeGameCarouselIndex = next }
        })
    }

    /// MP `.sh-dots` (padding-top 20rpx, 12rpx gap): grey .4 dots, the current one 32rpx wide in the text colour at .85.
    private func shelfPageDots(count: Int, active: Int) -> some View {
        HStack(spacing: VFTP.rpx(12)) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == active ? CYDS.Tone.text.opacity(0.85) : CYDS.Tone.text3.opacity(0.4))
                    .frame(width: VFTP.rpx(index == active ? 32 : 12), height: VFTP.rpx(12))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, VFTP.rpx(20))
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: active)
        .accessibilityHidden(true)
    }

    /// MP `lc__type--city` / `--free` and `tb--city` / `--free`: the type hue (lilac / mint in the prototype; the
    /// closest status hues here, info for 城市定向 and success for 自由探索).
    private func topicTint(_ item: DiscoveryTopicTemplate) -> Color {
        TemplateShelfCardCopy.topicIsCity(item.productType) ? CYColor.infoText : CYColor.successText
    }

    private enum TopicShelfRail { case rows, covers }

    /// `shelfKey` names a secondary shelf: its rows get `discovery.topic.<shelfKey>.<id>` so the main row id stays unique.
    /// `.rows` is MP `全部主题` (columns of up to 3). `.covers` is a named shelf of horizontal cover cards.
    /// MP `.sh-rail__in`: 20rpx between columns / cards, padding 24rpx 32rpx 8rpx under the `.sh5` heading.
    @ViewBuilder private func topicSection(_ title: LocalizedStringKey, rows: [DiscoveryTopicTemplate], rail: TopicShelfRail, shelfKey: String? = nil) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionHeading(title)
                ScrollView(.horizontal, showsIndicators: false) {
                    switch rail {
                    case .rows:
                        HStack(alignment: .top, spacing: VFTP.rpx(20)) {
                            ForEach(Array(Self.columns(rows).enumerated()), id: \.offset) { _, column in
                                VStack(alignment: .leading, spacing: 0) {
                                    ForEach(Array(column.enumerated()), id: \.element.id) { index, item in
                                        topicRowCard(item, index: index, shelfKey: shelfKey, isLast: index == column.count - 1)
                                    }
                                }
                                .frame(width: VFTP.rpx(622), alignment: .leading)
                            }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, VFTP.rpx(24))
                        .padding(.bottom, VFTP.rpx(8))
                    case .covers:
                        HStack(alignment: .top, spacing: VFTP.rpx(20)) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                                topicCoverCard(item, index: index, shelfKey: shelfKey)
                            }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, VFTP.rpx(24))
                        .padding(.bottom, VFTP.rpx(8))
                    }
                }
            }
        }
    }

    /// MP `applyTopicCat` page: the `.ch9` heading, then one `.tci` card per matching template (32rpx apart).
    @ViewBuilder private func topicCategoryPage(title: String, systemImage: String?, rows: [DiscoveryTopicTemplate], prop: Image? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            categoryHeading(title: title, systemImage: systemImage, prop: prop)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                Button { openTopic(item) } label: {
                    topicCategoryRow(item, index: index)
                }
                .buttonStyle(.cyPressable)
                .allowsHitTesting(topics.canOpen(reader: reader))
                .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
                .accessibilityIdentifier("discovery.topic.\(item.id)")
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, VFTP.rpx(32))
            }
        }
        .accessibilityIdentifier("discovery.shelf.category")
    }

    /// MP `.r5`: 208×128rpx cover (radius 24rpx), 24rpx gap, 14rpx above and below; name 29rpx 600, subtitle 25rpx and
    /// the type badge + meta line 22rpx in white .45; a hairline under the text except on the column's last row.
    private func topicRowCard(_ item: DiscoveryTopicTemplate, index: Int, shelfKey: String?, isLast: Bool = false) -> some View {
        Button { openTopic(item) } label: {
            HStack(alignment: .center, spacing: VFTP.rpx(24)) {
                topicThumb(item, index: index, width: VFTP.rpx(208), height: VFTP.rpx(128), radius: VFTP.rpx(24))
                    .padding(.vertical, VFTP.rpx(14))
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if item.name.isEmpty { Text("discovery.untitledTopic") } else { Text(verbatim: item.name) }
                    }
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                    let subtitle = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !subtitle.isEmpty {
                        Text(verbatim: subtitle)
                            .cyText(.meta)
                            .foregroundStyle(Self.shelfFg3)
                            .lineLimit(1)
                            .padding(.top, VFTP.rpx(4))
                    }
                    HStack(spacing: VFTP.rpx(12)) {
                        topicTypeBadge(item)
                        let meta = topicMeta(item)
                        if !meta.isEmpty {
                            Text(verbatim: meta)
                                .cyText(.caption)
                                .foregroundStyle(Self.shelfFg3)
                                .lineLimit(1)
                        }
                    }
                    .padding(.top, VFTP.rpx(8))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, VFTP.rpx(14))
                .overlay(alignment: .bottom) {
                    if !isLast { Divider() }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .allowsHitTesting(topics.canOpen(reader: reader))
        .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
        .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(item.id)" } ?? "discovery.topic.\(item.id)")
    }

    /// MP `.tb--city` / `.tb--free`: 21rpx 700 type word on its own soft tint, padding 4rpx 12rpx, radius 10rpx.
    private func topicTypeBadge(_ item: DiscoveryTopicTemplate) -> some View {
        let tint = topicTint(item)
        return Text(verbatim: topicType(item))
            .cyText(.micro, weight: .bold)
            .foregroundStyle(tint)
            .padding(.horizontal, VFTP.rpx(12))
            .padding(.vertical, VFTP.rpx(4))
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: VFTP.rpx(10), style: .continuous))
    }

    /// MP `.mc`: a 424rpx column — 424×238rpx cover (radius 28rpx), name 28rpx 600 16rpx below, meta 23rpx white .45.
    private func topicCoverCard(_ item: DiscoveryTopicTemplate, index: Int, shelfKey: String?) -> some View {
        Button { openTopic(item) } label: {
            VStack(alignment: .leading, spacing: 0) {
                topicThumb(item, index: index, width: VFTP.rpx(424), height: VFTP.rpx(238), radius: VFTP.rpx(28))
                Group { if item.name.isEmpty { Text("discovery.untitledTopic") } else { Text(verbatim: item.name) } }
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .padding(.top, VFTP.rpx(16))
                let meta = topicMeta(item)
                if !meta.isEmpty {
                    Text(verbatim: meta)
                        .cyText(.caption)
                        .foregroundStyle(Self.shelfFg3)
                        .lineLimit(2)
                        .padding(.top, VFTP.rpx(4))
                }
            }
            .frame(width: VFTP.rpx(424), alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .allowsHitTesting(topics.canOpen(reader: reader))
        .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
        .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(item.id)" } ?? "discovery.topic.\(item.id)")
    }

    /// MP `.tci`: a full-width 386rpx cover (radius 32rpx), then padding 20rpx 4rpx 28rpx — 「type · meta」 23rpx 600 in
    /// the type hue, name 36rpx 700, subtitle 26rpx white .55, description 26rpx white .45 (3 lines) — over a hairline.
    private func topicCategoryRow(_ item: DiscoveryTopicTemplate, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            DiscoveryShelfHeaderImage(art: TemplateShelfArt.topicCover(item.name), fallbackArt: Self.fallbackCoverArt(index: index), imageSource: item.imgUrl)
                .frame(maxWidth: .infinity)
                .frame(height: VFTP.rpx(386))
                .background(CYDS.Tone.card)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: [topicType(item), topicMeta(item)].filter { !$0.isEmpty }.joined(separator: " · "))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(topicTint(item))
                    .lineLimit(2)
                Group { if item.name.isEmpty { Text("discovery.untitledTopic") } else { Text(verbatim: item.name) } }
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .padding(.top, VFTP.rpx(6))
                let subtitle = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(.bodyCompact)
                        .foregroundStyle(Self.shelfFg2)
                        .lineLimit(2)
                        .padding(.top, VFTP.rpx(4))
                }
                let desc = item.description.trimmingCharacters(in: .whitespacesAndNewlines)
                if !desc.isEmpty {
                    Text(verbatim: desc)
                        .cyText(.bodyCompact)
                        .foregroundStyle(Self.shelfFg3)
                        .lineLimit(3)
                        .padding(.top, VFTP.rpx(12))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, VFTP.rpx(4))
            .padding(.top, VFTP.rpx(20))
            .padding(.bottom, VFTP.rpx(28))
            .overlay(alignment: .bottom) { Divider() }
        }
        .contentShape(Rectangle())
    }

    private func topicThumb(_ item: DiscoveryTopicTemplate, index: Int, width: CGFloat, height: CGFloat, radius: CGFloat = CYDS.Radius.inner) -> some View {
        DiscoveryShelfHeaderImage(art: TemplateShelfArt.topicCover(item.name), fallbackArt: Self.fallbackCoverArt(index: index), imageSource: item.imgUrl)
            .frame(width: width, height: height)
            .background(CYDS.Tone.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }

    private static func columns<T>(_ items: [T], size: Int = 3) -> [[T]] {
        stride(from: 0, to: items.count, by: size).map { start in
            Array(items[start..<min(start + size, items.count)])
        }
    }

    /// MP `.sh5`: 38rpx 700 shelf title with the grey 34rpx `chev.svg`, padding 44rpx 32rpx 0.
    private func sectionHeading(_ title: LocalizedStringKey, verbatimTitle: String? = nil) -> some View {
        HStack(spacing: VFTP.rpx(4)) {
            Group {
                if let shownTitle = verbatimTitle {
                    Text(verbatim: shownTitle)
                } else {
                    Text(title)
                }
            }
            .cyText(.sectionTitle)
            .foregroundStyle(CYDS.Tone.text)
            MPAsset.FeatureIcon.chev
                .resizable()
                .scaledToFit()
                .frame(width: VFTP.rpx(34), height: VFTP.rpx(34))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, VFTP.rpx(44))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// MP `featGames` rail (shelf/index.wxml:49-78): App Store game cards 636rpx wide, 20rpx apart, paging; no dots.
    @ViewBuilder private func featuredGameRail(_ rows: [DiscoveryPlayTemplate]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: VFTP.rpx(20)) {
                ForEach(rows.indices, id: \.self) { index in
                    let item = rows[index]
                    NavigationLink {
                        DiscoveryTemplateDetailView(id: item.id, reader: reader, authoringFactory: TemplateTabPolicy.refusal(for: .configure, previewOnly: false, scope: templateTabScope) == nil ? authoringFactory : nil, authoringRevision: authoringRevision, imageReader: imageReader, authoringCompletion: authoringCompletion)
                    } label: {
                        DiscoveryShelfFeaturedGameTile(item: item, fallbackArt: Self.fallbackCoverArt(index: index))
                    }
                    .buttonStyle(.cyPressable)
                    .pageTemplateGroupedCard(label: gameCardLabel(item), traits: .isButton)
                    .accessibilityIdentifier("discovery.play.featured.\(item.id)")
                }
            }
            .scrollTargetLayout()
            .padding(.top, VFTP.rpx(24))
            .padding(.bottom, VFTP.rpx(8))
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: gameCarouselPosition)
        .safeAreaPadding(.horizontal, CYDS.Space.pageX)
        .accessibilityIdentifier("discovery.featuredGames")
    }

    /// MP game shelves (`.col3--g`): a rail of 580rpx columns 24rpx apart, each column up to 3 `.r16` rows.
    @ViewBuilder private func gameSection(_ title: LocalizedStringKey, rows: [DiscoveryPlayTemplate], shelfKey: String) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionHeading(title)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: VFTP.rpx(24)) {
                        ForEach(Array(Self.columns(rows).enumerated()), id: \.offset) { _, column in
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(column) { item in
                                    gameRow(item, shelfKey: shelfKey)
                                }
                            }
                            .frame(width: VFTP.rpx(580), alignment: .leading)
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, VFTP.rpx(24))
                    .padding(.bottom, VFTP.rpx(8))
                }
            }
        }
    }

    /// MP `.gg`: two square-tile columns, 36rpx between rows and 24rpx between columns, padding 28rpx 32rpx 0.
    @ViewBuilder private func gameCategoryPage(title: String, systemImage: String?, rows: [DiscoveryPlayTemplate], prop: Image? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            categoryHeading(title: title, systemImage: systemImage, prop: prop)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: VFTP.rpx(24)), GridItem(.flexible())], alignment: .leading, spacing: VFTP.rpx(36)) {
                ForEach(rows) { item in
                    gameCategoryCell(item)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, VFTP.rpx(28))
        }
        .accessibilityIdentifier("discovery.shelf.category")
    }

    /// MP `.r16`: 120rpx prop on a soft radial disc, 24rpx gap, 14rpx above and below; name 30rpx 500, short 26rpx white .55.
    private func gameRow(_ item: DiscoveryPlayTemplate, shelfKey: String) -> some View {
        NavigationLink {
            gameDetail(item)
        } label: {
            HStack(spacing: VFTP.rpx(24)) {
                gameMark(item, side: VFTP.rpx(120))
                VStack(alignment: .leading, spacing: VFTP.rpx(4)) {
                    Group { if item.title.isEmpty { Text("discovery.untitledPlay") } else { Text(verbatim: item.title) } }
                        .cyText(.bodyCompact, weight: .medium)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    if let short = gameShort(item) {
                        Text(verbatim: short)
                            .cyText(.bodyCompact)
                            .foregroundStyle(Self.shelfFg2)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, VFTP.rpx(14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .pageTemplateGroupedCard(label: gameCardLabel(item), traits: .isButton)
        .accessibilityIdentifier("discovery.play.\(shelfKey).\(item.id)")
    }

    /// MP `.gg__it`: a square tile (radius 28rpx, card fill) holding the cover for featured plays or the prop at 62%,
    /// then the name 30rpx 600 16rpx below and the short line 25rpx white .55 (2 lines).
    private func gameCategoryCell(_ item: DiscoveryPlayTemplate) -> some View {
        NavigationLink {
            gameDetail(item)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if TemplateShelfCardCopy.featuredBlurb(item.title) != nil {
                            DiscoveryShelfHeaderImage(art: TemplateShelfArt.gameCover(item.title), fallbackArt: Self.fallbackCoverArt(index: 0), imageSource: item.imgUrl)
                        } else if let prop = TemplateShelfArt.gameProp(item.title) {
                            prop.resizable().scaledToFit().scaleEffect(0.62)
                        } else {
                            Image(systemName: "sparkles").cyText(.sectionTitle).foregroundStyle(Self.shelfFg2)
                        }
                    }
                    .background(CYDS.Tone.card)
                    .clipShape(RoundedRectangle(cornerRadius: VFTP.rpx(28), style: .continuous))
                    .accessibilityHidden(true)
                Group { if item.title.isEmpty { Text("discovery.untitledPlay") } else { Text(verbatim: item.title) } }
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .padding(.top, VFTP.rpx(16))
                if let short = gameShort(item) {
                    Text(verbatim: short)
                        .cyText(.meta)
                        .foregroundStyle(Self.shelfFg2)
                        .lineLimit(2)
                        .padding(.top, VFTP.rpx(4))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .pageTemplateGroupedCard(label: gameCardLabel(item), traits: .isButton)
        .accessibilityIdentifier("discovery.play.\(item.id)")
    }

    private func gameDetail(_ item: DiscoveryPlayTemplate) -> some View {
        DiscoveryTemplateDetailView(id: item.id, reader: reader, authoringFactory: TemplateTabPolicy.refusal(for: .configure, previewOnly: false, scope: templateTabScope) == nil ? authoringFactory : nil, authoringRevision: authoringRevision, imageReader: imageReader, authoringCompletion: authoringCompletion)
    }

    /// MP `.r16__ic`: the prop inset 8rpx in a round soft radial disc (white .12 → clear).
    private func gameMark(_ item: DiscoveryPlayTemplate, side: CGFloat = 36) -> some View {
        Group {
            if let prop = TemplateShelfArt.gameProp(item.title) {
                prop.resizable().scaledToFit()
            } else {
                Image(systemName: "sparkles").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(VFTP.rpx(8))
        .frame(width: side, height: side)
        .background(RadialGradient(colors: [CYDS.Tone.text.opacity(0.12), CYDS.Tone.text.opacity(0)], center: .center, startRadius: 0, endRadius: side / 2), in: Circle())
        .accessibilityHidden(true)
    }

    private func gameShort(_ item: DiscoveryPlayTemplate) -> String? {
        if let short = TemplateShelfCardCopy.short(item.title) {
            let text = locale.pick(short.zh, short.en)
            if !text.isEmpty { return text }
        }
        let desc = item.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return desc.isEmpty ? nil : desc
    }

    /// MP `.ch9`: the category prop at 128rpx on a soft radial disc, 24rpx gap, 44rpx 700 title; padding 32rpx 32rpx 12rpx.
    private func categoryHeading(title: String, systemImage: String?, prop: Image? = nil) -> some View {
        HStack(spacing: VFTP.rpx(24)) {
            if let prop {
                prop.resizable().scaledToFit()
                    .padding(VFTP.rpx(12))
                    .frame(width: VFTP.rpx(128), height: VFTP.rpx(128))
                    .background(RadialGradient(colors: [CYDS.Tone.text.opacity(0.14), CYDS.Tone.text.opacity(0)], center: .center, startRadius: 0, endRadius: VFTP.rpx(64)), in: Circle())
                    .accessibilityHidden(true)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: VFTP.rpx(128), height: VFTP.rpx(128))
                    .accessibilityHidden(true)
            }
            Text(verbatim: title)
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, VFTP.rpx(32))
        .padding(.bottom, VFTP.rpx(12))
        .accessibilityAddTraits(.isHeader)
    }
    /// R7-PC-A2-5: the generic failure names the shelf (MP `主题模板加载失败` / `玩法模板加载失败`).
    private func shelfIssue(_ error: Error, failedTitle: LocalizedStringKey = "discovery.loadFailed", retry: @escaping () -> Void) -> some View {
        let reason = error as? DiscoveryTemplateUnavailable
        let unauthorized = (error as? APIError) == .unauthorized
        let offline = reason == .offline || (error as? URLError)?.code == .notConnectedToInternet
        let title: LocalizedStringKey
        let detail: LocalizedStringKey?
        if unauthorized {
            title = "discovery.signInRequired"
            detail = "discovery.signInHint"
        } else if reason == .notFound || reason == .deleted {
            title = "discovery.templateMissing"
            detail = "discovery.templateMissingHint"
        } else if reason == .underReview {
            title = "discovery.templateReview"
            detail = "discovery.templateReviewHint"
        } else if reason == .offline {
            title = "discovery.templateOffline"
            detail = "discovery.templateOfflineHint"
        } else {
            title = failedTitle
            detail = nil
        }
        let canRetry = !unauthorized && (reason?.retryable ?? true)
        return ContentUnavailableView {
            Label(title, systemImage: offline ? "wifi.slash" : "exclamationmark.triangle")
        } description: {
            if let detail { Text(detail) }
        } actions: { CYStateActions {
            if canRetry {
                Button("action.retry", action: retry)
                    .accessibilityIdentifier("discovery.retry")
            }
        } }
    }

    private func topicCardLabel(_ item: DiscoveryTopicTemplate) -> Text {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: name)
        let subtitle = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if subtitle.isEmpty { return title }
        return title + Text(verbatim: ", ") + Text(verbatim: subtitle)
    }

    private func gameCardLabel(_ item: DiscoveryPlayTemplate) -> Text {
        let name = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = name.isEmpty ? Text("discovery.untitledPlay") : Text(verbatim: name)
        let short = TemplateShelfCardCopy.short(item.title).map { locale.pick($0.zh, $0.en) }
        let detail = short ?? item.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if detail.isEmpty { return title }
        return title + Text(verbatim: ", ") + Text(verbatim: detail)
    }

    /// MP shelf `decorateTopic` typeName (城市定向 / 自由探索).
    private func topicType(_ item: DiscoveryTopicTemplate) -> String {
        let pair = TemplateShelfCardCopy.topicType(item.productType)
        return locale.pick(pair.zh, pair.en)
    }
    /// MP shelf `decorateTopic` meta; 实验模板 only on the merchant (light) shelf.
    private func topicMeta(_ item: DiscoveryTopicTemplate) -> String {
        let pair = TemplateShelfCardCopy.topicMeta(item, merchantShelf: !isPlayerShelf)
        return locale.pick(pair.zh, pair.en)
    }

    private func loadTopics() async {
        await topics.load(reader: reader, visit: topics.visit)
    }

    private func shelfTag(_ tags: DiscoveryShelfTagSet, key: String) -> DiscoveryShelfTag? {
        tags.row.first { $0.key == key } ?? tags.groups.flatMap(\.tags).first { $0.key == key }
    }

    /// MP shelf tags (`.sh-tags`, padding 20rpx 32rpx 16rpx, 12rpx gap): 全部, then the row of tags with their 3D props,
    /// then 全部分类 in white .55. A tag opens the category page.
    @ViewBuilder private func shelfChipRow(_ tags: DiscoveryShelfTagSet, field: String, select: @escaping (String?) -> Void) -> some View {
        let featuredLabel = appLocalized("homeFeed.chip.all", locale: locale)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: VFTP.rpx(12)) {
                DiscoveryShelfTagChip(title: featuredLabel, prop: nil, isSelected: tags.selection == nil) {
                    select(nil)
                }
                .accessibilityIdentifier("\(field).all")

                ForEach(tags.row) { tag in
                    let name = locale.pick(tag.zh, tag.en)
                    DiscoveryShelfTagChip(title: name, prop: Self.tagProp(tag.key), isSelected: tags.selection == tag.key) {
                        select(tag.key)
                    }
                    .accessibilityIdentifier("\(field).\(tag.key)")
                }

                DiscoveryShelfTagChip(title: appLocalized("homeFeed.allCategories", locale: locale), prop: nil, isSelected: false, muted: true) {
                    showsAllTags = true
                }
                .accessibilityIdentifier("\(field).allCategories")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, VFTP.rpx(20))
            .padding(.bottom, VFTP.rpx(16))
        }
        .accessibilityIdentifier(field)
    }

    /// MP shelf/art.js TOPIC_TAG_GROUPS / GAME_TAG_GROUPS `icon`: the bundled 3D prop for a tag key (`art/props/*.png`).
    fileprivate static func tagProp(_ key: String) -> Image? {
        switch key {
        case "explore", "city": return MPAsset.FeatureIcon.catCity
        case "story": return MPAsset.FeatureIcon.tagStory
        case "survival": return MPAsset.FeatureIcon.tagFirstaid
        case "puzzle", "riddle": return MPAsset.FeatureIcon.tagPuzzle
        case "versus": return MPAsset.BadgeMedal.tagTrophy
        case "life": return MPAsset.FeatureIcon.catLife
        case "scifi": return MPAsset.FeatureIcon.catScifi
        case "nostalgia": return MPAsset.FeatureIcon.tagLamp
        case "calm": return MPAsset.FeatureIcon.catIndoor
        case "solo", "p1": return MPAsset.FeatureIcon.catSolo
        case "date": return MPAsset.FeatureIcon.tagBalloon
        case "newcomer": return MPAsset.FeatureIcon.tagSuitcase
        case "local": return MPAsset.FeatureIcon.tagLocal
        case "t1h": return MPAsset.FeatureIcon.tagClock1
        case "t2h": return MPAsset.FeatureIcon.catQuick
        case "halfday": return MPAsset.FeatureIcon.tagClocktower
        case "multiday": return MPAsset.FeatureIcon.tagTent
        case "promo": return MPAsset.FeatureIcon.tagPromo
        case "plugin": return MPAsset.FeatureIcon.tagMap
        case "icebreak": return MPAsset.FeatureIcon.tagIcebreak
        case "teambuild": return MPAsset.FeatureIcon.tagTeambuild
        case "quiz": return MPAsset.FeatureIcon.tagQuiz
        case "blind": return MPAsset.FeatureIcon.tagBlind
        case "photo": return MPAsset.FeatureIcon.tagPhoto
        case "relay": return MPAsset.FeatureIcon.tagRelay
        case "roleplay": return MPAsset.FeatureIcon.tagRoleplay
        case "collect": return MPAsset.FeatureIcon.tagCollect
        case "silent": return MPAsset.FeatureIcon.tagSilent
        case "sport": return MPAsset.FeatureIcon.tagBall
        case "taste": return MPAsset.FeatureIcon.tagTaste
        case "music": return MPAsset.FeatureIcon.tagMusic
        case "fashion": return MPAsset.FeatureIcon.tagFashion
        case "cafe": return MPAsset.FeatureIcon.tagCafe
        case "dining": return MPAsset.FeatureIcon.tagDining
        case "bar": return MPAsset.FeatureIcon.tagBar
        case "store": return MPAsset.FeatureIcon.tagVending
        case "retail": return MPAsset.FeatureIcon.tagRack
        case "books": return MPAsset.FeatureIcon.tagBooks
        case "street": return MPAsset.FeatureIcon.tagPin
        case "p2": return MPAsset.FeatureIcon.catMulti
        case "p3": return MPAsset.FeatureIcon.tagP3
        case "quick": return MPAsset.FeatureIcon.tagQuick
        case "night": return MPAsset.FeatureIcon.tagNight
        case "daily": return MPAsset.FeatureIcon.tagDaily
        case "shop": return MPAsset.FeatureIcon.catShop
        case "team": return MPAsset.FeatureIcon.catTeam
        default: return nil
        }
    }

    private static func chipIcon(for key: String) -> String {
        switch key {
        case "scifi", "mystery", "suspense": return "sparkles"
        case "nostalgia", "city", "history", "culture": return "building.2"
        case "solo": return "person"
        case "team", "group": return "person.3"
        case "shop", "store", "coffee", "food": return "storefront"
        case "light", "walk", "outdoor": return "figure.walk"
        case "photo", "camera": return "camera"
        case "puzzle", "hardcore": return "puzzlepiece"
        default: return "tag"
        }
    }

    private func loadShelfGames() async {
        await shelfGames.load { try await reader.discoveryPlayTemplates(keyword: "", packType: .single) }
    }
    private func reloadCurrent() async {
        if tab == .topics { await loadTopics() } else { await loadShelfGames() }
    }
}

/// Session shelves adopt a topic template into the professional editor. Fixture readers are not sessions, so they stay as they are.
@MainActor private struct SessionShelfTopicEditor: ViewModifier {
    let reader: any DiscoveryReading
    func body(content: Content) -> some View {
        if let session = reader as? AppSession {
            content.environment(\.topicEditorDestination, PublishTabRootView.topicEditorDestination(session: session))
        } else {
            content
        }
    }
}

/// Inline 模板 title when pushed or sheet-hosted; the large 发布 root title when the shelf is the tab root.
private struct DiscoveryTemplateShelfTitle: ViewModifier {
    let isTabRoot: Bool
    func body(content: Content) -> some View {
        if isTabRoot {
            content.cyRootHeader(.publish)
        } else {
            content.cyLargePageTitle("discovery.templateTab.title")
        }
    }
}

/// Fixtures have no session reader. The same search page still opens, and an unconfigured session does not post.
@MainActor private struct TemplateShelfSearchWithoutSession: View {
    @StateObject private var session = AppSession(composition: AppCompositionRoot(deployment: .unconfigured))
    var body: some View {
        SessionGlobalSearchView().environmentObject(session)
    }
}

/// `全部分类` sheet from the template shelf (MP shelf `cy-sheet` 全部分类, `.at`): per group a 22rpx 600 header in the
/// secondary text, then that group's tags as the same wrapping chips (16rpx between lines, 12rpx between chips) on
/// the raised fill, the chosen one inverted. A layered sheet with the grabber; drag down or pick a tag to close. Tags
/// with no matches are already omitted.
@MainActor private struct DiscoveryShelfCategorySheet: View {
    let groups: [DiscoveryShelfTagGroup]
    let selected: String?
    let choose: (String?) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let allCategories = appLocalized("homeFeed.allCategories", locale: locale)
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DiscoveryShelfTagFlow(spacing: VFTP.rpx(12), lineSpacing: VFTP.rpx(16)) {
                        DiscoveryShelfTagChip(title: appLocalized("homeFeed.chip.all", locale: locale), prop: nil,
                                              isSelected: selected == nil, onSheet: true) { choose(nil) }
                            .accessibilityHint(Text(verbatim: allCategories))
                            .accessibilityIdentifier("discovery.allCategories.all")
                    }
                    .padding(.top, VFTP.rpx(20))
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: locale.pick(group.zh, group.en))
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(.bottom, VFTP.rpx(16))
                                .accessibilityAddTraits(.isHeader)
                            DiscoveryShelfTagFlow(spacing: VFTP.rpx(12), lineSpacing: VFTP.rpx(16)) {
                                ForEach(group.tags) { tag in
                                    DiscoveryShelfTagChip(title: locale.pick(tag.zh, tag.en),
                                                          prop: DiscoveryTemplateBrowserView.tagProp(tag.key),
                                                          isSelected: selected == tag.key, onSheet: true) { choose(tag.key) }
                                        .accessibilityHint(Text(verbatim: locale.pick(group.zh, group.en)))
                                        .accessibilityIdentifier("discovery.allCategories.\(tag.key)")
                                }
                            }
                        }
                        .padding(.top, VFTP.rpx(20))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, VFTP.rpx(8))
                .padding(.bottom, VFTP.rpx(24))
            }
            .cyLiquidCanvas()
            .navigationTitle(Text(verbatim: allCategories))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// MP shelf `.tg`: a 60rpx chip (radius 30rpx, 26rpx sides) in 26rpx 500 text at .92 on the white .08 fill, its 52rpx 3D
/// prop overhanging 8rpx above and below with 36rpx before the word; chosen = inverted (white fill, near-black 600
/// text). `muted` is 全部分类 (white .55). On the 全部分类 sheet (`.at .tg`) the idle fill is the raised card colour.
@MainActor private struct DiscoveryShelfTagChip: View {
    let title: String
    let prop: Image?
    let isSelected: Bool
    var muted: Bool = false
    var onSheet: Bool = false
    let action: () -> Void

    var body: some View {
        let idleFill = onSheet ? CYDS.Tone.raised : DiscoveryTemplateBrowserView.shelfFill
        let idleText = muted ? DiscoveryTemplateBrowserView.shelfFg2 : CYDS.Tone.text
        return Button(action: action) {
            HStack(spacing: VFTP.rpx(36)) {
                if let prop {
                    prop.resizable().scaledToFit()
                        .frame(width: VFTP.rpx(52), height: VFTP.rpx(52))
                        .padding(.vertical, -VFTP.rpx(8))
                        .accessibilityHidden(true)
                }
                Text(verbatim: title)
                    .cyText(.label, weight: isSelected ? .semibold : .medium)
                    .foregroundStyle(isSelected ? CYDS.Tone.onAccent : idleText)
                    .opacity(isSelected || onSheet ? 1 : 0.92)
            }
            .padding(.leading, VFTP.rpx(prop == nil ? 26 : 10))
            .padding(.trailing, VFTP.rpx(26))
            .frame(minHeight: VFTP.rpx(60))
            .background(isSelected ? CYDS.Tone.accent : idleFill, in: RoundedRectangle(cornerRadius: VFTP.rpx(30), style: .continuous))
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Wrapping row for the 全部分类 sheet's chips (MP `.at__tags`: flex-wrap, `gap: 16rpx 12rpx`).
private struct DiscoveryShelfTagFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0 && x + size.width > width {
                x = 0
                y += row + lineSpacing
                row = 0
            }
            x += size.width + spacing
            row = max(row, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + lineSpacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}


/// MP shelf `.lc` featured topic card: landscape 622×368rpx, radius 40rpx, the cover full bleed; the caption sits on
/// the bottom scrim (padding 88rpx 28rpx 24rpx): type word 22rpx 600 in its hue, name 36rpx 700 white, meta 24rpx
/// white .75. The card grows taller rather than clipping at large text sizes.
private struct DiscoveryShelfFeatureTile: View {
    let art: Image?
    let fallbackArt: Image
    let imageSource: String?
    let title: Text
    var meta: String?
    /// MP `lc__type`: the topic type word (`自由探索` / `城市定向`).
    var eyebrow: String? = nil
    /// MP `lc__type--city` / `--free` hue.
    var eyebrowTint: Color = CYDS.Tone.onMedia

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous)
        let photo = DiscoveryShelfHeaderImage(art: art, fallbackArt: fallbackArt, imageSource: imageSource)
        VStack(alignment: .leading, spacing: VFTP.rpx(4)) {
            Spacer(minLength: 0)
            if let eyebrow, !eyebrow.isEmpty {
                Text(verbatim: eyebrow)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(eyebrowTint)
            }
            title
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(2)
            if let meta, !meta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: meta)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.75))
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, VFTP.rpx(28))
        .padding(.top, VFTP.rpx(88))
        .padding(.bottom, VFTP.rpx(24))
        .frame(width: VFTP.rpx(622), alignment: .bottomLeading)
        .frame(minHeight: VFTP.rpx(368), alignment: .bottomLeading)
        .background {
            photo
                .overlay { CYProgressiveCardBlur(start: 0.44, scrimOpacity: 0.78, darkScrim: true) { photo } }
        }
        .background(CYDS.Tone.card)
        .clipShape(shape)
        .contentShape(shape)
    }
}

/// One plain header image: the matched MP asset first, else the server cover over bundled fallback art (never a grey placeholder).
private struct DiscoveryShelfHeaderImage: View {
    let art: Image?
    let fallbackArt: Image
    let imageSource: String?
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            (art ?? fallbackArt)
                .resizable()
                .scaledToFill()
            if art == nil, let url = QuestifyCardArtwork.safeURL(imageSource) {
                CYAsyncImage(url: url, transaction: Transaction(animation: reduceMotion ? nil : QuestifyMotion.content)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill().transition(.opacity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }
}

@MainActor private struct PublicTemplateCatalogSelection {
    let id = UUID()
    let identity: String
    let coordinator: PublicTopicTemplateCoordinator
    let templateID: Int
}

/// One visible catalog visit owns accepted rows and any deferred unauthorized effect.
/// Hiding cancels acceptance, not the rows that still anchor a navigation transition.
@MainActor final class PublicTemplateCatalogVisitOwner: ObservableObject {
    @Published private(set) var value: [DiscoveryTopicTemplate]?
    @Published private(set) var error: Error?
    @Published private(set) var isLoading = false
    private(set) var visit = UUID()
    private(set) var visible = false
    private var covered = false
    private var readerID: ObjectIdentifier?
    private var identity: String?
    private var operation: UUID?

    @discardableResult func synchronize(reader: any DiscoveryReading) -> Bool {
        let next = reader.discoveryPresentationIdentity
        guard readerID != ObjectIdentifier(reader) || identity != next else { return false }
        cancelPending(); visit = UUID(); value = nil; error = nil; covered = false
        readerID = ObjectIdentifier(reader); identity = next
        return true
    }
    func appear(reader: any DiscoveryReading) -> UUID? {
        let changed = synchronize(reader: reader)
        guard !visible || changed else { return nil }
        visible = true; visit = UUID(); return visit
    }
    func disappear() { visible = false; visit = UUID(); cancelPending() }
    func cover() { covered = true; visit = UUID(); cancelPending() }
    func uncover() { covered = false; visit = UUID(); cancelPending() }
    func cancelPending() { visit = UUID(); operation = nil; isLoading = false }
    func canOpen(reader: any DiscoveryReading) -> Bool {
        visible && !covered && !isLoading && error == nil && value != nil && matches(reader)
    }
    private func matches(_ reader: any DiscoveryReading) -> Bool {
        readerID == ObjectIdentifier(reader) && identity == reader.discoveryPresentationIdentity && reader.isConfigured
    }
    func load(reader: any DiscoveryReading, visit expectedVisit: UUID) async {
        guard visible, !covered, visit == expectedVisit, matches(reader), operation == nil else { return }
        let request = reader.publicTopicTemplateCatalogRequest(), run = UUID()
        operation = run; isLoading = true; error = nil
        func current() -> Bool {
            !Task.isCancelled && visible && !covered && visit == expectedVisit && operation == run && matches(reader)
        }
        defer { if operation == run { operation = nil; isLoading = false } }
        do {
            let rows = try await request.read()
            guard current() else { return }
            value = rows
        } catch is CancellationError { }
        catch {
            guard current() else { return }
            self.error = error
            if error as? APIError == .unauthorized { request.onUnauthorized() }
        }
    }
}

/// MP shelf `.ap` featured game card (636rpx wide): the group eyebrow 24rpx 600 in the group hue, the two-line 40rpx
/// blurb (lead sentence in white, the rest white .55), then the 408rpx cover card (radius 32rpx) with the bottom
/// progressive blur and the `.ap__bar` (124rpx: 80rpx prop, name 28rpx 600, short 24rpx white .75, 使用 pill
/// 56rpx 28rpx 700 in link blue on a near-white fill).
private struct DiscoveryShelfFeaturedGameTile: View {
    let item: DiscoveryPlayTemplate
    let fallbackArt: Image
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VFTP.rpx(32), style: .continuous)
        let photo = DiscoveryShelfHeaderImage(art: TemplateShelfArt.gameCover(item.title), fallbackArt: fallbackArt, imageSource: item.imgUrl)
        let group = TemplateShelfCardCopy.group(item.title)
        VStack(alignment: .leading, spacing: 0) {
            if let group {
                Text(verbatim: locale.pick(group.name.zh, group.name.en))
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(Self.groupTint(group))
            }
            if let blurb = TemplateShelfCardCopy.featuredBlurb(item.title) {
                (Text(verbatim: locale.pick(blurb.lead.zh, blurb.lead.en)).foregroundStyle(CYDS.Tone.text)
                 + Text(verbatim: locale.pick(blurb.rest.zh, blurb.rest.en)).foregroundStyle(DiscoveryTemplateBrowserView.shelfFg2))
                    .cyText(.sectionTitle, weight: .regular)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2, reservesSpace: true)
                    .padding(.top, VFTP.rpx(4))
            }
            HStack(alignment: .center, spacing: VFTP.rpx(20)) {
                if let prop = TemplateShelfArt.gameProp(item.title) {
                    prop.resizable().scaledToFit()
                        .frame(width: VFTP.rpx(80), height: VFTP.rpx(80))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: VFTP.rpx(2)) {
                    DiscoveryTitle(text: item.title, fallback: "discovery.untitledPlay")
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    if let short = TemplateShelfCardCopy.short(item.title) {
                        Text(verbatim: locale.pick(short.zh, short.en))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.onMedia.opacity(0.75))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    }
                }
                Spacer(minLength: 0)
                Text("discovery.shelf.use")
                    .cyText(.bodyCompact, weight: .bold)
                    .foregroundStyle(CYDS.Tone.link)
                    .padding(.horizontal, VFTP.rpx(36))
                    .frame(minHeight: VFTP.rpx(56))
                    .background(CYDS.Tone.onMedia.opacity(0.92), in: Capsule())
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, VFTP.rpx(24))
            .frame(minHeight: VFTP.rpx(124))
            .frame(maxWidth: .infinity, minHeight: VFTP.rpx(408), alignment: .bottomLeading)
            .background {
                photo
                    .overlay { CYProgressiveCardBlur(start: 0.54, scrimOpacity: 0.7, darkScrim: true) { photo } }
            }
            .background(CYDS.Tone.card)
            .clipShape(shape)
            .contentShape(shape)
            .padding(.top, VFTP.rpx(20))
        }
        .frame(width: VFTP.rpx(636), alignment: .leading)
    }

    /// MP art.js GROUPS colour: 到店互动 orange, 小队协作 blue, 城市探索 green (the system status hues).
    private static func groupTint(_ group: TemplateShelfCardCopy.Group) -> Color {
        switch group {
        case .shop: return CYDS.Tone.warning
        case .team: return CYDS.Tone.info
        case .city: return CYDS.Tone.success
        }
    }
}
