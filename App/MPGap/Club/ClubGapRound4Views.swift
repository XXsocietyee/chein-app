import SwiftUI
#if canImport(MapKit)
import MapKit
#endif

/// Mount hook for `ClubStoryViews` (`CLB-topic-story-04`):
/// Tappable address row that opens Apple Maps (`MKMapItem`) when coordinates are present.
public struct ClubGapStoryMapAddressRow: View {
    public let stop: ClubStoryStopLocation
    /// CLB-r9-native-05: the pin follows Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var pinSide: CGFloat = 16

    public init(stop: ClubStoryStopLocation) {
        self.stop = stop
    }

    public var body: some View {
        Button(action: openInMaps) {
            HStack {
                MPAsset.FeatureIcon.pin
                    .resizable()
                    .scaledToFit()
                    .frame(width: pinSide, height: pinSide)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: stop.address)
                        .foregroundStyle(.primary)
                    if stop.hasCoordinates {
                        Text("club.story.openInMaps")
                            .font(.subheadline)
                            .foregroundStyle(.tint)
                    }
                }
                Spacer()
            }
        }
        .disabled(!stop.hasCoordinates)
    }

    private func openInMaps() {
        #if canImport(MapKit)
        guard let lat = stop.latitude, let lng = stop.longitude, stop.hasCoordinates else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)))
        item.name = stop.name.isEmpty ? stop.address : stop.name
        item.openInMaps()
        #endif
    }
}

/// Mount hook for `ClubFEReferenceSettlementSection` (`CLB-r7-D-01`):
/// Date range filter (`from` / `to`, `清除`) + `导出` button.
public struct ClubGapFEReferenceRangeBar: View {
    @Binding public var range: FEReferenceRangeFilter
    public let isExporting: Bool
    public let onExport: () -> Void

    public init(range: Binding<FEReferenceRangeFilter>, isExporting: Bool, onExport: @escaping () -> Void) {
        self._range = range
        self.isExporting = isExporting
        self.onExport = onExport
    }

    public var body: some View {
        Section {
            // CLB-r10-nat-detail-12: system date pickers (MP `picker mode="date"`), not typed date strings.
            dateRow("gap.club.settlement.rangeStart", text: $range.fromDate)
            dateRow("gap.club.settlement.rangeEnd", text: $range.toDate)
            HStack(spacing: 8) {
                if range.isActive {
                    Button("gap.club.settlement.rangeClear") { range.clear() }
                        .buttonStyle(.cy(.text, fullWidth: false))
                }
                Spacer()
                Button("gap.club.settlement.rangeExport", action: onExport)
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .disabled(isExporting)
            }
        }
    }
}

extension ClubGapFEReferenceRangeBar {
    /// An unset bound reads 未设置 / "Not set" and a tap sets it to today; a set bound is a compact `DatePicker`.
    @ViewBuilder fileprivate func dateRow(_ title: LocalizedStringKey, text: Binding<String>) -> some View {
        if let date = FEReferenceRangeFilter.date(text.wrappedValue) {
            DatePicker(title, selection: Binding(get: { date }, set: { text.wrappedValue = FEReferenceRangeFilter.text($0) }),
                       displayedComponents: .date)
        } else {
            Button { text.wrappedValue = FEReferenceRangeFilter.text(Date()) } label: {
                LabeledContent(title) { Text("gap.club.settlement.rangeUnset") }
            }
            .foregroundStyle(Color.primary)
        }
    }
}

/// Mount hook for `ClubGroupCodePresentation` (`CLB-group-code-05`):
/// Session picker step (`选择场次`, `暂无可带队的场次`, `缺少路线或场次信息` + `进入俱乐部管理`).
public struct ClubGapGroupCodeSessionPickerView: View {
    public let state: ClubGroupCodeStepState
    public let onSelectSession: (ClubManagedDirectorSession) -> Void
    public let onOpenManage: () -> Void
    /// CLB-r10-nat-group-code-03: when set, each session is a system `NavigationLink` row to this page.
    public let sessionDestination: ((ClubManagedDirectorSession) -> AnyView)?

    public init(
        state: ClubGroupCodeStepState,
        onSelectSession: @escaping (ClubManagedDirectorSession) -> Void,
        onOpenManage: @escaping () -> Void,
        sessionDestination: ((ClubManagedDirectorSession) -> AnyView)? = nil
    ) {
        self.state = state
        self.onSelectSession = onSelectSession
        self.onOpenManage = onOpenManage
        self.sessionDestination = sessionDestination
    }

    public var body: some View {
        List {
            switch state {
            case .selecting(let sessions):
                ForEach(sessions) { session in
                    if let sessionDestination {
                        NavigationLink { sessionDestination(session) } label: { Text(verbatim: session.title) }
                    } else {
                        Button {
                            onSelectSession(session)
                        } label: {
                            HStack {
                                Text(verbatim: session.title).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            case .empty:
                ContentUnavailableView {
                    Label("gap.club.groupCode.empty", systemImage: "calendar")
                } actions: { CYStateActions {
                    Button("gap.club.groupCode.enterManage", action: onOpenManage)
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }.listRowBackground(Color.clear)
            case .invalid:
                ContentUnavailableView {
                    Label("gap.club.groupCode.invalid", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("gap.club.groupCode.enterManage", action: onOpenManage)
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }.listRowBackground(Color.clear)
            case .noPermission:
                ContentUnavailableView {
                    Label("club.gov.groupCode.noPermission", systemImage: "lock")
                } actions: { CYStateActions {
                    Button("gap.club.groupCode.enterManage", action: onOpenManage)
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }.listRowBackground(Color.clear)
            }
        }
        .socialLiquidCanvas()
        .cyPageTitle("gap.club.groupCode.select")
    }
}
