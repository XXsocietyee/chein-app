import SwiftUI
import MapKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// S6 官方路线 list, pushed in the sheet. Same read as `OfficialRouteListView` (`OfficialRouteReader.list`).
@MainActor struct RoamMapHomeRoutesList: View {
    let reader: OfficialRouteReader
    @Bindable var model: RoamMapHomeModel
    /// 圣诞寻树 card + 继续 row on top (wave 2, MP `.orl-xmas`); nil without a topic destination.
    struct Xmas { let account: String; let isLive: (() async -> Bool)? }
    var xmas: Xmas? = nil
    private enum LoadState: Equatable { case loading, ready([OfficialRoute]), empty, failed, offline }
    @State private var state: LoadState = .loading
    @State private var xmasLive = false
    @State private var xmasResume: XmasHuntEntrySection<RoamMapHomeRoute>.Resume?
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var coverSide: CGFloat = 44
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }

    var body: some View {
        List {
            if xmas != nil, xmasLive {
                XmasHuntEntrySection(homeValue: RoamMapHomeRoute.xmasHunt, topicValue: { RoamMapHomeRoute.xmasTopic($0) },
                                     resume: xmasResume)
            }
            switch state {
            case .loading:
                // MP `cy-skeleton type="feed-card"` (P42: the page's own skeleton, not a spinner).
                CYSkeleton(variant: .feedCard, label: "nativeR2.mapHome.loading")
                    .listRowBackground(Color.clear)
            case .ready(let routes):
                ForEach(routes) { route in
                    NavigationLink(value: RoamMapHomeRoute.officialRoute(route.id)) { row(route) }
                        .accessibilityIdentifier("officialRoute.row." + route.id)
                }
            case .empty:
                // MP official-routes cy-empty: title only (还没有上架的官方线路). No subtitle and no action.
                CYEmptyState(systemImage: "point.topleft.down.to.point.bottomright.curvepath", "nativeR2.mapHome.routes.empty")
                    .accessibilityIdentifier("officialRoute.list.empty").listRowBackground(Color.clear)
            case .failed, .offline:
                ContentUnavailableView {
                    // MP official-routes/index.wxml:10: one error title (线路加载失败); offline only changes the glyph.
                    Label("nativeR2.mapHome.routes.failed",
                          systemImage: state == .offline ? "wifi.slash" : "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("action.retry") { Task { await load() } }.buttonStyle(.cy(.secondary, .l, fullWidth: false))
                } }
                .accessibilityIdentifier("officialRoute.list.error").listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        // MP official-routes cy-page-title 官方线路 (the passport/sheet entry stays 官方路线, as the MP card).
        .navigationTitle(Text("officialRoute.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // The 圣诞寻树 read runs beside the route list; the section is only mounted once the hunt is live.
            async let hunt: Void = loadXmas()
            await load()
            await hunt
        }
        .refreshable { await load(refreshing: true) }
        .accessibilityIdentifier("officialRoute.list")
    }

    /// MP `.orl-card`: the route's cover when it has one, then the name and `metaText` (city · distance · duration).
    private func row(_ route: OfficialRoute) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: route.name).lineLimit(2)
                let meta = OfficialRouteMeta.text(route, chinese: isChinese)
                if !meta.isEmpty {
                    Text(verbatim: meta).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        } icon: {
            if route.previewImage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath").foregroundStyle(CYColor.brand)
            } else {
                E1CoverArt(seed: route.name, symbol: "point.topleft.down.to.point.bottomright.curvepath",
                           imageURL: route.previewImage, symbolPoint: nil)
                    .frame(width: coverSide, height: coverSide)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
    }

    private func loadXmas() async {
        guard let xmas else { return }
        let read = await XmasHuntEntrySection<RoamMapHomeRoute>.load(account: xmas.account, isLive: xmas.isLive, locale: locale)
        xmasResume = read.resume
        xmasLive = read.live
    }

    private func load(refreshing: Bool = false) async {
        if !refreshing { state = .loading }
        do {
            let routes = try await reader.list()
            state = routes.isEmpty ? .empty : .ready(routes)
        } catch is CancellationError { return }
        catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            state = .offline
        } catch { state = .failed }
    }
}

/// S6 route card: the map draws the polyline and numbered stops; the sheet lists the stops.
/// Same read as `OfficialRouteDetailView` (`OfficialRouteReader.detail`). The MP has no start button here.
@MainActor struct RoamMapHomeRouteCard: View {
    let reader: OfficialRouteReader
    let routeID: String
    @Bindable var model: RoamMapHomeModel
    private enum LoadState: Equatable { case loading, ready(OfficialRouteDetail), notFound, failed }
    @State private var state: LoadState = .loading
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var stopImageSide: CGFloat = 56
    private var isChinese: Bool { locale.language.languageCode?.identifier == "zh" }

    var body: some View {
        List {
            switch state {
            case .loading:
                // MP `cy-skeleton type="feed-card"` (P42: the page's own skeleton, not a spinner).
                CYSkeleton(variant: .feedCard, label: "nativeR2.mapHome.loading")
                    .listRowBackground(Color.clear)
            case .ready(let detail):
                // MP official-route body, after cy-page-title (name + metaText): cover only when the route has one,
                // then 节点（N） and the stop rows (order, name, address, 参考停留).
                let meta = OfficialRouteMeta.text(detail.route, chinese: isChinese)
                let cover = detail.route.previewImage.trimmingCharacters(in: .whitespacesAndNewlines)
                if !meta.isEmpty || !cover.isEmpty {
                    Section {
                        if !meta.isEmpty {
                            Text(verbatim: meta).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if !cover.isEmpty {
                            Color.clear.aspectRatio(1.6, contentMode: .fit)
                                .overlay {
                                    E1CoverArt(seed: detail.route.name, symbol: "point.topleft.down.to.point.bottomright.curvepath",
                                               imageURL: detail.route.previewImage)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                                .listRowInsets(EdgeInsets())
                                .accessibilityHidden(true)
                        }
                    }
                }
                Section {
                    if detail.nodes.isEmpty {
                        CYEmptyState(systemImage: "mappin.slash", "nativeR2.mapHome.route.noStops")
                            .accessibilityIdentifier("officialRoute.detail.noStops")
                    } else {
                        ForEach(RoamMapHomePin.make(officialRoute: detail)) { pin in
                            NavigationLink(value: RoamMapHomeRoute.pin(pin.id)) { stopRow(pin) }
                        }
                    }
                } header: {
                    Text("officialRoute.detail.nodes \(detail.nodes.count)")
                }
            case .notFound:
                CYEmptyState(systemImage: "point.topleft.down.to.point.bottomright.curvepath", "nativeR2.mapHome.route.notFound")
                    .accessibilityIdentifier("officialRoute.detail.notFound").listRowBackground(Color.clear)
            case .failed:
                ContentUnavailableView {
                    Label("nativeR2.mapHome.routes.failed", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("action.retry") { Task { await load() } }.buttonStyle(.cy(.secondary, .l, fullWidth: false))
                } }
                .accessibilityIdentifier("officialRoute.detail.error").listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        // MP cy-page-title: route.name, or 线路详情 while loading and on error / not-found.
        .navigationTitle(detailNavigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // v3 §7: a text Close in the sheet's nav bar, no ✕.
                Button("action.close") { model.path.removeAll() }
            }
        }
        .task(id: routeID) { await load() }
        .accessibilityIdentifier("officialRoute.detail")
    }

    /// MP `route.name || '线路详情'` on `cy-page-title` (official-route/index.wxml). The name is the bar title, not a body heading.
    private var detailNavigationTitle: Text {
        if case .ready(let detail) = state {
            let name = detail.route.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { return Text(verbatim: name) }
        }
        return Text("officialRoute.detail.title")
    }

    private func stopRow(_ pin: RoamMapHomePin) -> some View {
        HStack(alignment: .top, spacing: 12) {
            stopText(pin)
            // MP `.orr-node__img` (`item.img` from the node's `imgUrl`): trailing thumbnail when the stop has a picture.
            if case .officialStop(let node) = pin.payload,
               !node.imageURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Spacer(minLength: 0)
                E1CoverArt(seed: node.name, symbol: "mappin", imageURL: node.imageURL, symbolPoint: nil)
                    .frame(width: stopImageSide, height: stopImageSide)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
    }

    private func stopText(_ pin: RoamMapHomePin) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: pin.title)
                if case .officialStop(let node) = pin.payload {
                    if !node.address.isEmpty {
                        Text(verbatim: node.address).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if node.stayMinutes > 0 {
                        // MP `.orr-node__sub`: 参考停留 N 分钟.
                        Text("officialRoute.detail.stay \(OfficialRouteFormat.duration(node.stayMinutes, chinese: isChinese))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        } icon: {
            Image(systemName: Self.numberSymbol(pin.monogram)).foregroundStyle(CYColor.brand)
        }
    }

    /// SF Symbols number the circles 0...50; longer routes fall back to a pin.
    private static func numberSymbol(_ monogram: String?) -> String {
        guard let monogram, let number = Int(monogram), (0...50).contains(number) else { return "mappin.circle.fill" }
        return monogram + ".circle.fill"
    }

    private func load() async {
        state = .loading
        do {
            let detail = try await reader.detail(routeID)
            state = .ready(detail)
            model.officialRoute = detail
        }
        catch is CancellationError { return }
        catch OfficialRouteReader.Failure.notFound { state = .notFound }
        catch { state = .failed }
    }
}
