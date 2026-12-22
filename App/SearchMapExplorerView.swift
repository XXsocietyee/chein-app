import SwiftUI

@MainActor struct SearchMapExplorerView<Destination: View>: View {
    enum Mode: String { case city, nearby }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    let reader: any SearchMapReading
    let mode: Mode
    let destination: (SearchMapDestination) -> Destination
    var onSignIn: (() -> Void)?
    @State private var filter: GlobalSearchQuery
    @State private var area: RoamSearchArea?
    @State private var tag = ""
    @State private var cityRole = ""
    @State private var sortType = 1
    @State private var showsArea = false
    @State private var showsFilters = false
    @State private var mapEnabled = true
    @State private var mapLayers = SearchMapLayerVisibility()
    @State private var layerNavigation: SearchMapLayerNavigation?
    @State private var publicLayerNavigation: MapPublicLayerDetailRoute?
    @State private var mapCameraIdentityArea: RoamSearchArea?
    @State private var categories: [DiscoveryCategory] = []
    @State private var categoryFailed = false
    @State private var cityResults: CityNodeSearchResults?
    @State private var pagination = SearchMapPagination()
    @State private var refresh = SearchMapRefresh()
    @State private var refreshOwnerActive = true
    @State private var nearbyResults: SearchMapNearbyResults?
    @State private var readOwner = ManualMapReadTaskOwner()
    @State private var loading = false
    /// R7-PC-A5-6: MP searchmap offline bar (pages/searchmap/index.wxml:81-85): 当前离线 + cache time + 重试连接.
    @Environment(\.searchMapConnectivity) private var injectedConnectivity
    @State private var ownConnectivity: SearchMapConnectivity?
    @State private var lastLoadedAt: Date?
    @State private var stillOffline = false
    @State private var issue: String?
    @State private var selectedPin: String?
    @State private var viewportSelection = SearchMapViewportSelection()
    @State private var viewportPresentationID = UUID()
    @State private var viewportFailed = false
    @State private var showsAllResults = false
    @AccessibilityFocusState private var selectionFocused: Bool
    @State private var gate = SearchMapQueryGate()
    @State private var categoryGate = SearchMapQueryGate()
    @State private var preparedScope: UUID?
    /// P41 清除筛选: bumped after the filters are cleared; the task re-searches the area once the onChange invalidations ran.
    @State private var clearedFiltersRequest = 0
    init(reader: any SearchMapReading, mode: Mode, initialFilter: GlobalSearchQuery = .init(),
         initialArea: RoamSearchArea? = nil, onSignIn: (() -> Void)? = nil,
         destination: @escaping (SearchMapDestination) -> Destination) {
        self.reader = reader; self.mode = mode; self.onSignIn = onSignIn; self.destination = destination
        _filter = State(initialValue: initialFilter); _area = State(initialValue: initialArea)
    }
    private struct MapPresentationIdentity: Hashable {
        let area: RoamSearchArea
        let scope: UUID
    }
    private var cityQuery: CityNodeSearchQuery? {
        // PG-007: the map request is always sort_type 1 (最近). 最热 is not offered.
        area.map { CityNodeSearchQuery(filter: filter, area: $0, tag: tag, cityRole: cityRole, sortType: 1) }
    }
    private var visibleCityResults: CityNodeSearchResults? {
        guard let query = cityQuery, pagination.matches(query: query, scope: reader.scope,
            manualAreaRevision: reader.manualAreaRevision) else { return nil }
        return cityResults
    }
    private var viewportContext: SearchMapViewportSelection.Context {
        .init(readerScope: reader.scope, manualAreaRevision: reader.manualAreaRevision, presentationID: viewportPresentationID)
    }
    private var pinSelectionContext: SearchMapLayerSelection {
        .init(readerID: ObjectIdentifier(reader), scope: reader.scope, manualAreaRevision: reader.manualAreaRevision,
              area: area, visibilityRevision: mapLayers.revision, pins: pins, presentationID: viewportPresentationID,
              activities: mapLayers.shows(.activities) && visibleCityResults != nil ? pagination.rows : [],
              cityPlaces: mapLayers.shows(.cityPlaces) ? visibleCityResults?.nodes ?? [] : [])
    }
    /// Capsule phase from the explorer's own rows; it never reads by itself.
    private var resultCapsule: SearchMapResultCapsule {
        let rows = visibleCityResults == nil ? [] : pagination.rows
        return .resolve(loading: loading, failed: visibleCityResults?.activityFailure != nil,
                        rows: rows.count, listOnly: rows.filter { !$0.hasValidCoordinates }.count)
    }
    var body: some View {
        ScrollViewReader { scroll in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // MP pages/searchmap order: the search + 筛选 row (`smapso_bar`), then the offline bar under it,
                // then the map and the result capsule.
                if mode == .city {
                    // The keyword field is the navigation bar's system search field (`.searchable` below);
                    // place suggestions for the typed keyword still list here.
                    EmptyView()
                        .modifier(MapPlaceSuggestions(keyword: filter.keyword, area: area))
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { filterControls }
                    VStack(alignment: .leading, spacing: 8) { filterControls }
                }
                if reader.isOfflineExample { Text("searchMap.offline").font(.caption).foregroundStyle(.secondary) }
                SearchMapOfflineBannerView(state: offlineBanner, stillOffline: stillOffline, retry: retryConnection)
                if let area, !area.label.isEmpty { Text(verbatim: area.label).font(.headline).accessibilityAddTraits(.isHeader) }
                if mode == .city { layerControls }
                // burn6 (std §5): one white primary on screen — while a pin's card shows its own primary action,
                // 搜索此区域 steps down to the stroked secondary.
                // QA-313: after the player moved the map, 搜索这一带 searches the moved map (the same confirmed read as
                // 搜索当前地图区域); otherwise the shown area (the 首页 city centre).
                Button { if !searchMovedMap() { startLoad() } } label: { Text("searchMap.searchArea").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(selectedPin == nil ? .primary : .secondary))
                    .disabled(area == nil || !reader.isConfigured || loading)
                    .accessibilityIdentifier("searchMap.searchArea")
                if visibleCityResults != nil { refreshControls }
                if let area {
                    if mapEnabled {
                        let capturedViewportContext = viewportContext
                        let capturedPinContext = pinSelectionContext
                        SearchMapCanvas(area: area, pins: pins, selectedID: selectedPin, offline: reader.isOfflineExample,
                            onViewportChange: { value in
                                guard capturedViewportContext == viewportContext, refreshOwnerActive, scenePhase == .active else { return }
                                viewportSelection.observe(value, context: capturedViewportContext); viewportFailed = false
                            }) { selectPin($0, rendered: capturedPinContext) }
                            .id(MapPresentationIdentity(area: mapCameraIdentityArea ?? area, scope: reader.scope))
                        if !reader.isOfflineExample { viewportControls }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Button("searchMap.showMap") { mapCameraIdentityArea = area; mapEnabled = true }.buttonStyle(.cy(.secondary, fullWidth: false))
                                .accessibilityIdentifier("searchMap.showMap")
                        }
                    }
                    SideQuestPlayerEntry(snapshot: SideQuestPlayerFlow.production)
                    if let selectedPin, pins.filter({ $0.id == selectedPin }).count == 1 { selectedPlaceSummary(selectedPin, area: area) }
                    // Mini-program result capsule under the map (pages/searchmap): 全部 N 个结果 opens the sheet.
                    if mode == .city, reader.isConfigured, mapLayers.shows(.activities), loading || visibleCityResults != nil {
                        SearchMapResultsCapsuleView(state: resultCapsule, retry: { startLoad() },
                                                    open: { showsAllResults = true })
                            .frame(maxWidth: .infinity)
                    }
                }
                if !reader.isConfigured { SearchMapIssue(key: "searchMap.notConfigured") }
                else if area == nil {
                    ContentUnavailableView {
                        Label("searchMap.areaRequired", systemImage: "location.slash")
                            .accessibilityIdentifier("searchMap.areaRequired")
                    }
                }
                // P10 + P42: redacted rows with the loading words as the VoiceOver label.
                else if loading { CYSkeleton(variant: .row, label: mode == .nearby ? "search.r3.loading.nearby" : "search.r3.loading.map").accessibilityIdentifier("searchMap.loading").listRowBackground(Color.clear) }
                else if let issue { SearchMapIssue(key: issue) { startLoad() } }
                if let result = visibleCityResults { cityContent(result) }
                if let result = nearbyResults { nearbyContent(result) }
                if let publicCoordinator = reader.publicLayerCoordinator {
                    MapPublicLayerSectionView(
                        coordinator: publicCoordinator,
                        reader: reader,
                        area: area,
                        selectedPin: selectedPin,
                        selectPin: { item in
                            let pinID = MapPublicLayerCoordinator.pinID(for: item.key)
                            publicCoordinator.selectItem(item.key)
                            selectPin(pinID, rendered: pinSelectionContext)
                        },
                        openDetail: { item in openPublicLayerDetail(item) },
                        destination: destination
                    )
                }
            }.padding()
        }
        .onChange(of: selectedPin) { _, value in
            guard value != nil else { return }
            scroll.scrollTo("selected-place-summary", anchor: .top)
            selectionFocused = true
        }
        .sensoryFeedback(.selection, trigger: selectedPin)
        }
        .task { if injectedConnectivity == nil, ownConnectivity == nil { ownConnectivity = SearchMapConnectivity() } }
        .onChange(of: pagination.rows.count) { _, count in if count > 0, isOnline { lastLoadedAt = Date() } }
        .onChange(of: isOnline) { wasOnline, nowOnline in
            if nowOnline { stillOffline = false }
            if SearchMapOfflineBanner.shouldRefreshOnReconnect(wasOnline: wasOnline, isOnline: nowOnline,
                                                               hasResults: !pagination.rows.isEmpty) { startLoad() }
        }
        .appNavigationTitle(key: mode == .city ? "searchMap.mapTitle" : "searchMap.nearby")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(SearchMapKeywordSearch(enabled: mode == .city, text: $filter.keyword))
        .cySheet(isPresented: $showsAllResults) {
            let renderedContext = pinSelectionContext
            SearchMapAllResultsSheet(rows: visibleCityResults == nil ? [] : pagination.rows, loading: loading,
                                     failed: visibleCityResults?.activityFailure != nil,
                                     refreshing: refresh.isLoading, refreshFailed: refresh.retainedActivities,
                                     offline: reader.isOfflineExample, retry: { startLoad() },
                                     open: { row in showsAllResults = false; openLayerActivity(row, rendered: renderedContext) },
                                     hasMore: visibleCityResults != nil && pagination.nextPage != nil,
                                     loadingMore: pagination.isLoading, pageFailed: pagination.failure != nil,
                                     loadMore: { startLoadMore() })
                .cySheet(detents: [.medium, .large])
        }
        .navigationDestination(item: $layerNavigation) { route in
            if route.readerID == ObjectIdentifier(reader), route.scope == reader.scope, reader.isConfigured {
                switch route.target {
                case .activity(let row): destination(.activity(row.id))
                case .relatedTopic(let row):
                    if let topic = row.linkedTopicID { destination(.topic(topic)) }
                case .cityPlace(let row):
                    SearchMapCityDetailView(id: row.id, reader: reader, origin: route.origin, destination: destination)
                }
            } else {
                MemberMissingLinkState(title: "mapLayers.changed", identifier: "mapLayers.staleSelection")
            }
        }
        .navigationDestination(item: $publicLayerNavigation) { route in
            if let publicCoordinator = reader.publicLayerCoordinator,
               publicCoordinator.acceptsDetailRoute(route),
               reader.isConfigured {
                switch route.target {
                case .store(let sourceID, _, _, _):
                    destination(.merchant(sourceID))
                case .activity(let sourceID, _):
                    destination(.activity(sourceID))
                case .roamPOI(let sourceID, _, let origin):
                    SearchMapCityDetailView(id: sourceID, reader: reader, origin: origin ?? area?.coordinate, destination: destination)
                case .theme(let target):
                    destination(.topic(target.topicID))
                case .storyNode(let target):
                    if let topicReader = reader.topicReader {
                        MapPublicStoryNodeDetailView(
                            destination: target,
                            reader: topicReader,
                            topicDestination: { AnyView(destination(.topic($0))) }
                        )
                    } else {
                        SearchMapIssue(key: "searchMap.notConfigured")
                    }
                }
            } else {
                MemberMissingLinkState(title: "mapLayers.changed", identifier: "mapLayers.staleSelection")
            }
        }
        .onChange(of: publicLayerNavigation) { _, next in
            if next == nil { reader.publicLayerCoordinator?.returnFromDetail() }
        }
        .cySheet(isPresented: $showsArea) { Group {
            RoamAreaPicker { selected in
                reader.selectManualArea(selected); area = selected; mapCameraIdentityArea = selected; invalidate(); reader.publicLayerCoordinator?.purgeAllState()
            }
        }.cySheet() }
        .cySheet(isPresented: $showsFilters) {
            SearchMapFilterSheet(filter: filter, categories: categories, categoryFailed: categoryFailed,
                                 tag: tag, cityRole: cityRole, sortType: sortType,
                                 applyCityOptions: { tag = $0; cityRole = $1; sortType = $2 }) { filter = $0; invalidate() }
                .cySheet(detents: [.large])
        }
        .task(id: reader.scope) {
            guard !Task.isCancelled else { return }
            readOwner.activate()
            if preparedScope != reader.scope {
                if let area { reader.selectManualArea(area) }
                preparedScope = reader.scope; invalidate(); categories = []; categoryFailed = false
                mapCameraIdentityArea = area; showsArea = false; showsFilters = false; mapLayers.showAll()
            }
            guard reader.isConfigured, mode == .city, categories.isEmpty else { return }
            let ticket = categoryGate.begin(scope: reader.scope)
            do {
                let values = try await reader.merchantCategories()
                guard categoryGate.accepts(ticket, scope: reader.scope) else { return }; categories = values; categoryFailed = false
            } catch {
                guard categoryGate.accepts(ticket, scope: reader.scope) else { return }; categoryFailed = true
            }
        }
        .onChange(of: filter) { _, _ in invalidate() }
        .onChange(of: tag) { _, _ in invalidate() }
        .onChange(of: cityRole) { _, _ in invalidate() }
        .onChange(of: sortType) { _, _ in invalidate() }
        .task(id: clearedFiltersRequest) { reloadAfterClearingFilters() }
        .onChange(of: mapLayers.revision) { _, _ in selectedPin = nil; selectionFocused = false; layerNavigation = nil }
        .onChange(of: scenePhase) { _, _ in invalidateViewport() }
        .onChange(of: reader.manualAreaRevision) { _, _ in invalidateViewport() }
        .onAppear { refreshOwnerActive = true; readOwner.activate() }
            .onDisappear { invalidateViewport(); readOwner.deactivate(); refresh.cancelPending(); pagination.cancelPending(); gate.invalidate(); categoryGate.invalidate(); loading = false; refreshOwnerActive = false }
    }
    @ViewBuilder private var viewportControls: some View {
        let context = viewportContext
        let ticket = viewportSelection.current(in: context)
        let enabled = ticket.map { viewportSelection.canSearch($0, context: context, readerConfigured: reader.isConfigured, active: refreshOwnerActive && scenePhase == .active) } == true
            && reader.isConfigured && refreshOwnerActive && scenePhase == .active && !loading && !refresh.isLoading && !pagination.isLoading
        VStack(alignment: .leading, spacing: 8) {
            Button("mapViewport.search") {
                guard enabled, let ticket, context == viewportContext, reader.isConfigured,
                      refreshOwnerActive, scenePhase == .active, !loading, !refresh.isLoading, !pagination.isLoading else { return }
                guard let center = viewportSelection.consume(ticket, context: viewportContext, readerConfigured: reader.isConfigured, active: refreshOwnerActive && scenePhase == .active),
                      context == viewportContext else { viewportFailed = true; return }
                guard center.datum == .gcj02 else { viewportFailed = true; return }
                let chosen = RoamSearchArea(coordinate: center.coordinate, label: appLocalized("mapViewport.areaLabel", locale: locale))
                area = chosen; startLoad(confirmedViewport: (center, ticket.viewport))
            }.buttonStyle(.cy(.secondary, fullWidth: false)).disabled(!enabled)
                .accessibilityIdentifier("mapViewport.search")
            Text(LocalizedStringKey(viewportFailed ? "mapViewport.failed" :
                !reader.isConfigured ? "mapViewport.unavailable" :
                ticket == nil ? "mapViewport.move" : "mapViewport.confirm"))
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .cyShimmer(active: loading || refresh.isLoading || pagination.isLoading)
                .accessibilityIdentifier("mapViewport.status")
            if let ticket {
                Button("mapViewport.clear") {
                    guard context == viewportContext, viewportSelection.current(in: context)?.id == ticket.id else { return }
                    invalidateViewport()
                }.frame(minHeight: 44)
                    .accessibilityIdentifier("mapViewport.clear")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func invalidateViewport() {
        viewportPresentationID = UUID(); viewportSelection.invalidate(); viewportFailed = false
    }
    private var layerControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("mapLayers.title").font(.headline).accessibilityAddTraits(.isHeader)
            Toggle("searchMap.kind.activity", isOn: Binding(get: { mapLayers.shows(.activities) },
                set: { mapLayers.set(.activities, visible: $0) }))
                .accessibilityIdentifier("mapLayers.activities")
            Toggle("searchMap.cityNodes", isOn: Binding(get: { mapLayers.shows(.cityPlaces) },
                set: { mapLayers.set(.cityPlaces, visible: $0) }))
                .accessibilityIdentifier("mapLayers.cityPlaces")
            if mapLayers.isEmpty {
                Text("mapLayers.none").font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mapLayers.none")
                Button("mapLayers.showAll") { mapLayers.showAll() }.frame(minHeight: 44)
                    .accessibilityIdentifier("mapLayers.showAll")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func selectPin(_ id: String, rendered: SearchMapLayerSelection) {
        guard layerNavigation == nil, rendered.accepts(id, current: pinSelectionContext, isConfigured: reader.isConfigured) else { return }
        selectedPin = id
    }
    @ViewBuilder private var filterControls: some View {
        // QA-313: the map opens on a city centre and moves with 搜索这一带; the typed-coordinates picker is only a
        // fallback for a host that could not give the map any centre.
        if area == nil {
            Button { showsArea = true } label: { Label("searchMap.chooseArea", systemImage: "mappin.and.ellipse") }
                .buttonStyle(.cy(.secondary, fullWidth: false)).accessibilityIdentifier("searchMap.chooseArea")
        }
        if mode == .city {
            Button { showsFilters = true } label: { Label("searchMap.filters", systemImage: "line.3.horizontal.decrease") }
                .buttonStyle(.cy(.secondary, fullWidth: false)).accessibilityIdentifier("searchMap.filters")
            // MP searchmap keeps 最近 inside 筛选 only (index.wxml:207-215). There is no sort control on the map.
        }
    }
    private func selectedPlaceSummary(_ id: String, area: RoamSearchArea) -> some View {
        let renderedContext = pinSelectionContext
        return GroupBox {
          VStack(alignment: .leading, spacing: 10) {
            Text("searchMap.selectedPlace").accessibilityIdentifier("searchMap.selectedSummary").font(.caption).foregroundStyle(.secondary).accessibilityFocused($selectionFocused)
            pinDetail(id, area: area)
            Button("searchMap.clearSelection") {
                guard selectedPin == id, renderedContext.accepts(id, current: pinSelectionContext, isConfigured: reader.isConfigured) else { return }
                selectedPin = nil
            }.frame(minHeight: 44)
                .accessibilityIdentifier("searchMap.selection.clear")
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
            .id("selected-place-summary")
    }
    private func selectPlace(_ id: String, title: String) -> some View {
        let renderedContext = pinSelectionContext
        return Button {
            // Reuse the exact map pin ID; selecting a row never enables map tiles/location.
            selectPin(id, rendered: renderedContext)
        } label: {
            Label(LocalizedStringKey(selectedPin == id ? "searchMap.placeSelected" : "searchMap.selectPlace"), systemImage: selectedPin == id ? "checkmark.circle.fill" : "mappin")
        }.frame(minHeight: 44).accessibilityIdentifier("searchMap.select." + id)
            .accessibilityLabel(joinedLabel(selectedPin == id ? "searchMap.placeSelected" : "searchMap.selectPlace", title))
            .accessibilityAddTraits(selectedPin == id ? .isSelected : [])
    }
    /// VoiceOver "action, place": the locale's own separator (a full-width comma in Chinese, never an English ": ").
    private func joinedLabel(_ key: String, _ title: String) -> Text {
        let action = appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
        return Text(verbatim: appJoinedPair(action, title, locale: locale))
    }
    private var pins: [SearchMapPin] {
        var result: [SearchMapPin] = []
        for activity in visibleCityResults == nil ? [] : pagination.rows {
            guard mapLayers.shows(.activities) else { continue }
            if let lat = activity.latitude, let lng = activity.longitude, let coordinate = RoamCoordinate(latitude: lat, longitude: lng) {
                result.append(SearchMapPin(id: "activity-\(activity.id)", title: activity.name, coordinate: coordinate, symbol: "calendar"))
            }
        }
        for node in visibleCityResults?.nodes ?? [] {
            guard mapLayers.shows(.cityPlaces) else { continue }
            if let coordinate = node.coordinate { result.append(SearchMapPin(id: "city-\(node.id)", title: node.name, coordinate: coordinate, symbol: "storefront")) }
        }
        for node in nearbyResults?.nodes ?? [] {
            if let coordinate = node.coordinate { result.append(SearchMapPin(id: "nearby-\(node.id)", title: node.addressName, coordinate: coordinate, symbol: "mappin")) }
        }
        for item in reader.publicLayerCoordinator?.visibleReadyItems ?? [] {
            if let coordinate = RoamCoordinate(latitude: item.coordinate.latitude, longitude: item.coordinate.longitude) {
                result.append(SearchMapPin(
                    id: MapPublicLayerCoordinator.pinID(for: item.key),
                    title: item.title,
                    coordinate: coordinate,
                    symbol: MapPublicLayerSectionView<Destination>.itemSymbol(for: item.key.type)
                ))
            }
        }
        return result
    }
    @ViewBuilder private func pinDetail(_ id: String, area: RoamSearchArea) -> some View {
        let renderedContext = pinSelectionContext
        if let row = (visibleCityResults == nil ? [] : pagination.rows).first(where: { "activity-\($0.id)" == id }) {
            Button { openLayerActivity(row, rendered: renderedContext) } label: {
                SearchMapActivityCard(item: row, offline: reader.isOfflineExample)
            }.buttonStyle(.plain).accessibilityIdentifier("searchMap.selected.activity.\(row.id)")
            // MP pages/searchmap `smap-sel-cta`: 查看活动详情 (primary), then 查看关联主题 (ghost) when linked.
            Button { openLayerActivity(row, rendered: renderedContext) } label: {
                Text("searchMap.w208.viewActivity").frame(maxWidth: .infinity)
            }.buttonStyle(.cy(.primary))
                .accessibilityIdentifier("searchMap.selected.viewActivity.\(row.id)")
            if let topic = row.linkedTopicID {
                Button { openLayerActivity(row, rendered: renderedContext, relatedTopic: true) } label: {
                    Text("searchMap.relatedTopic").frame(maxWidth: .infinity)
                }.buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("searchMap.selected.topic.\(topic)")
            }
        } else if let node = visibleCityResults?.nodes.first(where: { "city-\($0.id)" == id }) {
            // P45 place card: photo first (same card as the 商家节点 list), name, one fact line, one primary action.
            Button { openLayerCity(node, rendered: renderedContext) } label: {
                QuestifyImageEntityCard(imageSource: reader.isOfflineExample ? nil : node.imageURL, title: node.name, subtitle: node.templateTitle ?? node.merchantName, fallbackTitle: "searchMap.untitled", fallbackSymbol: "mappin", minimumHeight: 180) {
                    Label("searchMap.cityNodes", systemImage: "storefront")
                    if let distance = distanceText(to: node.coordinate) { Label { Text(verbatim: distance) } icon: { Image(systemName: "location") } }
                }
            }.buttonStyle(.plain).accessibilityIdentifier("searchMap.selected.city.\(node.id)")
            Button { openLayerCity(node, rendered: renderedContext) } label: {
                Text("searchMap.place.details").frame(maxWidth: .infinity)
            }.buttonStyle(.cy(.primary))
                .accessibilityIdentifier("searchMap.selected.cityDetail.\(node.id)")
        } else if let node = nearbyResults?.nodes.first(where: { "nearby-\($0.id)" == id }) {
            // P45: name, one fact line (distance · address), one primary action.
            Label { Text(verbatim: node.addressName).font(.headline) } icon: { Image(systemName: "mappin") }
            if let line = nearbyFactLine(node) { Text(verbatim: line).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            NavigationLink { nearbyDetail(node, area: area) } label: {
                Text("searchMap.place.details").frame(maxWidth: .infinity)
            }.buttonStyle(.cy(.primary))
                .accessibilityIdentifier("searchMap.selected.nearby.\(node.id)")
        } else if let key = MapPublicLayerCoordinator.parsePinID(id),
                  let item = reader.publicLayerCoordinator?.visibleReadyItems.first(where: { $0.key == key }) {
            // P45: name with its kind symbol, then one primary action.
            Label { Text(verbatim: item.title).font(.headline) } icon: { Image(systemName: MapPublicLayerSectionView<Destination>.itemSymbol(for: item.key.type)) }
            Button { openPublicLayerDetail(item) } label: {
                Text("searchMap.place.details").frame(maxWidth: .infinity)
            }.buttonStyle(.cy(.primary))
                .accessibilityLabel(joinedLabel("searchMap.place.details", item.title))
                .accessibilityIdentifier("searchMap.selected.publicLayer.\(item.key.type.rawValue).\(item.key.id)")
        }
    }
    private func openPublicLayerDetail(_ item: MapLayerItem) {
        guard layerNavigation == nil, publicLayerNavigation == nil, reader.isConfigured,
              let route = reader.publicLayerCoordinator?.openDetail(for: item.key) else { return }
        selectedPin = MapPublicLayerCoordinator.pinID(for: item.key)
        publicLayerNavigation = route
    }
    private func openLayerActivity(_ row: ActivitySummary, rendered: SearchMapLayerSelection, relatedTopic: Bool = false) {
        guard layerNavigation == nil, rendered.acceptsActivity(row, current: pinSelectionContext, isConfigured: reader.isConfigured),
              !relatedTopic || row.linkedTopicID != nil else { return }
        layerNavigation = SearchMapLayerNavigation(target: relatedTopic ? .relatedTopic(row) : .activity(row),
            readerID: rendered.readerID, scope: rendered.scope, origin: rendered.area?.coordinate)
    }
    private func openLayerCity(_ row: SearchMapCityNode, rendered: SearchMapLayerSelection) {
        guard layerNavigation == nil, rendered.acceptsCityPlace(row, current: pinSelectionContext, isConfigured: reader.isConfigured) else { return }
        layerNavigation = SearchMapLayerNavigation(target: .cityPlace(row), readerID: rendered.readerID,
            scope: rendered.scope, origin: rendered.area?.coordinate)
    }
    @ViewBuilder private func failure(_ failure: SearchMapFailure?, layer: LocalizedStringKey) -> some View {
        if let failure {
            Label(layer, systemImage: "exclamationmark.circle").font(.headline).accessibilityAddTraits(.isHeader)
            SearchMapIssue(key: failure == .unauthorized ? "searchMap.partialSignIn" : "searchMap.layerFailed") { startLoad() }
            if failure == .unauthorized, let onSignIn { Button("searchMap.signIn", action: onSignIn).frame(minHeight: 44) }
        }
    }
    /// P41: a zero-result area with narrowing filters (category, date, price, city tag/role) offers 清除筛选. Sort never narrows.
    private var filtersActive: Bool {
        filter != GlobalSearchQuery(keyword: filter.keyword) || !tag.isEmpty || !cityRole.isEmpty
    }
    /// Same reset as the filter sheet's 重置 + 搜索, keyword and sort kept.
    private func clearFilters() {
        let cleared = GlobalSearchQuery(keyword: filter.keyword)
        tag = ""
        cityRole = ""
        if filter != cleared { filter = cleared }
        clearedFiltersRequest += 1
    }
    private func reloadAfterClearingFilters() {
        guard clearedFiltersRequest > 0, area != nil, reader.isConfigured, !loading else { return }
        startLoad()
    }
    @ViewBuilder private func cityContent(_ value: CityNodeSearchResults) -> some View {
        let renderedContext = pinSelectionContext
        if mapLayers.shows(.activities) { failure(value.activityFailure, layer: "searchMap.kind.activity") }
        if mapLayers.shows(.cityPlaces) { failure(value.nodeFailure, layer: "searchMap.cityNodes") }
        if !mapLayers.isEmpty && (!mapLayers.shows(.activities) || pagination.rows.isEmpty) && (!mapLayers.shows(.cityPlaces) || value.nodes.isEmpty)
                    && (!mapLayers.shows(.activities) || value.activityFailure == nil) && (!mapLayers.shows(.cityPlaces) || value.nodeFailure == nil) {
            ContentUnavailableView {
                Label(LocalizedStringKey(mapLayers.shows(.activities) && pagination.nextPage != nil ? "mapPagination.noMatchesYet" : "searchMap.empty"), systemImage: "mappin.slash")
            } description: {
                if mapLayers.shows(.activities) && pagination.nextPage != nil {
                    Text("mapPagination.filteredPage")
                } else if filtersActive {
                    Text("searchMap.filteredEmpty")
                }
            } actions: { CYStateActions {
                if filtersActive {
                    Button("searchMap.clearFilters", action: clearFilters)
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("searchMap.empty.clearFilters")
                }
            } }
        }
        if mapLayers.shows(.activities) {
            Text("searchMap.kind.activity").font(.headline).accessibilityAddTraits(.isHeader)
            let missingCoordinateCount = pagination.rows.filter { !$0.hasValidCoordinates }.count
            if missingCoordinateCount > 0 {
                LabeledContent("searchMap.listOnly") { Text(missingCoordinateCount, format: .number) }.font(.footnote)
            }
            ForEach(pagination.rows) { row in
                Button { openLayerActivity(row, rendered: renderedContext) } label: {
                    SearchMapActivityCard(item: row, offline: reader.isOfflineExample)
                }.buttonStyle(.plain).accessibilityIdentifier("searchMap.city.activity.\(row.id)")
                if pins.contains(where: { $0.id == "activity-\(row.id)" }) { selectPlace("activity-\(row.id)", title: row.name) }
            }
            activityPaginationControls
        }
        if mapLayers.shows(.cityPlaces) {
            Text("searchMap.cityNodes").font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(value.nodes) { row in
                Button { openLayerCity(row, rendered: renderedContext) } label: {
                    QuestifyImageEntityCard(imageSource: reader.isOfflineExample ? nil : row.imageURL, title: row.name, subtitle: row.templateTitle ?? row.merchantName, fallbackTitle: "searchMap.untitled", fallbackSymbol: "mappin", minimumHeight: 230) {
                        Label("searchMap.cityNodes", systemImage: "mappin")
                        if let distance = distanceText(to: row.coordinate) { Label { Text(verbatim: distance) } icon: { Image(systemName: "location") } }
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("searchMap.city.node.\(row.id)")
                if row.coordinate != nil { selectPlace("city-\(row.id)", title: row.name) }
            }
        }
    }
    @ViewBuilder private var refreshControls: some View {
        if refresh.isLoading {
            ProgressView("mapRefresh.loading").accessibilityIdentifier("mapRefresh.loading")
            Text("mapRefresh.previousWhileLoading")
                .font(.footnote).fixedSize(horizontal: false, vertical: true)
                .cyShimmer(active: true)
                .accessibilityIdentifier("mapRefresh.previousWhileLoading")
        } else {
            Button { startRefresh() } label: {
                Text(LocalizedStringKey(refresh.hasRetainedResults ? "mapRefresh.retry" : "mapRefresh.refresh"))
            }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(loading || pagination.isLoading || !reader.isConfigured)
                .accessibilityIdentifier("mapRefresh.refresh")
        }
        if refresh.retainedActivities {
            Label("mapRefresh.retainedActivities", systemImage: "exclamationmark.circle")
                .font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mapRefresh.retainedActivities")
        }
        if refresh.retainedNodes {
            Label("mapRefresh.retainedNodes", systemImage: "exclamationmark.circle")
                .font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mapRefresh.retainedNodes")
        }
    }
    @ViewBuilder private var activityPaginationControls: some View {
        if pagination.isLoading {
            ProgressView("mapPagination.loading").accessibilityIdentifier("mapPagination.loading")
        } else if let failure = pagination.failure {
            // ds-consistency r3 run 70: kit section failure; "rows kept" is its detail line.
            CYSectionFailure(detail: Text("mapPagination.retained")) {
                Text(LocalizedStringKey(failure == .unauthorized ? "searchMap.partialSignIn" : "mapPagination.failed"))
            } actions: {
                if failure == .unauthorized, let onSignIn {
                    Button("searchMap.signIn", action: onSignIn)
                } else {
                    Button("mapPagination.retry") { startLoadMore() }
                        .disabled(refresh.isLoading)
                        .accessibilityIdentifier("mapPagination.retry")
                }
            }
            .accessibilityIdentifier("mapPagination.failure")
        } else if pagination.nextPage != nil {
            // ADA §3 paging: the MP onReachBottom; startLoadMore() guards loading / refresh / configuration itself.
            CYLoadMoreRow("mapPagination.more") { startLoadMore() }
                .disabled(loading || refresh.isLoading || !reader.isConfigured)
                .accessibilityIdentifier("mapPagination.more")
        }
    }
    @ViewBuilder private func nearbyContent(_ value: SearchMapNearbyResults) -> some View {
        if value.city.resolved { Text(verbatim: value.city.city).font(.headline).accessibilityAddTraits(.isHeader) }
        else if value.city.manualInputRequired || value.cityFailed {
            Text(LocalizedStringKey(value.city.worthRetrying ? "searchMap.cityRateLimited" : "searchMap.cityManual")).font(.footnote)
        }
        if value.nodes.isEmpty {
            ContentUnavailableView {
                Label("searchMap.empty", systemImage: "mappin.slash")
                    .accessibilityIdentifier("searchMap.nearby.empty")
            }
        }
        ForEach(Array(value.nodes.enumerated()), id: \.offset) { _, node in
            NavigationLink {
                if let area { nearbyDetail(node, area: area) }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: node.addressName).font(.headline).foregroundStyle(.primary)
                    // P18 result row: name, then distance · area on one quiet line.
                    if let line = nearbyFactLine(node) { Text(verbatim: line).font(.subheadline).foregroundStyle(.secondary) }
                    if node.coordinate == nil { Label("searchMap.noCoordinates", systemImage: "mappin.slash").font(.caption).foregroundStyle(.secondary) }
                }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("searchMap.nearby.node.\(node.id)")
            if node.coordinate != nil { selectPlace("nearby-\(node.id)", title: node.addressName) }
        }
    }
    /// "350 m · 黄浦区…": straight-line distance from the search center, then the node's address.
    private func nearbyFactLine(_ node: RoamRouteNode) -> String? {
        var parts: [String] = []
        if let distance = distanceText(to: node.coordinate) { parts.append(distance) }
        if let address = node.address, !address.isEmpty { parts.append(address) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    /// Straight-line distance from the search center in the locale's road unit (`350 m`, `0.2 mi`).
    private func distanceText(to coordinate: RoamCoordinate?) -> String? {
        guard let area, let coordinate else { return nil }
        return LocaleDisplay.distance(meters: SearchRoutePreview.distance(area.coordinate, coordinate), locale: locale)
    }
    private func nearbyDetail(_ node: RoamRouteNode, area: RoamSearchArea) -> some View {
        List {
            if let address = node.address {
                Section { Text(verbatim: address).foregroundStyle(.secondary) }
            }
            if let topicID = node.topicId, topicID > 0 {
                NavigationLink { destination(.topic(topicID)) } label: { Text("searchMap.relatedTopic") }
            }
            if let coordinate = node.coordinate {
                NavigationLink { SearchRoutePreviewView(origin: area.coordinate, destination: coordinate, name: node.addressName, scope: reader.scope, navigationReference: try? WalkingTargetReference(kind: .nearbyNode, id: node.id), offline: reader.isOfflineExample) } label: { Text("searchMap.routePreview") }.accessibilityIdentifier("searchMap.openRoute")
            }
        }.listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text(verbatim: node.addressName))
            .navigationBarTitleDisplayMode(.inline)
    }
    private func invalidate() {
        layerNavigation = nil; publicLayerNavigation = nil
        invalidateViewport()
        readOwner.cancel(); refresh.invalidate(); gate.invalidate(); pagination.invalidate(); cityResults = nil; nearbyResults = nil; selectedPin = nil; issue = nil; loading = false
    }
    private var connectivity: SearchMapConnectivity? { injectedConnectivity ?? ownConnectivity }
    private var isOnline: Bool { connectivity?.isOnline ?? true }
    private var offlineBanner: SearchMapOfflineBanner {
        .resolve(online: isOnline, lastLoaded: lastLoadedAt, hasResults: !pagination.rows.isEmpty)
    }
    /// 重试连接: re-read the path; online refreshes, still offline says so.
    private func retryConnection() {
        let online = connectivity?.recheck() ?? true
        stillOffline = !online
        if online { startLoad() }
    }
    private func startLoad(confirmedViewport: (center: RuntimeLocationProjection.MapCenter, viewport: SearchMapViewport)? = nil) {
        // This button explicitly searches the shown manual area, including after another view changed it.
        if let area { reader.selectManualArea(area) }
        invalidate()
        if let publicCoordinator = reader.publicLayerCoordinator, publicCoordinator.isConfigured, publicCoordinator.isAuthenticated {
            if let confirmedViewport,
               let box = try? MapPublicLayerBoundingBox.fromConfirmedCenter(
                   confirmedViewport.center,
                   latitudeSpan: confirmedViewport.viewport.latitudeSpan,
                   longitudeSpan: confirmedViewport.viewport.longitudeSpan
               ) {
                publicCoordinator.loadAuthorizedViewport(box, origin: confirmedViewport.center.coordinate, label: area?.label)
            } else if let area {
                publicCoordinator.loadManualArea(area)
            }
        }
        readOwner.start { await performLoad() }
    }
    private func startRefresh() {
        // Refresh must not reselect the area: re-selection changes its revision and
        // would authorize a different read. A changed area requires Search this area.
        guard refreshOwnerActive, mode == .city, reader.isConfigured, !loading, let query = cityQuery,
              let result = visibleCityResults,
              let ticket = refresh.begin(query: query, scope: reader.scope,
                  manualAreaRevision: reader.manualAreaRevision, result: result, pagination: pagination) else { return }
        readOwner.start { await performRefresh(ticket) }
    }
    private func acceptsRefresh(_ ticket: SearchMapRefresh.Ticket) -> Bool {
        !Task.isCancelled && reader.isConfigured && refresh.accepts(ticket, query: cityQuery,
            scope: reader.scope, manualAreaRevision: reader.manualAreaRevision)
    }
    private func performRefresh(_ ticket: SearchMapRefresh.Ticket) async {
        defer { refresh.cancel(ticket) }
        guard acceptsRefresh(ticket) else { return }
        do {
            let result = try await reader.citySearch(ticket.query)
            guard acceptsRefresh(ticket) else { return }
            applyRefresh(ticket, result: result)
        } catch is CancellationError { }
        catch {
            guard acceptsRefresh(ticket) else { return }
            switch error as? APIError {
            case .unauthorized, .notConfigured, .invalidConfiguration, .invalidRequest:
                invalidate(); issue = SearchMapIssue.key(error)
            default:
                applyRefresh(ticket, result: .init(activities: [], nodes: [],
                    activityFailure: .unavailable, nodeFailure: .unavailable))
            }
        }
    }
    private func applyRefresh(_ ticket: SearchMapRefresh.Ticket, result: CityNodeSearchResults) {
        guard let update = refresh.finish(ticket, result: result, query: cityQuery,
            scope: reader.scope, manualAreaRevision: reader.manualAreaRevision) else { return }
        cityResults = update.result; pagination = update.pagination
        // A removed object must not leave a stale selected card. Kept IDs render
        // the current shared list projection, preserving activity/topic separation.
        if let selectedPin, !pins.contains(where: { $0.id == selectedPin }) { self.selectedPin = nil }
    }
    /// QA-313: the moved map's centre (the viewport ticket), read exactly as 搜索当前地图区域 does. False when the map
    /// was not moved or cannot be searched now, so the caller searches the shown area.
    private func searchMovedMap() -> Bool {
        let context = viewportContext
        let active = refreshOwnerActive && scenePhase == .active
        guard let ticket = viewportSelection.current(in: context),
              viewportSelection.canSearch(ticket, context: context, readerConfigured: reader.isConfigured, active: active),
              reader.isConfigured, active, !loading, !refresh.isLoading, !pagination.isLoading else { return false }
        guard let center = viewportSelection.consume(ticket, context: viewportContext, readerConfigured: reader.isConfigured, active: active),
              context == viewportContext else { viewportFailed = true; return true }
        guard center.datum == .gcj02 else { viewportFailed = true; return true }
        let chosen = RoamSearchArea(coordinate: center.coordinate, label: appLocalized("mapViewport.areaLabel", locale: locale))
        area = chosen; startLoad(confirmedViewport: (center, ticket.viewport))
        return true
    }
    private func startLoadMore() {
        guard mode == .city, reader.isConfigured, !loading, !refresh.isLoading, visibleCityResults != nil,
              let query = cityQuery,
              let ticket = pagination.begin(query: query, scope: reader.scope,
                  manualAreaRevision: reader.manualAreaRevision) else { return }
        readOwner.start { await performLoadMore(ticket) }
    }
    private func performLoadMore(_ ticket: SearchMapPagination.Ticket) async {
        defer { pagination.cancel(ticket) }
        guard acceptsPage(ticket) else { return }
        do {
            let page = try await reader.cityActivityPage(ticket.query, page: ticket.page)
            guard acceptsPage(ticket) else { return }
            pagination.finish(ticket, page: page)
        } catch is CancellationError { }
        catch {
            guard acceptsPage(ticket) else { return }
            pagination.fail(ticket, error: error as? APIError == .unauthorized ? .unauthorized : .unavailable)
        }
    }
    private func acceptsPage(_ ticket: SearchMapPagination.Ticket) -> Bool {
        !Task.isCancelled && reader.isConfigured && reader.scope == ticket.scope &&
            reader.manualAreaRevision == ticket.manualAreaRevision && cityQuery == ticket.query
    }
    private func load() async {
        await readOwner.run { await performLoad() }
    }
    private func performLoad() async {
        guard let area, reader.isConfigured else { return }
        let query = CityNodeSearchQuery(filter: filter, area: area, tag: tag, cityRole: cityRole, sortType: 1)
        let capturedScope = reader.scope, areaRevision = reader.manualAreaRevision
        let ticket = gate.begin(scope: capturedScope)
        pagination.invalidate()
        loading = true; issue = nil; cityResults = nil; nearbyResults = nil; selectedPin = nil
        defer { if gate.accepts(ticket, scope: reader.scope) { loading = false } }
        do {
            if mode == .city {
                let value = try await reader.citySearch(query)
                guard gate.accepts(ticket, scope: reader.scope), reader.manualAreaRevision == areaRevision,
                      self.area == area, filter == query.filter, tag == query.tag, cityRole == query.cityRole, query.sortType == 1 else { return }
                pagination.reset(query: query, scope: capturedScope, manualAreaRevision: areaRevision, result: value)
                cityResults = value
            } else {
                let value = try await reader.nearby(area: area)
                guard gate.accepts(ticket, scope: reader.scope), self.area == area else { return }; nearbyResults = value
            }
        } catch {
            guard gate.accepts(ticket, scope: reader.scope) else { return }; issue = SearchMapIssue.key(error)
        }
    }
}

/// The city keyword is the system search field in the navigation bar (city mode only).
private struct SearchMapKeywordSearch: ViewModifier {
    let enabled: Bool
    @Binding var text: String
    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content.searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("searchMap.cityPlaceholder"))
        } else {
            content
        }
    }
}
