import MapKit
import SwiftUI

// Code r3 · C1 创作页 (Figma 237:31646, verify-r1 3.4): the parts of the topic editor's first screen.
// The save chip + 列表 / 地图 row, the 主题详情 card, chapter cards, the node map, and the undo toast that is the
// editor's one delete rule. Copy lives in the `OpsR3` string table.

/// Localized text in the `OpsR3` string table (code r3 · ops worker).
enum OpsR3Text {
    static let table = "OpsR3"
    static func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }
    static func string(_ key: String, locale: Locale) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: table, locale: locale))
    }
}

/// 列表 / 地图 on the 创作页 (Figma 237:31646 · 237:32444).
enum ProjectEditCanvas: String, CaseIterable, Identifiable {
    case list, map
    var id: String { rawValue }
    var key: String { "editor.canvas." + rawValue }
}

/// The row under the topic title: frosted glass save chip leading + compact summary metadata trailing.
struct ProjectEditOverviewBar: View {
    let saveState: EditorSaveState
    var saveDetail: Text? = nil
    @Binding var canvas: ProjectEditCanvas
    var summaryText: String? = nil
    var tint: Color = CYDS.Tone.card.opacity(0.5)

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            EditorSaveChip(state: saveState, detail: saveDetail)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1)
                .background(tint, in: Capsule())
                .cyGlass(in: Capsule())
                .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: 1))
            if let summaryText, !summaryText.isEmpty {
                Text(verbatim: summaryText)
                    .cyText(.caption, weight: .medium)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
                    .padding(.horizontal, CYDS.Space.x3)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(tint, in: Capsule())
                    .cyGlass(in: Capsule())
                    .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: 1))
            }
            Spacer(minLength: 0)
        }
        .sensoryFeedback(.selection, trigger: canvas)
    }
}

/// `主题详情` entry (MP fabu wxml:126-133): frosted glass module card with cover thumbnail and status line.
struct ProjectEditTopicCard: View {
    let name: String
    let cover: String
    let missing: Int
    var tint: Color = CYDS.Tone.card.opacity(0.5)
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 44

    var body: some View {
        Button(action: action) {
            CYGlassModuleCard(tint: tint, padding: CYDS.Space.x4) {
                HStack(spacing: CYDS.Space.x3) {
                    CYCachedAsyncImage(cover.isEmpty ? nil : cover, role: .cover)
                        .frame(width: coverWidth, height: coverWidth * 58 / 44)
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: "主题详情")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        if missing > 0 {
                            Label { Text("mpPublish.topicDetail.missing \(missing)") }
                                icon: { Image(systemName: "exclamationmark.circle.fill") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.danger)
                        } else {
                            Text("mpPublish.topicDetail.complete")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.caption, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("projectEdit.topicCard")
    }

    /// MP `TOPIC_DETAIL_ISSUE_KEYS` (fabu index.js:180): the card counts only what the sheet edits —
    /// subtitle (主题描述), description (剧情详情), imgUrl (竖版封面) and categoryIds (主题类别).
    static func missingCount(_ draft: ProjectEditDraft) -> Int {
        let blank: (String) -> Bool = { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return [blank(draft.subtitle), blank(draft.description), blank(draft.imgUrl), draft.categoryIDs.isEmpty].filter { $0 }.count
    }
}

/// Opens the 主题详情 sheet; `anchor` scrolls it to a field when a 发布前检查 row points inside the sheet.
struct ProjectEditTopicDetailRequest: Identifiable {
    let id = UUID()
    let anchor: String?
    /// Issue anchors whose fields live in the sheet (the name stays on page 1).
    static let anchors: Set<String> = ["project-issue-anchor-description", "project-issue-anchor-cover",
                                       "project-issue-anchor-categories", "project-issue-anchor-topicRewards",
                                       "project-issue-anchor-completionRules"]
}

/// MP fabu step3.wxml (page 2 · 票务设置): the 票务 card on page 1 pushes this page. `anchor` scrolls it to a field when
/// a 发布前检查 row points at 档期, 俱乐部承接 or 票务.
struct ProjectEditTicketSettingsRequest: Identifiable, Hashable {
    let id = UUID()
    let anchor: String?
    static let anchors: Set<String> = ["project-issue-anchor-start", "project-issue-anchor-end",
                                       "project-issue-anchor-deadline", "project-issue-anchor-clubLead",
                                       "project-issue-anchor-tickets"]
}

/// Pushes the 票务设置 page, and opens it when the root issue list targets one of its fields.
struct ProjectEditTicketSettingsHost<Page: View>: ViewModifier {
    @Binding var request: ProjectEditTicketSettingsRequest?
    let rootRequestID: UUID?
    let rootAnchor: String?
    let page: (String?) -> Page

    func body(content: Content) -> some View {
        content
            .onChange(of: rootRequestID) { _, _ in
                guard let rootAnchor, ProjectEditTicketSettingsRequest.anchors.contains(rootAnchor) else { return }
                request = ProjectEditTicketSettingsRequest(anchor: rootAnchor)
            }
            .navigationDestination(item: $request) { value in
                page(value.anchor)
            }
    }
}

/// Presents the 主题详情 sheet, and opens it when the root issue list targets one of its fields.
struct ProjectEditTopicDetailHost<Sheet: View>: ViewModifier {
    @Binding var request: ProjectEditTopicDetailRequest?
    let rootRequestID: UUID?
    let rootAnchor: String?
    let sheet: (String?) -> Sheet

    func body(content: Content) -> some View {
        content
            .onChange(of: rootRequestID) { _, _ in
                guard let rootAnchor, ProjectEditTopicDetailRequest.anchors.contains(rootAnchor) else { return }
                request = ProjectEditTopicDetailRequest(anchor: rootAnchor)
            }
            .cySheet(item: $request) { value in
                sheet(value.anchor)
            }
    }
}

/// 地图 view of the 创作页 (Figma 237:32444): every node with usable coordinates as a numbered `Annotation` connected by
/// a route `MapPolyline`; selecting one opens the Apple Maps-style place sheet with 编辑节点.
struct ProjectEditNodeMap<Destination: View>: View {
    struct Pin: Identifiable, Hashable {
        let id: String
        let chapterID: String
        let ordinal: Int
        let name: String
        let address: String
        let coordinate: CLLocationCoordinate2D
        let isConfigured: Bool
        static func == (lhs: Pin, rhs: Pin) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }
    let chapters: [ProjectEditChapter]
    /// r4 (`237:32444`): `false` in the Form is a still preview (no pan, no pins to tap, so a drag over it scrolls the
    /// page) that opens the full-bleed page; `true` is that page: edge to edge under the bars, every gesture on.
    var fullBleed: Bool = false
    @ViewBuilder let destination: (_ chapterID: String, _ nodeID: String) -> Destination
    @State private var selection: String?
    @State private var editing: Pin?
    /// Node card peek; grows with Dynamic Type so 编辑节点 stays on screen at accessibility sizes.
    @ScaledMetric(relativeTo: .title3) private var nodePeekScaled: CGFloat = 180
    private var nodePeek: CGFloat { min(nodePeekScaled, 420) }
    @State private var position: MapCameraPosition = .automatic

    private var pins: [Pin] {
        var ordinal = 0
        return chapters.flatMap { chapter in
            chapter.nodes.compactMap { node -> Pin? in
                guard node.hasUsableCoordinates, let lon = Double(node.longitude), let lat = Double(node.latitude) else { return nil }
                ordinal += 1
                return Pin(
                    id: node.id,
                    chapterID: chapter.id,
                    ordinal: ordinal,
                    name: node.name,
                    address: node.address,
                    coordinate: .init(latitude: lat, longitude: lon),
                    isConfigured: (node.templateID ?? 0) > 0
                )
            }
        }
    }
    private var unplaced: Int { chapters.reduce(0) { $0 + $1.nodes.count } - pins.count }

    var body: some View {
        let pins = pins
        let orderedCoordinates = pins.map(\.coordinate)
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            mapContent(pins: pins, orderedCoordinates: orderedCoordinates)
            if unplaced > 0 {
                Text("editor.map.unplaced \(unplaced)", tableName: OpsR3Text.table)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, fullBleed ? CYSpacing.lg : 0)
            }
        }
        .background(fullBleed ? CYDS.Tone.bg : Color.clear)
        .accessibilityIdentifier(Self.identifier(fullBleed: fullBleed))
    }

    @ViewBuilder
    private func mapContent(pins: [Pin], orderedCoordinates: [CLLocationCoordinate2D]) -> some View {
        let mapView = Map(position: $position, interactionModes: fullBleed ? .all : [], selection: fullBleed ? $selection : .constant(nil)) {
            if orderedCoordinates.count > 1 {
                MapPolyline(coordinates: orderedCoordinates)
                    .stroke(CYDS.Tone.text.opacity(0.35), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: orderedCoordinates)
                    .stroke(CYDS.Tone.link, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            ForEach(pins) { pin in
                Annotation(pin.name.isEmpty ? "—" : pin.name, coordinate: pin.coordinate) {
                    mapPinBadge(pin: pin, total: pins.count, isSelected: selection == pin.id)
                        .onTapGesture {
                            if fullBleed { selection = pin.id }
                        }
                }
                .tag(pin.id)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .onAppear { position = Self.camera(for: pins) }
        .onChange(of: pins.map(\.id)) { _, _ in position = Self.camera(for: pins) }
        .mapControls { if fullBleed { MapCompass(); MapScaleView() } }
        .frame(maxWidth: .infinity)
        .frame(height: fullBleed ? nil : 220)
        .frame(maxHeight: fullBleed ? .infinity : nil)
        .ignoresSafeArea(.container, edges: fullBleed ? [.top, .bottom] : [])
        .overlay {
            if pins.isEmpty {
                ContentUnavailableView {
                    Label { OpsR3Text.text("editor.map.empty.title") } icon: { Image(systemName: "mappin.slash") }
                } description: {
                    OpsR3Text.text("editor.map.empty.message")
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !fullBleed, !pins.isEmpty {
                // The preview's one action: opens the full-bleed page (the label names it).
                NavigationLink { ProjectEditNodeMapPage(chapters: chapters, destination: destination) } label: {
                    Label { OpsR3Text.text("editor.map.open") } icon: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                }
                .buttonStyle(.cy(.secondary, .l))
                .padding(CYSpacing.sm)
                .accessibilityIdentifier("projectEdit.map.open")
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .cySheet(isPresented: Binding(get: { fullBleed && pins.contains { $0.id == selection } },
                                    set: { if !$0 { selection = nil } })) {
            if let pin = pins.first(where: { $0.id == selection }) {
                nodeSheet(pin)
                    .presentationDetents([.height(nodePeek), .medium, .large])
                    .presentationBackgroundInteraction(.enabled(upThrough: .height(nodePeek)))
            }
        }
        .navigationDestination(item: $editing) { pin in destination(pin.chapterID, pin.id) }

        if fullBleed {
            mapView
        } else {
            mapView
                .background(CYDS.Tone.card)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
                )
        }
    }

    private func pinColor(for pin: Pin, total: Int) -> Color {
        if pin.ordinal == 1 { return CYDS.Tone.success }
        if total > 1 && pin.ordinal == total { return CYDS.Tone.danger }
        return pin.isConfigured ? CYDS.Tone.link : CYDS.Tone.neutral
    }

    private func mapPinBadge(pin: Pin, total: Int, isSelected: Bool) -> some View {
        let size: CGFloat = isSelected ? 34 : 28
        return ZStack {
            Circle()
                .fill(pinColor(for: pin, total: total))
            Circle()
                .strokeBorder(CYDS.Tone.text, lineWidth: isSelected ? 2.5 : 2)
            Text(verbatim: "\(pin.ordinal)")
                .cyText(.caption, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .monospacedDigit()
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
    }

    /// Not localization keys: the preview's and the page's accessibility identifiers.
    static func identifier(fullBleed: Bool) -> String {
        let suffix = fullBleed ? "mapPage" : "map"
        return "projectEdit." + suffix
    }

    /// A region that holds every pin with a margin; a single pin gets a street-level span instead of the closest zoom.
    static func camera(for pins: [Pin]) -> MapCameraPosition {
        guard let first = pins.first else { return .automatic }
        var minLat = first.coordinate.latitude, maxLat = minLat, minLon = first.coordinate.longitude, maxLon = minLon
        for pin in pins {
            minLat = min(minLat, pin.coordinate.latitude); maxLat = max(maxLat, pin.coordinate.latitude)
            minLon = min(minLon, pin.coordinate.longitude); maxLon = max(maxLon, pin.coordinate.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.012, (maxLat - minLat) * 1.6), longitudeDelta: max(0.012, (maxLon - minLon) * 1.6))
        return .region(MKCoordinateRegion(center: center, span: span))
    }

    /// Apple Maps place sheet: name, address, and the one 编辑节点 action (pushes the node editor on this stack).
    private func nodeSheet(_ pin: Pin) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ProjectEditName(value: pin.name, fallback: "projectEdit.untitledNode")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            if !pin.address.isEmpty {
                Text(verbatim: pin.address)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(2)
            }
            Button { editing = pin; selection = nil } label: {
                OpsR3Text.text("editor.map.editNode").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, .l))
            .accessibilityIdentifier("projectEdit.map.editNode")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card)
    }
}

/// The full-bleed 地图 page (`237:32444`): the map runs under the navigation bar and to the bottom edge; the system back
/// returns to the Form, the inline title is 地图, and the node card with 编辑节点 floats above the home indicator.
struct ProjectEditNodeMapPage<Destination: View>: View {
    let chapters: [ProjectEditChapter]
    @ViewBuilder let destination: (_ chapterID: String, _ nodeID: String) -> Destination

    var body: some View {
        ProjectEditNodeMap(chapters: chapters, fullBleed: true, destination: destination)
            .preferredColorScheme(.dark)
            .navigationTitle(OpsR3Text.text("editor.map.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .cyTransparentEdgeNav()
    }
}

/// The editor's one delete rule (verify-r1 3.4, Figma 237:67919 / 237:68146): a delete happens at once and leaves a
/// toast with 撤销 for five seconds. The same undo is registered with the window's `UndoManager`, so shake to undo
/// and ⌘Z work too. Only a delete that takes nodes or story with it asks first, once.
@MainActor final class ProjectEditUndoCenter: ObservableObject {
    @Published var toast: EditorToastRequest?
    private weak var undoManager: UndoManager?

    func attach(_ manager: UndoManager?) { undoManager = manager }

    /// Records one undoable delete. `restore` puts the previous state back and reports whether it could.
    func recordDelete(message: String, actionName: String, restore: @escaping @MainActor () -> Bool) {
        let manager = undoManager
        manager?.registerUndo(withTarget: self) { center in
            MainActor.assumeIsolated { _ = restore(); center.toast = nil }
        }
        manager?.setActionName(actionName)
        toast = EditorToastRequest(message: message, icon: .none, undoTitle: nil, onUndo: { [weak manager] in
            if let manager, manager.canUndo { manager.undo() } else { _ = restore() }
        })
    }
}
