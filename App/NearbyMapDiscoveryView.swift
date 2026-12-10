import SwiftUI

/// Existing read-only sources and original destinations. Supplying this value creates no approval.
@MainActor struct NearbyMapDiscoverySources {
    let places: (any RoamReading)?
    let events: (any RoamReading)?
    let selectManualArea: (NearbyQueryContext) -> Void
    let destination: (RoamMapItem) -> AnyView
}

enum NearbyMapDiscoveryLayer: String, CaseIterable, Hashable { case all, team, place, shop }
struct NearbyMapDiscoveryFilter: Equatable {
    var layer: NearbyMapDiscoveryLayer = .all
    var tag = ""
    var includesTeams: Bool { layer == .all || layer == .team }
    /// MP `utils/roam-hangout.js` `isMapItem`: activities, plus topics whose productType is 1 (城市定向) or 2 (自由探索).
    static func isMapEvent(_ event: RoamEvent) -> Bool {
        event.isSupported && (event.kind == "activity" || (event.kind == "topic" && (event.productType == 1 || event.productType == 2)))
    }
    /// MP `roam-place-map.js` `visibleTags`: reserved `roam:*` tags stay off the player menu and badge.
    static func playerTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags.filter { !$0.isEmpty && !$0.hasPrefix("roam:") && seen.insert($0).inserted }
    }
    /// MP `fmtKm`: `1.5km` / `10km` / `820m`. A missing distance is omitted, never written as 0.
    static func metricDistance(_ meters: Double?) -> String? {
        guard let meters, meters.isFinite else { return nil }
        if meters >= 1000 {
            let digits = meters >= 10000 ? 0 : 1
            return String(format: "%.\(digits)fkm", locale: Locale(identifier: "en_US_POSIX"), meters / 1000)
        }
        return "\(Int(meters.rounded()))m"
    }
    func includes(_ item: RoamMapItem) -> Bool {
        switch item {
        case .event(let event):
            guard Self.isMapEvent(event) else { return false }
            return layer == .all || (layer == .place && (tag.isEmpty || tag == (event.kind == "topic" ? "主题" : "活动")))
        case .place(let place):
            guard place.isSupported else { return false }
            let visible = Self.playerTags(place.tags)
            return layer == .all || (layer == (place.type == 2 ? .shop : .place) && (tag.isEmpty || visible.contains(tag)))
        case .route, .player: return false
        }
    }
    static func options(items: [RoamMapItem], layer: NearbyMapDiscoveryLayer) -> [String] {
        var values: [String] = []
        func add(_ value: String) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("roam:"), !values.contains(trimmed), values.count < 12 else { return }
            values.append(trimmed)
        }
        // map-layers.js filterOptions: 主题 / 活动 from this screen's items, then that layer's visible tags. Cap 12.
        if layer == .place {
            for item in items {
                if case .event(let event) = item, isMapEvent(event) { add(event.kind == "topic" ? "主题" : "活动") }
            }
        }
        for item in items {
            if case .place(let place) = item, (place.type == 2 ? NearbyMapDiscoveryLayer.shop : .place) == layer {
                for tag in playerTags(place.tags) { add(tag) }
            }
        }
        return values
    }
    func count(in items: [RoamMapItem]) -> Int { items.filter(includes).count }
}

/// One original reader, identity and exact manually submitted query. No device fix or credential.
struct NearbyMapDiscoveryScope: Equatable {
    let readerID: ObjectIdentifier
    let identity: RoamReadIdentity
    let area: RoamSearchArea
    let query: NearbyQueryContext
    @MainActor init?(reader: (any RoamReading)?, query: NearbyQueryContext?) {
        guard let reader, reader.isConfigured, let identity = reader.identity,
              let area = reader.searchArea, let query, query.valid,
              area.coordinate.latitude == query.latitude, area.coordinate.longitude == query.longitude else { return nil }
        readerID = ObjectIdentifier(reader); self.identity = identity; self.area = area; self.query = query
    }
}
struct NearbyMapDiscoverySelection: Identifiable {
    let id = UUID()
    let item: RoamMapItem
    let scope: NearbyMapDiscoveryScope
}

struct NearbyMapDiscoveryInput: Equatable {
    let placesID: ObjectIdentifier?
    let eventsID: ObjectIdentifier?
    let placesIdentity: RoamReadIdentity?
    let eventsIdentity: RoamReadIdentity?
    let placesArea: RoamSearchArea?
    let eventsArea: RoamSearchArea?
    let placesConfigured: Bool
    let eventsConfigured: Bool
    let query: NearbyQueryContext?
    @MainActor init(sources: NearbyMapDiscoverySources?, query: NearbyQueryContext?) {
        if let reader = sources?.places { placesID = ObjectIdentifier(reader) } else { placesID = nil }
        if let reader = sources?.events { eventsID = ObjectIdentifier(reader) } else { eventsID = nil }
        placesIdentity = sources?.places?.identity; eventsIdentity = sources?.events?.identity
        placesArea = sources?.places?.searchArea; eventsArea = sources?.events?.searchArea
        placesConfigured = sources?.places?.isConfigured ?? false; eventsConfigured = sources?.events?.isConfigured ?? false
        self.query = query
    }
}

@MainActor final class NearbyMapDiscoveryModel: ObservableObject {
    enum Phase: Equatable { case unavailable, waiting, loading, loaded, failed }
    @Published private(set) var placesPhase: Phase = .unavailable
    @Published private(set) var eventsPhase: Phase = .unavailable
    @Published private(set) var placesIssue: RoamScreenIssue?
    @Published private(set) var eventsIssue: RoamScreenIssue?
    /// HTTP 403 on that read. MP nearby sets `nearbyReadAccess = 'denied'` and titles the banner 当前内容无法查看.
    @Published private(set) var placesAccessDenied = false
    @Published private(set) var eventsAccessDenied = false
    @Published private var places: [RoamMapItem] = []
    @Published private var events: [RoamMapItem] = []
    @Published private(set) var snapshotID = UUID()
    private var placesOwner: NearbyMapDiscoveryScope?
    private var eventsOwner: NearbyMapDiscoveryScope?
    private weak var placesReader: (any RoamReading)?
    private weak var eventsReader: (any RoamReading)?
    private var query: NearbyQueryContext?
    private var generation = UUID()
    private var input: NearbyMapDiscoveryInput?
    private var wasActive = false
    private var placesTask: Task<Void, Never>?
    private var eventsTask: Task<Void, Never>?
    deinit { placesTask?.cancel(); eventsTask?.cancel() }
    var visibleItems: [RoamMapItem] {
        let p = placesPhase == .loaded && placesOwner == NearbyMapDiscoveryScope(reader: placesReader, query: query) ? places : []
        let e = eventsPhase == .loaded && eventsOwner == NearbyMapDiscoveryScope(reader: eventsReader, query: query) ? events : []
        return e + p
    }
    /// The current host must still supply these exact sources before its next change callback runs.
    func currentItems(sources: NearbyMapDiscoverySources?, query: NearbyQueryContext?) -> [RoamMapItem] {
        guard input == NearbyMapDiscoveryInput(sources: sources, query: query) else { return [] }
        return visibleItems
    }
    func cancel() {
        generation = UUID(); input = nil; placesTask?.cancel(); eventsTask?.cancel(); placesTask = nil; eventsTask = nil
        snapshotID = UUID(); places = []; events = []; placesOwner = nil; eventsOwner = nil
        placesPhase = placesReader?.isConfigured == true ? .waiting : .unavailable
        eventsPhase = eventsReader?.isConfigured == true ? .waiting : .unavailable
        placesIssue = nil; eventsIssue = nil; placesAccessDenied = false; eventsAccessDenied = false
    }
    func load(sources: NearbyMapDiscoverySources?, query: NearbyQueryContext?, active: Bool, force: Bool = false) {
        let next = NearbyMapDiscoveryInput(sources: sources, query: query)
        if input == next, wasActive == active, !force || placesPhase == .loading || eventsPhase == .loading { return }
        cancel(); input = next; wasActive = active; self.query = query
        placesReader = sources?.places; eventsReader = sources?.events
        placesIssue = nil; eventsIssue = nil; placesAccessDenied = false; eventsAccessDenied = false
        placesPhase = sources?.places?.isConfigured == true ? .waiting : .unavailable
        eventsPhase = sources?.events?.isConfigured == true ? .waiting : .unavailable
        if let reader = placesReader, reader.isConfigured, reader.identity == nil { placesPhase = .failed; placesIssue = .unauthorized }
        if let reader = eventsReader, reader.isConfigured, reader.identity == nil { eventsPhase = .failed; eventsIssue = .unauthorized }
        guard active else { return }
        let ticket = generation
        if let reader = placesReader, let captured = NearbyMapDiscoveryScope(reader: reader, query: query) {
            placesPhase = .loading
            placesTask = Task { [weak self] in
                guard let self, !Task.isCancelled, self.generation == ticket,
                      captured == NearbyMapDiscoveryScope(reader: self.placesReader, query: self.query) else { return }
                do {
                    let rows = try await reader.roamPlaces(radiusM: captured.query.radius)
                    guard !Task.isCancelled, self.generation == ticket,
                          captured == NearbyMapDiscoveryScope(reader: self.placesReader, query: self.query) else { return }
                    self.places = RoamMapItem.unique(rows.filter(\.isSupported).map(RoamMapItem.place))
                    self.placesOwner = captured; self.snapshotID = UUID(); self.placesPhase = .loaded
                } catch {
                    guard !Task.isCancelled, !(error is CancellationError), self.generation == ticket,
                          captured == NearbyMapDiscoveryScope(reader: self.placesReader, query: self.query) else { return }
                    self.places = []; self.placesAccessDenied = Self.accessDenied(error)
                    self.placesIssue = RoamScreenIssue(error: error); self.placesPhase = .failed
                }
            }
        }
        if let reader = eventsReader, let captured = NearbyMapDiscoveryScope(reader: reader, query: query) {
            eventsPhase = .loading
            eventsTask = Task { [weak self] in
                guard let self, !Task.isCancelled, self.generation == ticket,
                      captured == NearbyMapDiscoveryScope(reader: self.eventsReader, query: self.query) else { return }
                do {
                    let result = try await reader.roamEvents(radiusM: captured.query.radius)
                    guard !Task.isCancelled, self.generation == ticket,
                          captured == NearbyMapDiscoveryScope(reader: self.eventsReader, query: self.query) else { return }
                    self.events = RoamMapItem.unique(result.items.filter(NearbyMapDiscoveryFilter.isMapEvent).map(RoamMapItem.event))
                    self.eventsOwner = captured; self.snapshotID = UUID(); self.eventsPhase = .loaded
                } catch {
                    guard !Task.isCancelled, !(error is CancellationError), self.generation == ticket,
                          captured == NearbyMapDiscoveryScope(reader: self.eventsReader, query: self.query) else { return }
                    self.events = []; self.eventsAccessDenied = Self.accessDenied(error)
                    self.eventsIssue = RoamScreenIssue(error: error); self.eventsPhase = .failed
                }
            }
        }
    }
    func select(_ item: RoamMapItem, rendered: UUID, active: Bool) -> NearbyMapDiscoverySelection? {
        guard active, rendered == snapshotID, visibleItems.contains(item) else { return nil }
        let reader: (any RoamReading)?
        switch item { case .place: reader = placesReader; case .event: reader = eventsReader; default: return nil }
        guard let scope = NearbyMapDiscoveryScope(reader: reader, query: query) else { return nil }
        return .init(item: item, scope: scope)
    }
    /// Navigation may outlive the overview's read task; the detail always performs its own original read.
    func mayRemainOpen(_ selection: NearbyMapDiscoverySelection) -> Bool {
        let reader: (any RoamReading)?
        switch selection.item { case .place: reader = placesReader; case .event: reader = eventsReader; default: return false }
        return selection.scope == NearbyMapDiscoveryScope(reader: reader, query: query)
    }
    /// MP `session.failureStatus` 403 → 当前内容无法查看. 401 stays a normal load failure.
    private static func accessDenied(_ error: Error) -> Bool {
        if case APIError.httpStatus(let code) = error { return code == 403 }
        if case APIError.businessCode(let code) = error { return code == 403 }
        return false
    }
}

struct NearbyMapDiscoveryControls: View {
    @Environment(\.locale) private var locale
    @Binding var filter: NearbyMapDiscoveryFilter
    let items: [RoamMapItem]
    /// MP `layerSheet`: 地点 / 商家 open the menu; they do not switch the layer until a row is chosen.
    @State private var layerSheet: NearbyMapDiscoveryLayer?
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.sm) {
                    directChip(.all, accessibility: locale.pick("全部节点", "All nodes"))
                    directChip(.team, accessibility: locale.pick("只看主题队伍", "Theme teams only"))
                    menuChip(.place)
                    menuChip(.shop)
                }
            }
            .accessibilityIdentifier("nearby.discovery.layers")
            if let layerSheet, layerSheet == .place || layerSheet == .shop {
                menu(layerSheet)
            }
        }
        .onChange(of: filter.layer) { _, _ in layerSheet = nil }
    }
    private func directChip(_ layer: NearbyMapDiscoveryLayer, accessibility: String) -> some View {
        Button {
            layerSheet = nil
            filter.layer = layer
            filter.tag = ""
        } label: {
            chipLabel(layer)
        }
        .buttonStyle(.cy(filter.layer == layer ? .primary : .secondary, fullWidth: false))
        .accessibilityLabel(Text(verbatim: accessibility))
        .accessibilityAddTraits(filter.layer == layer ? .isSelected : [])
    }
    private func menuChip(_ layer: NearbyMapDiscoveryLayer) -> some View {
        let open = layerSheet == layer
        let sub = filter.layer == layer ? filter.tag : ""
        let prefix = layer == .shop
            ? String(localized: LocalizedStringResource("nearby.map.shops", table: "NearbyMapDiscovery", locale: locale))
            : String(localized: LocalizedStringResource("nearby.map.places", table: "NearbyMapDiscovery", locale: locale))
        let accessibility = open
            ? locale.pick("收起选项", "Hide options")
            : locale.pick("\(prefix)\(sub.isEmpty ? "" : "：\(sub)")，展开选项", "\(prefix)\(sub.isEmpty ? "" : ": \(sub)"), show options")
        return Button {
            layerSheet = open ? nil : layer
        } label: {
            HStack(spacing: CYSpacing.xs) {
                chipLabel(layer)
                Image(systemName: open ? "chevron.up" : "chevron.down")
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.cy(filter.layer == layer ? .primary : .secondary, fullWidth: false))
        .accessibilityLabel(Text(verbatim: accessibility))
        .accessibilityAddTraits(filter.layer == layer ? .isSelected : [])
    }
    @ViewBuilder private func chipLabel(_ layer: NearbyMapDiscoveryLayer) -> some View {
        switch layer {
        case .all: Text("nearby.map.all", tableName: "NearbyMapDiscovery")
        case .team: G8JS.text("g8js.nearby.teamsChip")
        case .place:
            if filter.layer == .place, !filter.tag.isEmpty { optionLabel(filter.tag) }
            else { Text("nearby.map.places", tableName: "NearbyMapDiscovery") }
        case .shop:
            if filter.layer == .shop, !filter.tag.isEmpty { optionLabel(filter.tag) }
            else { Text("nearby.map.shops", tableName: "NearbyMapDiscovery") }
        }
    }
    /// Menu words: 活动 / 主题 use the catalog; a place tag is the server's own word.
    private static let optionKeys: [String: String] = ["活动": "roam.filter.activity", "主题": "roam.filter.topic"]
    @ViewBuilder private func optionLabel(_ tag: String) -> some View {
        if let key = Self.optionKeys[tag] { Text(LocalizedStringKey(key)) }
        else { Text(verbatim: tag) }
    }
    private func menu(_ layer: NearbyMapDiscoveryLayer) -> some View {
        let options = NearbyMapDiscoveryFilter.options(items: items, layer: layer)
        let chosen = filter.layer == layer ? filter.tag : nil
        return VStack(alignment: .leading, spacing: CYSpacing.xs) {
            menuRow(layer: layer, tag: "", hot: false, on: chosen?.isEmpty == true) {
                G8JS.text(layer == .shop ? "g8js.nearby.allShops" : "g8js.nearby.allPlaces")
            }
            ForEach(options, id: \.self) { tag in
                menuRow(layer: layer, tag: tag, hot: tag == "活动", on: chosen == tag) { optionLabel(tag) }
            }
        }
        .padding(CYSpacing.sm)
        .background(CYColor.sheetGlass, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .accessibilityIdentifier("nearby.discovery.category")
    }
    private func menuRow<Title: View>(layer: NearbyMapDiscoveryLayer, tag: String, hot: Bool, on: Bool, @ViewBuilder title: () -> Title) -> some View {
        let count = NearbyMapDiscoveryFilter(layer: layer, tag: tag).count(in: items)
        return Button {
            filter.layer = layer
            filter.tag = tag
            layerSheet = nil
        } label: {
            HStack(spacing: CYSpacing.sm) {
                title()
                if hot { Text("roam.goals.period.week").cyText(.caption).foregroundStyle(CYColor.dangerText) }
                Spacer(minLength: CYSpacing.sm)
                Text(verbatim: String(count)).cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary)
                if on { Image(systemName: "checkmark").foregroundStyle(CYColor.successText).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.cy(on ? .primary : .secondary, fullWidth: true))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct NearbyMapDiscoveryStatusView: View {
    @ObservedObject var model: NearbyMapDiscoveryModel
    let filter: NearbyMapDiscoveryFilter
    let retry: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            // MP nearby wxml:61-62: one cy-error. 403 is 当前内容无法查看; 401 and a topics failure are 附近信息获取失败. Both offer 重试.
            // A non-auth place failure only clears the pins (fetchPois fail) and does not add a second banner.
            if model.eventsAccessDenied || model.placesAccessDenied {
                CYErrorState(LocalizedStringKey("nearby.w208.issue.denied"), onRetry: retry)
            } else if model.eventsPhase == .failed || model.eventsIssue == .unauthorized || model.placesIssue == .unauthorized {
                CYErrorState(LocalizedStringKey("nearby.w208.issue.failed"), onRetry: retry)
            } else if filter.layer != .team {
                if model.eventsPhase == .loading || (model.placesPhase == .loading && model.eventsPhase != .loaded) {
                    CYSkeleton(variant: .row, label: model.eventsPhase == .loading ? "nearby.map.eventsLoading" : "nearby.map.poisLoading")
                } else if model.eventsPhase != .loaded && model.placesPhase != .loaded && (model.eventsPhase == .waiting || model.placesPhase == .waiting) {
                    CYEmptyState(systemImage: "location.slash", LocalizedStringKey("nearby.map.areaRequired"), tableName: "NearbyMapDiscovery", kind: .location)
                }
            }
        }
        .accessibilityIdentifier("nearby.discovery.readStatus")
    }
}

struct NearbyMapDiscoveryRow: View {
    let item: RoamMapItem
    let open: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Button(action: open) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md)) : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.md))
            layout {
                cover
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    title.cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary).lineLimit(1)
                    if let subtitle {
                        Text(verbatim: subtitle).cyText(.caption).foregroundStyle(CYColor.textTertiary).lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                badge
            }
            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("nearby.discovery.row.\(item.id)")
    }
    /// MP list row: round photo for topics, activities and landmarks; shops stay rounded-rect. Missing art uses the bundled city placeholder (live `discover.webp` is not in the asset catalog).
    private var cover: some View {
        let shape: AnyShape = coverIsRound
            ? AnyShape(Circle())
            : AnyShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        return RoamEntryCover(source: coverSource, fallbackArt: MPAsset.BannerCover.homeRouteCityPlaceholder)
            .frame(width: CYSpacing.jumbo, height: CYSpacing.jumbo)
            .clipShape(shape)
            .accessibilityHidden(true)
    }
    private var coverIsRound: Bool {
        if case .place(let place) = item { return place.type != 2 }
        return true
    }
    private var coverSource: String? {
        guard case .place(let place) = item else { return nil }
        return place.coverImage.flatMap { QuestifyCardArtwork.safeURL($0) != nil ? $0 : nil }
    }
    @ViewBuilder private var title: some View {
        if case .place(let place) = item, place.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text("roam.unnamed")
        } else if item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(verbatim: "")
        } else {
            Text(verbatim: item.title)
        }
    }
    /// MP `_listRows`: events join address and distance; places show the address only.
    private var subtitle: String? {
        switch item {
        case .event(let event):
            var parts: [String] = []
            if let address = event.addressName?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty { parts.append(address) }
            if let distance = NearbyMapDiscoveryFilter.metricDistance(event.distance) { parts.append(distance) }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .place(let place):
            let address = place.address?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return address.isEmpty ? nil : address
        case .route, .player: return nil
        }
    }
    @ViewBuilder private var badge: some View {
        switch item {
        case .event(let event) where event.kind == "topic" && event.productType == 2:
            CYStatusChip("roam.freeExploration", tone: .success).singleLine()
        case .event(let event) where event.kind == "topic" && event.productType == 1:
            CYStatusChip("roam.cityOrientation", tone: .success).singleLine()
        case .event:
            CYStatusChip(verbatim: locale.pick("热门活动", "Popular events"), tone: .success).singleLine()
        case .place(let place):
            if let tag = NearbyMapDiscoveryFilter.playerTags(place.tags).first {
                CYStatusChip(verbatim: tag, tone: place.type == 2 ? .warning : .success).singleLine()
            } else if place.type == 2 {
                CYStatusChip(verbatim: String(localized: LocalizedStringResource("nearby.map.shops", table: "NearbyMapDiscovery", locale: locale)), tone: .warning).singleLine()
            } else {
                CYStatusChip(placeCategoryKey(place), tone: .success).singleLine()
            }
        case .route, .player:
            EmptyView()
        }
    }
    /// MP `presentationForPoi` when a landmark has no player-visible tag.
    private func placeCategoryKey(_ place: RoamPlace) -> LocalizedStringKey {
        if place.tags.contains("roam:park") { return "roam.cityGuide.category.park" }
        if place.tags.contains("roam:street") { return "roam.cityGuide.category.street" }
        if place.tags.contains("roam:shop") { return "roam.cityGuide.category.shop" }
        return "roam.cityGuide.category.landmark"
    }
}

@MainActor struct NearbyMapEventDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let content: AnyView
    var body: some View {
        NavigationStack {
            content.toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("action.close") { dismiss() }.buttonStyle(.cy(.text, fullWidth: false))
            } }
        }
    }
}
