import SwiftUI
import MapKit

// 圣诞寻树 city → route picker (prototype `xmasCities` / `xmasCity`, owner rules: flat top-down map, buttons not
// swipes, popup height follows content). Every route is its own colour with a thick dark outline; the start of each
// route carries its letter; the trees of the picked route are numbered in walking order. A tap on a line, a start
// letter, a tree or a list row picks the route: the map zooms to it and the floating card turns into the route's
// details with 返回 / 选择这条路线 (→ the route's own topic detail, where it is bought for ¥9.9 and played).

/// The cities of the catalogue. Picking one opens its route map.
struct XmasCityListView: View {
    let catalog: XmasHuntCatalog
    var cardCount: Int = 0
    var onMyCards: (() -> Void)?
    let onCity: (XmasCity) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            Section {
                ForEach(catalog.localized(for: locale).cities) { city in
                    Button { onCity(city) } label: {
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(verbatim: city.name).cyText(.cardTitle)
                            if let blurb = city.blurb, !blurb.isEmpty {
                                Text(verbatim: blurb).cyText(.meta).foregroundStyle(.secondary)
                            }
                            Text("xmasHunt.city.counts \(city.routes.count) \(city.trees.count)")
                                .cyText(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("xmasHunt.city." + city.id)
                }
            } footer: {
                Text("xmasHunt.city.footer")
            }
            if let onMyCards {
                Section {
                    Button(action: onMyCards) {
                        LabeledContent { Text("xmasHunt.cards.count \(cardCount)") } label: { Text("xmasHunt.cards.mine") }
                    }
                    .accessibilityIdentifier("xmasHunt.city.myCards")
                }
            }
        }
        .cyPageTitle("xmasHunt.title")
    }
}

/// One city's route map with the route list / route detail card over it.
struct PlayXmasRoutePicker: View {
    /// The city as stored (Chinese with its `en` overlays); `city` is it in the app's language.
    private let source: XmasCity
    /// Opens the route's topic detail. Nil (or a route without a topic yet) disables 选择这条路线.
    var topicDestination: ((Int) -> AnyView)?
    /// Called when 选择这条路线 opens the topic (the 继续 row remembers it).
    var onChoose: ((XmasRoute) -> Void)? = nil

    init(city: XmasCity, topicDestination: ((Int) -> AnyView)? = nil, onChoose: ((XmasRoute) -> Void)? = nil) {
        self.source = city
        self.topicDestination = topicDestination
        self.onChoose = onChoose
    }

    @State private var selected: Int?
    @State private var camera: MapCameraPosition = .automatic
    @State private var openTopic: Int?
    @State private var tappedTree: XmasTree?
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale
    private var city: XmasCity { source.localized(for: locale) }

    var body: some View {
        ZStack(alignment: .bottom) {
            map
                .ignoresSafeArea(edges: .top)
            card
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x3)
        }
        .cyPageTitle("xmasHunt.city.title \(city.name)")
        .cyThemePlay(CYThemeLook(style: .stardust, palette: .xmas))
        .onAppear { camera = .rect(Self.rect(city.routes.flatMap { $0.line(in: city) })) }
        .cyFeedback(.select, trigger: selected)
        .navigationDestination(item: $openTopic) { id in
            (topicDestination?(id) ?? AnyView(EmptyView()))
                // The topic paints its own look (its server look_json); the picker's 圣诞 look must not carry over.
                .environment(\.cyThemeLook, nil)
                .environment(\.cyInThemePlay, false)
        }
    }

    // MARK: Map

    private var map: some View {
        MapReader { proxy in
            Map(position: $camera, interactionModes: [.zoom]) {
                ForEach(Array(city.routes.enumerated()), id: \.element.id) { index, route in
                    let line = route.line(in: city)
                    let dim = selected != nil && selected != index
                    // Thick outline first, the route colour on top (owner: each route its own colour, thick outline).
                    MapPolyline(coordinates: line)
                        .stroke(CYXmasTone.night.swiftUIColor.opacity(dim ? 0.25 : 0.9),
                                style: StrokeStyle(lineWidth: selected == index ? 11 : 9, lineCap: .round, lineJoin: .round))
                    MapPolyline(coordinates: line)
                        .stroke(CYXmasTone.route(index).opacity(dim ? 0.3 : 1),
                                style: StrokeStyle(lineWidth: selected == index ? 6 : 4.5, lineCap: .round, lineJoin: .round))
                    Annotation(route.name, coordinate: CLLocationCoordinate2D(latitude: route.start.lat, longitude: route.start.lng)) {
                        Button { pick(index) } label: {
                            Text(verbatim: XmasRouteStyle.letter(at: index))
                                .cyText(.label, weight: .heavy)
                                .foregroundStyle(CYXmasTone.night.swiftUIColor)
                                .frame(width: 30, height: 30)
                                .background(CYXmasTone.route(index), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .frame(minWidth: 44, minHeight: 44)
                        .opacity(dim ? 0.4 : 1)
                        .accessibilityLabel(Text("xmasHunt.route.a11y \(XmasRouteStyle.letter(at: index)) \(route.name)"))
                    }
                    .annotationTitles(.hidden)
                }
                ForEach(markers) { marker in
                    Annotation(marker.tree.shortName, coordinate: marker.tree.coordinate) {
                        Button { tapTree(marker.tree) } label: { treeMark(marker) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: marker.tree.name))
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .onTapGesture { point in
                if let index = Self.nearestRoute(to: point, routes: city.routes.map { $0.line(in: city) }, slop: 16,
                                                 project: { proxy.convert($0, to: .local) }) {
                    pick(index)
                }
            }
        }
        .accessibilityIdentifier("xmasHunt.map")
    }

    private struct Marker: Identifiable {
        let tree: XmasTree
        /// 1-based place on the picked route; nil when no route is picked or the tree is not on it.
        let number: Int?
        let dim: Bool
        var id: String { tree.id }
    }

    private var markers: [Marker] {
        guard let selected, city.routes.indices.contains(selected) else {
            return city.trees.map { Marker(tree: $0, number: nil, dim: false) }
        }
        let stops = city.routes[selected].stops
        return city.trees.map { tree in
            let place = stops.firstIndex(of: tree.id)
            return Marker(tree: tree, number: place.map { $0 + 1 }, dim: place == nil)
        }
    }

    @ViewBuilder private func treeMark(_ marker: Marker) -> some View {
        ZStack {
            Circle().fill(CYXmasTone.ivory.swiftUIColor)
                .frame(width: marker.number == nil ? 14 : 24, height: marker.number == nil ? 14 : 24)
            if let number = marker.number {
                Text(verbatim: String(number))
                    .cyText(.micro, weight: .heavy, monospacedDigit: true)
                    .foregroundStyle(CYXmasTone.navy.swiftUIColor)
            } else {
                Image(systemName: "tree.fill").cyText(.micro, weight: .bold)
                    .foregroundStyle(CYXmasTone.navy.swiftUIColor)
            }
        }
        .frame(minWidth: 44, minHeight: 44)
        .opacity(marker.dim ? 0.3 : 1)
    }

    // MARK: Card

    private var card: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let selected, city.routes.indices.contains(selected) {
                routeDetail(city.routes[selected], index: selected)
                    .transition(.opacity)
            } else {
                routeList.transition(.opacity)
            }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyPopSurface(.modal)
        // Owner rule: the card's height follows its content live (soft spring); Reduce Motion cross-fades.
        .animation(reduceMotion ? CYMotion.fade : CYMotion.springSoft, value: selected)
    }

    private var routeList: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let blurb = city.blurb, !blurb.isEmpty {
                Text(verbatim: blurb).cyText(.bodyMedium)
            }
            if let best = city.bestTime, !best.isEmpty {
                Text(verbatim: best).cyText(.meta).foregroundStyle(CYDSSurface(look: CYThemeLook(style: .stardust, palette: .xmas)).text2)
            }
            ScrollView {
                VStack(spacing: CYDS.Space.x2) {
                    ForEach(Array(city.routes.enumerated()), id: \.element.id) { index, route in
                        Button { pick(index) } label: { routeRow(route, index: index) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("xmasHunt.route." + route.id)
                    }
                }
            }
            .frame(maxHeight: 260)
            Text("xmasHunt.city.hint").cyText(.caption).foregroundStyle(.secondary)
        }
    }

    private func routeRow(_ route: XmasRoute, index: Int) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Text(verbatim: XmasRouteStyle.letter(at: index))
                .cyText(.label, weight: .heavy)
                .foregroundStyle(CYXmasTone.night.swiftUIColor)
                .frame(width: 28, height: 28)
                .background(CYXmasTone.route(index), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: route.name).cyText(.bodyMedium).multilineTextAlignment(.leading)
                Text(verbatim: summary(route)).cyText(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, CYDS.Space.x1)
        .contentShape(Rectangle())
    }

    private func summary(_ route: XmasRoute) -> String {
        XmasRouteStyle.summary(city: city, route: route, locale: locale)
    }

    private func routeDetail(_ route: XmasRoute, index: Int) -> some View {
        let trees = city.trees(of: route)
        let hints = XmasRouteFacts.restHints(city: city, route: route)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            routeRow(route, index: index).accessibilityAddTraits(.isHeader)
            Text("xmasHunt.route.from \(route.start.name)").cyText(.meta)
            if let how = route.start.how, !how.isEmpty { Text(verbatim: how).cyText(.caption).foregroundStyle(.secondary) }
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(Array(trees.enumerated()), id: \.element.id) { number, tree in
                        if let hint = hints.first(where: { $0.toTreeID == tree.id }) {
                            restHint(hint)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                            Text(verbatim: String(number + 1)).cyText(.caption, weight: .bold, monospacedDigit: true)
                                .frame(width: 20, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: tree.shortName).cyText(.body)
                                if tree.free == false {
                                    Text("xmasHunt.tree.paid \(tree.fee ?? "")").cyText(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 220)
            HStack(spacing: CYDS.Space.x3) {
                Button { back() } label: { Text("xmasHunt.route.back") }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("xmasHunt.route.back")
                Button { if let id = route.topicId { onChoose?(route); openTopic = id } } label: { Text("xmasHunt.route.choose") }
                    .buttonStyle(.cy(.primary))
                    .disabled(route.topicId == nil || topicDestination == nil)
                    .accessibilityIdentifier("xmasHunt.route.choose")
            }
            if route.topicId == nil {
                Text("xmasHunt.route.notOnSale").cyText(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// 「坐一下再走」 before a long stretch.
    private func restHint(_ hint: XmasRestHint) -> some View {
        Label {
            if let place = hint.restAt {
                Text("xmasHunt.rest.at \(place) \(hint.meters)")
            } else {
                Text("xmasHunt.rest.generic \(hint.meters)")
            }
        } icon: { Image(systemName: "chair.lounge") }
        .cyText(.caption)
        .accessibilityIdentifier("xmasHunt.rest." + hint.toTreeID)
    }

    // MARK: Actions

    private func pick(_ index: Int) {
        guard city.routes.indices.contains(index) else { return }
        selected = index
        let rect = Self.rect(city.routes[index].line(in: city))
        if reduceMotion { camera = .rect(rect) } else { withAnimation(CYMotion.springSoft) { camera = .rect(rect) } }
    }

    private func back() {
        selected = nil
        let rect = Self.rect(city.routes.flatMap { $0.line(in: city) })
        if reduceMotion { camera = .rect(rect) } else { withAnimation(CYMotion.springSoft) { camera = .rect(rect) } }
    }

    private func tapTree(_ tree: XmasTree) {
        if let selected, city.routes[selected].stops.contains(tree.id) { return }
        if let index = city.routes.firstIndex(where: { $0.stops.contains(tree.id) }) { pick(index) }
    }

    // MARK: Geometry

    /// The map rect around the points, padded so the card does not cover the lower half of the route.
    static func rect(_ points: [CLLocationCoordinate2D]) -> MKMapRect {
        guard !points.isEmpty else { return .world }
        var rect = MKMapRect.null
        for point in points {
            let p = MKMapPoint(point)
            rect = rect.union(MKMapRect(x: p.x, y: p.y, width: 0, height: 0))
        }
        let padX = max(rect.width * 0.25, 400), padTop = max(rect.height * 0.2, 400), padBottom = max(rect.height * 1.1, 1200)
        return MKMapRect(x: rect.minX - padX, y: rect.minY - padTop, width: rect.width + padX * 2, height: rect.height + padTop + padBottom)
    }

    /// The route whose line passes within `slop` points of the tap, nearest first.
    static func nearestRoute(to tap: CGPoint, routes: [[CLLocationCoordinate2D]], slop: CGFloat,
                             project: (CLLocationCoordinate2D) -> CGPoint?) -> Int? {
        var best: (Int, CGFloat)?
        for (index, line) in routes.enumerated() {
            let points = line.compactMap(project)
            guard points.count > 1 else { continue }
            for k in 1..<points.count {
                let d = distance(tap, points[k - 1], points[k])
                if d <= slop, d < (best?.1 ?? .greatestFiniteMagnitude) { best = (index, d) }
            }
        }
        return best?.0
    }

    static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let length = dx * dx + dy * dy
        guard length > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / length))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }
}
