import SwiftUI

// Mini-program subpackageRoam/official-routes + official-route, hosted inside the Roam start tab
// (an intro-card push, no new top-level page). Read-only: "start this route" stays unported, as in the source
// (chengyin master official-route/index.js still has no start action; it only reads GET /api/preset/route/info).
// Not ported yet: the MP list also merges platform CLASSIC topics (POST /api/topic/list, publisher PLATFORM,
// opening the topic page) and the Christmas tree-hunt entry card; `OfficialRouteReader` only reads preset routes.

@MainActor struct OfficialRouteListView: View {
    @Environment(\.locale) private var locale
    private var officialRouteIsChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    let reader: OfficialRouteReader
    @State private var state: LoadState = .loading
    /// MP `this._seq`: only the newest list read may write state.
    @State private var loadSequence = 0
    /// Route cards zoom into the detail they open (iOS 18+; a plain push on iOS 17 and under Reduce Motion).
    @Namespace private var hero
    private enum LoadState { case loading, ready([OfficialRoute]), empty, failed }
    private var stateKey: Int {
        switch state { case .loading: return 0; case .ready: return 1; case .empty: return 2; case .failed: return 3 }
    }
    var body: some View {
        // cloud-1205 page-motion: a ZStack (was a Group) so the skeleton and the list overlap while they cross-fade;
        // every branch fills the screen, so the layout is unchanged.
        ZStack {
            switch state {
            case .loading:
                // MP cy-skeleton feed-card (P42); the loading words stay the VoiceOver label.
                ScrollView {
                    // MP `.orl__body` padding: space-3 top, page-x sides.
                    CYSkeleton(variant: .feedCard, label: "officialRoute.list.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x3)
                }
                .scrollDisabled(true)
                .cyLoadSwapBranch()
            case .failed:
                // MP cy-error: 线路加载失败 + 重试 (no second line). A dropped network uses this same state.
                CYEmptyState(systemImage: "exclamationmark.triangle", "officialRoute.list.error",
                             messageIdentifier: "officialRoute.list.error", actionTitle: "officialRoute.retry",
                             kind: .failure, action: { Task { await load() } })
            case .empty:
                // MP cy-empty kind="empty": title 还没有上架的官方线路, no button.
                CYEmptyState(systemImage: "point.topleft.down.to.point.bottomright.curvepath", "officialRoute.list.empty",
                             messageIdentifier: "officialRoute.list.empty")
            case .ready(let routes):
                ScrollView {
                    // OfficialRouteCard draws its own surface. vf 12-11: MP `.orl__body` gap space-3 (12 pt),
                    // padding space-3 / page-x / space-6 (12 / 16 / 32 pt); cards press with cy-pressed (0.97 + haptic).
                    LazyVStack(spacing: CYDS.Space.x3) {
                        ForEach(routes, id: \.id) { route in
                            NavigationLink {
                                OfficialRouteDetailView(reader: reader, routeID: route.id)
                                    .cyHeroDestination(route.id, in: hero)
                            } label: {
                                row(route)
                                    .cyHeroSource(route.id, in: hero, cornerRadius: CYDS.Radius.card)
                            }
                                .buttonStyle(.cyPressable)
                                .accessibilityLabel(Text("officialRoute.list.open \(route.name)"))
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x8)
                }
                .cyLoadSwapBranch()
            }
        }
        .cyLoadSwap(value: stateKey)
        // vf 12-11: MP cy-page-title 官方线路 is the page's large left title (58rpx 800), not an inline bar title.
        .cyLargePageTitle("officialRoute.title")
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
        catch { if sequence == loadSequence { state = .failed } }
    }
}

@MainActor struct OfficialRouteDetailView: View {
    @Environment(\.locale) private var locale
    private var officialRouteIsChinese: Bool { locale.language.languageCode?.identifier == "zh" }
    let reader: OfficialRouteReader
    let routeID: String
    @State private var state: LoadState = .loading
    private enum LoadState { case loading, ready(OfficialRouteDetail), notFound, failed }
    var body: some View {
        Group {
            switch state {
            case .loading:
                ScrollView {
                    CYSkeleton(variant: .feedCard, label: "officialRoute.detail.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x3)
                }
                .scrollDisabled(true)
            case .failed:
                // MP cy-error: title + retry, no second line.
                CYEmptyState(systemImage: "exclamationmark.triangle", "officialRoute.detail.error",
                             messageIdentifier: "officialRoute.detail.error", actionTitle: "officialRoute.retry",
                             kind: .failure, action: { Task { await load() } })
            case .notFound:
                // MP cy-empty kind="empty" for a missing or delisted route.
                CYEmptyState(systemImage: "questionmark.circle", "officialRoute.detail.notFound",
                             messageIdentifier: "officialRoute.detail.notFound")
            case .ready(let detail):
                content(detail)
            }
        }
        // vf 12-11: MP cy-page-title (route.name || 线路详情) is the large left title; the meta line sits under it.
        .cyLargePageTitle(verbatim: navTitle)
        .cyDomainScreen(.player)
        .task { await load() }
        .accessibilityIdentifier("officialRoute.detail")
    }
    /// RROUTE-2: the route's own name is the inline title once loaded; 线路详情 only while loading / on errors.
    private var navTitle: String {
        if case .ready(let detail) = state, !detail.route.name.isEmpty { return detail.route.name }
        return appLocalized("officialRoute.detail.title", locale: locale)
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

