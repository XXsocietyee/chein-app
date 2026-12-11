import SwiftUI

@MainActor struct GlobalSearchView<Destination: View>: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.themeDomain) private var themeDomain
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    /// R7-PC-A3-1 MP-first: MP search2 searches 主题、活动、俱乐部、商家 for every viewer (pages/search2/index.wxml:13;
    /// utils/discover-search.js:199-210 always requests the merchant lane), so players keep the merchant lane and copy.
    private var hidesMerchants: Bool { false }
    private var searchKinds: [GlobalSearchKind] { GlobalSearchKind.allCases.filter { !(hidesMerchants && $0 == .merchant) } }
    let reader: any SearchMapReading
    var historyNamespace: String? = nil
    var publicMerchant = PublicMerchantHomeContext()
    var onSignIn: (() -> Void)? = nil
    var recommendedKeywords: [String] = []
    var publicLayers: MapPublicLayerCaller? = nil
    /// MP link keyword / filters (PC-A-3-2): applied and searched once.
    var initialQuery: GlobalSearchQuery? = nil
    /// P-021 / P-026: the host's search model when the host draws the system search field (首页 searches in place).
    /// Nil: this page owns the model and draws the field itself.
    var searchSession: GlobalSearchSession? = nil
    let destination: (SearchMapDestination) -> Destination
    @State private var initialQueryApplied = false
    @State private var ownSearchSession = GlobalSearchSession()
    /// The one search model: the host's, or this page's own.
    private var searchModel: GlobalSearchSession { searchSession ?? ownSearchSession }
    private var hostsField: Bool { searchSession == nil }
    /// PC-A-4-1: 主题模板 / 玩法模板 results for the same keyword (nil = not searched or not available).
    @State private var templateResults: GlobalTemplateSearchResults?
    @Environment(\.globalTemplateSearch) private var templateLanes
    @State private var filter = GlobalSearchQuery()
    /// R7-PC-A3-2: MP search2 `navigateToSearchList` toast (pages/search2/index.js:130, 250).
    @State private var emptySearchToast: LocalizedStringKey?
    /// PC-A-3-3: empty Search submit. Nil hides the prompt.
    @State private var emptySearchNotice: LocalizedStringKey?
    /// R7-PC-A4-1: unified rows are inline, so the topic/activity lanes step aside (pages/search2/result/index.js:95-100).
    @State private var unifiedReplacesLanes = false
    @State private var categoryRecovery = SearchMapCategoryRecovery()
    @State private var categoryPresentationID = UUID()
    @State private var filterPresentationID = UUID()
    @State private var filterSheetVisible = false
    /// MP wave2 4bbf1363: a filtered search ran; the next search from the field drops category/date/price.
    @State private var filtersConsumed = false
    @State private var retainedResults = GlobalSearchRetainedResults()
    @State private var isVisible = false
    /// Search lifecycle (docs/release/state-machines/views.md); results live in `retainedResults`.
    @State private var phase: CYPhase<Void, String> = .idle
    private var issue: String? { phase.failure }
    private var loading: Bool { phase.isLoading }
    /// Guard: only an in-flight search falls back to idle; a failure stays visible.
    private func settleLoading() { if phase.isLoading { phase = .idle } }
    /// Result scope, from the system scope bar (`.searchScopes`).
    private var selectedKind: GlobalSearchKind? { searchModel.scope }
    @State private var showsFilters = false
    @State private var history: [String] = []
    @State private var historyFailure = false
    @State private var preparedOwner: ReadOwner?
    @State private var mapRoute: MapRoute?
    @State private var showsMapExplorer = false
    @State private var mapExplorerKeyword = ""
    @State private var mapExplorerCategoryID: Int?
    @State private var mapExplorerDestination: SearchMapDestination?
    private let historyStore = SearchMapLocalHistory()

    private struct ReadOwner: Equatable {
        let readerID: ObjectIdentifier
        let scope: UUID
        let authenticated: Bool
        let configured: Bool
    }
    private var readOwner: ReadOwner {
        .init(readerID: ObjectIdentifier(reader), scope: reader.scope,
              authenticated: reader.isAuthenticated, configured: reader.isConfigured)
    }
    private var resultContext: GlobalSearchResultContext {
        .init(readerID: ObjectIdentifier(reader), scope: reader.scope, isAuthenticated: reader.isAuthenticated,
              isConfigured: reader.isConfigured, query: filter)
    }
    /// Design fixtures (`d2-search`, `d2-search-results`) render the real page: the 示例内容 note is hidden there,
    /// while `isOfflineExample` still keeps every write offline (same rule as Square).
    private var showsOfflineExampleNote: Bool {
        reader.isOfflineExample && (reader as? any SearchMapOfflineNoteHiding)?.hidesOfflineExampleNote != true
    }
    /// Mini-program `pages/search2`: search field with 筛选, then 搜索历史, 推荐搜索 and 类别, then the map entry.
    /// Results replace the suggestions in place (the mini-program pushes `search2/result`).
    var body: some View {
        let hasSnapshot = retainedResults.snapshot(in: resultContext) != nil
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                topSearchHeader
                // The primary action appears once a keyword or category can search. An empty Search key
                // shows the prompt and does not start a request. MP `search2/result` has no search button:
                // once this query's results (or its request) are on screen, the button steps away.
                if filter.canSearch && !loading && !hasSnapshot {
                    Button { submitSearch() } label: {
                        Text("searchMap.search").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary)).disabled(!reader.isConfigured)
                    .accessibilityIdentifier("searchMap.submit")
                    .padding(.horizontal, CYDS.Space.pageX)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                Group {
                    if !reader.isConfigured {
                        CYGroupedSectionCard { SearchMapIssue(key: "searchMap.notConfigured") }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        if loading, retainedResults.snapshot(in: resultContext)?.results.rows.isEmpty ?? true {
                            CYGroupedSectionCard {
                                // MP search2/result wxml:20 `showSearchSkeleton && !visibleResults.length`; P42: the first load draws the result rows' own shape (name · meta, P18 text rows);
                                // VoiceOver reads the P10 loading words once.
                                GlobalSearchLoadingSkeleton()
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        // mp-states r3 (MP search2/result wxml:23 cy-error): a failed search reads 没能完成搜索 with 重试.
                        if let issue {
                            CYGroupedSectionCard {
                                SearchMapIssue(key: issue == "searchMap.failed" ? "globalSearch.failed" : issue) { Task { await search() } }
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if let snapshot = retainedResults.snapshot(in: resultContext) {
                            results(snapshot.results, retainedKinds: snapshot.retainedKinds)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if !loading && issue == nil {
                            suggestions
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                }
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: loading)
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: hasSnapshot)
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: issue)
                // MP order: `search-actions__map` (在地图上找) is the last block of search2; `search2/result` has no map entry.
                if showsSuggestions {
                    mapSection
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
        .background(CYDS.Tone.bg)
        .globalSearchPageChrome(hostsField ? ownSearchSession : nil)
        .sensoryFeedback(.selection, trigger: showsMapExplorer)
        .sheet(isPresented: $showsMapExplorer) {
            mapExplorerSheet
        }
        .navigationDestination(item: $mapRoute) { route in
            let _ = recordRoute(route)
            switch route {
            case .city: SearchMapExplorerView(reader: reader, mode: .city, initialFilter: filter, onSignIn: onSignIn, destination: destination)
            case .nearby: SearchMapExplorerView(reader: reader, mode: .nearby, onSignIn: onSignIn, destination: destination)
            case .shops: MerchantDiscoverView(reader: reader, publicMerchant: publicMerchant)
            }
        }
        .cyToast(message: $emptySearchToast)
        .cySheet(isPresented: $showsFilters) {
            let presentationID = filterPresentationID
            let context = categoryRecovery.context(for: categoryOwner)
            let applyContext = categoryRecovery.presentationContext(for: categoryOwner)
            SearchMapFilterSheet(filter: filter, categories: categories, categoryFailed: categoryFailed,
                                 categoryLoading: categoryLoading, categoryLoaded: categoryLoaded,
                                 retryCategories: context.map { captured in {
                                     guard showsFilters, filterSheetVisible, presentationID == filterPresentationID else { return }
                                     _ = categoryRecovery.retry(in: captured)
                                 } }) { next in
                guard showsFilters, filterSheetVisible, presentationID == filterPresentationID,
                      let applyContext, categoryRecovery.acceptsPresentation(applyContext) else { return }
                applyFilter(next)
            }
            .onAppear {
                guard showsFilters, presentationID == filterPresentationID, categoryRecovery.owns(categoryOwner) else { return }
                filterSheetVisible = true; updateCategoryPresentation()
            }
            .onDisappear {
                guard presentationID == filterPresentationID, categoryRecovery.owns(categoryOwner) else { return }
                filterSheetVisible = false; updateCategoryPresentation()
            }
            .cySheet()
        }
        // PC-A-4-1: every content search also runs the two template lanes; their failure never fails the page.
        .onChange(of: loading) { _, isLoading in
            guard isLoading, let templateLanes else { return }
            let query = filter, scope = reader.scope
            templateResults = nil
            Task { @MainActor in
                let templates = await templateLanes.search(query)
                guard isVisible, filter == query, reader.scope == scope else { return }
                templateResults = templates
            }
        }
        .task(id: readOwner) {
            await prepare()
            if let initialQuery, !initialQueryApplied, reader.isConfigured {
                initialQueryApplied = true; filter = initialQuery; searchModel.keyword = initialQuery.keyword
                // The task can start before onAppear marks the page visible; search() refuses an invisible page.
                for _ in 0..<40 where !isVisible && !Task.isCancelled { try? await Task.sleep(nanoseconds: 50_000_000) }
                await search()
            }
        }
        #if DEBUG
        .task {
            // Design fixtures only: `--design-search-keyword <text>` runs one search so the results list can be shot.
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "--design-search-keyword"), args.indices.contains(i + 1) else { return }
            try? await Task.sleep(nanoseconds: 800_000_000)
            setKeyword(args[i + 1]); await search()
        }
        #endif
        .onChange(of: categoryOwner) { _, _ in updateCategoryPresentation() }
        .onChange(of: scenePhase) { _, _ in updateCategoryPresentation() }
        .onChange(of: showsFilters) { _, visible in
            if !visible { filterSheetVisible = false }
            updateCategoryPresentation()
        }
        .onAppear {
            isVisible = true; categoryPresentationID = UUID(); updateCategoryPresentation()
            searchModel.kinds = searchKinds
            searchModel.suggestionPool = history + recommendedKeywords
        }
        // The system field drives the query: typing, a completion, the Search key.
        .onChange(of: searchModel.keyword) { _, value in setKeyword(value) }
        .onChange(of: searchModel.submitCount) { _, _ in submitSearch() }
        .onChange(of: history) { _, value in searchModel.suggestionPool = value + recommendedKeywords }
        .onDisappear {
            isVisible = false; retainedResults.cancelPending(); settleLoading()
            categoryRecovery.update(reader: reader, presentationID: nil, active: false)
        }
        .onChange(of: filter.keyword) { _, _ in emptySearchNotice = nil }
    }
    private var categoryOwner: SearchMapCategoryRecovery.Owner { .init(reader: reader) }
    /// The search2 page itself (no results, not loading, no failure): suggestions instead of results.
    private var showsSuggestions: Bool {
        reader.isConfigured && !loading && issue == nil && retainedResults.snapshot(in: resultContext) == nil
    }
    /// MP `pages/search2/result` field placeholder includes 帖文. The landing field does not.
    private var usesResultPrompt: Bool {
        reader.isConfigured && (loading || issue != nil || retainedResults.snapshot(in: resultContext) != nil)
    }
    private func showsRow(_ row: GlobalSearchRow) -> Bool {
        if hidesMerchants && row.kind == .merchant { return false }
        if let kind = selectedKind { return row.kind == kind }
        return !(unifiedReplacesLanes && (row.kind == .topic || row.kind == .activity))
    }
    /// MP merges unified rows only for a bare keyword: no category, date or price narrowing.
    private var unifiedKeywordOnly: Bool {
        filter.categoryID == nil && filter.startDate == nil && filter.endDate == nil
            && filter.minimumPrice == nil && filter.maximumPrice == nil
    }
    private var categories: [DiscoveryCategory] { categoryRecovery.owns(categoryOwner) ? categoryRecovery.categories : [] }
    private var categoryFailed: Bool { categoryRecovery.owns(categoryOwner) && categoryRecovery.phase == .failed }
    private var categoryLoading: Bool { categoryRecovery.owns(categoryOwner) && categoryRecovery.phase == .loading }
    private var categoryLoaded: Bool { categoryRecovery.owns(categoryOwner) && categoryRecovery.phase == .loaded }
    /// mp-home r3 (continue 64, sweep d70797fe2 zh `d2-search`): before the scene is active the directory read has not
    /// started (`.idle`), so 类别 was missing and popped in later. A configured reader always reads it once active, so
    /// the page shows the MP §3.12 skeleton until the directory settles (an empty directory still hides the section).
    private var categoryPending: Bool {
        categoryLoading || (categoryOwner.configured && categoryRecovery.phase == .idle && categories.isEmpty)
    }
    private func openFilters() {
        filterPresentationID = UUID(); filterSheetVisible = false; showsFilters = true
        updateCategoryPresentation()
    }
    private func updateCategoryPresentation() {
        // The page and sheet share the directory, never a draft or search request.
        // Switching surfaces retires callbacks; a settled directory survives reopening.
        let presentationID = showsFilters ? (filterSheetVisible ? filterPresentationID : nil) : categoryPresentationID
        categoryRecovery.update(reader: reader, presentationID: presentationID,
                                active: isVisible && scenePhase == .active)
        if let context = categoryRecovery.context(for: categoryOwner) {
            categoryRecovery.loadIfNeeded(in: context)
        }
    }
    /// vf-home-search 12-11, MP search2: `cy-page-title` 搜索 (58rpx / 800, 48rpx under the back row, 16rpx above the
    /// content, page-x inset), then `.wp` (24rpx inset) `.sousuo`: the `cy-search` pill and the ghost xs 筛选, 24rpx apart.
    private var topSearchHeader: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if hostsField {
                Text("searchMap.title")
                    .cyText(.pageTitle, weight: .heavy)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, MPMetrics.rpx(48))
                    .padding(.bottom, MPMetrics.rpx(16) - CYDS.Space.x3)
                HStack(spacing: MPMetrics.rpx(24)) {
                    inlineSearchField
                    inlineFilterButton
                }
                .padding(.horizontal, Self.wpInset - CYDS.Space.pageX)
            } else {
                HStack(spacing: CYDS.Space.x2) {
                    inlineFilterButton
                    Spacer(minLength: 0)
                    mapExplorerCompactButton
                }
            }
            // PC-A-3-3: an empty Search submit shows the prompt inline, as form validation does; no request starts.
            if let emptySearchNotice {
                Label(emptySearchNotice, systemImage: "info.circle")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("searchMap.emptySearchNotice")
            }
            if historyFailure {
                Text("searchMap.historyUnavailable")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if showsOfflineExampleNote {
                Label("searchMap.offline", systemImage: "wifi.slash")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    /// Liquid Dark (12-10): the search pill (`CYSearchPill`, refs 1698 / 1699): magnifier, hairline capsule, fill on focus.
    private var inlineSearchField: some View {
        CYSearchPill(
            prompt: Text(LocalizedStringKey(SearchDiscoveryFilterParity.searchPromptKey(onResults: usesResultPrompt))),
            text: Binding(
                get: { searchModel.keyword },
                // Typing edits the keyword only; clearing (⊗) also resets the filter, as the old ✕ did.
                set: { value in
                    if value.isEmpty { setKeyword("") } else { searchModel.keyword = value }
                }
            ),
            identifier: "searchMap.searchField",
            onSubmit: { searchModel.submit() }
        )
    }

    /// MP `cy-btn variant=ghost size=xs` 筛选: glass fill (`--cy-bg-glass` rgba(28,28,30,.82)), `--cy-comp-btn-radius`
    /// 24rpx, 8rpx side padding, 24rpx / 600 label after the 32rpx `icon_cat` glyph (8rpx gap), 88rpx tall.
    private var inlineFilterButton: some View {
        Button { openFilters() } label: {
            HStack(spacing: MPMetrics.rpx(8)) {
                Image(systemName: "square.grid.2x2")
                    .cyText(.caption, weight: .semibold)
                    .frame(width: MPMetrics.rpx(32), height: MPMetrics.rpx(32))
                    .accessibilityHidden(true)
                Text("searchMap.filters")
                    .cyText(.caption, weight: .semibold)
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, MPMetrics.rpx(16))
            .frame(minWidth: CYDS.Size.touch, minHeight: max(MPMetrics.rpx(88), CYDS.Size.touch))
            .background(Self.ghostFill, in: RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
        }
        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
        .fixedSize(horizontal: true, vertical: false)
        .pageTemplateControl(label: Text("searchMap.filters"), traits: .isButton)
        .accessibilityIdentifier("searchMap.filters")
    }

    private var categoryGridColumns: [GridItem] {
        // MP `.type-list .li { width: 50% }` with 12rpx item margins: 24rpx between tiles.
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: MPMetrics.rpx(24))]
            : [
                GridItem(.flexible(), spacing: MPMetrics.rpx(24)),
                GridItem(.flexible(), spacing: MPMetrics.rpx(24))
            ]
    }

    /// MP search2 literal values (search2/index.wxss + cy-btn / common.wxss), vf-home-search 12-11.
    /// `.wp`: 24rpx page inset under the page title.
    private static var wpInset: CGFloat { MPMetrics.rpx(24) }
    /// `cy-btn--ghost` on the player side: `--cy-bg-glass` rgba(28,28,30,.82).
    private static var ghostFill: Color { CYDS.Tone.card.opacity(0.82) }
    /// `.hot-keys .li` border: 1rpx `--cy-border-line` (= `--cy-color-border-strong` rgba(255,255,255,.16)).
    private static var chipStroke: Color { Color.white.opacity(0.16) }
    /// `.type-list .item` fill: `--cy-bg-card` (= `--cy-color-bg-surface`, a near-black step above the page).
    private static var tileFill: Color { Color.white.opacity(0.04) }

    @ViewBuilder private var suggestions: some View {
        let context = categoryRecovery.context(for: categoryOwner)
        VStack(alignment: .leading, spacing: 0) {
        // Mini-program 搜索历史 (`hot-keys` block, search2 wxml:19-34): recent keywords as the same wrapping chips as
        // 推荐搜索, with 清空 on the header line. A single keyword is removed from its chip's context menu / VoiceOver action.
        // MP `.hot-keys { margin: 64rpx 0 }` (adjacent margins collapse to one 64rpx gap).
        if !history.isEmpty {
            VStack(alignment: .leading, spacing: MPMetrics.rpx(30)) {
                HStack(alignment: .firstTextBaseline) {
                    sectionTitle("search.r3.recent")
                    Spacer()
                    Button { if historyStore.clear(namespace: historyNamespace) { history = [] }; historyFailure = historyStore.failed } label: {
                        Text("search.r3.history.clearAll")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                        .accessibilityIdentifier("searchMap.clearHistory")
                        .accessibilityLabel(Text("searchMap.clearHistory.a11y"))
                }
                capsuleLayout {
                    ForEach(Array(history.enumerated()), id: \.element) { index, keyword in
                        Button { setKeyword(keyword); Task { await search() } } label: {
                            keywordChip(keyword)
                        }
                        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                        .disabled(!reader.isConfigured)
                        .cyFluidSearchBead(index: index, isVisible: isVisible)
                        .contextMenu {
                            Button(role: .destructive) { removeHistory(keyword) } label: {
                                Label { Text("search.r3.history.remove.a11y \(keyword)") } icon: { Image(systemName: "trash") }
                            }
                        }
                        .accessibilityLabel(Text(verbatim: keyword))
                        .accessibilityAction(named: Text("search.r3.history.remove.a11y \(keyword)")) { removeHistory(keyword) }
                        .accessibilityIdentifier("searchMap.history.\(index)")
                    }
                }
            }
            .padding(.horizontal, Self.wpInset)
            .padding(.top, MPMetrics.rpx(64))
        }
        if !recommendedKeywords.isEmpty {
            VStack(alignment: .leading, spacing: MPMetrics.rpx(30)) {
                sectionTitle("searchMap.recommended")
                // MP `hot-keys .li` chips: wrapping flow of outlined 88rpx chips directly on the page.
                capsuleLayout {
                    ForEach(Array(recommendedKeywords.enumerated()), id: \.offset) { index, keyword in
                        Button {
                            setKeyword(keyword); Task { await search() }
                        } label: {
                            keywordChip(keyword)
                        }
                        .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                        .disabled(!reader.isConfigured)
                        .cyFluidSearchBead(index: index, isVisible: isVisible)
                        .accessibilityLabel(Text(verbatim: keyword))
                        .accessibilityIdentifier("searchMap.recommended.\(index)")
                    }
                }
            }
            .padding(.horizontal, Self.wpInset)
            .padding(.top, MPMetrics.rpx(64))
        }
        // 类别 hides once the directory is known to be empty; loading and failure still show.
        if categoryPending || categoryFailed || !categories.isEmpty {
            VStack(alignment: .leading, spacing: MPMetrics.rpx(30)) {
                sectionTitle("searchMap.categories")
                if categoryPending {
                    // MP search2 §3.12: the 类别 first load draws the 2-column cards' own shape (skeleton), not loading text.
                    categorySkeleton
                } else if categoryFailed {
                    SearchMapIssue(key: "searchMap.categoryFailed") {
                        guard !showsFilters, let context else { return }
                        _ = categoryRecovery.retry(in: context)
                    }
                    .padding(CYDS.Space.x4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                }
                if !categories.isEmpty {
                    // MP `type-list`: 50 %-wide tiles with 12rpx margins: `--cy-bg-card` fill, 10rpx padding, 16rpx
                    // corners, a 68 × 72rpx icon box 20rpx before the 24rpx bold name.
                    LazyVGrid(columns: categoryGridColumns, spacing: MPMetrics.rpx(24)) {
                        ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                            let isSelected = filter.categoryID == category.id
                            Button {
                                guard !showsFilters, let context, categoryRecovery.accepts(context) else { return }
                                var next = filter; next.categoryID = category.id; applyFilter(next)
                            } label: {
                                categoryTile(name: category.name, symbol: SearchCategorySymbol.name(for: category.name), isSelected: isSelected)
                            }
                            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                            .cyFluidSearchBead(index: index, isVisible: isVisible)
                            .accessibilityLabel(Text(verbatim: category.name))
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .accessibilityIdentifier("searchMap.category.\(category.id)")
                        }
                    }
                    .padding(.horizontal, MPMetrics.rpx(12))
                }
            }
            .padding(.horizontal, Self.wpInset)
            .padding(.top, MPMetrics.rpx(64))
        }
        }
    }
    /// One MP `.type-list .li .item`: the icon box, the name; the selected tile is outlined (MP `.li.active`).
    private func categoryTile(name: String, symbol: String, isSelected: Bool) -> some View {
        HStack(spacing: MPMetrics.rpx(20)) {
            Image(systemName: symbol)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: MPMetrics.rpx(68), height: MPMetrics.rpx(72))
                .accessibilityHidden(true)
            Text(verbatim: name)
                .cyText(.caption, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(MPMetrics.rpx(10))
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
        .background(isSelected ? CYDS.Tone.card : Self.tileFill,
                    in: RoundedRectangle(cornerRadius: MPMetrics.rpx(16), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MPMetrics.rpx(16), style: .continuous)
                .strokeBorder(isSelected ? CYDS.Tone.text : Color.clear, lineWidth: CYDS.Size.hairline)
        )
        .contentShape(RoundedRectangle(cornerRadius: MPMetrics.rpx(16), style: .continuous))
    }
    private var mapExplorerCompactButton: some View {
        Button { openMapExplorer() } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "map.fill")
                    .cyText(.caption, weight: .semibold)
                Text("globalSearch.map.compact")
                    .cyText(.caption, weight: .semibold)
            }
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.chip)
            .cyGlass(in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("globalSearch.mapExplorerEntry")
        .accessibilityLabel(Text("globalSearch.map.explore"))
    }

    private var mapExplorerSheet: some View {
        NavigationStack {
            SearchMapExplorerGapView(
                keyword: $mapExplorerKeyword,
                categories: mapExplorerCategories,
                selectedCategoryID: $mapExplorerCategoryID,
                places: mapExplorerPlaces,
                isLoading: loading,
                locationDenied: false,
                onSearch: submitMapExplorerSearch,
                onOpenLocationSettings: {},
                onOpenInMaps: openMapExplorerPlaceInMaps,
                onSelectPlace: openMapExplorerPlaceDetail
            )
            .navigationDestination(item: $mapExplorerDestination) { dest in
                destination(dest)
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CYDS.Tone.bg)
    }

    private var mapExplorerCategories: [SearchMapCategoryChip] {
        categories.map { SearchMapCategoryChip(id: $0.id, name: $0.name) }
    }

    private var mapExplorerPlaces: [SearchMapPlaceItem] {
        let rows = retainedResults.snapshot(in: resultContext)?.results.rows.filter(showsRow) ?? []
        let baseLat = 31.2304
        let baseLon = 121.4737
        return rows.enumerated().map { index, row in
            let ring = Double((index % 5) - 2) * 0.008
            let step = Double((index / 5) - 1) * 0.007
            let kindText = appLocalized(Self.mapKindLabelKey(for: row.kind), locale: locale)
            let subtitle = row.detail ?? row.tags.first ?? ""
            return SearchMapPlaceItem(
                id: row.id,
                title: row.title,
                subtitle: subtitle,
                address: subtitle.isEmpty ? kindText : subtitle,
                latitude: baseLat + ring,
                longitude: baseLon + step,
                kindLabel: kindText
            )
        }
    }

    private static func mapKindLabelKey(for kind: GlobalSearchKind) -> String.LocalizationValue {
        switch kind {
        case .topic: return "globalSearch.mapKind.topic"
        case .activity: return "globalSearch.mapKind.activity"
        case .club: return "globalSearch.mapKind.club"
        case .merchant: return "globalSearch.mapKind.merchant"
        }
    }

    private func openMapExplorer() {
        mapExplorerKeyword = filter.keyword
        mapExplorerCategoryID = filter.categoryID
        mapExplorerDestination = nil
        showsMapExplorer = true
    }

    private func submitMapExplorerSearch() {
        var next = filter
        next.keyword = mapExplorerKeyword
        next.categoryID = mapExplorerCategoryID
        setKeyword(mapExplorerKeyword)
        applyFilter(next)
    }

    private func openMapExplorerPlaceInMaps(_ place: SearchMapPlaceItem) {
        let encoded = place.title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "maps://?ll=\(place.latitude),\(place.longitude)&q=\(encoded)") else { return }
        openURL(url)
    }

    private func openMapExplorerPlaceDetail(_ place: SearchMapPlaceItem) {
        let rows = retainedResults.snapshot(in: resultContext)?.results.rows ?? []
        guard let row = rows.first(where: { $0.id == place.id }) else { return }
        mapExplorerDestination = row.destination
    }

    private enum MapRoute: String, Hashable, Identifiable { case city, nearby, shops
        var id: Self { self }
    }
    private func recordRoute(_ route: MapRoute) {
        var list = (UserDefaults.standard.stringArray(forKey: globalSearchRecentRoutesKey) ?? []).filter { $0 != route.rawValue }
        list.insert(route.rawValue, at: 0)
        UserDefaults.standard.set(Array(list.prefix(4)), forKey: globalSearchRecentRoutesKey)
    }
    /// Mini-program `search-actions` (search2 wxml:82-87): one full-width ghost `cy-btn` 在地图上找 (gps 32rpx glyph,
    /// glass fill, 24rpx corners, 88rpx tall, 28rpx / 700) as the page's last block, 48rpx below 类别. The native nearby /
    /// shops / map-explorer entries stay reachable from the compact 更多查找方式 square beside it.
    private var mapSection: some View {
        HStack(spacing: MPMetrics.rpx(24)) {
            Button { mapRoute = .city } label: {
                HStack(spacing: MPMetrics.rpx(12)) {
                    Image(systemName: "location.north.line")
                        .cyText(.bodyCompact, weight: .bold)
                        .accessibilityHidden(true)
                    Text("searchMap.citySearch")
                        .cyText(.bodyCompact, weight: .bold)
                }
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, minHeight: max(MPMetrics.rpx(88), CYDS.Size.touch))
                .background(Self.ghostFill, in: RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
            }
            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
            .pageTemplateControl(label: Text("searchMap.citySearch"), traits: .isButton)
            .accessibilityIdentifier("searchMap.citySearch")
            moreWaysMenu(includesNearby: true)
        }
        .padding(.horizontal, Self.wpInset)
        .padding(.top, MPMetrics.rpx(48) - CYDS.Space.x5)
    }
    private func moreWaysMenu(includesNearby: Bool) -> some View {
        Menu {
            if hostsField {
                Button { openMapExplorer() } label: { Label { Text("globalSearch.map.explore") } icon: { Image(systemName: "map.fill") } }
                    .accessibilityIdentifier("globalSearch.mapExplorerEntry")
            }
            if includesNearby {
                Button { mapRoute = .nearby } label: { Label("searchMap.nearby", systemImage: "location") }
            }
            if !hidesMerchants {
                Button { mapRoute = .shops } label: { Label("merchant.discover.title", systemImage: "storefront") }
                    .accessibilityIdentifier("merchant.discover.entry")
            }
        } label: {
            Image(systemName: "ellipsis")
                .cyText(.body, weight: .medium)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: max(MPMetrics.rpx(88), CYDS.Size.touch), height: max(MPMetrics.rpx(88), CYDS.Size.touch))
                .background(Self.ghostFill, in: RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
        }
        .pageTemplateControl(
            label: Text(LocalizedStringResource("searchMap.moreWays", defaultValue: "More ways to find")),
            traits: .isButton
        )
        .accessibilityIdentifier("searchMap.more")
    }
    /// P42: redacted 2-column cards in the same grid as the loaded 类别, no shimmer, not hittable.
    private var categorySkeleton: some View {
        LazyVGrid(columns: categoryGridColumns, spacing: MPMetrics.rpx(24)) {
            ForEach(0..<4, id: \.self) { _ in
                categoryTile(name: "Category", symbol: "square.grid.2x2", isSelected: false)
            }
        }
        .padding(.horizontal, MPMetrics.rpx(12))
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("search.r3.loading.categories"))
        .accessibilityIdentifier("globalSearch.category.loading")
    }
    /// Wrapping chip row; a plain column at accessibility sizes so no chip is clipped (P12).
    private var capsuleLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(TemplateChipFlow(spacing: MPMetrics.rpx(20)))
    }
    private func removeHistory(_ keyword: String) {
        history = historyStore.remove(keyword, namespace: historyNamespace, current: history)
        historyFailure = historyStore.failed
    }
    /// MP `hot-keys .li`: one outlined dark chip, shared by 搜索历史 and 推荐搜索 (user data, so verbatim).
    /// MP `.hot-keys .li`: 24rpx label, 88rpx tall, 24rpx side padding, `--cy-radius-md` 24rpx corners, 1rpx
    /// `--cy-border-line` outline, no fill; 20rpx between chips.
    private func keywordChip(_ keyword: String) -> some View {
        Text(verbatim: keyword)
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text)
            .lineLimit(1)
            .padding(.horizontal, MPMetrics.rpx(24))
            .frame(minHeight: max(MPMetrics.rpx(88), CYDS.Size.touch))
            .overlay(
                RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous)
                    .strokeBorder(Self.chipStroke, lineWidth: CYDS.Size.hairline)
            )
            .contentShape(RoundedRectangle(cornerRadius: MPMetrics.rpx(24), style: .continuous))
    }
    /// MP `.g-type1`: 28rpx bold in the title ink, 30rpx above the content.
    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .cyText(.bodyCompact, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .accessibilityAddTraits(.isHeader)
    }
    @ViewBuilder private func results(_ value: GlobalSearchResults, retainedKinds: [GlobalSearchKind]) -> some View {
        // Design System v2 Tier 3: ONLY the clean Apple Games `CYFilterChip` rail remains on the standalone search
        // results screen (no redundant segmented `.searchScopes` picker above 筛选).
        if (hostsField || !searchModel.isPresented), searchModel.kinds.count > 1 {
            resultScopeChips
                .padding(.horizontal, CYDS.Space.pageX)
        }
        if (loading && !value.rows.isEmpty) || !retainedKinds.isEmpty || !value.gatedKinds.isEmpty || !value.deniedKinds.isEmpty || !value.failedKinds.isEmpty {
            CYGroupedSectionCard {
                if loading && !value.rows.isEmpty {
                    Text("globalSearchRetention.refreshing").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("globalSearchRetention.refreshing")
                }
                if !retainedKinds.isEmpty {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("globalSearchRetention.stale")
                        ForEach(retainedKinds, id: \.self) { kind in Label(kind.titleKey, systemImage: "clock.arrow.circlepath") }
                    }.cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("globalSearchRetention.stale")
                }
                if !value.gatedKinds.isEmpty {
                    Label("searchMap.partialSignIn", systemImage: "lock").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("searchMap.guestGate")
                    if let onSignIn {
                        Button("searchMap.signIn", action: onSignIn)
                            .buttonStyle(.cy(.text, fullWidth: false))
                    }
                }
                if value.deniedKinds.contains(.club) {
                    // MP search2/result cy-inline-error 当前身份不能搜索俱乐部 (club/list 403); the other lanes stay listed.
                    Label("globalSearch.clubDenied", systemImage: "person.crop.circle.badge.xmark").cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("globalSearch.clubDenied")
                }
                if !value.failedKinds.isEmpty {
                    // Mini-program info banner: one line of copy with 重试本页 trailing, stacking vertically at >= .xxLarge.
                    Group {
                        if dynamicTypeSize >= .xxLarge {
                            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                                HStack(alignment: .top, spacing: CYSpacing.md) {
                                    Image(systemName: "info.circle").foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                                    Text(LocalizedStringKey(Self.failureKey(value)))
                                        .cyText(.body)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Button("searchMap.retryPage") { Task { await search() } }
                                    .buttonStyle(.cy(.text, fullWidth: false))
                            }
                        } else {
                            HStack(spacing: CYSpacing.md) {
                                Image(systemName: "info.circle").foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                                Text(LocalizedStringKey(Self.failureKey(value)))
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: CYSpacing.sm)
                                Button("searchMap.retryPage") { Task { await search() } }
                                    .buttonStyle(.cy(.text, fullWidth: false))
                            }
                        }
                    }
                    .accessibilityIdentifier("searchMap.partialFailure")
                }
            }
        }
        let visible = value.rows.filter(showsRow)
        Group {
            // pages/search2/index readiness: a failed/gated player lane beside empty lanes is unknown, not "no results".
            if !loading, GlobalSearchEntryReadiness.phase(configured: reader.isConfigured, loading: loading, issueKey: nil,
                                                          results: value) == .unknown {
                CYGroupedSectionCard {
                    Label("searchMap.unknownResults", systemImage: "questionmark.circle")
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("searchMap.unknown")
                }
            }
            if value.showsEmptyState(for: selectedKind, isLoading: loading) {
                // Liquid Dark (12-10, ref 1685): the hairline empty card. G8-pages home-search: MP search2/result cy-empty
                // is 没有找到 with `sub=""` (no tip line); mp-states r3: its one action is the MP footer 刷新.
                CYLiquidEmptyState(
                    systemImage: "magnifyingglass",
                    title: "globalSearch.empty",
                    actionTitle: "searchMap.refreshResults",
                    showsOr: false,
                    titleIdentifier: "searchMap.empty",
                    actionIdentifier: "searchMap.refreshResults"
                ) {
                    _ = Task { await search() }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            if !visible.isEmpty {
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, row in
                        NavigationLink { destination(row.destination) } label: {
                            GlobalSearchResultCard(row: row, offline: reader.isOfflineExample)
                        }
                        .buttonStyle(.plain)
                        .cyFluidSearchBead(index: index, isVisible: !loading)
                        .accessibilityIdentifier("searchMap.result.\(row.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: selectedKind)
        // MP wave2 a13a2980 (discover-search.js PLAYER_TAB_KEY): for players a topic template is a 主题, so it also
        // lists under the 主题 tab. Merchants keep templates on the all-results page only.
        if selectedKind == .topic, themeDomain != .merchant, let templateResults {
            let topicTemplates = templateResults.rows.filter { $0.kind == .topicTemplate }
            if !topicTemplates.isEmpty {
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(topicTemplates) { row in
                        NavigationLink { templateLanes?.destination(row) } label: {
                            GlobalSearchTemplateCard(row: row)
                        }
                        .buttonStyle(.plain)
                        .disabled(row.previewOnly)
                        .accessibilityIdentifier("searchMap.templateResult.\(row.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        if selectedKind == nil, let templateResults, !templateResults.rows.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                sectionTitle("searchMap.templates")
                    .padding(.horizontal, CYDS.Space.pageX + CYDS.Space.x1)
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(templateResults.rows) { row in
                        NavigationLink { templateLanes?.destination(row) } label: {
                            GlobalSearchTemplateCard(row: row)
                        }
                        .buttonStyle(.plain)
                        .disabled(row.previewOnly)
                        .accessibilityIdentifier("searchMap.templateResult.\(row.id)")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
        }
        if !loading, selectedKind == nil {
            UnifiedSearchEntry(keyword: filter.keyword, keywordOnly: unifiedKeywordOnly,
                               onRows: { unifiedReplacesLanes = $0 }, destination: destination)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        // Mini-program result footer: "内容已加载完" under results; "刷新搜索结果" also stays on an empty or failed page.
        if !loading, !value.showsEmptyState(for: selectedKind, isLoading: loading) {
            VStack(spacing: CYSpacing.xs) {
                if !visible.isEmpty {
                    Text("searchMap.endOfResults").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                Button("searchMap.refreshResults") { Task { await search() } }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("searchMap.refreshResults")
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    /// Player lanes read the page model (em dash when failed or gated); merchant keeps its own count.
    /// MP `search2/result` `cy-tabs variant="chip"`: 全部 then each kind with its settled count.
    private var resultScopeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYSpacing.sm) {
                CYFilterChip("searchMap.all", systemImage: CYChipIcons.all, isSelected: searchModel.scope == nil) { searchModel.scope = nil }
                    .cyFluidSearchBead(index: 0, isVisible: !loading)
                ForEach(Array(searchModel.kinds.enumerated()), id: \.element) { index, kind in
                    CYFilterChip(kind.titleKey, systemImage: Self.scopeIcon(for: kind), count: Int(searchModel.scopeCounts[kind] ?? ""),
                                 isSelected: searchModel.scope == kind) { searchModel.scope = kind }
                        .cyFluidSearchBead(index: index + 1, isVisible: !loading)
                }
            }
        }
        // mp-home r3 (continue 38, ADA d2-search-results zh): the last chip was cut flat at the row inset ("商"), so
        // the row did not read as scrollable. Chips now run on to the screen edge, like the 首页 city rail.
        .scrollClipDisabled()
        // Next round (motion): switching the result scope ticks like a segmented control.
        .sensoryFeedback(.selection, trigger: searchModel.scope)
        .accessibilityIdentifier("searchMap.resultScopes")
    }
    private static func scopeIcon(for kind: GlobalSearchKind) -> String {
        switch kind {
        case .topic: return "map"
        case .activity: return "calendar"
        case .club: return "person.3"
        case .merchant: return "storefront"
        }
    }
    /// MP search2/result `publish()` (index.js:178-184): every lane failed → 搜索服务暂不可用，请重试; some failed with no
    /// rows → 部分搜索没有完成，请重试后再确认结果; some failed beside rows → 部分搜索没有完成，结果可能不全.
    static func failureKey(_ value: GlobalSearchResults) -> String {
        if value.allFailed { return "searchMap.allFailed" }
        return value.rows.isEmpty ? "searchMap.partialFailureNoResults" : "searchMap.partialFailure"
    }
    private func countText(_ value: GlobalSearchResults, _ kind: GlobalSearchKind) -> String {
        GlobalSearchEntryReadiness.countText(value, kind: kind) ?? String(value.count(kind))
    }
    private func applyFilter(_ next: GlobalSearchQuery) {
        // Invalidate synchronously, including category-only searches cleared to an empty query.
        filtersConsumed = next.isNarrowed
        filter = next; invalidate(); Task { await search() }
    }
    private func setKeyword(_ value: String) {
        if !searchModel.keyword.utf8.elementsEqual(value.utf8) { searchModel.keyword = value }
        guard !filter.keyword.utf8.elementsEqual(value.utf8) else { return }
        invalidate(); filter.keyword = value
    }
    private func invalidate() {
        retainedResults.invalidate(); phase = .idle
        searchModel.scope = nil; searchModel.scopeCounts = [:]
    }
    private func prepare() async {
        guard !Task.isCancelled else { return }
        if preparedOwner != readOwner {
            preparedOwner = readOwner; invalidate()
            history = historyStore.read(namespace: historyNamespace); historyFailure = historyStore.failed
        }
        updateCategoryPresentation()
    }
    /// Keyboard Search and the search button. No keyword and no category is a prompt, not a request.
    private func submitSearch() {
        if filtersConsumed, filter.isNarrowed { filtersConsumed = false; filter = filter.keywordOnly(); invalidate() }
        guard filter.canSearch else {
            emptySearchNotice = LocalizedStringKey("searchMap.needKeywordOrCategory")
            return
        }
        emptySearchNotice = nil
        Task { await search() }
    }
    private func search() async {
        let query = filter
        guard isVisible else { return }
        guard reader.isConfigured else { return }
        guard query.canSearch else {
            // MP: no keyword, category, date or narrowed price → toast('请输入关键词或选择类别').
            let narrowedPrice = (query.minimumPrice ?? 0) > 0 || (query.maximumPrice.map { $0 < 1000 } ?? false)
            if query.startDate == nil, query.endDate == nil, !narrowedPrice { emptySearchToast = "searchMap.emptySubmit" }
            return
        }
        let captured = resultContext
        let ticket = retainedResults.begin(in: captured)
        phase = .loading
        do {
            let value = try await reader.search(query)
            guard !Task.isCancelled, isVisible, filter == query, retainedResults.accepts(ticket, in: resultContext) else { return }
            phase = .loaded(())
            retainedResults.finish(value, ticket: ticket, in: resultContext)
            searchModel.scopeCounts = Dictionary(uniqueKeysWithValues: searchKinds.map { ($0, countText(value, $0)) })
            // VoiceOver: results replace the suggestions in place, so say how many arrived.
            let found = value.rows.filter(showsRow).count
            AccessibilityNotification.Announcement(found == 0
                ? appLocalized("globalSearch.empty", locale: locale)
                : appLocalized("globalSearch.resultsAnnounced \(found)", locale: locale)).post()
            history = historyStore.add(query.keyword, namespace: historyNamespace, current: history); historyFailure = historyStore.failed
        } catch {
            guard isVisible, retainedResults.accepts(ticket, in: resultContext) else { return }
            retainedResults.fail(ticket, in: resultContext)
            phase = error is CancellationError ? .idle : .failed(SearchMapIssue.key(error), retry: nil)
        }
    }
}

private let globalSearchRecentRoutesKey = "globalSearch.recentRoutes.v1"

// MARK: - Page chrome (P-022)

extension View {
    /// Standalone search owns its own bold top-left `搜索` header and inline search+filter row (matching MP `search2`),
    /// so navigation chrome stays minimal and transparent; a hosted page (首页) leaves chrome to the host.
    @MainActor @ViewBuilder fileprivate func globalSearchPageChrome(_ ownSession: GlobalSearchSession?) -> some View {
        if ownSession != nil {
            self
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .cyTransparentEdgeNav()
                .cyHideTabBar()
        } else {
            self
        }
    }
}

/// mp-home r3 (00:10 sweep d2-search / d2-search-results): demo wording must not appear in a rendered fixture.
@MainActor protocol SearchMapOfflineNoteHiding { var hidesOfflineExampleNote: Bool { get } }

/// mp-home r3 (P41): the MP `search2/result` empty state is 没有找到 with no sub line; the description now quotes the
/// query and gives one tip, so no-results reads as a turn, not a wall. Category-only searches show the tip alone.
struct GlobalSearchEmptyDescription: View {
    let keyword: String

    private var trimmed: String { keyword.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: CYSpacing.xs) {
            if !trimmed.isEmpty {
                Text("globalSearch.emptyQuery \(trimmed)")
            }
            Text("searchMap.emptyHint")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("globalSearch.emptyDescription")
    }
}

/// mp-home r3 (P42; MP `search2/result` loading): three redacted result rows in place of a centred spinner.
/// The scope chips, field and title stay live; nothing shimmers (Reduce Motion safe).
struct GlobalSearchLoadingSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: CYDS.Space.x3) {
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .fill(CYDS.Tone.raised)
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "Placeholder result name")
                            .cyText(.cardTitle)
                        Text(verbatim: "Placeholder distance and area line")
                            .cyText(.meta)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, 2)
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("search.r3.loading.results"))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("searchMap.loading")
    }
}

/// Bundled photographic cover art for search result thumbnails when offline or without a remote image URL.
private enum GlobalSearchFallbackArt {
    private static let topicCovers: [Image] = [
        MPAsset.BannerCover.feNight,
        MPAsset.BannerCover.pagesTemplatedetailArtCoversTopicTreasureHunter,
        MPAsset.BannerCover.feCoffee,
        MPAsset.BannerCover.pagesTemplatedetailArtCoversTopicOldMovie
    ]
    private static let activityCovers: [Image] = [
        MPAsset.BannerCover.event,
        MPAsset.BannerCover.homeBannerFriends,
        MPAsset.BannerCover.feFriends,
        MPAsset.BannerCover.cityCamera
    ]
    private static let clubCovers: [Image] = [
        MPAsset.BannerCover.homeBannerClub,
        MPAsset.BannerCover.clubCoverDefault,
        MPAsset.BannerCover.feMove
    ]
    private static let merchantCovers: [Image] = [
        MPAsset.BannerCover.feTea,
        MPAsset.BannerCover.homeBannerMerchant,
        MPAsset.BannerCover.pagesTemplatedetailArtCoversTopicFlavorTour,
        MPAsset.BannerCover.mer1
    ]

    static func image(for kind: GlobalSearchKind, title: String) -> Image {
        if kind == .topic, let art = TemplateShelfArt.topicCover(title) { return art }
        if kind == .activity, let art = TemplateShelfArt.gameCover(title) { return art }
        let bucket: [Image]
        switch kind {
        case .topic: bucket = topicCovers
        case .activity: bucket = activityCovers
        case .club: bucket = clubCovers
        case .merchant: bucket = merchantCovers
        }
        let seed = title.utf8.reduce(0) { $0 &+ Int($1) }
        return bucket[abs(seed) % bucket.count]
    }

    static func templateImage(for row: GlobalTemplateSearchRow) -> Image {
        if row.kind == .topicTemplate, let art = TemplateShelfArt.topicCover(row.title) { return art }
        if row.kind != .topicTemplate, let art = TemplateShelfArt.gameCover(row.title) { return art }
        let bucket = row.kind == .topicTemplate ? topicCovers : activityCovers
        let seed = row.title.utf8.reduce(0) { $0 &+ Int($1) }
        return bucket[abs(seed) % bucket.count]
    }
}

/// Leading 56×56 cover thumbnail (or circular avatar for clubs) that always renders rich photography.
private struct GlobalSearchThumb: View {
    let url: URL?
    let fallback: Image
    let isCircular: Bool

    var body: some View {
        Group {
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallback.resizable().scaledToFill()
                    }
                }
            } else {
                fallback.resizable().scaledToFill()
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(isCircular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)))
        .accessibilityHidden(true)
    }
}

/// Search result card: progressive-blur photo card when a live topic/activity has a remote cover,
/// otherwise a crisp dark Revolut card with a 56×56 leading cover thumbnail (or circular avatar for clubs).
private struct GlobalSearchResultCard: View {
    let row: GlobalSearchRow
    let offline: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private var coverURL: URL? { offline ? nil : QuestifyCardArtwork.safeURL(row.imageURL) }
    private var usesPhotoCard: Bool {
        (row.kind == .topic || row.kind == .activity) && !typeSize.isAccessibilitySize && coverURL != nil
    }
    private var fallbackArt: Image { GlobalSearchFallbackArt.image(for: row.kind, title: row.title) }

    var body: some View {
        if usesPhotoCard, let url = coverURL {
            CYPhotoCard(aspectRatio: 16 / 10) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallbackArt.resizable().scaledToFill()
                    }
                }
            } caption: {
                Text(row.kind.titleKey)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                Group {
                    if row.title.isEmpty { Text("searchMap.untitled") } else { Text(verbatim: row.title) }
                }
                .cyText(.cardTitle)
                .lineLimit(2)
                if let detail = row.detail, !detail.isEmpty {
                    Text(verbatim: detail)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.82))
                        .lineLimit(1)
                }
                if !row.tags.isEmpty {
                    Text(verbatim: row.tags.prefix(3).joined(separator: " · "))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.75))
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                GlobalSearchThumb(url: coverURL, fallback: fallbackArt, isCircular: row.kind == .club)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Group {
                        if row.title.isEmpty { Text("searchMap.untitled") } else { Text(verbatim: row.title) }
                    }
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    if let detail = row.detail, !detail.isEmpty {
                        Text(verbatim: detail)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                    }
                    HStack(spacing: CYDS.Space.x2) {
                        Text(row.kind.titleKey)
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, 2)
                            .background(CYDS.Tone.raised, in: Capsule())
                        if let firstTag = row.tags.first, !firstTag.isEmpty {
                            Text(verbatim: firstTag)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Progressive-blur photo card for template search results with covers (`CYPhotoCard`),
/// falling back to a dark Revolut card with a 56×56 leading cover thumbnail.
private struct GlobalSearchTemplateCard: View {
    let row: GlobalTemplateSearchRow
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.themeDomain) private var themeDomain

    private var coverURL: URL? { QuestifyCardArtwork.safeURL(row.imageURL) }
    private var fallbackArt: Image { GlobalSearchFallbackArt.templateImage(for: row) }
    private var kindKey: LocalizedStringKey {
        if themeDomain == .merchant { return row.kind == .topicTemplate ? "searchMap.kind.topicTemplate" : "searchMap.kind.playTemplate" }
        return row.kind == .topicTemplate ? "searchMap.kind.topic" : "discovery.games"
    }

    var body: some View {
        if !typeSize.isAccessibilitySize, let url = coverURL {
            CYPhotoCard(aspectRatio: 16 / 10) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallbackArt.resizable().scaledToFill()
                    }
                }
            } caption: {
                Text(kindKey)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                Text(verbatim: row.title)
                    .cyText(.cardTitle)
                    .lineLimit(2)
                if let detail = row.detail, !detail.isEmpty {
                    Text(verbatim: detail)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.82))
                        .lineLimit(2)
                }
                if row.previewOnly {
                    Text("searchMap.template.previewOnly")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.75))
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                GlobalSearchThumb(url: coverURL, fallback: fallbackArt, isCircular: false)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: row.title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    if let detail = row.detail, !detail.isEmpty {
                        Text(verbatim: detail)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(1)
                    }
                    HStack(spacing: CYDS.Space.x2) {
                        Text(kindKey)
                            .cyText(.caption, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, 2)
                            .background(CYDS.Tone.raised, in: Capsule())
                        if row.previewOnly {
                            Text("searchMap.template.previewOnly")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !row.previewOnly {
                    Image(systemName: "chevron.right")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }
}
