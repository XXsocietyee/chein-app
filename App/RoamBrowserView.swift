import SwiftUI

/// Read-only roaming browser. Integration injects a live reader and an explicitly selected area.
/// The screen never prompts for location permission, reads GPS, follows the user, or starts a roam.
@MainActor
struct RoamBrowserView: View {
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.locale) private var locale
    @State private var trackedRoamStart = false
    let reader: any RoamReading
    var nearbyEventsReader: RoamNearbyEventsReader? = nil
    var nearbyPlayersReader: RoamNearbyPlayersReader? = nil
    var onChooseArea: (() -> Void)? = nil
    var onOpenAccount: (() -> Void)? = nil
    var experienceReader: (any RoamExperienceReading)? = nil
    var albumMetadataReader: RoamAlbumMetadataReader? = nil
    var tileMemoryReader: RoamTileMemoryReader? = nil
    var sessionFactReader: RoamSessionFactReader? = nil
    var cityDestination: (() -> AnyView)? = nil
    var territoryDestination: (() -> AnyView)? = nil
    var nearbyTeamsDestination: (() -> AnyView)? = nil
    var stampDestination: (() -> AnyView)? = nil
    var liveDestination: (() -> AnyView)? = nil
    var posterDestination: ((RoamNodeDetail) -> AnyView)? = nil
    var eventDestination: ((RoamEventDestination) -> AnyView)? = nil
    var nearbyEventDestination: ((RoamEventDestination) -> AnyView)? = nil
    var playerProfileDestination: ((Int) -> AnyView)? = nil
    var couponWalletDestination: (() -> AnyView)? = nil
    /// 官方线路 (preset routes) read; nil hides the intro card.
    var officialRouteReader: OfficialRouteReader? = nil
    var mediaScope: UUID = UUID()
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    /// Mini-program 开始漫游 / 漫游护照 home. All optional: hosts without them keep the plain browser.
    var entryReader: (any RoamEntryNearbyReading)? = nil
    var entryTeams: ((RoamSearchArea) async -> [NearbyTeam]?)? = nil
    var myTeamsDestination: (() -> AnyView)? = nil
    var nearbyTeamDestination: ((NearbyTeamID) -> AnyView)? = nil
    /// Passport tools: 那年今日 / 月度回顾 and the private 探索目标 / 时光胶囊 / 导出.
    var toolsReader: (any RoamPassportToolsReading)? = nil
    var passportToolsReader: (any RoamPassportToolsReading)? = nil
    var privateToolsReader: (any RoamPrivateToolsServing)? = nil
    /// Existing account-scoped topic detail; nil keeps unconfigured hosts unavailable.
    var anniversaryRouteDestination: ((String) -> AnyView)? = nil
    /// B03 开始漫游 permission notice: a static OS location-status reader (never prompts). nil hides the notice.
    var locationSettings: (any RoamLocationSettingsProviding)? = nil
    /// `POST /api/config/features`. Nil leaves demo pins and the footprint edge off.
    var featureFlags: (() async -> LaunchFeatureFlags)? = nil
    /// ROAM-3: opened as the 漫游护照与工具 sheet over the City map root. The sheet has no second map, GO or
    /// large 漫游 title: it opens on the passport tab under an inline sheet title with one ✕.
    var presentedAsSheet = false
    @Environment(\.dismiss) private var dismiss
    @State private var appliedSheetDefaults = false
    @State private var homeTab: RoamHomeTab = .start
    /// cloud-1205: stamps go to the app-level queue when one is mounted above; the local one only in fixtures.
    @Environment(\.cyCelebrationCenter) private var sharedCelebrations
    @State private var localCelebrations = CYCelebrationCenter()
    @State private var entryCard: RoamNearbyEventsEntrySelection?
    @State private var recoveryEntry = RoamHomeRecoveryEntry()
    @Environment(\.scenePhase) private var recoveryScenePhase
    @StateObject private var shopVisitors = RoamShopVisitorsModel()
    private var recoveryReadOwner: RoamHomeRecoveryOwner? { experienceReader.map { RoamHomeRecoveryOwner(reader: $0) } }
    private var recoveryBanner: RoamHomeRecoveryBanner? { recoveryEntry.banner(reader: experienceReader) }
    @State private var layer: RoamLayer = .places
    @State private var radiusM = 3000
    @State private var placeFilter: RoamPlaceFilter = .all
    @State private var eventFilter: RoamEventFilter = .all
    @State private var showsMap = true
    @State private var query = ""
    @State private var items: [RoamMapItem] = []
    @State private var selected: RoamMapItem?
    @State private var loadedKey: RequestKey?
    @State private var readOwner = ManualMapReadTaskOwner()
    /// Fetch lifecycle (docs/release/state-machines/views.md); rows live in `items`, `loadedKey` guards a stale key.
    @State private var phase: CYPhase<Void, RoamScreenIssue> = .idle
    private var loading: Bool { phase.isLoading }
    private var issue: RoamScreenIssue? { phase.failure }
    /// Guard: only an in-flight fetch falls back to idle; a failure stays visible.
    private func settleLoading() { if phase.isLoading { phase = .idle } }
    @State private var generation = 0
    @State private var retainedRead = RoamRetainedRead()
    @State private var toolbarRoute: RoamBrowserToolbarRoute?
    /// Hosted lookups only: whether the `roam.more` probe below has listed the menu's page entries.
    @State private var hostedOverflowOpen = false
    @State private var peekCount: Int?
    @State private var introTeamsLive: Int?
    @State private var confirmingUnsavedExit = false
    @State private var roamToastMessage: String?
    /// ROAM-13: the 本城推荐 card being resolved to its server place (MP `onEntryCityPlaceTap`).
    @State private var cityGuideOpen: RoamCityGuideOpen?
    /// Exact `roamDemoPois` (and a debug build, matching `canUseDemoRoamPois`). A missing flag injects nothing.
    @State private var demoPinsEnabled = false
    /// Exact `roamNpcEvent`. Off leaves the footprint edge hidden.
    @State private var footprintEdgeEnabled = false
    @State private var footprintHint: RoamFootprintHint?
    @State private var footprintDismissed = false
    /// Map-first layout: map fills the screen, the segmented tabs / search / lists live in the bottom sheet.
    /// DEBUG screenshots can start expanded with `--design-detent medium|large`; Release always starts collapsed.
    private static var initialDetent: CYPanelDetent {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "--design-detent"), a.indices.contains(i + 1) {
            switch a[i + 1] { case "medium": return .medium; case "large": return .large; default: break }
        }
        #endif
        return .compact
    }
    private var mapMode: Bool { showsMap && cameraScope != nil && !presentedAsSheet }

    private var effectiveReader: any RoamReading {
        if layer == .events, let nearbyEventsReader { return nearbyEventsReader }
        if layer == .players, let nearbyPlayersReader { return nearbyPlayersReader }
        return reader
    }
    private var entryScope: RoamNearbyEventsEntryScope? {
        entryReader.flatMap { RoamNearbyEventsEntryScope(reader: $0) }
    }
    private func eventDetailDestination(for item: RoamMapItem) -> ((RoamEventDestination) -> AnyView)? {
        if case .event = item { return nearbyEventDestination ?? eventDestination }
        return eventDestination
    }
    private var radiusOptions: [Int] {
        nearbyPlayersReader != nil && layer == .players ? [1000, 3000] : [1000, 3000, 5000, 10000, 20000]
    }
    private var effectiveRadiusM: Int {
        nearbyPlayersReader != nil && layer == .players ? min(radiusM, RoamNearbyPlayersReadRoute.maximumRadius) : radiusM
    }
    private struct RequestKey: Hashable {
        let readerID: ObjectIdentifier
        let identity: RoamReadIdentity?
        let area: RoamSearchArea?
        let layer: RoamLayer
        let radius: Int
        let configured: Bool
    }
    private var requestKey: RequestKey {
        let reader = effectiveReader
        return RequestKey(readerID: ObjectIdentifier(reader), identity: reader.identity, area: reader.searchArea, layer: layer, radius: effectiveRadiusM, configured: reader.isConfigured)
    }
    private var cameraScope: RoamMapCameraScope? {
        let reader = effectiveReader
        return RoamMapCameraScope(readerID: ObjectIdentifier(reader), identity: reader.identity,
            area: reader.searchArea, isConfigured: reader.isConfigured)
    }
    private struct PresentationKey: Hashable {
        let request: RequestKey
        let generation: Int
        let query: String
        let placeFilter: RoamPlaceFilter
        let eventFilter: RoamEventFilter
    }
    private var presentationKey: PresentationKey {
        PresentationKey(request: requestKey, generation: generation, query: query,
            placeFilter: placeFilter, eventFilter: eventFilter)
    }
    private var visibleItems: [RoamMapItem] {
        guard loadedKey == requestKey, !loading, issue == nil else { return [] }
        return filtered(rowsWithDemoPins(items))
    }
    /// Demo seeds sit beside the current read. They are not written into the retained snapshot.
    private func rowsWithDemoPins(_ rows: [RoamMapItem]) -> [RoamMapItem] {
        guard demoPinsEnabled, layer == .places, let center = effectiveReader.searchArea?.coordinate else { return rows }
        #if DEBUG
        let known = Set(rows.map(\.id))
        let extras = RoamDemoPins.places(around: center).filter { !known.contains("place-\($0.id)") }.map(RoamMapItem.place)
        return extras.isEmpty ? rows : rows + extras
        #else
        return rows
        #endif
    }
    private func filtered(_ rows: [RoamMapItem]) -> [RoamMapItem] {
        rows.filter { item in
            switch item {
            case .place(let place): if !placeFilter.includes(place) { return false }
            case .event(let event): if eventFilter != .all && event.kind != eventFilter.rawValue { return false }
            default: break
            }
            return query.isEmpty || item.title.localizedCaseInsensitiveContains(query)
        }
    }
    private var retentionScope: RoamRetainedRead.Scope? {
        let reader = effectiveReader
        return .init(readerID: ObjectIdentifier(reader), identity: reader.identity, area: reader.searchArea,
              layer: layer, radius: effectiveRadiusM, query: query, placeFilter: placeFilter,
              eventFilter: eventFilter, isConfigured: reader.isConfigured)
    }
    private var readSnapshot: RoamRetainedRead.Snapshot? { retainedRead.snapshot(in: retentionScope) }
    private var retainedRows: [RoamMapItem] {
        guard let snapshot = readSnapshot, snapshot.isRetained else { return [] }
        return snapshot.items.filter { item in
            switch item {
            case .place(let place): if !placeFilter.includes(place) { return false }
            case .event(let event): if eventFilter != .all && event.kind != eventFilter.rawValue { return false }
            default: break
            }
            return query.isEmpty || item.title.localizedCaseInsensitiveContains(query)
        }
    }
    // Split out of `body` so the type checker stays within its limit (CI: expression too complex).
    @ViewBuilder private var browserHome: some View {
        let reader = effectiveReader
        Group {
            if mapMode {
                results
            } else {
                VStack(spacing: 0) {
                    // MP `.intro-nav`: tabs inset 46rpx (= the ticket inset `--roam-card-inset`).
                    RoamHomeTabPicker(selection: $homeTab).padding(.horizontal, RoamHomeMetrics.cardInset).padding(.top, 6)
                    if homeTab == .passport {
                        passportView
                    } else {
                        ZStack {
                            if !reader.isConfigured {
                                statusWithStartHeader(.notConfigured)
                            } else if reader.identity == nil {
                                statusWithStartHeader(.unauthorized)
                            } else if reader.searchArea == nil {
                                statusWithStartHeader(.areaRequired)
                            } else {
                                results
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                // MP `.intro` floor: `--roam-home-bg` under both tabs (no glow, no gradient).
                .background(RoamHomeMetrics.floor.ignoresSafeArea())
            }
        }
        .cySheet(item: $entryCard) { selection in Group {
            RoamEntryActivitySheet(card: selection.card, eventDestination: nearbyEventDestination ?? eventDestination,
                teamDestination: nearbyTeamDestination, readOnly: nearbyEventDestination != nil,
                isCurrent: { selection.mayRemainOpen(in: entryScope) })
        }.cySheet(detents: [.large]) }
        .onChange(of: entryScope) { _, _ in entryCard = nil }
        .onChange(of: recoveryReadOwner) { _, _ in
            recoveryEntry.reload(reader: experienceReader, hasDestination: liveDestination != nil)
        }
        .onChange(of: liveDestination != nil) { _, _ in
            recoveryEntry.reload(reader: experienceReader, hasDestination: liveDestination != nil)
        }
        .onChange(of: homeTab) { _, tab in
            if tab == .start { recoveryEntry.reload(reader: experienceReader, hasDestination: liveDestination != nil) }
        }
        .onAppear {
            if presentedAsSheet && !appliedSheetDefaults { appliedSheetDefaults = true; homeTab = .passport }
            guard !trackedRoamStart else { return }
            trackedRoamStart = true
            MiniProgramAnalytics.track(analytics, "roam_start", bizType: "roam", pagePath: "/pages/roam/index")
        }
        .onChange(of: recoveryScenePhase) { _, phase in
            recoveryEntry.setForeground(phase == .active, reader: experienceReader, hasDestination: liveDestination != nil)
        }
    }

    var body: some View {
        NavigationStack {
            browserHome
            .navigationDestination(item: $recoveryEntry.target) { target in
                Group {
                    if recoveryEntry.matches(target, reader: experienceReader, hasDestination: liveDestination != nil), let liveDestination {
                        liveDestination()
                    } else {
                        CYEmptyState(systemImage: "arrow.clockwise", "roamEvent.changed")
                    }
                }
                .cyPushedChrome()
            }
            // verify-r1 2.5 / N-12: the same root header as the other tabs (large title on the left), not a centred one.
            // ROAM-3: as a sheet, the system inline sheet title + ✕ instead of a second large 漫游 root title.
            .modifier(RoamBrowserHeader(asSheet: presentedAsSheet, inline: mapMode, onClose: { dismiss() }))
            .modifier(RoamSearchableUnlessMap(enabled: !mapMode, text: $query))
            .task(id: requestKey) {
                guard !Task.isCancelled else { return }
                readOwner.activate(); await load()
            }
            .task { await loadRoamFlags() }
            .task(id: footprintToken) { await loadFootprintHint() }
            .onAppear {
                readOwner.activate()
                recoveryEntry.appear(reader: experienceReader, foreground: recoveryScenePhase == .active, hasDestination: liveDestination != nil)
            }
            .onDisappear {
                recoveryEntry.disappear()
                retainedRead.clear(); selected = nil; readOwner.deactivate(); generation += 1; settleLoading()
            }
            .onChange(of: requestKey) { _, _ in selected = nil }
            .onChange(of: query) { _, _ in selected = nil }
            .onChange(of: placeFilter) { _, _ in selected = nil }
            .onChange(of: eventFilter) { _, _ in selected = nil }
            .onChange(of: retentionScope) { _, scope in retainedRead.retainOnly(scope: scope) }
            .task(id: cityGuideOpen) { await resolveCityGuidePlace() }
            .cySheet(item: $selected) { item in
                RoamItemDetailView(item: item, reader: reader, mediaScope: mediaScope, makeExternalMaps: makeExternalMaps, stampDestination: stampDestination, posterDestination: posterDestination, eventDestination: eventDetailDestination(for: item), playerProfileDestination: playerProfileDestination, couponWalletDestination: couponWalletDestination)
                    .cyDomainSheet(detents: [.half, .full])
            }
            .cyModalOverlay(isPresented: confirmingUnsavedExit) {
                PlayUnsavedEditModal(
                    onKeepEditing: { confirmingUnsavedExit = false },
                    onDiscard: {
                        confirmingUnsavedExit = false
                        selected = nil
                    }
                )
            }
            .cyToast(verbatimMessage: $roamToastMessage)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    overflowMenu { Label("roam.toolbar.more", systemImage: "ellipsis.circle") }
                }
            }
            .background { RoamHostedAccessibilityGroup(items: overflowAccessibilityItems) }
            .navigationDestination(item: $toolbarRoute) { route in
                Group {
                    switch route {
                    case .experience:
                        if let experienceReader {
                            RoamExperienceHubView(reader: experienceReader, albumMetadataReader: albumMetadataReader, tileMemoryReader: tileMemoryReader, sessionFactReader: sessionFactReader, stampDestination: stampDestination, liveDestination: liveDestination, toolsReader: passportToolsReader ?? toolsReader, privateToolsReader: privateToolsReader, anniversaryRouteDestination: anniversaryRouteDestination)
                        }
                    case .city: cityDestination?()
                    case .territory: territoryDestination?()
                    case .nearbyTeams: nearbyTeamsDestination?()
                    }
                }
                .cyPushedChrome()
            }
        }
        // Hosts the stamp slam (a stamp made in the pushed camera, or in the item sheet, which re-hosts the overlay).
        .cyCelebrations(local: localCelebrations, shared: sharedCelebrations)
    }
    private var passportView: some View {
        RoamHomePassportView(reader: experienceReader, albumMetadataReader: albumMetadataReader,
            stampDestination: stampDestination, liveDestination: liveDestination,
            toolsReader: passportToolsReader ?? toolsReader, discoverDestination: nearbyTeamsDestination,
            officialRouteReader: officialRouteReader,
            anniversaryRouteDestination: anniversaryRouteDestination,
            privateToolsReader: privateToolsReader,
            collectionObjectDestination: { AnyView(SessionObjectCardsView()) })
    }
    /// The toolbar `Menu` becomes a UIKit bar button that keeps its "More" label but not `roam.more`, and its entries
    /// live in a UIKit context menu, so hosted lookups find neither. Name the menu and its page entries here (the same
    /// pattern as the other roam screens' hosted probes). Each entry has the real entry's condition and sets the same
    /// `toolbarRoute`; nothing is listed that the menu does not show.
    private var overflowAccessibilityItems: [RoamHostedAccessibilityItem] {
        var items = [RoamHostedAccessibilityItem(identifier: "roam.more", action: { hostedOverflowOpen.toggle() })]
        guard hostedOverflowOpen else { return items }
        if experienceReader != nil {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.experience.open", action: { openHostedOverflow(.experience) }))
        }
        if territoryDestination != nil {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.more.city", action: { openHostedOverflow(.territory) }))
        } else if cityDestination != nil {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.more.city", action: { openHostedOverflow(.city) }))
        }
        if nearbyTeamsDestination != nil {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.more.nearbyTeams", action: { openHostedOverflow(.nearbyTeams) }))
        }
        return items
    }
    private func openHostedOverflow(_ route: RoamBrowserToolbarRoute) {
        hostedOverflowOpen = false
        toolbarRoute = route
    }
    /// The ONE overflow menu: area, list/map display, account, passport tools, city, nearby teams, refresh.
    private func overflowMenu<L: View>(@ViewBuilder label: () -> L) -> some View {
        let reader = effectiveReader
        return Menu {
            if let onChooseArea {
                Button("roam.area.title", systemImage: "mappin.and.ellipse", action: onChooseArea)
                    .accessibilityIdentifier("roam.chooseArea")
            }
            if !presentedAsSheet {
                Button { showsMap.toggle() } label: {
                    Label(LocalizedStringKey(showsMap ? "roam.listOnly" : "roam.showMap"), systemImage: showsMap ? "list.bullet" : "map")
                }.accessibilityIdentifier("roam.display.toggle")
            }
            if let onOpenAccount {
                Button("tabBar.passport", systemImage: "book.closed", action: onOpenAccount)
                    .accessibilityIdentifier("roam.account.open")
            }
            if experienceReader != nil {
                Button { toolbarRoute = .experience } label: {
                    Label("roam.experience.title", systemImage: "book.closed")
                }.accessibilityIdentifier("roam.experience.open")
            }
            // Design hand-off r1 PL-16 (owner Q-A): one CITY home. N01 城市大富翁 (the territory board) is the CITY entry;
            // the older 城市经营 page (A10) is retired as a home and stays reachable from N01's 更多 menu.
            if territoryDestination != nil {
                Button { toolbarRoute = .territory } label: {
                    Label {
                        Text("nativeR2.mapHome.cityBoard")
                    } icon: {
                        Image(systemName: "building.2")
                    }
                }
                .accessibilityIdentifier("roam.more.city")
            } else if cityDestination != nil {
                Button { toolbarRoute = .city } label: { Label("city.read.title", systemImage: "building.2") }
                    .accessibilityIdentifier("roam.more.city")
            }
            if nearbyTeamsDestination != nil {
                Button { toolbarRoute = .nearbyTeams } label: { Label("nearby.title", systemImage: "person.3") }
                    .accessibilityIdentifier("roam.more.nearbyTeams")
            }
            Button { startLoad() } label: { Label("action.retry", systemImage: "arrow.clockwise") }
                .disabled(loading || !reader.isConfigured || reader.identity == nil || reader.searchArea == nil)
                .accessibilityIdentifier("roam.refresh")
        } label: { label() }
        .accessibilityLabel(Text("roam.toolbar.more"))
        .accessibilityIdentifier("roam.more")
    }
    /// Liquid Dark search pill (refs 1698 / 1699). The MP start tab has no search above its tickets, so on the map
    /// panel this filter sits inside the native 附近 browser section below the MP sections (see `resultsList`).
    private var searchField: some View {
        CYSearchPill("roam.search", text: $query, identifier: "roam.search")
    }
    /// Collapsed sheet line: "Nearby activities N" (em dash while the count is unknown).
    private func peekLine(count: Int?) -> some View {
        HStack(spacing: CYSpacing.sm) {
            // MP `.entry-peek__head`: 33rpx bold primary.
            Text(entryReader != nil ? "roam.w208.entry.title" : "roam.browse.header")
                .cyText(.cardTitle, weight: .bold).foregroundStyle(CYColor.textPrimary)
                .cyShimmer(active: loading || loadedKey != requestKey)
            Spacer(minLength: 0)
            Group { if let count { Text(count, format: .number) } else { Text(verbatim: "—").accessibilityLabel(Text("roam.peek.countUnknown")) } }
                .cyText(.cardTitle, weight: .bold, monospacedDigit: true).foregroundStyle(CYColor.textPrimary)
            // MP `.entry-peek__chev`: a small bold chevron in text-secondary.
            Image(systemName: "chevron.up").cyText(.caption, weight: .bold).foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
        }
        // The panel itself is the surface (MP `.entry-peek` has no pill), so the collapsed line draws none.
        .padding(.horizontal, RoamHomeMetrics.cardInset).frame(maxWidth: .infinity, minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.sheet.peek")
    }
    @ViewBuilder private var mapPanel: some View {
        let renderedKey = presentationKey
        let renderedItems = visibleItems
        VStack(spacing: 0) {
            RoamHomeTabPicker(selection: $homeTab).padding(.horizontal, RoamHomeMetrics.cardInset).padding(.bottom, CYSpacing.sm)
            if homeTab == .passport {
                passportView
            } else {
                resultsList(renderedKey: renderedKey, renderedItems: renderedItems)
            }
        }
    }
    private var hasStartHeader: Bool { nearbyTeamsDestination != nil || entryReader != nil || recoveryBanner != nil || locationSettings != nil }
    /// 开始漫游 tab body above the browser: intro cards, recovery notice and the 附近活动 peek.
    @ViewBuilder private var startHeader: some View {
        // Mini-program order (pages/roam/index.wxml:91-99): the permission shell (需要定位才能开始漫游), then the
        // recovery card (上次漫游需要确认), then the three intro tickets, then the 附近活动 peek.
        if let locationSettings { RoamHomeLocationNotice(provider: locationSettings) }
        if let recoveryBanner, let experienceReader {
            let rendered = recoveryEntry.revision
            RoamHomeRecoveryBannerView(banner: recoveryBanner, onContinue: liveDestination == nil ? nil : {
                recoveryEntry.continueToExistingDestination(reader: experienceReader, hasDestination: liveDestination != nil, rendered: rendered)
            }) {
                if let sessionFactReader { return AnyView(RoamRecoveryView(reader: sessionFactReader).id(sessionFactReader.scope)) }
                return AnyView(RoamRecoveryView(reader: experienceReader))
            }
        }
        if nearbyTeamsDestination != nil || liveDestination != nil {
            // MP intro: three tickets (NO.01–03). 官方路线 lives on the 漫游护照 tab as a play card (MP _loadOfficialRoutes).
            RoamHomeIntroCards(start: startDestination, nearby: nearbyTeamsDestination, myTeams: myTeamsDestination ?? nearbyTeamsDestination,
                               teamsLive: introTeamsLive)
        }
        if let entryReader {
            RoamEntryPeekView(reader: entryReader, teams: entryTeams, onSignIn: onOpenAccount, onOpenMap: nearbyTeamsDestination,
                onChooseArea: onChooseArea, onBeginRead: { entryCard = nil }, onOpenSelection: { entryCard = $0 }, onCount: { peekCount = $0 }, onTeamsLive: { introTeamsLive = $0 },
                cityStrip: RoamCityGuideStrip.resolve(latitude: entryReader.searchArea?.coordinate.latitude, longitude: entryReader.searchArea?.coordinate.longitude),
                cityPlaces: loadedPlaces,
                onOpenCityPlace: { cityGuideOpen = RoamCityGuideOpen(place: $0) },
                onOpen: { _ in })
        }
    }
    private func startDestination() -> AnyView {
        if let liveDestination { return liveDestination() }
        return AnyView(RoamPreflightRulesView())
    }
    @ViewBuilder private func statusWithStartHeader(_ issue: RoamScreenIssue) -> some View {
        if hasStartHeader {
            ScrollView {
                // MP `.intro-permission`: margin space-3 (12) × 46rpx inset.
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    startHeader
                    RoamStatusView(issue: issue, onSignIn: onOpenAccount)
                }
                .padding(.horizontal, RoamHomeMetrics.cardInset).padding(.vertical, CYDS.Space.x3)
            }
        } else {
            RoamStatusView(issue: issue, onSignIn: onOpenAccount)
        }
    }
    /// Browser controls as list rows under the 附近 section: area, layer, radius and the layer's filter.
    @ViewBuilder private var controls: some View {
        let reader = effectiveReader
        if reader.isOfflineExample {
            Label("roam.offlineExample", systemImage: "testtube.2")
                .cyText(.caption).foregroundStyle(CYColor.warningText).accessibilityIdentifier("roam.fixture.notice")
        }
        if let area = reader.searchArea {
            Label {
                if area.label.isEmpty { Text("roam.suppliedArea") } else { Text(verbatim: area.label) }
            } icon: { Image(systemName: "mappin.and.ellipse") }
        }
        let roamDistrict = reader.searchArea?.label ?? ""
        InGameChannelRowButton(
            scope: .roam(district: roamDistrict),
            titleKey: "ingame.channel.roam",
            subtitleKey: "ingame.channel.roamSubtitle",
            accessibilityID: "ingame.channel.roam.entry",
            reloadTrigger: roamDistrict
        )
        Picker("roam.layer", selection: $layer) {
            ForEach(RoamLayer.allCases, id: \.self) { value in
                Text(LocalizedStringKey("roam.layer." + String(value.rawValue))).tag(value)
            }
        }
        .accessibilityIdentifier("roam.layer")
        Picker("roam.radius", selection: Binding(get: { effectiveRadiusM }, set: { radiusM = $0 })) {
            ForEach(radiusOptions, id: \.self) { radius in
                Text(verbatim: radiusLabel(radius)).tag(radius)
            }
        }
        .accessibilityIdentifier("roam.radius")
        if layer == .places {
            RoamCatalogFilterRail(selection: $placeFilter, accessibilityID: "roam.placeFilter", options: RoamPlaceFilter.allCases.map { value in
                (value, LocalizedStringKey("roam.filter." + value.rawValue))
            })
        } else if layer == .events {
            RoamCatalogFilterRail(selection: $eventFilter, accessibilityID: "roam.eventFilter", options: RoamEventFilter.allCases.map { value in
                (value, LocalizedStringKey("roam.filter." + value.rawValue))
            })
        }
    }
    /// Radius choice in the reader's units text (1 km / 1公里); VoiceOver no longer spells a hard-coded "km".
    private func radiusLabel(_ meters: Int) -> String {
        let distance = Measurement(value: Double(meters) / 1000, unit: UnitLength.kilometers)
        return distance.formatted(.measurement(width: .abbreviated, usage: .asProvided).locale(locale))
    }
    private var results: some View {
        let renderedKey = presentationKey
        let renderedItems = visibleItems
        // Map-first: full-bleed map, glass area pill, the white GO circle, and the existing list
        // (intro cards, controls, rows) in a three-detent panel. List-only keeps the plain list.
        return Group {
            if mapMode, let scope = cameraScope {
                let count = entryReader != nil ? peekCount : (loadedKey == requestKey && !loading && issue == nil ? renderedItems.count : nil)
                CYMapScaffold(detent: Self.initialDetent, peek: AnyView(peekLine(count: count)), map: {
                    // Keeps its camera state through loading, errors and empty filters; pins follow visibleItems.
                    // MP `.intro-stage`: the entry map at 32 % on the #111 floor, faded out at the edges.
                    Group {
                        if reader.isOfflineExample { CYMapPlaceholder() } else { roamMap(scope: scope, key: renderedKey, items: renderedItems) }
                    }
                    .modifier(RoamIntroStage())
                }, controls: {
                    // N-ROAM-MAP (r10): title and the ONE overflow menu live in the system navigation bar
                    // (MP pages/roam/index.wxml nav title); nothing is drawn over the map.
                    EmptyView()
                }, floating: {
                    // Mini-program layout: rules (info) · GO · open map. Three floating controls, no more.
                    // G11: round glass icon buttons either side of the one primary (design-system L button).
                    HStack(spacing: CYSpacing.xl) {
                        NavigationLink { RoamPreflightRulesView().cyPushedChrome() } label: {
                            CYGlassIconLabel(systemImage: "info")
                        }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("roam.preflightRules.availability"))
                            .accessibilityIdentifier("roam.rules")
                        NavigationLink { startDestination().cyPushedChrome() } label: {
                            Label("roam.w208.intro.start", systemImage: "figure.walk")   // ROAM-12: 走起
                        }
                            .buttonStyle(.cy(.primary, .l, fullWidth: false))
                            .accessibilitySortPriority(10)   // the one primary action is read before rules / open map
                            .accessibilityIdentifier("roam.go")
                        if let nearbyTeamsDestination {
                            NavigationLink { nearbyTeamsDestination().cyPushedChrome() } label: {
                                CYGlassIconLabel(systemImage: "map")
                            }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("nearby.title"))
                                .accessibilityIdentifier("roam.openMap")
                        }
                    }
                }, panel: { mapPanel })
                // vf 12-11: the MP home has no system material under its cards; the panel is the solid dark surface.
                .environment(\.cyMapPanelFollowsAppearance, false)
            } else {
                resultsList(renderedKey: renderedKey, renderedItems: renderedItems)
            }
        }
    }
    private func roamMap(scope: RoamMapCameraScope, key: PresentationKey, items: [RoamMapItem]) -> some View {
        RoamMapView(area: scope.area, items: items, selectedID: selected?.id,
            interactionID: AnyHashable(key), fillsHeight: true,
            footprintHighlight: footprintDismissed ? nil : footprintHint?.coordinate,
            onSelect: { item in
            select(item, key: key, snapshot: items)
        }).id(scope)
        .modifier(RoamMapWeather(area: scope.area))
    }
    private func resultsList(renderedKey: PresentationKey, renderedItems: [RoamMapItem]) -> some View {
        List {
            // Mini-program order: intro tickets and 附近活动 first, then the nearby map browser.
            if hasStartHeader { Section { startHeader } }
            Section {
                if mapMode { searchField }
                controls
            } header: {
                Text("roam.browse.header")
                    .cyShimmer(active: loading || loadedKey != requestKey)
            }
            if loading || loadedKey != requestKey {
                CYSkeleton().accessibilityIdentifier("roam.loading")
            } else if let issue {
                RoamStatusView(issue: issue, retry: { startLoad() }, onSignIn: onOpenAccount)
            } else if visibleItems.isEmpty {
                VStack(spacing: CYSpacing.sm) {
                    CYEmptyState(systemImage: "map", "roam.empty", actionTitle: "action.retry") { startLoad() }
                    Text(LocalizedStringKey(query.isEmpty && placeFilter == .all && eventFilter == .all ? "roam.emptyHint" : "roam.filteredEmptyHint"))
                        .cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center).padding(.horizontal, CYSpacing.xxl)
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("roam.empty")
            } else if showsMap && !visibleItems.contains(where: { $0.coordinate != nil }) {
                Label("roam.noCoordinates", systemImage: "mappin.slash")
                    .foregroundStyle(.secondary)
            }
            if let snapshot = readSnapshot {
                Section {
                    LabeledContent("roamRetained.readAt") {
                        Text(verbatim: LocaleDisplay.dayTime(snapshot.readAt, locale: locale))
                            .fixedSize(horizontal: false, vertical: true)
                    }.accessibilityIdentifier("roamRetained.readAt")
                    if snapshot.isRetained {
                        Label("roamRetained.previous", systemImage: "clock.arrow.circlepath")
                            .fixedSize(horizontal: false, vertical: true)
                        Text("roamRetained.readOnly").cyText(.bodyCompact).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("roamRetained.notice")
                        ForEach(retainedRows) { item in
                            // Static rows have no gesture, detail link, map action or selection.
                            RoamItemRow(item: item, navigable: false)
                                .accessibilityHint(Text("roamRetained.readOnly"))
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("roamRetained.row.\(item.id)")
                        }
                    }
                }
            }
            if let hint = footprintHint, !footprintDismissed {
                footprintEdgeCard(hint)
            }
            ForEach(visibleItems) { item in
                Button {
                    select(item, key: renderedKey, snapshot: renderedItems)
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        RoamItemRow(item: item, showsCurrentReadStatus: true)
                        RoamPlaceVisitorsLine(item: item, model: shopVisitors)
                    }
                }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("roam.row.\(item.id)")
            }
        }
        .modifier(RoamShopVisitorsLoad(items: visibleItems, model: shopVisitors))
        .modifier(RoamMapListStyle(plain: mapMode))
        .listRowBackground(Color.clear)
        .scrollContentBackground(.hidden)
        .background(mapMode ? Color.clear : RoamHomeMetrics.floor)
        .contentMargins(.bottom, mapMode ? 24 : 0, for: .scrollContent)
        .refreshable { await load() }
        .accessibilityIdentifier("roam.content")
    }
    // Both map members and ordinary rows resolve against the same current read.
    // Closures from a previous refresh/filter/session may not reopen stale detail.
    private func select(_ item: RoamMapItem, key: PresentationKey, snapshot: [RoamMapItem]) {
        let reader = effectiveReader
        guard reader.isConfigured, reader.identity != nil, reader.searchArea != nil,
              key == presentationKey, loadedKey == key.request,
              !loading, issue == nil, snapshot == visibleItems,
              visibleItems.contains(item) else { return }
        selected = item
    }
    private var loadedPlaces: [RoamPlace] {
        items.compactMap { if case .place(let place) = $0 { return place } else { return nil } }
    }
    /// MP `readStripPlace`: a loaded place with the exact seed tag first, then a wide public read
    /// (MP radius 100 km, Core cap 20 km) matched by the same tag, never by name. Failure = MP toast 这个地点暂时打不开，请重试.
    /// The app reads at the current search area (the MP reads at the catalog city centre).
    private func resolveCityGuidePlace() async {
        guard let request = cityGuideOpen else { return }
        defer { if cityGuideOpen == request { cityGuideOpen = nil } }
        if let row = loadedPlaces.first(where: { $0.carriesCityGuideSeed(request.place.seed) }) {
            selected = .place(row); return
        }
        let area = reader.searchArea
        // Core caps `/api/roam/pois` at 20 km (RoamService.validate); the MP asks for 100 km.
        let rows = try? await reader.roamPlaces(radiusM: 20_000)
        guard !Task.isCancelled, cityGuideOpen == request, reader.searchArea == area else { return }
        if let row = rows?.first(where: { $0.carriesCityGuideSeed(request.place.seed) }) {
            selected = .place(row)
        } else {
            roamToastMessage = appLocalized("roam.cityGuide.openFailed", locale: locale)
        }
    }
    private var footprintToken: String {
        let area = reader.searchArea?.coordinate
        return "\(footprintEdgeEnabled)|\(area?.latitude ?? 0)|\(area?.longitude ?? 0)"
    }
    private func loadRoamFlags() async {
        guard let featureFlags else { demoPinsEnabled = false; footprintEdgeEnabled = false; return }
        let flags = await featureFlags()
        #if DEBUG
        demoPinsEnabled = flags.isOn("roamDemoPois")
        #else
        demoPinsEnabled = false
        #endif
        footprintEdgeEnabled = flags.isOn("roamNpcEvent")
    }
    /// Latest saved track edge, only when `roamNpcEvent` is on and a neighbour tile is still unlit.
    /// `closeFootprintHint` stays dismissed for the rest of this visit; a later area read does not bring the card back.
    private func loadFootprintHint() async {
        guard footprintEdgeEnabled, let experience = experienceReader, let tiles = tileMemoryReader,
              let current = reader.searchArea?.coordinate else {
            footprintHint = nil
            return
        }
        let records = (try? experience.history()) ?? []
        var revealed = Set<String>()
        var after = 0
        for _ in 0..<4 {
            guard let page = try? await tiles.tilePage(afterID: after, limit: 2000) else { break }
            revealed.formUnion(page.tiles)
            if !page.hasMore || page.nextAfterId <= after { break }
            after = page.nextAfterId
        }
        guard !Task.isCancelled else { return }
        footprintHint = RoamFootprintHint.build(records: records, current: current, revealedTiles: revealed)
    }
    @ViewBuilder private func footprintEdgeCard(_: RoamFootprintHint) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            HStack {
                Text("roam.footprintEdge.title").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Spacer(minLength: CYSpacing.sm)
                Button { footprintDismissed = true } label: { Image(systemName: "xmark").accessibilityHidden(true) }
                    .cyText(.caption, weight: .semibold).foregroundStyle(CYColor.textSecondary)
                    .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    .accessibilityLabel(Text("roam.footprintEdge.close"))
                    .accessibilityIdentifier("roam.footprintEdge.close")
            }
            Text("roam.footprintEdge.body").cyText(.bodyCompact, weight: .heavy).foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, CYSpacing.sm)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.footprintEdge")
    }
    private func startLoad() {
        selected = nil; loadedKey = nil; generation += 1
        readOwner.start { await performLoad() }
    }
    private func load() async {
        selected = nil; loadedKey = nil; generation += 1
        await readOwner.run { await performLoad() }
    }
    private func performLoad() async {
        let reader = effectiveReader
        generation += 1
        let operation = generation
        let key = requestKey
        let retainedTicket = retainedRead.begin(scope: retentionScope)
        selected = nil; items = []; phase = .idle; loadedKey = nil
        guard reader.isConfigured, reader.identity != nil, reader.searchArea != nil else { return }
        phase = .loading
        defer { if operation == generation { settleLoading() } }
        do {
            let result: [RoamMapItem]
            switch key.layer {
            case .places: result = try await reader.roamPlaces(radiusM: key.radius).map(RoamMapItem.place)
            case .routes: result = try await reader.roamRouteNodes(radiusM: key.radius).map(RoamMapItem.route)
            case .events: result = try await reader.roamEvents(radiusM: key.radius).items.map(RoamMapItem.event)
            case .players: result = try await reader.roamPlayers(radiusM: key.radius).map(RoamMapItem.player)
            }
            try Task.checkCancellation()
            guard operation == generation, key == requestKey else { return }
            items = RoamMapItem.unique(result); phase = .loaded(()); loadedKey = key
            if let retainedTicket { retainedRead.finish(retainedTicket, items: items, readAt: Date()) }
        } catch is CancellationError {
            if let retainedTicket { retainedRead.cancel(retainedTicket) }
        }
        catch {
            guard operation == generation, key == requestKey else { return }
            if let retainedTicket { retainedRead.fail(retainedTicket, error: error) }
            phase = .failed(RoamScreenIssue(error: error), retry: nil); loadedKey = key
        }
    }
}

struct RoamItemRow: View {
    let item: RoamMapItem
    var navigable = true
    // Explicit opt-in by the current authorized result list. Retained rows and
    // other callers cannot accidentally display old account facts as current.
    var showsCurrentReadStatus = false
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Photo-led row: generated category art stands in until the place carries a photo.
            CYCoverArt(seed: String(describing: item.id), symbol: item.symbol, showsDebugLabel: false)
                .frame(width: 60, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                RoamTitle(item.title).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                Text(item.kindLabel).cyText(.caption).foregroundStyle(CYColor.textTertiary)
                if case .place(let place) = item, place.isDemoBrowse {
                    Text("roam.demo.browseCaption").cyText(.caption).foregroundStyle(CYColor.warningText)
                    if place.type == 2 { Text("roam.demo.merchantBanner").cyText(.meta) }
                    Text("roam.demo.browseOnly").cyText(.meta)
                }
                if showsCurrentReadStatus, case .place(let place) = item, !place.isDemoBrowse {
                    RoamPlaceReadStatusLabel(status: place.readStatus).cyText(.meta)
                }
                if let address = item.address, !address.isEmpty { Text(verbatim: address).cyText(.bodyCompact) }
                if let distance = item.distance, distance >= 0, distance.isFinite {
                    RoamDistanceLabel(meters: distance)
                }
                if item.coordinate == nil { Label("roam.noCoordinates", systemImage: "mappin.slash").cyText(.meta) }
            }
            Spacer(minLength: 0)
            if navigable {
                Image(systemName: "chevron.right").foregroundStyle(CYColor.textTertiary).cyText(.caption)
            }
        }
        .padding(.vertical, CYDS.Space.x2).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Toolbar menu destinations; the menu cannot host NavigationLinks directly.
private enum RoamBrowserToolbarRoute: Hashable, Identifiable {
    case experience, city, territory, nearbyTeams
    var id: Self { self }
}

/// System `.searchable` only outside the map layout; on the map the sheet pins its own search field.
private struct RoamSearchableUnlessMap: ViewModifier {
    let enabled: Bool
    @Binding var text: String
    @ViewBuilder func body(content: Content) -> some View {
        if enabled { content.searchable(text: $text, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "roam.search") } else { content }
    }
}

/// ROAM-3: tab-root header on the page, inline sheet title + one ✕ cancellation item in the sheet.
private struct RoamBrowserHeader: ViewModifier {
    let asSheet: Bool
    /// N-ROAM-MAP (r10): on the map the system bar stays visible with an inline title (MP pages/roam/index.json nav bar).
    var inline: Bool = false
    let onClose: () -> Void
    @Environment(\.locale) private var locale
    @ViewBuilder func body(content: Content) -> some View {
        if asSheet {
            content
                .appNavigationTitle("roam.passportSheet.title").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.close", action: onClose)
                            .accessibilityIdentifier("roam.passportSheet.close")
                    }
                }
        } else {
            content
                .navigationTitle(appLocalized(String.LocalizationValue(stringLiteral: RootTab.roam.titleKey), locale: locale))
                .navigationBarTitleDisplayMode(inline ? .inline : .large)
                .modifier(RoamMapBarMaterial(enabled: inline))
        }
    }
}

/// vf 12-11: the MP home has no bar (`.intro-chrome` is the `--cy-comp-nav-scrim` fade), so over the map the system bar
/// keeps its default clear background; the map's #111 top shade carries the white title, kept dark-scheme here so the
/// title and the overflow button stay light on any map style.
private struct RoamMapBarMaterial: ViewModifier {
    let enabled: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content.toolbarColorScheme(.dark, for: .navigationBar)
        } else { content }
    }
}

/// MP pages/roam/index.wxss `.intro` values with no CYDS token: the home floor `--roam-home-bg` (grey 17/255) and the
/// card / tab inset `--roam-card-inset` 46rpx (= 23 pt on a 375 pt screen).
private enum RoamHomeMetrics {
    static let floor = Color(white: 17.0 / 255.0)
    static let cardInset: CGFloat = 23
}

/// MP `.intro-map__el` (opacity .32) + `.intro-stage__shade` (index.wxss:660-664, 770-771): the map dimmed on the
/// #111 floor with two linear fades into it. The shade takes no touches, so pins stay tappable.
private struct RoamIntroStage: ViewModifier {
    func body(content: Content) -> some View {
        content
            .opacity(0.32)
            .background(RoamHomeMetrics.floor)
            .overlay { shade.allowsHitTesting(false).accessibilityHidden(true) }
    }
    private var shade: some View {
        let floor = RoamHomeMetrics.floor
        return ZStack {
            LinearGradient(stops: [
                .init(color: floor, location: 0), .init(color: floor.opacity(0.7), location: 0.08),
                .init(color: .clear, location: 0.26), .init(color: .clear, location: 0.74),
                .init(color: floor.opacity(0.7), location: 0.92), .init(color: floor, location: 1),
            ], startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [
                .init(color: floor, location: 0), .init(color: floor.opacity(0.6), location: 0.20),
                .init(color: .clear, location: 0.34), .init(color: .clear, location: 0.62),
                .init(color: floor.opacity(0.9), location: 0.78), .init(color: floor, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
    }
}

private struct RoamMapListStyle: ViewModifier {
    let plain: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if plain { content.listStyle(.plain) } else { content }
    }
}

/// pages/roam nearby filter as the same text chips the rest of the app uses (`CYFilterChip`), not a system picker.
struct RoamCatalogFilterRail<Value: Hashable>: View {
    @Binding var selection: Value
    var accessibilityID: String
    let options: [(Value, LocalizedStringKey)]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYSpacing.sm) {
                ForEach(options, id: \.0) { value, title in
                    CYFilterChip(title, systemImage: "", isSelected: selection == value) { selection = value }
                }
            }
        }
        .accessibilityIdentifier(accessibilityID)
    }
}
