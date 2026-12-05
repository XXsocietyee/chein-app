import SwiftUI

// Mini-program subpackageRoam/official-routes + official-route, hosted inside the Roam start tab
// (an intro-card push, no new top-level page). Read-only: "start this route" stays unported, as in the source.

@MainActor struct OfficialRouteListView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    private var officialRouteIsChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    let reader: OfficialRouteReader
    @State private var state: LoadState = .loading
    /// MP `this._seq`: only the newest list read may write state.
    @State private var loadSequence = 0
    /// Route cards zoom into the detail they open (iOS 18+; a plain push on iOS 17 and under Reduce Motion).
    @Namespace private var hero
    private enum LoadState { case loading, ready([OfficialRoute]), empty, failed, offline }
    private var stateKey: Int {
        switch state { case .loading: return 0; case .ready: return 1; case .empty: return 2; case .failed: return 3; case .offline: return 4 }
    }
    var body: some View {
        // cloud-1205 page-motion: a ZStack (was a Group) so the skeleton and the list overlap while they cross-fade;
        // every branch fills the screen, so the layout is unchanged.
        ZStack {
            switch state {
            case .loading:
                // MP cy-skeleton feed-card (P42); the loading words stay the VoiceOver label.
                ScrollView {
                    CYSkeleton(variant: .feedCard, label: "officialRoute.list.loading")
                        .padding(.horizontal)
                }
                .scrollDisabled(true)
                .cyLoadSwapBranch()
            case .failed:
                // MP cy-error: 线路加载失败 + 重试 (no second line).
                ContentUnavailableView {
                    Label("officialRoute.list.error", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button { Task { await load() } } label: { Text("officialRoute.retry") }.buttonStyle(.cy(.secondary, fullWidth: false))
                } }
            case .offline:
                ContentUnavailableView {
                    Label("officialRoute.list.error", systemImage: "wifi.slash")
                } description: {
                    Text("cy.kit.offline.body")
                } actions: { CYStateActions {
                    Button { Task { await load() } } label: { Text("officialRoute.retry") }.buttonStyle(.cy(.secondary, fullWidth: false))
                } }
            case .empty:
                // MP cy-empty kind="empty". The next step is the same return the map-home list already offers.
                ContentUnavailableView {
                    Label("officialRoute.list.empty", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                } actions: { CYStateActions {
                    Button("roamSub.w208.poi.backToMap") { dismiss() }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("officialRoute.list.empty.backToMap")
                } }
            case .ready(let routes):
                ScrollView {
                    // OfficialRouteCard draws its own surface; the links stay plain.
                    LazyVStack(spacing: 16) {
                        ForEach(routes, id: \.id) { route in
                            NavigationLink {
                                OfficialRouteDetailView(reader: reader, routeID: route.id)
                                    .cyHeroDestination(route.id, in: hero)
                            } label: {
                                row(route)
                                    .cyHeroSource(route.id, in: hero, cornerRadius: CYDS.Radius.card)
                            }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("officialRoute.list.open \(route.name)"))
                        }
                    }
                    .padding(.horizontal).padding(.vertical, 12)
                }
                .cyLoadSwapBranch()
            }
        }
        .cyLoadSwap(value: stateKey)
        .navigationTitle(Text("officialRoute.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.player)
        // MP loads in onLoad only: popping back from a route keeps the list and scroll position.
        // A read cancelled before it finished leaves `.loading`, so that case still loads on return.
        .task { if stateKey == 0 { await load() } }
        .refreshable { await load(refreshing: true) }
        .accessibilityIdentifier("officialRoute.list")
    }
    private func row(_ route: OfficialRoute) -> some View { OfficialRouteCard(route: route, chinese: officialRouteIsChinese) }
    private func load(refreshing: Bool = false) async {
        loadSequence += 1; let sequence = loadSequence
        if !refreshing { state = .loading }
        do {
            let routes = try await reader.list()
            guard sequence == loadSequence else { return }
            state = routes.isEmpty ? .empty : .ready(routes)
        } catch is CancellationError { return }
        catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            if sequence == loadSequence { state = .offline }
        } catch { if sequence == loadSequence { state = .failed } }
    }
}

@MainActor struct OfficialRouteDetailView: View {
    @Environment(\.locale) private var locale
    private var officialRouteIsChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    let reader: OfficialRouteReader
    let routeID: String
    @State private var state: LoadState = .loading
    @State private var showShare = false
    private enum LoadState { case loading, ready(OfficialRouteDetail), notFound, failed }
    var body: some View {
        Group {
            switch state {
            case .loading:
                ScrollView {
                    CYSkeleton(variant: .feedCard, label: "officialRoute.detail.loading")
                        .padding(.horizontal)
                }
                .scrollDisabled(true)
            case .failed:
                ContentUnavailableView {
                    Label("officialRoute.detail.error", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button { Task { await load() } } label: { Text("officialRoute.retry") }.buttonStyle(.cy(.secondary, fullWidth: false))
                } }
            case .notFound:
                ContentUnavailableView("officialRoute.detail.notFound", systemImage: "questionmark.circle")
            case .ready(let detail):
                content(detail)
            }
        }
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyDomainScreen(.player)
        .toolbar {
            if case .ready = state {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showShare = true } label: { Label("officialRoute.share", systemImage: "square.and.arrow.up") }
                        .accessibilityIdentifier("officialRoute.share")
                }
            }
        }
        .cySheet(isPresented: $showShare) { Group {
            if case .ready(let detail) = state { CatalogShareCardView(content: shareContent(detail), tint: .ember, link: PublicContentShareLink.officialRoute(id: routeID)) }
        }.cySheet() }
        .task { await load() }
        .accessibilityIdentifier("officialRoute.detail")
    }
    /// Share card content: name, city (behind the composer's place toggle), duration / distance / stops and the
    /// relative shape of the stops. No coordinates, addresses or node names leave in the image.
    private func shareContent(_ detail: OfficialRouteDetail) -> CYShareCardContent {
        let route = detail.route
        let duration = OfficialRouteFormat.duration(route.totalMinutes, chinese: officialRouteIsChinese)
        let metric = OfficialRouteFormat.distance(route.distanceKm)
        let distance = (!metric.isEmpty && LocaleDisplay.usesMiles(locale)) ? (LocaleDisplay.distance(kilometers: route.distanceKm, locale: locale) ?? metric) : metric
        let located = detail.nodes.filter { $0.latitude != nil && $0.longitude != nil }
        return CYShareCardContent(
            kind: .route,
            eyebrow: appLocalized("share.card.route.eyebrow", locale: locale),
            title: route.name,
            subtitle: nil,
            place: route.city.isEmpty ? nil : route.city,
            stats: [
                CYShareStat(appLocalized("share.card.stat.duration", locale: locale), duration.isEmpty ? nil : duration),
                CYShareStat(appLocalized("share.card.stat.distance", locale: locale), distance.isEmpty ? nil : distance),
                CYShareStat(appLocalized("share.card.stat.stops", locale: locale), detail.nodes.isEmpty ? nil : String(detail.nodes.count)),
            ],
            silhouette: CYShareCardContent.silhouette(latitudes: located.compactMap(\.latitude), longitudes: located.compactMap(\.longitude)),
            artSeed: route.name,
            artSymbol: "point.topleft.down.to.point.bottomright.curvepath",
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true) // MP share card: no cover → the route illustration
    }
    /// RROUTE-2: the route's own name is the inline title once loaded; 线路详情 only while loading / on errors.
    private var navTitle: Text {
        if case .ready(let detail) = state, !detail.route.name.isEmpty { return Text(verbatim: detail.route.name) }
        return Text("officialRoute.detail.title")
    }
    private func content(_ detail: OfficialRouteDetail) -> some View {
        OfficialRouteDetailContent(detail: detail, chinese: officialRouteIsChinese)
    }
    static func mapURL(lat: Double, lng: Double, name: String) -> URL? {
        var c = URLComponents(string: "https://maps.apple.com/")
        c?.queryItems = [URLQueryItem(name: "ll", value: "\(lat),\(lng)"), URLQueryItem(name: "q", value: name)]
        return c?.url
    }
    private func load() async {
        state = .loading
        do { state = .ready(try await reader.detail(routeID)) }
        catch is CancellationError { return }
        catch OfficialRouteReader.Failure.notFound { state = .notFound }
        catch { state = .failed }
    }
}

