import SwiftUI
import MapKit
import CheinDesign
import CheinAssets
import CheinRoute

struct L18MapDraft {
    @Binding var chapters: [TopicEditorScreen.Chapter]
    @Binding var selection: Int
    let title: @MainActor (TopicEditorScreen.Chapter, Int) -> CheinCopy
    let copy: @MainActor (String) -> CheinCopy
    /// The route's own name, as the editor has it when the map opens.
    let name: CheinCopy
}

private enum L18MapDraftKey: EnvironmentKey {
    static var defaultValue: L18MapDraft? { nil }
}

extension EnvironmentValues {
    var l18MapDraft: L18MapDraft? {
        get { self[L18MapDraftKey.self] }
        set { self[L18MapDraftKey.self] = newValue }
    }
}

/// 地图 (proto r2 `publish-map`, zzz-r2-1219f-b.js): the dark map full bleed, the route as a coral dotted line, each stop
/// a numbered 朱印 seal with its name under it, and one glass card at the bottom that names the route (N 章 · M 站).
/// No title, no search, no FAB and no save / next bar. With live data the map is MapKit at the places' coordinates and
/// seals only select; on the review host's picture they still follow the finger (lift 1.3×) and a drop says "已移动节点位置".
/// The editor supplies the current chapters. A standalone map starts empty.
struct PublishMapScreen: View {
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @State private var live: String
    @State private var toast: CheinCopy?
    @State private var toastSeq = 0
    @Environment(\.l18MapDraft) private var draft
    @State private var nodes: [MapStop] = []
    @State private var chapters: [CheinCopy] = []
    @State private var opened: String?
    @State private var dragging: String?
    @State private var dragMoved = false
    @State private var liftTick = 0
    @State private var dropTick = 0
    @State private var pickTick = 0

    struct MapStop: Identifiable, Equatable {
        var id: String
        var name: CheinCopy
        var chapter: CheinCopy
        var place: CheinCopy
        var game: CheinCopy
        var x: CGFloat
        var y: CGFloat
        /// The picked place of the stop (live map); nil when no place was picked.
        var latitude: Double? = nil
        var longitude: Double? = nil
    }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private func loadRoute() {
        #if DEBUG
        if state == "live", draft == nil {
            // `publish-map@live`: the editor's route as a live author has it, each stop at its picked place.
            var route = TopicEditorScreen.Chapter.route
            for ci in route.indices {
                for ni in route[ci].nodes.indices {
                    let point = L18PublishLiveSample.places[route[ci].nodes[ni].name]
                    route[ci].nodes[ni].latitude = point?.latitude
                    route[ci].nodes[ni].longitude = point?.longitude
                }
            }
            let copy: @MainActor (String) -> CheinCopy = { CheinCopy(zh: $0, en: TopicEditorScreen.english[$0] ?? $0) }
            _ = build(route, title: { chapter, _ in copy(chapter.title) }, copy: copy)
            return
        }
        #endif
        guard let draft else {
            // CheinHost catalogue without a live source: the prototype's pj1 route (城市线索路线, 3 章 · 6 站), as the
            // reference renders `publish-map`. The live app opens the map only from the editor, which supplies a draft.
            if CheinData.resolve(L18PublishData.self) == nil {
                let route = TopicEditorScreen.Chapter.route
                let copy: @MainActor (String) -> CheinCopy = { CheinCopy(zh: $0, en: TopicEditorScreen.english[$0] ?? $0) }
                _ = build(route, title: { chapter, _ in copy(chapter.title) }, copy: copy)
            } else {
                nodes = []
                chapters = []
            }
            return
        }
        let route = build(draft.chapters, title: draft.title, copy: draft.copy)
        if let kept = Self.routeToKeep(route, editor: draft.chapters, liveMap: liveMap) { draft.chapters = kept }
    }

    /// The route the editor takes back once the map has set every stop's point; nil when it keeps its own. The live
    /// map draws the places' coordinates, so its points stay out of the editor's form: written back, a route nobody
    /// changed would read as changed (未保存, and 取消 asks to discard).
    static func routeToKeep(_ route: [TopicEditorScreen.Chapter], editor: [TopicEditorScreen.Chapter], liveMap: Bool) -> [TopicEditorScreen.Chapter]? {
        guard !liveMap, route != editor else { return nil }
        return route
    }

    /// Fills `chapters` / `nodes` from a route and returns it with every stop's map point set.
    private func build(
        _ source: [TopicEditorScreen.Chapter],
        title: @MainActor (TopicEditorScreen.Chapter, Int) -> CheinCopy,
        copy: @MainActor (String) -> CheinCopy
    ) -> [TopicEditorScreen.Chapter] {
        var route = source
        let span = CGFloat(max(1, route.reduce(0) { $0 + $1.nodes.count } - 1))
        chapters = route.indices.map { title(route[$0], $0) }
        nodes = []
        for ci in route.indices {
            for ni in route[ci].nodes.indices {
                let stop = route[ci].nodes[ni]
                let point = stop.mapPoint ?? Self.position(stop.name, nodes.count, span)
                route[ci].nodes[ni].mapPoint = point
                let placed: Bool = L18TopicPlaces.usable(latitude: stop.latitude, longitude: stop.longitude)
                nodes.append(MapStop(id: stop.id,
                    name: stop.name == "新节点" ? CheinCopy(zh: "新节点", en: "New stop") : copy(stop.name),
                    chapter: chapters[ci],
                    place: stop.addr.isEmpty ? CheinCopy(zh: "还没选地点", en: "No place picked yet") : copy(stop.addr),
                    game: copy(stop.game.isEmpty ? "细节观察" : stop.game), x: point.x, y: point.y,
                    latitude: placed ? stop.latitude : nil, longitude: placed ? stop.longitude : nil))
            }
        }
        return route
    }

    /// `empty` renders no pins even though the draft still holds its chapters (proto: `state === 'empty' ? [] : mapNodes(S)`).
    private var shown: [MapStop] { live == "empty" ? [] : nodes }

    /// The editor's route with live data: a real map (MapKit) at the places' coordinates. The review host keeps the
    /// prototype's picture.
    private var liveMap: Bool { (draft != nil || state == "live") && CheinData.resolve(L18PublishData.self) != nil }

    /// Stops of the live map that have a picked place, with their number on the whole route.
    private var placed: [(number: Int, stop: MapStop, coordinate: CLLocationCoordinate2D)] {
        var out: [(number: Int, stop: MapStop, coordinate: CLLocationCoordinate2D)] = []
        for (offset, stop) in shown.enumerated() {
            guard let latitude = stop.latitude, let longitude = stop.longitude else { continue }
            out.append((number: offset + 1, stop: stop, coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        }
        return out
    }

    /// Live map: stops still without a place (not drawn).
    private var unplacedCount: Int { liveMap ? shown.count - placed.count : 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if !liveMap {
                    route(in: geo.size)
                        .allowsHitTesting(false)
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, stop in
                        pin(index: index, stop: stop, size: geo.size)
                    }
                }
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    card
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.bottom, CheinSpace.titleToContent + 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                nav
            }
            .coordinateSpace(name: "l18map")
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        // The map runs full bleed under the status bar and the clear nav (the pin layer stays clipped to the safe area).
        .background {
            if liveMap {
                liveRouteMap.ignoresSafeArea()
            } else {
                L18MapBackdrop().ignoresSafeArea()
            }
        }
        #if os(iOS)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .overlay(alignment: .bottom) { toastView }
        .animation(CheinMotion.pop, value: toastSeq)
        .l18SwipeGuard(dragging == nil)
        .cheinHaptic(.medium, trigger: liftTick)
        .cheinHaptic(.light, trigger: dropTick)
        .cheinHaptic(.selection, trigger: pickTick)
        .onAppear { loadRoute() }
        .onChange(of: state) { _, next in
            live = next
            loadRoute()
            dragging = nil
        }
        .task(id: toastSeq) {
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.glass) { toast = nil }
        }
        .accessibilityIdentifier(opened ?? "publish-map")
    }

    // MARK: nav (clear glass back only)

    @ViewBuilder
    private var nav: some View {
        // Prototype `nav: { clear: true, title: '' }`: only the back, over the map.
        if !hasSystemBack {
            L18MapGlassButton(system: "chevron.left", label: L18Copy.back, haptic: .selection) { goBack() }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    // MARK: route + pins

    private func route(in size: CGSize) -> some View {
        Path { path in
            guard shown.count > 1, let first = shown.first else { return }
            path.move(to: CGPoint(x: size.width * first.x, y: size.height * first.y))
            for stop in shown.dropFirst() {
                path.addLine(to: CGPoint(x: size.width * stop.x, y: size.height * stop.y))
            }
        }
        // Prototype `.tb-route path`: coral, 3 pt, dash 2 · 7, round caps, 90 %.
        .stroke(CheinColor.accent.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [2, 7]))
    }

    /// Prototype `.tb-pin`: a 30 pt seal (tilted -5°, 3°, -2°, 6° in turn) with a 4 pt drop shadow, and the stop's
    /// name under it (12 pt semibold, text shadow).
    private func pin(index: Int, stop: MapStop, size: CGSize) -> some View {
        let lifted = dragging == stop.id && dragMoved
        let tilt: [Double] = [-5, 3, -2, 6]
        let name = stop.name.zh.isEmpty ? CheinCopy(zh: "未命名节点", en: "Untitled stop") : stop.name
        return CheinPaperSeal("\(index + 1)", size: 30, angle: tilt[index % tilt.count])
            .shadow(color: Color.black.opacity(0.45), radius: 6, y: 4)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .overlay(alignment: .top) {
                Text(name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .shadow(color: Color.black, radius: 1.5, y: 1)
                    .lineLimit(1)
                    .fixedSize()
                    .offset(y: CheinHit.minimum - 3)
                    .allowsHitTesting(false)
            }
            .scaleEffect(lifted ? 1.3 : 1)
            .animation(lifted ? nil : CheinMotion.pop, value: lifted)
            .contentShape(Rectangle())
            .gesture(drag(stopID: stop.id, index: index, in: size))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(lang == .en
                ? "Stop \(index + 1) \(name.en), drag to move"
                : "第 \(index + 1) 站 \(name.zh)，拖动可移动"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { select(index) }
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            .position(x: size.width * stop.x, y: size.height * stop.y)
            .zIndex(lifted ? 2 : 0)
    }

    /// Live: dark grey MapKit map, the dotted route in the order of the stops, one seal per placed stop at its
    /// coordinate, the camera fitted to all of them (`.automatic`). Seals don't move by hand; a tap selects.
    private var liveRouteMap: some View {
        let points: [(number: Int, stop: MapStop, coordinate: CLLocationCoordinate2D)] = placed
        let above: [Bool] = Self.namesAbove(points.map { $0.coordinate })
        return Map(initialPosition: .automatic, interactionModes: [.pan, .zoom]) {
            if points.count > 1 {
                MapPolyline(coordinates: points.map { $0.coordinate })
                    .stroke(CheinColor.accent.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [2, 7]))
            }
            ForEach(Array(points.enumerated()), id: \.element.stop.id) { offset, point in
                Annotation(coordinate: point.coordinate, anchor: .center) {
                    livePin(number: point.number, stop: point.stop, nameAbove: above[offset])
                } label: {
                    Text(livePinName(point.stop).text(lang))
                }
                // The system's titles leave out names near each other; the seal draws its own.
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .saturation(0) // the author look is black, white and grey only
        .environment(\.colorScheme, .dark)
    }

    private func livePinName(_ stop: MapStop) -> CheinCopy {
        stop.name.zh.isEmpty ? CheinCopy(zh: "未命名节点", en: "Untitled stop") : stop.name
    }

    /// Two close stops write their names on opposite sides: a stop's name goes above its seal when its nearest stop lies
    /// south of it, else below.
    static func namesAbove(_ points: [CLLocationCoordinate2D]) -> [Bool] {
        points.indices.map { index in
            let here = points[index]
            func distance(_ other: CLLocationCoordinate2D) -> Double {
                hypot(other.latitude - here.latitude, (other.longitude - here.longitude) * cos(here.latitude * .pi / 180))
            }
            guard let nearest = points.indices.filter({ $0 != index }).min(by: { distance(points[$0]) < distance(points[$1]) }) else { return false }
            let other = points[nearest]
            return other.latitude == here.latitude ? index < nearest : other.latitude < here.latitude
        }
    }

    private func livePin(number: Int, stop: MapStop, nameAbove: Bool) -> some View {
        let tilt: [Double] = [-5, 3, -2, 6]
        let name: CheinCopy = livePinName(stop)
        return Button { select(number - 1) } label: {
            CheinPaperSeal("\(number)", size: 30, angle: tilt[(number - 1) % tilt.count])
                .shadow(color: Color.black.opacity(0.45), radius: 6, y: 4)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
                .overlay(alignment: nameAbove ? .bottom : .top) {
                    // The dark plate keeps the name readable where the route runs through it.
                    Text(name.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, CheinRadius.xs / 2)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .offset(y: nameAbove ? 3 - CheinHit.minimum : CheinHit.minimum - 3)
                        .allowsHitTesting(false)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(lang == .en ? "Stop \(number) \(name.en)" : "第 \(number) 站 \(name.zh)"))
    }

    /// pointerdown captures the pin; any movement moves it (no threshold), pointerup saves or selects.
    private func drag(stopID: String, index: Int, in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("l18map"))
            .onChanged { value in
                if dragging != stopID {
                    dragging = stopID
                    dragMoved = false
                }
                let distance = hypot(value.translation.width, value.translation.height)
                guard distance > 2 || dragMoved else { return }
                if !dragMoved {
                    dragMoved = true
                    liftTick += 1
                }
                guard let at = nodes.firstIndex(where: { $0.id == stopID }), size.width > 0, size.height > 0 else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    nodes[at].x = min(max(value.location.x / size.width, 0.04), 0.96)
                    nodes[at].y = min(max(value.location.y / size.height, 0.10), 0.78)
                }
            }
            .onEnded { _ in
                let moved = dragMoved
                dragging = nil
                dragMoved = false
                if moved {
                    if let draft, let pin = nodes.first(where: { $0.id == stopID }) {
                        for ci in draft.chapters.indices {
                            if let ni = draft.chapters[ci].nodes.firstIndex(where: { $0.id == stopID }) {
                                draft.chapters[ci].nodes[ni].mapPoint = CGPoint(x: pin.x, y: pin.y)
                                break
                            }
                        }
                    }
                    dropTick += 1
                    // The pin's point is not part of what the route sends: with live data nothing claims it was kept.
                    if CheinData.resolve(L18PublishData.self) == nil {
                        report(CheinCopy(zh: "已移动节点位置", en: "Stop moved"))
                    }
                } else {
                    select(index)
                }
            }
    }

    /// Prototype pin tap: a toast that names the stop (第 N 站 · name).
    private func select(_ index: Int) {
        guard shown.indices.contains(index) else { return }
        pickTick += 1
        // Live: nothing in the editor reads the selection; written, it too would mark the route as changed.
        if let draft, !liveMap { draft.selection = index }
        let name = shown[index].name
        report(CheinCopy(zh: "第 \(index + 1) 站 · \(name.zh)", en: "Stop \(index + 1) · \(name.en)"))
    }

    // MARK: card

    /// Prototype `.tb-mcard`: 12 pt from the sides, 28 pt corners, warm card at 86 % over a blur, hairline edge.
    private var card: some View {
        VStack(spacing: 0) {
            if shown.isEmpty {
                // Prototype R.empty(pin, 还没有站点, 回到章节添加) in `.tb-mcard .r2-cuv` (28 / 24 / 24).
                L18Cuv(
                    icon: "mappin",
                    title: CheinCopy(zh: "还没有站点", en: "No stops yet"),
                    button: CheinCopy(zh: "回到章节添加", en: "Add stops"),
                    insets: EdgeInsets(top: 28, leading: 24, bottom: 24, trailing: 24)
                ) { goBack() }
            } else {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s - 2))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        // The editor's route name; the sample route's name only without a draft (CheinHost catalogue).
                        L18Label(copy: draft?.name ?? CheinCopy(zh: "城市线索路线", en: "City clue route"), style: .body, weight: .semibold)
                        L18Label(
                            copy: unplacedCount > 0
                                ? CheinCopy(zh: "\(chapters.count) 章 · \(shown.count) 站 · \(unplacedCount) 站未选地点",
                                            en: "\(cheinCount(chapters.count, "chapter", "chapters")) · \(cheinCount(shown.count, "stop", "stops")) · \(unplacedCount) without a place")
                                : CheinCopy(zh: "\(chapters.count) 章 · \(shown.count) 站", en: "\(cheinCount(chapters.count, "chapter", "chapters")) · \(cheinCount(shown.count, "stop", "stops"))"),
                            style: .subhead,
                            color: CheinColor.textSecondary
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight + 10)
                .accessibilityElement(children: .combine)
                if live == "no-permission" {
                    Rectangle()
                        .fill(CheinColor.separator)
                        .frame(height: 0.5)
                        .accessibilityHidden(true)
                    locationRow
                }
            }
        }
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .background(CheinColor.surface.opacity(0.86), in: CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.separator, lineWidth: 0.5))
        .animation(CheinMotion.pop, value: live)
    }

    /// Prototype no-permission row: warn dot + 定位未开启, 地图停在市中心, then the accent 开启.
    private var locationRow: some View {
        HStack(spacing: CheinRadius.xs + 2) {
            Circle()
                .fill(CheinColor.warning)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            L18Label(copy: CheinCopy(zh: "定位未开启", en: "Location off"), style: .subhead, weight: .semibold)
            L18Label(copy: CheinCopy(zh: "地图停在市中心", en: "Showing the city center"), style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                pickTick += 1
                withAnimation(CheinMotion.pop) { live = "normal" }
                report(CheinCopy(zh: "已打开定位设置", en: "Opening location settings"))
            } label: {
                L18Label(copy: CheinCopy(zh: "开启", en: "Turn on"), style: .subhead, weight: .medium, color: CheinColor.accent)
                    .padding(.leading, CheinRadius.xs + 2)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.fieldHeight - 2)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            L18Toast(copy: toast)
                .padding(.bottom, CheinSpace.rowHeight * 2)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(toastSeq)
                .allowsHitTesting(false)
        }
    }

    /// `data-back`: pops to the editor, which shows the moved and added stops. Leaving never toasts.
    private func goBack() {
        opened = CheinLink.to("publish-topic")
        l18Leave(popAction, dismiss)
    }

    private func report(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    private static func position(_ name: String, _ i: Int, _ span: CGFloat) -> CGPoint {
        let h = (Int(name.utf16.first ?? 0) * 37 + i * 53) % 9
        return CGPoint(x: CGFloat((i % 2 == 1 ? 68 : 30) + h - 4) / 100, y: (22 + CGFloat(i) / span * 50) / 100)
    }
}

/// `.tb-mapimg`: `assets/gameplay/map-9914601-dark.jpg`, cover-cropped, warmed and dimmed (`sepia(.25) saturate(.8)
/// brightness(.9)`) under a 10 % ground wash (`.tb-map::after`).
private struct L18MapBackdrop: View {
    var body: some View {
        ZStack {
            CheinColor.ground
            CheinPicture("gameplay/map-9914601-dark.jpg")
                .saturation(0.8)
                .brightness(-0.05)
            CheinColor.ground.opacity(0.1)
        }
        .accessibilityHidden(true)
    }
}

/// The prototype's clear nav glass buttons (`nav: { clear: true }`).
private struct L18MapGlassButton: View {
    @Environment(\.cheinLang) private var lang
    var system: String
    var label: CheinCopy
    var haptic: CheinHaptic
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L18PressStyle(scale: 0.88))
        .accessibilityLabel(label.text(lang))
        .cheinHaptic(haptic, trigger: taps)
    }
}

#Preview("publish-map") {
    PublishMapScreen(state: "normal")
}
