import SwiftUI
import MapKit
import CheinDesign
import CheinRoute
#if os(iOS)
import UIKit
#endif

// ui-1 place-card — design/ui1-1222 `ui1-roam/index.html` phone A3 「地点卡（代替大地图）」.
// A system sheet with a grabber: share (leading) · name + sub · close (trailing); 路线 · 电话 · 收藏 as three equal
// buttons; one facts row (步行 · 距离 · 开放); a flat dark MapKit map with the dotted walking line; then 地址 / 集合.
// Rows and buttons without a value are left out. Replaces the `roam-map` page for "在地图中打开 / 查看地图".
//
// Inside this lane: `.placeCardSheet(item:)`. From another lane (no import of L03RoamLive):
//   `.sheet(item: $place) { CheinRoute.view("place-card", params: $0.params)?.cheinOwnsNavigation() }` with
//   `PlaceCardPlace.Key` params (the lane stack of `place-card` gives the sheet its own navigation stack).

extension View {
    /// Presents the place card for `item` as a system sheet.
    public func placeCardSheet(item: Binding<PlaceCardPlace?>) -> some View {
        sheet(item: item) { place in
            CheinNavigationRoot { PlaceCardSheet(place: place) }
                .cheinOwnsNavigation()
        }
    }
}

/// The sheet body. Needs a surrounding navigation stack for its toolbar (`.placeCardSheet` and the lane stack of
/// `place-card` both give one).
public struct PlaceCardSheet: View {
    let place: PlaceCardPlace
    private let fixture: Fixture?

    @StateObject private var route = PlaceCardRouteModel()
    @State private var favourited: Bool
    @State private var favouritedKnown: Bool
    @State private var favouriteBusy = false
    @State private var favouriteHaptic = 0
    @State private var favouriteFailed = 0
    @State private var favouriteError = false
    /// The node's rating, only when the server has one (mini-program `roam-place-card` 评分).
    @State private var rating: String?
    @State private var routeMenu = false
    @State private var amapInstalled = false
    @State private var camera: MapCameraPosition
    /// Sample only: bumped on every camera tick so the marks drawn over the sample's map follow it (`PlaceCardMarks`).
    @State private var cameraTick = 0
    /// Sample only: the size of the drawn map, which the marks over it are laid out in.
    @State private var mapSize = CGSize.zero
    /// Bar and content, measured: the sheet is as tall as they are (`sheetOpts: { fit: true }`), 0 before the first layout.
    @State private var barHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(place: PlaceCardPlace) {
        self.init(place: place, fixture: nil)
    }

    init(place: PlaceCardPlace, fixture: Fixture?) {
        self.place = place
        self.fixture = fixture
        _favourited = State(initialValue: fixture?.favourited ?? place.favourited)
        _favouritedKnown = State(initialValue: fixture != nil || place.favouritedKnown)
        _camera = State(initialValue: .region(MKCoordinateRegion(center: place.coordinate, latitudinalMeters: 700, longitudinalMeters: 700)))
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if namedInContent { header }
                PlaceCardVisitorsRow(roamID: place.roamID, fixture: fixture?.visitors)
                buttons
                facts
                map
                rows
            }
            .padding(.bottom, PlaceCardMetric.side)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { barHeight = $0 }
        .background(PlaceCardInk.sheet.ignoresSafeArea())
        .foregroundStyle(PlaceCardInk.ink)
        .navigationTitle(place.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .toolbar { toolbar }
        .environment(\.colorScheme, .dark)
        .presentationDetents([opening, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(PlaceCardInk.sheet)
        .cheinHaptic(.success, trigger: favouriteHaptic)
        .cheinHaptic(.error, trigger: favouriteFailed)
        .task { await start() }
        .task { await loadFavourite() }
        .onChange(of: route.phase) { _, phase in frame(phase) }
    }

    private var opening: PresentationDetent {
        contentHeight > 0 ? .height(barHeight + contentHeight) : .fraction(PlaceCardMetric.detent)
    }

    // MARK: Header (toolbar; at accessibility sizes, and for a long name, it moves into the content so it can wrap)

    private var namedInContent: Bool {
        typeSize.isAccessibilitySize || PlaceCardTitle.wraps(place.name, place.subtitle)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .cancellationAction) {
            Button { dismiss() } label: {
                Label(PlaceCardText.close.text(lang), systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .fontWeight(.semibold)
            }
            .accessibilityLabel(PlaceCardText.close.text(lang))
        }
        ToolbarItem(placement: .principal) {
            if !namedInContent { titleBlock }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if let url = place.shareURL {
                ShareLink(item: url, subject: Text(place.name), message: Text(shareMessage)) {
                    Label(PlaceCardText.share.text(lang), systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                }
                .accessibilityLabel(PlaceCardText.share.text(lang))
            }
        }
        #else
        ToolbarItem(placement: .cancellationAction) {
            Button(PlaceCardText.close.text(lang)) { dismiss() }
        }
        #endif
    }

    private var titleBlock: some View {
        VStack(spacing: 0) {
            Text(place.name)
                .font(.chein(.title3, weight: .bold))
                .multilineTextAlignment(.center)
            if let sub = place.subtitle {
                Text(sub)
                    .font(.chein(.caption))
                    .foregroundStyle(PlaceCardInk.label)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var header: some View {
        titleBlock
            .frame(maxWidth: .infinity)
            .padding(.horizontal, PlaceCardMetric.side)
            .padding(.top, PlaceCardMetric.factsTop)
    }

    // MARK: 路线 · 电话 · 收藏

    private var stackLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: PlaceCardMetric.buttonGap))
            : AnyLayout(HStackLayout(spacing: PlaceCardMetric.buttonGap))
    }

    private var routeActions: [CheinPopupAction] {
        var actions = [CheinPopupAction(PlaceCardText.appleMaps.text(lang)) { openAppleMaps() }]
        if amapInstalled, let url = place.amapURL {
            actions.append(CheinPopupAction(PlaceCardText.amap.text(lang)) { openURL(url) })
        }
        return actions
    }

    @ViewBuilder private var buttons: some View {
        stackLayout {
            Button { routeMenu = true } label: {
                PlaceCardButtonLabel(symbol: "arrow.turn.up.right", title: PlaceCardText.route.text(lang), primary: true)
            }
            // The menu at the button shows no title; the list of the largest text covers the button, so it names itself.
            .cheinActions(
                typeSize.isAccessibilitySize ? PlaceCardText.routeMenu.text(lang) : nil,
                isPresented: $routeMenu,
                actions: routeActions,
                cancel: PlaceCardText.cancel.text(lang)
            )
            if let url = place.phoneURL {
                Button { openURL(url) } label: {
                    PlaceCardButtonLabel(symbol: "phone", title: PlaceCardText.call.text(lang), primary: false)
                }
                .accessibilityLabel(PlaceCardText.call.text(lang) + " " + (place.phone ?? ""))
            }
            if showsFavourite {
                Button { toggleFavourite() } label: {
                    PlaceCardButtonLabel(
                        symbol: favourited ? "heart.fill" : "heart",
                        title: (favourited ? PlaceCardText.saved : PlaceCardText.save).text(lang),
                        primary: false
                    )
                }
                .disabled(favouriteBusy)
                .accessibilityAddTraits(favourited ? .isSelected : [])
            }
        }
        .buttonStyle(PlaceCardPressStyle(reduceMotion: reduceMotion))
        .padding(.horizontal, PlaceCardMetric.side)
        .padding(.top, PlaceCardMetric.buttonTop)
        if favouriteError {
            // Status next to its button (R10); red only for errors.
            Text(PlaceCardText.saveFailed.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.destructive)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, PlaceCardMetric.side)
                .padding(.top, PlaceCardMetric.buttonGap)
        }
    }

    private var showsFavourite: Bool {
        if let fixture { return fixture.favourite }
        guard place.poiID != nil, let data = l03Live(PlaceCardFavouriteData.self) else { return false }
        return data.isAvailable
    }

    /// The node's own flag (`api/city/nodes/{id}`, the place page's read); nil without an answer. The same read brings
    /// the rating.
    private func readFavourite(_ poi: Int) async -> Bool? {
        guard let data = l03Live(L03PlaceDetailData.self),
              case .loaded(let detail) = await data.place(id: String(poi)) else { return nil }
        rating = detail.rating
        return detail.favourited
    }

    private func loadFavourite() async {
        guard fixture == nil, let poi = place.poiID else { return }
        guard let saved = await readFavourite(poi), showsFavourite, !favouritedKnown, !favouriteBusy else { return }
        favourited = saved
        favouritedKnown = true
    }

    private func toggleFavourite() {
        if fixture != nil {
            favourited.toggle()
            if favourited { favouriteHaptic += 1 }
            return
        }
        guard let poi = place.poiID, let data = l03Live(PlaceCardFavouriteData.self), !favouriteBusy else { return }
        favouriteBusy = true
        favouriteError = false
        Task { @MainActor in
            defer { favouriteBusy = false }
            do {
                if !favouritedKnown {
                    // The write only toggles: a place that is already saved must not be taken out by this tap.
                    guard let saved = await readFavourite(poi) else { throw PlaceCardFavouriteUnread() }
                    favouritedKnown = true
                    if saved {
                        favourited = true
                        return
                    }
                }
                favourited = try await data.toggle(poiID: poi)
                if favourited { favouriteHaptic += 1 }
            } catch {
                favouriteError = true
                favouriteFailed += 1
                AccessibilityNotification.Announcement(PlaceCardText.saveFailed.text(lang)).post()
            }
        }
    }

    // MARK: 步行 · 距离 · 开放

    private var factItems: [(CheinCopy, String?)] {
        var items: [(CheinCopy, String?)] = []
        switch route.phase {
        case .route(let seconds, let meters):
            items.append((PlaceCardText.walk, PlaceCardText.minutes(seconds, lang)))
            items.append((PlaceCardText.distance, PlaceCardText.meters(meters, lang)))
        case .loading:
            // Laid out, redacted until MapKit answers (no "—").
            items.append((PlaceCardText.walk, nil))
            items.append((PlaceCardText.distance, nil))
        case .idle, .pinOnly:
            break
        }
        if let opening = place.opening { items.append((PlaceCardText.open, opening)) }
        return items
    }

    @ViewBuilder private var facts: some View {
        let items = factItems
        if !items.isEmpty {
            stackLayout {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    PlaceCardFact(label: item.0.text(lang), value: item.1, working: PlaceCardText.working.text(lang))
                        // `.pfs div` border-left: as tall as the fact itself, never around the text.
                        .overlay(alignment: .leading) {
                            if index > 0 && !typeSize.isAccessibilitySize {
                                PlaceCardInk.fill.frame(width: 1).accessibilityHidden(true)
                            }
                        }
                }
            }
            .padding(.horizontal, typeSize.isAccessibilitySize ? PlaceCardMetric.side : PlaceCardMetric.factsSide)
            .padding(.top, PlaceCardMetric.factsTop)
        }
    }

    // MARK: Map

    private var showsLine: Bool {
        if case .route = route.phase { return true }
        return false
    }

    /// `me: !pinOnly`: you are on the map while the way is still worked out, too.
    private var showsYou: Bool { showsLine || route.phase == .loading }

    /// The live card keeps MapKit's own `MapPolyline` and `Annotation`: they move with the map, and nothing shows that
    /// they are missing on a phone (the 12-22 picture run loaded no tile at all). Only the sample (`fixture != nil`)
    /// draws the line, the 你 dot and the pin over the map from its projection, so they show even without tiles.
    private var map: some View {
        MapReader { proxy in
            Map(position: $camera, interactionModes: [.pan, .zoom]) {
                if fixture == nil {
                    if let line = route.polyline, showsLine {
                        MapPolyline(line)
                            .stroke(PlaceCardInk.ink, style: StrokeStyle(lineWidth: PlaceCardMetric.lineWidth, lineCap: .round, lineJoin: .round, dash: PlaceCardMetric.lineDash))
                    }
                    if showsYou {
                        UserAnnotation()
                    }
                    Annotation(place.name, coordinate: place.coordinate, anchor: .bottom) {
                        PlaceCardPin(photo: place.photo)
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
            .mapControlVisibility(.hidden)
            // The tick only matters for the marks drawn over the sample's map; the live card never counts it.
            .onMapCameraChange(frequency: fixture == nil ? .onEnd : .continuous) { _ in
                if fixture != nil { cameraTick &+= 1 }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                if fixture != nil { mapSize = size }
            }
            .overlay {
                if fixture != nil { marks(proxy) }
            }
        }
        .environment(\.colorScheme, .dark)
        .background(PlaceCardInk.mapWell)
        .frame(height: PlaceCardMetric.mapHeight)
        .clipShape(RoundedRectangle(cornerRadius: PlaceCardMetric.mapRadius, style: .continuous))
        .padding(.horizontal, PlaceCardMetric.side)
        .padding(.top, PlaceCardMetric.mapTop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((showsLine ? PlaceCardText.mapWithYou : PlaceCardText.mapLabel).text(lang) + L03Text.comma(lang) + place.name)
    }

    /// Sample only (`fixture != nil`). `.plc-m svg`: the dotted walking line, the 你 dot at its start, and the pin, at
    /// their map positions (`PlaceCardMarks.layout`).
    private func marks(_ proxy: MapProxy) -> some View {
        let projected = showsLine ? route.lineCoordinates.map { proxy.convert($0, to: .local) } : []
        let layout = PlaceCardMarks.layout(pin: proxy.convert(place.coordinate, to: .local), line: projected, cameraTick: cameraTick, size: mapSize)
        return ZStack(alignment: .topLeading) {
            if layout.line.count > 1 {
                Path { $0.addLines(layout.line) }
                    .stroke(PlaceCardInk.ink, style: StrokeStyle(lineWidth: PlaceCardMetric.lineWidth, lineCap: .round, lineJoin: .round, dash: PlaceCardMetric.lineDash))
            }
            if let me = layout.line.first {
                PlaceCardMe().position(me)
            }
            if let pin = layout.pin {
                PlaceCardPin(photo: place.photo)
                    .fixedSize()
                    .position(x: pin.x, y: pin.y - PlaceCardMetric.pinHeight / 2)
            }
        }
        .frame(width: mapSize.width, height: mapSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func frame(_ phase: PlaceCardRouteModel.Phase) {
        guard case .route = phase, let line = route.polyline else { return }
        let rect = line.boundingMapRect
        let pad = max(rect.size.width, rect.size.height) * 0.35 + 120
        let padded = rect.insetBy(dx: -pad, dy: -pad)
        if reduceMotion {
            camera = .rect(padded)
        } else {
            withAnimation(.easeOut(duration: 0.35)) { camera = .rect(padded) }
        }
    }

    // MARK: 地址 · 集合 · 评分

    @ViewBuilder private var rows: some View {
        let items: [(CheinCopy, String)] = [
            place.address.map { (PlaceCardText.address, $0) },
            place.meeting.map { (PlaceCardText.meet, PlaceCardText.meeting($0, lang, timeZone: place.meetingZone())) },
            rating.map { (PlaceCardText.rating, $0) }
        ].compactMap { $0 }
        if !items.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    if index > 0 { PlaceCardInk.rowLine.frame(height: 1).accessibilityHidden(true) }
                    PlaceCardRow(label: item.0.text(lang), value: item.1, stacked: typeSize.isAccessibilitySize)
                }
            }
            .background(PlaceCardInk.row, in: RoundedRectangle(cornerRadius: PlaceCardMetric.rowsRadius, style: .continuous))
            .padding(.horizontal, PlaceCardMetric.side)
            .padding(.top, PlaceCardMetric.rowsTop)
        }
    }

    // MARK: Actions

    private var shareMessage: String {
        [place.name, place.address].compactMap { $0 }.joined(separator: " · ")
    }

    private func start() async {
        #if os(iOS)
        if let fixture {
            amapInstalled = fixture.amap
        } else if let probe = URL(string: "iosamap://") {
            amapInstalled = UIApplication.shared.canOpenURL(probe)
        }
        #endif
        #if DEBUG
        if let fixture {
            route.fixture(fixture.phase, line: fixture.line)
            return
        }
        #endif
        await route.load(to: place)
    }

    private func openAppleMaps() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        item.name = place.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

/// The saved flag could not be read, so nothing was written.
private struct PlaceCardFavouriteUnread: Error {}

/// The bar holds one line of about twelve Chinese characters between its two buttons; a longer name (or a line under it
/// of more than twenty) would be cut there.
enum PlaceCardTitle {
    static func wraps(_ name: String, _ sub: String?) -> Bool {
        width(name) > 12 || width(sub ?? "") > 20
    }

    /// In Chinese characters: a Latin letter counts for a little more than half.
    private static func width(_ text: String) -> Double {
        text.unicodeScalars.reduce(0) { $0 + ($1.value < 0x2E80 ? 0.55 : 1) }
    }
}

// MARK: - Pieces

private struct PlaceCardButtonLabel: View {
    let symbol: String
    let title: String
    let primary: Bool

    var body: some View {
        VStack(spacing: 2) {
            L03Glyph(symbol, .body)
                .accessibilityHidden(true)
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, minHeight: PlaceCardMetric.buttonHeight)
        .foregroundStyle(primary ? PlaceCardInk.onPrimary : PlaceCardInk.ink)
        .background(primary ? PlaceCardInk.ink : PlaceCardInk.fill,
                    in: RoundedRectangle(cornerRadius: PlaceCardMetric.buttonRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PlaceCardMetric.buttonRadius, style: .continuous))
    }
}

/// Press scale .96 (proto); none with Reduce Motion.
private struct PlaceCardPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(reduceMotion ? nil : CheinMotion.press, value: configuration.isPressed)
    }
}

private struct PlaceCardFact: View {
    let label: String
    let value: String?
    let working: String

    var body: some View {
        VStack(spacing: 0) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(PlaceCardInk.label)
            Group {
                if let value {
                    Text(value)
                } else {
                    Text("00 分钟").redacted(reason: .placeholder)
                }
            }
            .font(.chein(.subhead, weight: .semibold))
            .monospacedDigit()
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value ?? working)
    }
}

private struct PlaceCardRow: View {
    let label: String
    let value: String
    let stacked: Bool

    var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        layout {
            Text(label)
                .font(.chein(.footnote))
                .foregroundStyle(PlaceCardInk.label)
                .layoutPriority(1)
            if !stacked { Spacer(minLength: 0) }
            Text(value)
                .font(.chein(.subhead))
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PlaceCardMetric.rowPadH)
        .padding(.vertical, PlaceCardMetric.rowPadV)
        .accessibilityElement(children: .combine)
    }
}

/// Where the sample's marks stand over the map. `proxy.convert` is only documented as optional, so a missing position
/// is never guessed after the map has moved: the pin stands in the middle (where the camera starts) only before the
/// first camera tick, later there is no pin without a position; the walking line is drawn only when every point has one.
enum PlaceCardMarks {
    static func layout(pin: CGPoint?, line: [CGPoint?], cameraTick: Int, size: CGSize) -> (pin: CGPoint?, line: [CGPoint]) {
        let middle = cameraTick == 0 ? CGPoint(x: size.width / 2, y: size.height / 2) : nil
        let points = line.compactMap { $0 }
        return (pin ?? middle, points.count == line.count ? points : [])
    }
}

/// `.me` in the sample: your position at the start of the line (halo, white ring, black ring, white core).
private struct PlaceCardMe: View {
    var body: some View {
        ZStack {
            Circle().fill(PlaceCardInk.halo).frame(width: 40, height: 40)
            Circle().fill(PlaceCardInk.ink).frame(width: 17, height: 17)
            Circle().fill(PlaceCardInk.onPrimary).frame(width: 13.5, height: 13.5)
            Circle().fill(PlaceCardInk.ink).frame(width: 7.5, height: 7.5)
        }
        .accessibilityHidden(true)
    }
}

/// `.pin2`: the place photo in a white ring with a tail; a grey disc with a pin symbol when there is no photo.
private struct PlaceCardPin: View {
    let photo: URL?

    var body: some View {
        VStack(spacing: -1) {
            ZStack {
                Circle().fill(PlaceCardInk.ink)
                Group {
                    if let photo {
                        AsyncImage(url: photo) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            PlaceCardInk.fill
                        }
                    } else {
                        ZStack {
                            PlaceCardInk.fill
                            CheinPin(style: .footnote).foregroundStyle(PlaceCardInk.ink)
                        }
                    }
                }
                .frame(width: PlaceCardMetric.pin - 2 * PlaceCardMetric.pinRing, height: PlaceCardMetric.pin - 2 * PlaceCardMetric.pinRing)
                .clipShape(Circle())
            }
            .frame(width: PlaceCardMetric.pin, height: PlaceCardMetric.pin)
            PlaceCardPinTail()
                .fill(PlaceCardInk.ink)
                .frame(width: PlaceCardMetric.pinTailWidth, height: PlaceCardMetric.pinTailHeight)
        }
        .accessibilityHidden(true)
    }
}

private struct PlaceCardPinTail: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

// MARK: - Route page (`place-card`) and fixtures

extension PlaceCardSheet {
    /// Previews and CheinHost states only (never in a live sheet).
    struct Fixture {
        var phase: PlaceCardRouteModel.Phase
        var favourite: Bool
        var favourited: Bool
        var amap: Bool
        /// 谁来过 (CheinHost / previews only): the faces the sample shows; nil reads nothing.
        var visitors: PlaceCardVisitors? = nil
        /// The walking line the sample draws (MapKit is not asked in a fixture); empty for none.
        var line: [CLLocationCoordinate2D] = []
    }
}

/// `place-card` as a page id: what `CheinRoute.view("place-card", params:)` gives another lane to put in its sheet.
/// Without a name and coordinate there is no place to show (never a made-up one).
struct PlaceCardRoutePage: View {
    let params: [String: String]
    var state: String = "normal"
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        #if DEBUG
        if params.isEmpty, CheinData.samplesAllowed, let sample = PlaceCardSamples.state(state) {
            PlaceCardSheet(place: sample.place, fixture: sample.fixture)
        } else {
            live
        }
        #else
        live
        #endif
    }

    @ViewBuilder private var live: some View {
        if let place = PlaceCardPlace(params: params) {
            PlaceCardSheet(place: place)
        } else {
            // Native behaviour 2: the lane's missing state, the card's own Close, and a sheet as tall as its content.
            L03StateBox(symbol: "mappin", title: PlaceCardText.missing.text(lang))
                .padding(.vertical, CheinSpace.sectionTop)
                .frame(maxWidth: .infinity)
                .cheinSheetBody()
                .background(PlaceCardInk.sheet.ignoresSafeArea())
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: {
                            Label(PlaceCardText.close.text(lang), systemImage: "xmark")
                                .labelStyle(.iconOnly)
                                .fontWeight(.semibold)
                        }
                        .accessibilityLabel(PlaceCardText.close.text(lang))
                    }
                }
                .cheinPresentation(.medium)
        }
    }
}

/// `place-card` as a host page: the card in its system sheet over the ground, as another lane shows it. Closing the
/// sheet goes back.
struct PlaceCardHostPage: View {
    let state: String
    let params: [String: String]
    @Environment(\.cheinLocalBack) private var localBack
    @State private var shown = true

    var body: some View {
        CheinColor.ground
            .ignoresSafeArea()
            .sheet(isPresented: $shown, onDismiss: { localBack?() }) {
                CheinNavigationRoot { PlaceCardRoutePage(params: params, state: state) }
                    .cheinOwnsNavigation()
            }
    }
}

#if DEBUG
/// The A3 phone's place, for previews and CheinHost states. Sample content, Debug only.
enum PlaceCardSamples {
    static let place = PlaceCardPlace(
        name: "永嘉路红砖街角", subtitle: "集合点 · 上海徐汇", latitude: 31.2095, longitude: 121.4553,
        address: "永嘉路与陕西南路路口", phone: "021-6433 0000", opening: "全天", photo: nil,
        meeting: PlaceCardPlace.date("2026-12-27T06:00:00Z"), poiID: 3, favourited: false
    )

    /// The A3 walking line: from you, west-south-west of the corner, along the street to the pin (about 290 m).
    static let line: [CLLocationCoordinate2D] = [
        (31.20830, 121.45265), (31.20857, 121.45330), (31.20880, 121.45385), (31.20912, 121.45468), (31.20950, 121.45530)
    ].map { CLLocationCoordinate2D(latitude: $0.0, longitude: $0.1) }

    static func state(_ state: String) -> (place: PlaceCardPlace, fixture: PlaceCardSheet.Fixture)? {
        let route = PlaceCardRouteModel.Phase.route(seconds: 240, meters: 290)
        switch state {
        case "normal":
            return (place, .init(phase: route, favourite: true, favourited: false, amap: true, visitors: PlaceCardVisitorsSamples.twelve, line: line))
        case "no-visitors": return (place, .init(phase: route, favourite: true, favourited: false, amap: true, line: line))
        case "loading": return (place, .init(phase: .loading, favourite: true, favourited: false, amap: true))
        case "no-location", "offline", "error":
            return (place, .init(phase: .pinOnly, favourite: true, favourited: false, amap: true))
        case "no-amap": return (place, .init(phase: route, favourite: true, favourited: false, amap: false, line: line))
        case "favourited": return (place, .init(phase: route, favourite: true, favourited: true, amap: true, line: line))
        case "signed-out": return (place, .init(phase: route, favourite: false, favourited: false, amap: true, line: line))
        case "minimal":
            let bare = PlaceCardPlace(name: place.name, latitude: place.latitude, longitude: place.longitude, address: place.address)
            return (bare, .init(phase: .pinOnly, favourite: false, favourited: false, amap: true))
        default: return nil
        }
    }
}

#Preview("地点卡") {
    Color.black.sheet(isPresented: .constant(true)) {
        CheinNavigationRoot { PlaceCardRoutePage(params: [:], state: "normal") }.cheinOwnsNavigation()
    }
}

#Preview("地点卡 · 只有地址") {
    Color.black.sheet(isPresented: .constant(true)) {
        CheinNavigationRoot { PlaceCardRoutePage(params: [:], state: "minimal") }.cheinOwnsNavigation()
    }
}

#Preview("地点卡 · 计算中") {
    Color.black.sheet(isPresented: .constant(true)) {
        CheinNavigationRoot { PlaceCardRoutePage(params: [:], state: "loading") }.cheinOwnsNavigation()
    }
}
#endif
