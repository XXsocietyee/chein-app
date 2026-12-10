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
    @State private var searchKeyword = ""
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
                ContentUnavailableView {
                    Label("discovery.unavailable", systemImage: "network.slash")
                        .accessibilityIdentifier("discovery.unavailable")
                } description: {
                    Text("auth.notConfigured")
                }
            } else {
                // mp-r3-publish / G11 / Apple Games iOS 26: dynamic ambient blurred backdrop synced to the top
                // featured square carousel, followed by L1 tabs, search, L2 icon-bearing chips, and 2-column 1:1 grid.
                ZStack(alignment: .top) {
                    ambientBackdrop
                    ScrollView {
                        VStack(alignment: .leading, spacing: CYDS.Space.section) {
                            merchantAccessBanner
                            shelfTopRow
                            templateSearchBar
                            if tab == .topics { topicShelf }
                            else { gameShelf }
                        }
                        .padding(.top, CYDS.Space.x2)
                        .padding(.bottom, isTabRoot ? CYDS.Size.tabBarClearance : CYDS.Space.x6)
                    }
                    .refreshable { await reloadCurrent() }
                }
                .cyPageBackground()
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
            ToolbarItem(placement: .topBarTrailing) {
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
        }.cySheet(detents: [.large]) }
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

    /// MP `tpl-toprow`: L1 tabs (`主题` / `玩法`) and the search entry on the same row.
    private var shelfTopRow: some View {
        HStack(spacing: CYDS.Space.x3) {
            CYTextTabBar(
                [
                    CYTabBarItem(Shelf.topics, "discovery.topics"),
                    CYTabBarItem(Shelf.games, "discovery.games")
                ],
                selection: $tab
            )
            .accessibilityIdentifier("discovery.shelf")
            .pageTemplateReadingOrder(30)

            NavigationLink { templateShelfSearch.cyPushedChrome() } label: {
                CYGlassIconLabel(systemImage: "magnifyingglass")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlayerShelf ? Text("discovery.player.searchAll") : Text("discovery.searchAll"))
            .accessibilityIdentifier("discovery.globalSearch")
            .pageTemplateReadingOrder(35)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var trimmedSearchKeyword: String {
        searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// MP pages/template/index.js:300-331: in-page template search filtering both Topic & Game tabs.
    private var templateSearchBar: some View {
        HStack(spacing: CYDS.Space.x2) {
            CYFormSearchRow(
                prompt: Text(verbatim: locale.pick("搜索主题或玩法名称", "Search topics or games")),
                text: $searchKeyword,
                identifier: "discovery.template.search"
            )
            if !searchKeyword.isEmpty {
                Button {
                    CYHaptics.selection.play()
                    searchKeyword = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(CYDS.Tone.text3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: locale.pick("清除搜索", "Clear search")))
                .accessibilityIdentifier("discovery.template.search.clear")
            }
        }
        .padding(.horizontal, CYDS.Space.x3)
        .frame(minHeight: CYDS.Size.touch)
        .background(CYDS.Tone.card, in: Capsule())
        .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private func topicMatchesSearch(_ item: DiscoveryTopicTemplate, keyword: String) -> Bool {
        item.name.localizedCaseInsensitiveContains(keyword)
            || item.subtitle.localizedCaseInsensitiveContains(keyword)
            || item.description.localizedCaseInsensitiveContains(keyword)
    }

    private func gameMatchesSearch(_ item: DiscoveryPlayTemplate, keyword: String) -> Bool {
        if item.title.localizedCaseInsensitiveContains(keyword) { return true }
        if let desc = item.description, desc.localizedCaseInsensitiveContains(keyword) { return true }
        if let short = TemplateShelfCardCopy.short(item.title),
           short.zh.localizedCaseInsensitiveContains(keyword) || short.en.localizedCaseInsensitiveContains(keyword) {
            return true
        }
        return false
    }

    /// MP template/index.wxml topic block: L2 icon-bearing category chips (`推荐` first), featured progressive-blur
    /// hero banner, then clean dark card list below.
    @ViewBuilder private var topicShelf: some View {
        if let error = topics.error {
            CYGroupedSectionCard { shelfIssue(error, failedTitle: topicsFailedKey) { Task { await loadTopics() } } }
        }
        if topics.isLoading {
            DiscoveryTemplateSyncingRow(hasLoadedRows: topics.value != nil)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        if let rows = topics.value {
            let catalog = SearchDiscoveryFilterParity.visibleTopics(rows)
            if catalog.isEmpty {
                emptyTopics.padding(.horizontal, CYDS.Space.pageX)
            } else {
                let keyword = trimmedSearchKeyword
                let searchedCatalog = keyword.isEmpty ? catalog : catalog.filter { topicMatchesSearch($0, keyword: keyword) }
                let tags = SearchDiscoveryFilterParity.topicTags(in: catalog, selected: topicTag)
                shelfChipRow(SearchDiscoveryFilterParity.topicTags(in: rows, selected: topicTag), field: "shelf.topic") { topicTag = $0 }
                    .pageTemplateReadingOrder(20)
                if searchedCatalog.isEmpty {
                    ContentUnavailableView {
                        Label("discovery.noResults", systemImage: "magnifyingglass")
                    } description: {
                        Text(verbatim: locale.pick("换个名称试试，或清除搜索查看全部模板", "Try another keyword or clear search to view all templates"))
                    } actions: { CYStateActions {
                        Button(locale.pick("清除搜索", "Clear search")) {
                            CYHaptics.selection.play()
                            searchKeyword = ""
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("discovery.template.search.emptyClear")
                    } }
                    .padding(.horizontal, CYDS.Space.pageX)
                } else if let selection = tags.selection {
                    // cloud-1209 (MP shelf/index.js:327-337 `applyTopicCat`, index.wxml:80-92): a tag opens its category
                    // page in place of the shelves: the tag's name, then every matching topic as a full-width row.
                    let matched = SearchDiscoveryFilterParity.topics(searchedCatalog, matching: selection)
                    let tag = tags.row.first(where: { $0.key == selection }) ?? tags.groups.flatMap(\.tags).first(where: { $0.key == selection })
                    topicCategoryPage(title: tag.map { locale.pick($0.zh, $0.en) }, rows: matched)
                } else {
                    // R7-PC-A2-3 topic half (MP shelf/index.js:309 `buildTopics`): 精选 rail in FEATURED_TOPICS order.
                    if keyword.isEmpty {
                        let featured = TemplateShelfArt.featuredTopics(catalog)
                        if !featured.isEmpty { featuredTopicRail(featured) }
                        // cloud-1209 (MP shelf/index.wxml:50-76): 全部主题 is a sideways rail of 3-row columns; the
                        // TOPIC_SHELVES rows that have content are sideways rails of single cards.
                        topicRail("discovery.shelf.allTopics", rows: searchedCatalog, threeRow: true)
                        topicRail("discovery.shelf.withinTwoHours", rows: searchedCatalog.filter { ($0.totalTime ?? 0) > 0 && ($0.totalTime ?? 0) <= 7200 }, threeRow: false, shelfKey: "shelf2h")
                        topicRail("discovery.shelf.scifi", rows: SearchDiscoveryFilterParity.topics(searchedCatalog, matching: "scifi"), threeRow: false, shelfKey: "shelfScifi")
                        topicRail("discovery.shelf.cityMemory", rows: SearchDiscoveryFilterParity.topics(searchedCatalog, matching: "nostalgia"), threeRow: false, shelfKey: "shelfMemory")
                        topicRail("discovery.shelf.solo", rows: SearchDiscoveryFilterParity.topics(searchedCatalog, matching: "solo"), threeRow: false, shelfKey: "shelfSolo")
                    } else {
                        topicSection("discovery.searchResults", rows: searchedCatalog, verbatimTitle: locale.pick("搜索「\(keyword)」· \(searchedCatalog.count) 个", "Search \"\(keyword)\" · \(searchedCatalog.count)"))
                    }
                }
            }
        }
    }

    private var emptyTopics: some View {
        ContentUnavailableView {
            Label(emptyTopicsKey, systemImage: "map")
        } description: {
            EmptyView()
        } actions: {
            DiscoveryTemplateEmptyRefresh { Task { await loadTopics() } }
        }
    }

    /// Every tag group of the current shelf, for the 全部分类 sheet (same source as the filter menu).
    private var allTagGroups: [DiscoveryShelfTagGroup] {
        tab == .topics
            ? SearchDiscoveryFilterParity.topicTags(in: topics.value ?? [], selected: topicTag).groups
            : SearchDiscoveryFilterParity.gameTags(in: shelfGames.value ?? [], selected: gameTag).groups
    }

    /// MP template/index.wxml game block: L2 icon-bearing category chips (`推荐` first), featured progressive-blur
    /// hero banner, then clean dark card list below.
    @ViewBuilder private var gameShelf: some View {
        if let error = shelfGames.error, shelfGames.value == nil {
            CYGroupedSectionCard { shelfIssue(error, failedTitle: gamesFailedKey) { Task { await loadShelfGames() } } }
        } else if let rows = shelfGames.value {
            let shelf = SearchDiscoveryFilterParity.shelfGames(rows)
            if shelf.isEmpty {
                emptyGames.padding(.horizontal, CYDS.Space.pageX)
            } else {
                let keyword = trimmedSearchKeyword
                let searchedShelf = keyword.isEmpty ? shelf : shelf.filter { gameMatchesSearch($0, keyword: keyword) }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    shelfChipRow(SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag), field: "shelf.game") { gameTag = $0 }
                    if gameTag != nil {
                        Button("discovery.clearFilters") {
                            gameTag = nil
                        }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityLabel(Text("discovery.clearFilters"))
                        .accessibilityValue(Text(verbatim: clearFilterSpoken))
                    }
                }
                .pageTemplateReadingOrder(20)
                if searchedShelf.isEmpty {
                    ContentUnavailableView {
                        Label("discovery.noResults", systemImage: "magnifyingglass")
                    } description: {
                        Text(verbatim: locale.pick("换个名称试试，或清除搜索查看全部模板", "Try another keyword or clear search to view all templates"))
                    } actions: { CYStateActions {
                        Button(locale.pick("清除搜索", "Clear search")) {
                            CYHaptics.selection.play()
                            searchKeyword = ""
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("discovery.template.search.emptyClear")
                    } }
                    .padding(.horizontal, CYDS.Space.pageX)
                } else if let selection = SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag).selection {
                    // MP pages/template/index.js:439-481: pin matching games to the top (匹配模板) and keep non-matching visible below (其他模板).
                    let matchedAll = SearchDiscoveryFilterParity.games(rows, matching: selection)
                    let matched = keyword.isEmpty ? matchedAll : matchedAll.filter { gameMatchesSearch($0, keyword: keyword) }
                    let matchedIDs = Set(matched.map(\.id))
                    let others = searchedShelf.filter { !matchedIDs.contains($0.id) }
                    let tag = shelfTag(SearchDiscoveryFilterParity.gameTags(in: rows, selected: selection), key: selection)
                    let matchedTitle = tag.map { "\(locale.pick($0.zh, $0.en)) · \(locale.pick("匹配模板", "Matching"))" } ?? locale.pick("匹配模板", "Matching templates")
                    if !matched.isEmpty {
                        gameSection("discovery.searchResults", rows: matched, verbatimTitle: matchedTitle)
                    }
                    if !others.isEmpty {
                        gameSection("discovery.games", rows: others, verbatimTitle: locale.pick("其他模板", "Other templates"), shelfKey: "other")
                    }
                } else if keyword.isEmpty {
                    // R7-PC-A2-3 / A2-6 (MP shelf/index.js:340 `buildGames`).
                    let featured = TemplateShelfArt.featuredGameTitles.compactMap { title in
                        shelf.first { $0.title.trimmingCharacters(in: .whitespacesAndNewlines) == title }
                    }
                    if !featured.isEmpty { featuredGameRail(featured) }
                    gameSection("discovery.shelf.group.shop", rows: SearchDiscoveryFilterParity.games(rows, matching: "shop"))
                    gameSection("discovery.shelf.group.team", rows: SearchDiscoveryFilterParity.games(rows, matching: "team"))
                    gameSection("discovery.shelf.group.city", rows: SearchDiscoveryFilterParity.games(rows, matching: "city"))
                } else {
                    gameSection("discovery.searchResults", rows: searchedShelf, verbatimTitle: locale.pick("搜索「\(keyword)」· \(searchedShelf.count) 个", "Search \"\(keyword)\" · \(searchedShelf.count)"))
                }
            }
        } else {
            loadingRow.padding(.horizontal, CYDS.Space.pageX)
        }
    }

    private var emptyGames: some View {
        ContentUnavailableView {
            Label(emptyGamesKey, systemImage: "sparkles.rectangle.stack")
        } description: {
            EmptyView()
        } actions: {
            DiscoveryTemplateEmptyRefresh { Task { await loadShelfGames() } }
        }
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
        let keyword = trimmedSearchKeyword
        if tab == .topics {
            guard let rows = topics.value else { return nil }
            let catalog = SearchDiscoveryFilterParity.visibleTopics(rows)
            guard !catalog.isEmpty else { return nil }
            let searchedCatalog = keyword.isEmpty ? catalog : catalog.filter { topicMatchesSearch($0, keyword: keyword) }
            let tags = SearchDiscoveryFilterParity.topicTags(in: catalog, selected: topicTag)
            if keyword.isEmpty, tags.selection == nil {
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
                let matched = SearchDiscoveryFilterParity.topics(searchedCatalog, matching: selection)
                if let first = matched.first ?? searchedCatalog.first {
                    return AmbientBackdropArtwork(
                        id: "topic.filter.\(first.id)",
                        art: TemplateShelfArt.topicCover(first.name),
                        fallbackArt: Self.fallbackCoverArt(index: 0),
                        imageSource: first.imgUrl
                    )
                }
            } else if let first = searchedCatalog.first {
                return AmbientBackdropArtwork(
                    id: "topic.search.\(first.id)",
                    art: TemplateShelfArt.topicCover(first.name),
                    fallbackArt: Self.fallbackCoverArt(index: 0),
                    imageSource: first.imgUrl
                )
            }
            return nil
        } else {
            guard let rows = shelfGames.value else { return nil }
            let shelf = SearchDiscoveryFilterParity.shelfGames(rows)
            guard !shelf.isEmpty else { return nil }
            let searchedShelf = keyword.isEmpty ? shelf : shelf.filter { gameMatchesSearch($0, keyword: keyword) }
            let selection = SearchDiscoveryFilterParity.gameTags(in: rows, selected: gameTag).selection
            if keyword.isEmpty, selection == nil {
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
                let matchedAll = SearchDiscoveryFilterParity.games(rows, matching: selection)
                let matched = keyword.isEmpty ? matchedAll : matchedAll.filter { gameMatchesSearch($0, keyword: keyword) }
                if let first = matched.first ?? searchedShelf.first {
                    return AmbientBackdropArtwork(
                        id: "game.filter.\(first.id)",
                        art: TemplateShelfArt.gameCover(first.title),
                        fallbackArt: Self.fallbackCoverArt(index: 0),
                        imageSource: first.imgUrl
                    )
                }
            } else if let first = searchedShelf.first {
                return AmbientBackdropArtwork(
                    id: "game.search.\(first.id)",
                    art: TemplateShelfArt.gameCover(first.title),
                    fallbackArt: Self.fallbackCoverArt(index: 0),
                    imageSource: first.imgUrl
                )
            }
            return nil
        }
    }

    /// Apple Games iOS 26 dynamic ambient top backdrop: full-bleed blurred artwork synced to the featured carousel,
    /// smoothly crossfading and melting cleanly into OLED `CYDS.Tone.bg`.
    @ViewBuilder private var ambientBackdrop: some View {
        if let active = activeAmbientArtwork {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 420)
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
                    .opacity(reduceTransparency ? 0.24 : 0.62)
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

    private var squareGridColumns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible())]
        }
        return [
            GridItem(.flexible(), spacing: CYDS.Space.x3),
            GridItem(.flexible(), spacing: CYDS.Space.x3)
        ]
    }

    /// MP `featTopics` swiper (shelf/index.wxml:21-36): Apple Games 1:1 large square featured cards synced to the ambient backdrop.
    @ViewBuilder private func featuredTopicRail(_ rows: [DiscoveryTopicTemplate]) -> some View {
        TabView(selection: $activeTopicCarouselIndex) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                Button { openTopic(item) } label: {
                    DiscoveryShelfFeatureTile(
                        art: TemplateShelfArt.topicCover(item.name),
                        fallbackArt: Self.fallbackCoverArt(index: index),
                        imageSource: item.imgUrl,
                        title: item.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: item.name),
                        meta: topicMeta(item),
                        eyebrow: topicType(item)
                    )
                }
                .buttonStyle(.plain)
                .allowsHitTesting(topics.canOpen(reader: reader))
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x6)
                .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
                .accessibilityIdentifier("discovery.topic.featured.\(item.id)")
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .indexViewStyle(.page(backgroundDisplayMode: .interactive))
        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 0.88 : 0.96, contentMode: .fit)
        .accessibilityIdentifier("discovery.featuredTopics")
    }

    /// `shelfKey` names a secondary shelf: its rows get `discovery.topic.<shelfKey>.<id>` so the main row id stays unique.
    @ViewBuilder private func topicSection(_ title: LocalizedStringKey, rows: [DiscoveryTopicTemplate], hint: LocalizedStringKey? = nil, hero: Bool = false, verbatimTitle: String? = nil, shelfKey: String? = nil) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                sectionHeading(title, verbatimTitle: verbatimTitle)
                if hero, let first = rows.first {
                    Button { openTopic(first) } label: {
                        DiscoveryShelfFeatureTile(
                            art: TemplateShelfArt.topicCover(first.name),
                            fallbackArt: Self.fallbackCoverArt(index: 0),
                            imageSource: first.imgUrl,
                            title: first.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: first.name),
                            meta: topicMeta(first),
                            eyebrow: topicType(first)
                        )
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(topics.canOpen(reader: reader))
                    .pageTemplateGroupedCard(label: topicCardLabel(first), traits: .isButton)
                    .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(first.id)" } ?? "discovery.topic.\(first.id)")
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                let gridRows = hero ? Array(rows.dropFirst()) : rows
                if !gridRows.isEmpty {
                    LazyVGrid(columns: squareGridColumns, spacing: CYDS.Space.x3) {
                        ForEach(Array(gridRows.enumerated()), id: \.offset) { offset, item in
                            let index = hero ? offset + 1 : offset
                            Button { openTopic(item) } label: {
                                DiscoveryShelfSquareCard(
                                    art: TemplateShelfArt.topicCover(item.name),
                                    fallbackArt: Self.fallbackCoverArt(index: index),
                                    imageSource: item.imgUrl,
                                    badge: topicSquareBadge(item),
                                    title: item.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: item.name),
                                    meta: topicSquareMeta(item)
                                )
                            }
                            .buttonStyle(.plain)
                            .allowsHitTesting(topics.canOpen(reader: reader))
                            .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
                            .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(item.id)" } ?? "discovery.topic.\(item.id)")
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                if let hint {
                    Text(hint)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)
                }
            }
        }
    }

    /// MP `sh-rail`: one shelf scrolled sideways. `threeRow` stacks three row cards per column (MP `col3` / `r5`),
    /// otherwise one square card per stop (MP `mc`). Columns are sized from the screen width, not a fixed width.
    @ViewBuilder private func topicRail(_ title: LocalizedStringKey, rows: [DiscoveryTopicTemplate], threeRow: Bool, shelfKey: String? = nil) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                sectionHeading(title)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                        if threeRow {
                            let columns = stride(from: 0, to: rows.count, by: 3).map { Array(rows[$0..<min($0 + 3, rows.count)]) }
                            ForEach(Array(columns.enumerated()), id: \.offset) { column, items in
                                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                    ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                                        topicRowButton(item, index: column * 3 + offset, shelfKey: shelfKey)
                                    }
                                }
                                .containerRelativeFrame(.horizontal) { width, _ in width * (dynamicTypeSize.isAccessibilitySize ? 0.9 : 0.82) }
                            }
                        } else {
                            ForEach(Array(rows.enumerated()), id: \.offset) { offset, item in
                                Button { openTopic(item) } label: {
                                    DiscoveryShelfSquareCard(
                                        art: TemplateShelfArt.topicCover(item.name),
                                        fallbackArt: Self.fallbackCoverArt(index: offset),
                                        imageSource: item.imgUrl,
                                        badge: topicSquareBadge(item),
                                        title: item.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: item.name),
                                        meta: topicSquareMeta(item)
                                    )
                                }
                                .buttonStyle(.plain)
                                .allowsHitTesting(topics.canOpen(reader: reader))
                                .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
                                .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(item.id)" } ?? "discovery.topic.\(item.id)")
                                .containerRelativeFrame(.horizontal) { width, _ in width * (dynamicTypeSize.isAccessibilitySize ? 0.8 : 0.44) }
                            }
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                .scrollTargetBehavior(.viewAligned)
                .accessibilityIdentifier("discovery.shelf.rail.\(shelfKey ?? "all")")
            }
        }
    }

    /// MP `r5` / `tci` row: cover on the left, name, type and meta beside it.
    private func topicRowButton(_ item: DiscoveryTopicTemplate, index: Int, shelfKey: String?) -> some View {
        Button { openTopic(item) } label: {
            DiscoveryShelfRowCard(
                art: TemplateShelfArt.topicCover(item.name),
                fallbackArt: Self.fallbackCoverArt(index: index),
                imageSource: item.imgUrl,
                title: item.name.isEmpty ? Text("discovery.untitledTopic") : Text(verbatim: item.name),
                type: topicType(item),
                meta: topicMeta(item)
            )
        }
        .buttonStyle(.plain)
        .allowsHitTesting(topics.canOpen(reader: reader))
        .pageTemplateGroupedCard(label: topicCardLabel(item), traits: .isButton)
        .accessibilityIdentifier(shelfKey.map { "discovery.topic.\($0).\(item.id)" } ?? "discovery.topic.\(item.id)")
    }

    /// MP category page (`topicCat`): the tag's name as the heading, every matching topic as a row.
    @ViewBuilder private func topicCategoryPage(title: String?, rows: [DiscoveryTopicTemplate]) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Group {
                if let title { Text(verbatim: title) } else { Text("discovery.topics") }
            }
            .cyText(.sectionTitle)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.pageX)
            .accessibilityAddTraits(.isHeader)
            if rows.isEmpty {
                Text("contentGaps.shelf.categoryEmpty")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.pageX)
            } else {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { offset, item in
                        topicRowButton(item, index: offset, shelfKey: "category")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        .accessibilityIdentifier("discovery.shelf.category")
    }

    private func topicSquareBadge(_ item: DiscoveryTopicTemplate) -> String {
        if item.chapterCount > 0 {
            return locale.pick("\(item.chapterCount) 章", "\(item.chapterCount) ch")
        }
        return topicType(item)
    }

    private func topicSquareMeta(_ item: DiscoveryTopicTemplate) -> String? {
        let meta = topicMeta(item).trimmingCharacters(in: .whitespacesAndNewlines)
        if !meta.isEmpty { return meta }
        return topicType(item)
    }

    private func sectionHeading(_ title: LocalizedStringKey, verbatimTitle: String? = nil) -> some View {
        Group {
            if let shownTitle = verbatimTitle {
                Text(verbatim: shownTitle)
            } else {
                Text(title)
            }
        }
        .cyText(.meta, weight: .semibold)
        .foregroundStyle(CYDS.Tone.text2)
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityAddTraits(.isHeader)
    }

    /// MP `featGames` swiper (shelf/index.wxml:49-78): Apple Games 1:1 large square featured cards synced to the ambient backdrop.
    @ViewBuilder private func featuredGameRail(_ rows: [DiscoveryPlayTemplate]) -> some View {
        TabView(selection: $activeGameCarouselIndex) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                NavigationLink {
                    DiscoveryTemplateDetailView(id: item.id, reader: reader, authoringFactory: TemplateTabPolicy.refusal(for: .configure, previewOnly: false, scope: templateTabScope) == nil ? authoringFactory : nil, authoringRevision: authoringRevision, imageReader: imageReader, authoringCompletion: authoringCompletion)
                } label: {
                    DiscoveryShelfFeaturedGameTile(item: item, fallbackArt: Self.fallbackCoverArt(index: index))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x6)
                .pageTemplateGroupedCard(label: gameCardLabel(item), traits: .isButton)
                .accessibilityIdentifier("discovery.play.featured.\(item.id)")
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .indexViewStyle(.page(backgroundDisplayMode: .interactive))
        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 0.88 : 0.96, contentMode: .fit)
        .accessibilityIdentifier("discovery.featuredGames")
    }

    @ViewBuilder private func gameSection(_ title: LocalizedStringKey, rows: [DiscoveryPlayTemplate], hero: Bool = false, verbatimTitle: String? = nil, shelfKey: String? = nil) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                sectionHeading(title, verbatimTitle: verbatimTitle)
                if hero, let first = rows.first {
                    NavigationLink {
                        DiscoveryTemplateDetailView(id: first.id, reader: reader, authoringFactory: TemplateTabPolicy.refusal(for: .configure, previewOnly: false, scope: templateTabScope) == nil ? authoringFactory : nil, authoringRevision: authoringRevision, imageReader: imageReader, authoringCompletion: authoringCompletion)
                    } label: {
                        DiscoveryShelfFeaturedGameTile(item: first, fallbackArt: Self.fallbackCoverArt(index: 0))
                    }
                    .buttonStyle(.plain)
                    .pageTemplateGroupedCard(label: gameCardLabel(first), traits: .isButton)
                    .accessibilityIdentifier(shelfKey.map { "discovery.play.\($0).\(first.id)" } ?? "discovery.play.\(first.id)")
                    .padding(.horizontal, CYDS.Space.pageX)
                }
                let gridRows = hero ? Array(rows.dropFirst()) : rows
                if !gridRows.isEmpty {
                    LazyVGrid(columns: squareGridColumns, spacing: CYDS.Space.x3) {
                        ForEach(Array(gridRows.enumerated()), id: \.offset) { offset, item in
                            let index = hero ? offset + 1 : offset
                            NavigationLink {
                                DiscoveryTemplateDetailView(id: item.id, reader: reader, authoringFactory: TemplateTabPolicy.refusal(for: .configure, previewOnly: false, scope: templateTabScope) == nil ? authoringFactory : nil, authoringRevision: authoringRevision, imageReader: imageReader, authoringCompletion: authoringCompletion)
                            } label: {
                                DiscoveryShelfSquareCard(
                                    art: TemplateShelfArt.gameCover(item.title),
                                    fallbackArt: Self.fallbackCoverArt(index: index),
                                    imageSource: item.imgUrl,
                                    badge: gameSquareBadge(item),
                                    title: item.title.isEmpty ? Text("discovery.untitledPlay") : Text(verbatim: item.title),
                                    meta: gameSquareMeta(item)
                                )
                            }
                            .buttonStyle(.plain)
                            .pageTemplateGroupedCard(label: gameCardLabel(item), traits: .isButton)
                            .accessibilityIdentifier(shelfKey.map { "discovery.play.\($0).\(item.id)" } ?? "discovery.play.\(item.id)")
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
            }
        }
    }

    private func gameSquareBadge(_ item: DiscoveryPlayTemplate) -> String? {
        if let group = TemplateShelfCardCopy.group(item.title) {
            return locale.pick(group.name.zh, group.name.en)
        }
        if let mins = item.durationMinutes {
            return locale.pick("\(mins) 分钟", "\(mins) min")
        }
        return nil
    }

    private func gameSquareMeta(_ item: DiscoveryPlayTemplate) -> String? {
        if let short = TemplateShelfCardCopy.short(item.title) {
            return locale.pick(short.zh, short.en)
        }
        let desc = item.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return desc.isEmpty ? nil : desc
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
    /// A chosen category chip is spoken by its shelf name. No chosen tag is unknown.
    private var clearFilterSpoken: String {
        guard let gameTag else { return "—" }
        let tags = SearchDiscoveryFilterParity.gameTags(in: shelfGames.value ?? [], selected: gameTag)
        if let tag = shelfTag(tags, key: gameTag) { return locale.pick(tag.zh, tag.en) }
        return "—"
    }

    private func shelfTag(_ tags: DiscoveryShelfTagSet, key: String) -> DiscoveryShelfTag? {
        tags.row.first { $0.key == key } ?? tags.groups.flatMap(\.tags).first { $0.key == key }
    }

    /// MP `tpl-chips`: horizontal scroll of L2 icon-bearing `CYFilterChip`s (`推荐` first, then shelf tags, then `全部分类`).
    @ViewBuilder private func shelfChipRow(_ tags: DiscoveryShelfTagSet, field: String, select: @escaping (String?) -> Void) -> some View {
        let featuredLabel = locale.pick("推荐", "Featured")
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                CYFilterChip(
                    verbatim: featuredLabel,
                    systemImage: "sparkles",
                    isSelected: tags.selection == nil
                ) {
                    select(nil)
                }
                .accessibilityIdentifier("\(field).all")

                ForEach(tags.row) { tag in
                    let name = locale.pick(tag.zh, tag.en)
                    CYFilterChip(
                        verbatim: name,
                        systemImage: Self.chipIcon(for: tag.key),
                        isSelected: tags.selection == tag.key
                    ) {
                        select(tag.key)
                    }
                    .accessibilityIdentifier("\(field).\(tag.key)")
                }

                CYFilterChip(
                    verbatim: locale.pick("全部分类", "All categories"),
                    systemImage: "square.grid.2x2",
                    isSelected: false
                ) {
                    showsAllTags = true
                }
                .accessibilityIdentifier("\(field).allCategories")
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .accessibilityIdentifier(field)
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

/// `全部分类` sheet from the template shelf. Tags with no matches are already omitted.
@MainActor private struct DiscoveryShelfCategorySheet: View {
    let groups: [DiscoveryShelfTagGroup]
    let selected: String?
    let choose: (String?) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(locale.pick("全部", "All"), isSelected: selected == nil, hint: locale.pick("全部分类", "All categories")) { choose(nil) }
                        .accessibilityIdentifier("discovery.allCategories.all")
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.tags) { tag in
                            row(locale.pick(tag.zh, tag.en), isSelected: selected == tag.key, hint: locale.pick(group.zh, group.en)) { choose(tag.key) }
                                .accessibilityIdentifier("discovery.allCategories.\(tag.key)")
                        }
                    } header: {
                        Text(verbatim: locale.pick(group.zh, group.en))
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text(verbatim: locale.pick("全部分类", "All categories")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: { dismiss() }) {
                        Label("action.close", systemImage: "xmark")
                    }
                    .accessibilityIdentifier("discovery.allCategories.close")
                    .accessibilityLabel(Text("action.close"))
                    .accessibilityValue(Text(verbatim: locale.pick("全部分类", "All categories")))
                    .accessibilityHint(Text(verbatim: locale.pick("全部分类", "All categories")))
                }
            }
        }
    }

    /// Settings-style choice row: the chosen value carries a tinted checkmark.
    private func row(_ title: String, isSelected: Bool, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(verbatim: title).foregroundStyle(.primary)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityHidden(true)
                }
            }
        }
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityHint(Text(verbatim: hint))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}


/// Apple Games iOS 26 featured carousel card: 1:1 large square card with `CYDS.Radius.sheet` corners,
/// 6-layer `CYProgressiveCardBlur`, top-left glass mode pill, and bold `.cyText(.pageTitle)` caption.
private struct DiscoveryShelfFeatureTile: View {
    let art: Image?
    let fallbackArt: Image
    let imageSource: String?
    let title: Text
    var meta: String?
    /// MP `lc__type`: the topic type pill (`自由探索` / `城市定向`).
    var eyebrow: String? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        let photo = DiscoveryShelfHeaderImage(art: art, fallbackArt: fallbackArt, imageSource: imageSource)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                photo.aspectRatio(1, contentMode: .fill)
            }
            .overlay {
                CYProgressiveCardBlur(start: 0.44, scrimOpacity: 0.64) { photo }
            }
            .overlay(alignment: .topLeading) {
                if let eyebrow, !eyebrow.isEmpty {
                    Text(verbatim: eyebrow)
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1 + 2)
                        .cyGlass(in: Capsule())
                        .padding(CYDS.Space.x4)
                }
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    title
                        .cyText(.pageTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                    if let meta, !meta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(verbatim: meta)
                            .cyText(.meta)
                            .foregroundStyle(Color.white.opacity(0.84))
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
            }
            .clipped()
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: CYDS.Size.hairline))
            .contentShape(shape)
    }
}

/// Apple Games iOS 26 2-column 1:1 square grid card: `CYDS.Radius.card` continuous corners,
/// subtle `0.5pt` specular hairline border, 6-layer `CYProgressiveCardBlur`, top-left compact glass badge,
/// and bottom-left 2-line title + meta caption.
private struct DiscoveryShelfSquareCard: View {
    let art: Image?
    let fallbackArt: Image
    let imageSource: String?
    let badge: String?
    let title: Text
    let meta: String?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let photo = DiscoveryShelfHeaderImage(art: art, fallbackArt: fallbackArt, imageSource: imageSource)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                photo.aspectRatio(1, contentMode: .fill)
            }
            .overlay {
                CYProgressiveCardBlur(start: 0.44, scrimOpacity: 0.66) { photo }
            }
            .overlay(alignment: .topLeading) {
                if let badge, !badge.isEmpty {
                    Text(verbatim: badge)
                        .cyText(.micro, weight: .semibold)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                        .padding(CYDS.Space.x3)
                }
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    title
                        .cyText(.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                    if let meta, !meta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(verbatim: meta)
                            .cyText(.caption)
                            .foregroundStyle(Color.white.opacity(0.80))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
            }
            .clipped()
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.10), lineWidth: CYDS.Size.hairline))
            .contentShape(shape)
    }
}

/// MP shelf `r5` row card: a square cover, then the name, the type and one meta line. Text wraps; nothing is fixed width.
private struct DiscoveryShelfRowCard: View {
    let art: Image?
    let fallbackArt: Image
    let imageSource: String?
    let title: Text
    let type: String
    let meta: String
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 64

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            DiscoveryShelfHeaderImage(art: art, fallbackArt: fallbackArt, imageSource: imageSource)
                .frame(width: side, height: side)
                .clipShape(shape)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                let line = [type, meta].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                if !line.isEmpty {
                    Text(verbatim: line.joined(separator: " · "))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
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

/// MP shelf `.ap` featured game card: Apple Games 1:1 large square card with 6-layer `CYProgressiveCardBlur`,
/// top-left glass group pill, bottom-left prop + `.cyText(.pageTitle)` title + short line + glass 使用 cue.
private struct DiscoveryShelfFeaturedGameTile: View {
    let item: DiscoveryPlayTemplate
    let fallbackArt: Image
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var propSide: CGFloat = 34
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
        let photo = DiscoveryShelfHeaderImage(art: TemplateShelfArt.gameCover(item.title), fallbackArt: fallbackArt, imageSource: item.imgUrl)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                photo.aspectRatio(1, contentMode: .fill)
            }
            .overlay {
                CYProgressiveCardBlur(start: 0.44, scrimOpacity: 0.64) { photo }
            }
            .overlay(alignment: .topLeading) {
                if let group = TemplateShelfCardCopy.group(item.title) {
                    Text(verbatim: locale.pick(group.name.zh, group.name.en))
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1 + 2)
                        .cyGlass(in: Capsule())
                        .padding(CYDS.Space.x4)
                }
            }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: CYDS.Space.x2) {
                    if let prop = TemplateShelfArt.gameProp(item.title) {
                        prop.resizable().scaledToFit()
                            .frame(width: min(propSide, 48), height: min(propSide, 48))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        DiscoveryTitle(text: item.title, fallback: "discovery.untitledPlay")
                            .cyText(.pageTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        if let short = TemplateShelfCardCopy.short(item.title) {
                            Text(verbatim: locale.pick(short.zh, short.en))
                                .cyText(.meta)
                                .foregroundStyle(Color.white.opacity(0.84))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text("discovery.shelf.use")
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
            }
            .clipped()
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: CYDS.Size.hairline))
            .contentShape(shape)
    }
}
