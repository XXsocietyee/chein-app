import SwiftUI

/// Normal-map-entry view adapter for `POST /api/map/public-layers`.
/// Displays per-layer status (`OK`, empty `OK`, `FAILED`, `UNAVAILABLE`), same-cursor pagination
/// and retry controls, withheld-item diagnostics, and routes ready items to real detail screens.
@MainActor struct MapPublicLayerSectionView<Destination: View>: View {
    @ObservedObject var coordinator: MapPublicLayerCoordinator
    let reader: any SearchMapReading
    let area: RoamSearchArea?
    let selectedPin: String?
    let selectPin: (MapLayerItem) -> Void
    let openDetail: (MapLayerItem) -> Void
    let destination: (SearchMapDestination) -> Destination

    /// The section's copy lives in `MapPublicLayers.xcstrings` (several keys exist only there).
    static var table: String { "MapPublicLayers" }

    static func label(_ key: String) -> Text {
        Text(LocalizedStringKey(key), tableName: table)
    }

    /// mp-home r3 continue 106: no MP base, so a guest or an unconfigured route renders nothing
    /// (P27 / OWNER RULE 2: no dead line, no toggles that cannot load).
    var body: some View {
        if coordinator.isConfigured && coordinator.isAuthenticated {
            panel
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection
            layerFilterBar
            Group {
                if let errorKey = coordinator.errorKey {
                    SearchMapIssue(key: errorKey) {
                        if coordinator.canRetry {
                            coordinator.retryFailedPage()
                        } else if let area {
                            coordinator.loadManualArea(area)
                        }
                    }
                    .accessibilityIdentifier("mapPublicLayers.error")
                }
                if !coordinator.pages.isEmpty {
                    layerStatusList
                }
                if !coordinator.visibleReadyItems.isEmpty {
                    readyItemsList
                }
                paginationControls
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: CYRadius.hero))
        .accessibilityIdentifier("mapPublicLayers.section")
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Self.label("mapPublicLayers.title")
                    .cyText(.cardTitle)
                Self.label("mapPublicLayers.datumNotice")
                    .cyText(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let area {
                Button {
                    coordinator.loadManualArea(area)
                } label: {
                    Self.label("mapPublicLayers.load")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .frame(minHeight: 44)
                .disabled(coordinator.isLoading)
                .accessibilityIdentifier("mapPublicLayers.load")
            }
        }
    }

    private var layerFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MapPublicLayerAdapter.knownSources, id: \.self) { source in
                    let isSelected = coordinator.selectedLayers.contains(source)
                    Button {
                        coordinator.toggleLayer(source)
                    } label: {
                        Label {
                            Self.label(Self.layerTitleKey(for: source))
                        } icon: {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        }
                        .cyText(.meta)
                        .foregroundStyle(isSelected ? CYDS.Tone.bg : CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x2)
                        .background(isSelected ? CYDS.Tone.text : CYDS.Tone.raised, in: Capsule(style: .continuous))
                        .contentShape(Capsule(style: .continuous))
                    }
                    // v3 §5: a filter chip is a capsule with the one press feel, not a system bordered button.
                    .buttonStyle(.cyPressable)
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("mapPublicLayers.toggle.\(source)")
                }
            }
        }
    }

    private var layerStatusList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(coordinator.pages, id: \.source) { page in
                layerStatusRow(page)
            }
        }
        .accessibilityIdentifier("mapPublicLayers.statusList")
    }

    @ViewBuilder
    private func layerStatusRow(_ page: MapPublicLayerPage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: Self.statusSymbol(for: page))
                .accessibilityHidden(true).foregroundStyle(Self.statusColor(for: page.status))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Self.label(Self.layerTitleKey(for: page.source))
                        .cyText(.bodyMedium)
                    Self.label(Self.statusTitleKey(for: page))
                        .cyText(.meta)
                        .foregroundStyle(.secondary)
                }
                if let reason = page.reason, !reason.isEmpty {
                    Text(verbatim: reason)
                        .cyText(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("mapPublicLayers.layer.\(page.source).reason")
                }
            }
            Spacer()
            if page.status == .failed && coordinator.canRetry {
                Button {
                    coordinator.retryFailedPage()
                } label: {
                    Self.label("mapPublicLayers.retry")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("mapPublicLayers.layer.\(page.source).retry")
            }
        }
        .padding(8)
        .background(.background, in: RoundedRectangle(cornerRadius: CYRadius.sm))
        .accessibilityIdentifier(Self.layerStatusIdentifier(for: page))
    }

    private var readyItemsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(coordinator.visibleReadyItems, id: \.key) { item in
                readyItemRow(item)
            }
        }
        .accessibilityIdentifier("mapPublicLayers.items")
    }

    @ViewBuilder
    private func readyItemRow(_ item: MapLayerItem) -> some View {
        let pinID = MapPublicLayerCoordinator.pinID(for: item.key)
        let isSelected = selectedPin == pinID || coordinator.selectedItemKey == item.key
        let wireItem = coordinator.wireItem(for: item.key)
        VStack(alignment: .leading, spacing: 8) {
            Button {
                openDetail(item)
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: Self.itemSymbol(for: item.key.type))
                        .font(.headline)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: item.title)
                            .cyText(.bodyMedium)
                            .multilineTextAlignment(.leading)
                        if let wireItem,
                           let parentLabel = Self.parentContextSummary(for: wireItem) {
                            Text(verbatim: parentLabel)
                                .cyText(.meta)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .accessibilityIdentifier("mapPublicLayers.parent.\(item.key.type.rawValue).\(item.key.id)")
                        }
                        if let summary = wireItem?.summary, !summary.isEmpty {
                            Text(verbatim: summary)
                                .cyText(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        HStack(spacing: 8) {
                            Self.label(Self.clientTypeTitleKey(for: item.key.type))
                                .cyText(.meta)
                                .foregroundStyle(.secondary)
                            CYStatusChip(LocalizedStringKey(Self.markerStateTitleKey(for: item.state)), tableName: Self.table)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: CYRadius.card))
            }
            .buttonStyle(.cyPressable)
            .accessibilityIdentifier("mapPublicLayers.item.\(item.key.type.rawValue).\(item.key.id)")

            HStack(spacing: 12) {
                Button {
                    selectPin(item)
                } label: {
                    Label(
                        LocalizedStringKey(isSelected ? "searchMap.placeSelected" : "searchMap.selectPlace"),
                        systemImage: isSelected ? "checkmark.circle.fill" : "mappin"
                    )
                    .cyText(.meta)
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .accessibilityIdentifier("mapPublicLayers.select.\(item.key.type.rawValue).\(item.key.id)")

                if item.key.type == .store,
                   item.capabilities.contains(.navigate),
                   !item.capabilities.contains(.register),
                   let origin = coordinator.viewportSource?.originCoordinate ?? area?.coordinate,
                   let destinationCoord = RoamCoordinate(latitude: item.coordinate.latitude, longitude: item.coordinate.longitude),
                   let storeID = Int(item.key.id), storeID > 0 {
                    NavigationLink {
                        SearchRoutePreviewView(
                            origin: origin,
                            destination: destinationCoord,
                            name: item.title,
                            scope: reader.scope,
                            navigationReference: nil,
                            offline: reader.isOfflineExample
                        )
                    } label: {
                        Label("searchMap.routePreview", systemImage: "location.north.line")
                            .cyText(.meta)
                    }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("mapPublicLayers.navigate.store.\(storeID)")
                }
            }
        }
        .id(MapPublicLayerCoordinator.scrollAnchorID(for: item.key))
    }

    @ViewBuilder
    private var paginationControls: some View {
        if coordinator.isLoading {
            ProgressView {
                Self.label("mapPublicLayers.loading")
            }
                .accessibilityIdentifier("mapPublicLayers.loading")
        } else if coordinator.canRetry {
            // ds-consistency r3 run 69: a failed next page is the kit section failure (rows above stay).
            CYSectionFailure {
                Self.label("mapPublicLayers.failedRetainedCursor")
            } actions: {
                Button {
                    coordinator.retryFailedPage()
                } label: {
                    Self.label("mapPublicLayers.retry")
                }
                .accessibilityIdentifier("mapPublicLayers.retry")
            }
        } else if coordinator.canLoadNextPage {
            Button {
                coordinator.loadNextPage()
            } label: {
                Self.label("mapPublicLayers.nextPage")
            }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .frame(minHeight: 44)
            .accessibilityIdentifier("mapPublicLayers.nextPage")
        } else if coordinator.isComplete {
            Self.label("mapPublicLayers.complete")
                .cyText(.meta)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("mapPublicLayers.complete")
        }
    }

    static func itemSymbol(for type: MapSourceType) -> String {
        switch type {
        case .store: return "storefront"
        case .registrableActivity: return "calendar"
        case .roamPOI: return "mappin.and.ellipse"
        case .themeNode: return "sparkles"
        case .storyNode: return "book.pages"
        case .sideQuest: return "flag"
        case .cityBoardPoint: return "building.2"
        }
    }

    static func parentContextSummary(for item: MapPublicWireItem) -> String? {
        let parts = [item.topicName, item.chapterTitle]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " · ")
    }

    static func layerTitleKey(for source: String) -> String {
        switch source {
        case "roam_poi": return "mapPublicLayers.source.roam_poi"
        case "store": return "mapPublicLayers.source.store"
        case "activity": return "mapPublicLayers.source.activity"
        case "theme": return "mapPublicLayers.source.theme"
        case "story_node": return "mapPublicLayers.source.story_node"
        default: return source
        }
    }

    static func clientTypeTitleKey(for type: MapSourceType) -> String {
        switch type {
        case .roamPOI: return "mapPublicLayers.source.roam_poi"
        case .store: return "mapPublicLayers.source.store"
        case .registrableActivity: return "mapPublicLayers.source.activity"
        case .themeNode: return "mapPublicLayers.source.theme"
        case .storyNode: return "mapPublicLayers.source.story_node"
        case .sideQuest: return "mapPublicLayers.source.sideQuest"
        case .cityBoardPoint: return "mapPublicLayers.source.cityBoardPoint"
        }
    }

    static func markerStateTitleKey(for state: MapMarkerVisualState) -> String {
        switch state {
        case .locked: return "mapPublicLayers.markerState.locked"
        case .standard, .selected: return "mapPublicLayers.markerState.available"
        case .active: return "mapPublicLayers.markerState.active"
        case .completed: return "mapPublicLayers.markerState.completed"
        case .interactive: return "mapPublicLayers.markerState.interactive"
        case .unavailable: return "mapPublicLayers.markerState.unavailable"
        case .inReview: return "mapPublicLayers.markerState.inReview"
        }
    }

    private static func statusTitleKey(for page: MapPublicLayerPage) -> String {
        switch page.status {
        case .idle: return "mapPublicLayers.status.idle"
        case .ok: return page.isEmptySuccess ? "mapPublicLayers.status.empty" : "mapPublicLayers.status.ok"
        case .unavailable: return "mapPublicLayers.status.unavailable"
        case .failed: return "mapPublicLayers.status.failed"
        }
    }

    private static func statusSymbol(for page: MapPublicLayerPage) -> String {
        switch page.status {
        case .idle: return "clock"
        case .ok: return page.isEmptySuccess ? "tray" : "checkmark.circle.fill"
        case .unavailable: return "slash.circle"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private static func statusColor(for status: MapPublicLayerStatus) -> Color {
        switch status {
        case .idle: return .secondary
        case .ok: return .green
        case .unavailable: return .orange
        case .failed: return .red
        }
    }

    private static func layerStatusIdentifier(for page: MapPublicLayerPage) -> String {
        switch page.status {
        case .idle: return "mapPublicLayers.layer.\(page.source).idle"
        case .ok: return page.isEmptySuccess ? "mapPublicLayers.layer.\(page.source).empty" : "mapPublicLayers.layer.\(page.source).ok"
        case .unavailable: return "mapPublicLayers.layer.\(page.source).unavailable"
        case .failed: return "mapPublicLayers.layer.\(page.source).failed"
        }
    }
}
