import SwiftUI

/// `components/cy/map-address-search` remote leg: after 350 ms of no typing, keyword ≥ 2, near the map centre.
/// Results follow the local ones with same-name rows removed; at most five rows are shown.
@MainActor final class MapPlaceSearchModel: ObservableObject {
    @Published private(set) var places: [MapSearchPlayerService.Place] = []
    @Published private(set) var searching = false
    @Published private(set) var remoteError = false
    private var token = 0
    static let maxResults = 5

    func search(_ keyword: String, latitude: Double, longitude: Double, localNames: Set<String>, client: PlayerCapabilityClient) async {
        token += 1
        let current = token
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, latitude != 0, longitude != 0 else {
            searching = false; remoteError = false; places = []; return
        }
        searching = true; remoteError = false
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard current == token else { return }
        if Task.isCancelled { searching = false; return }
        let service = MapSearchPlayerService(client: client)
        var remoteFailed = false
        var rows: [MapSearchPlayerService.Place] = []
        do {
            rows = try await service.placeSearch(keyword: trimmed, latitude: latitude, longitude: longitude, localNames: localNames)
        } catch {
            guard current == token else { return }
            remoteFailed = true
        }
        guard current == token else { return }
        if Task.isCancelled { searching = false; return }
        // Live map-address-search: an empty Tencent list, or a failed place search, falls back to city nodes.
        // A failed place search stays marked even when the node library still has rows.
        if remoteFailed || rows.isEmpty {
            do {
                rows = try await service.cityNodePlaces(keyword: trimmed, latitude: latitude, longitude: longitude, localNames: localNames)
            } catch {
                guard current == token else { return }
                rows = []
                remoteFailed = true
            }
        }
        guard current == token else { return }
        places = Array(rows.prefix(Self.maxResults))
        remoteError = remoteFailed
        searching = false
    }
}

// Map weather ambience moved to `App/NativeR2/MapHome/MapWeatherLayer.swift` (fix/1128c-ai-weather: particles,
// chip, WeatherKit and the `WeatherContext` hand-off).

/// `open-address.js`: open a text-only address in Maps after `api/map/geocode`; 「暂时无法定位」 on failure.
struct GeocodedAddressButton: View {
    let name: String
    let address: String
    let city: String
    let client: PlayerCapabilityClient
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @State private var missed = false
    @State private var busy = false

    var body: some View {
        Button {
            Task {
                busy = true
                if let point = await MapSearchPlayerService(client: client).geocode(address: address, region: city),
                   let url = URL(string: "maps://?ll=\(point.latitude),\(point.longitude)&q=\(name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")") {
                    missed = false; openURL(url)
                } else { missed = true }
                busy = false
            }
        } label: {
            // open-address.js: a failed geocode toasts 暂时无法定位 and leaves the address in place.
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                if missed {
                    Text(verbatim: PlayerCapabilityCopy.text("暂时无法定位", "Can't find this place right now", locale))
                        .foregroundStyle(CYColor.textSecondary)
                }
            }
        }
        .disabled(busy || address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .accessibilityIdentifier("map.geocode.open")
    }
}

/// `pages/search2/result` content leg: signed-in unified search over topic/activity (+post when community read is open).
struct UnifiedSearchResultsView: View {
    let keyword: String
    let cityCode: String
    let includePosts: Bool
    let client: PlayerCapabilityClient
    var open: (MapSearchPlayerService.SearchItem) -> Void = { _ in }
    @Environment(\.locale) private var locale
    @State private var items: [MapSearchPlayerService.SearchItem] = []
    @State private var page = 0
    @State private var hasMore = false
    @State private var loading = false
    @State private var contentFailed = false
    @State private var denied = false
    @State private var unavailable = false
    @State private var loaded = false

    private var types: [String] { includePosts ? ["topic", "activity", "post"] : ["topic", "activity"] }

    var body: some View {
        List {
            // pages/search2/result content leg: skeleton, 没有找到, inline 重试本页, 没有更多了 / 重新搜索.
            if loading && items.isEmpty && !contentFailed && !denied && !unavailable {
                CYSkeleton(variant: .row, label: "searchMap.loading")
                    .listRowBackground(Color.clear)
            }
            ForEach(items) { item in
                Button { open(item) } label: {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(verbatim: item.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        Text("searchMap.unified.row \(typeLabel(item.type)) \(detailText(item))")
                            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .accessibilityIdentifier("search.unified.\(item.id)")
            }
            if hasMore && !contentFailed && !denied {
                CYLoadMoreRow("context.picker.more", isLoading: loading) { Task { await load(page + 1) } }
                    .accessibilityIdentifier("search.unified.more")
            }
            if denied {
                CYSectionFailure {
                    Text(verbatim: ChannelCopy.text("当前身份不能查看这些内容", "This role can't view these results", locale: locale))
                } actions: {
                    Button("searchMap.retryPage") { Task { await load(max(page, 0) + 1) } }
                        .accessibilityIdentifier("search.unified.retry")
                }
                .accessibilityIdentifier("search.unified.failed")
            } else if contentFailed {
                CYSectionFailure {
                    Text("searchMap.unified.failed")
                } actions: {
                    Button("searchMap.retryPage") { Task { await load(max(page, 0) + 1) } }
                        .accessibilityIdentifier("search.unified.retry")
                }
                .accessibilityIdentifier("search.unified.failed")
            }
            if unavailable {
                Text(verbatim: PlayerCapabilityCopy.text("内容搜索暂未开放，可稍后重试", "Content search isn't open yet. Try again later.", locale))
                    .foregroundStyle(CYColor.textSecondary)
            }
            if loaded && items.isEmpty && !contentFailed && !denied && !unavailable && !loading {
                CYEmptyState(systemImage: "magnifyingglass", "globalSearch.empty")
                    .accessibilityIdentifier("search.unified.empty")
            }
            if loaded && !hasMore && !contentFailed && !denied && !unavailable && !loading {
                Text("searchMap.endOfResults").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Button("searchMap.refreshResults") { Task { await load(1) } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
        }
        .task(id: keyword + "|" + cityCode) {
            items = []; page = 0; loaded = false; contentFailed = false; denied = false; unavailable = false
            await load(1)
        }
    }

    private func typeLabel(_ type: String) -> String {
        switch type {
        case "topic": return appLocalized("searchMap.unified.type.topic", locale: locale)
        case "activity": return appLocalized("searchMap.unified.type.activity", locale: locale)
        case "post": return appLocalized("searchMap.unified.type.post", locale: locale)
        default: return type
        }
    }

    private func detailText(_ item: MapSearchPlayerService.SearchItem) -> String {
        guard let key = item.fallbackKey else { return item.detail }
        return appLocalized(String.LocalizationValue(key), locale: locale)
    }

    private func load(_ next: Int) async {
        guard !loading else { return }
        loading = true; contentFailed = false; denied = false
        if next == 1 { unavailable = false }
        do {
            let result = try await MapSearchPlayerService(client: client).unifiedSearch(keyword: keyword, types: types, cityCode: cityCode, page: next)
            if next == 1 { items = result.items }
            else {
                var seen = Set(items.map(\.id))
                items += result.items.filter { seen.insert($0.id).inserted }
            }
            page = next; hasMore = MapSearchPlayerService.hasMore(result, pageNumber: next)
            unavailable = false
        } catch PlayerCapabilityFailure.rejected(let code, _) where code == 503 || code == 404 {
            unavailable = true; hasMore = false
        } catch PlayerCapabilityFailure.rejected(let code, _) where code == 403 {
            items = []; hasMore = false; denied = true; unavailable = false
        } catch {
            contentFailed = true; unavailable = false
        }
        loaded = true
        loading = false
    }
}
