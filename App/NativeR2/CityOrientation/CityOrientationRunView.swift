import SwiftUI
import MapKit
import UIKit

/// Plain distance text for the run: "120 m", "1.2 km", or an em dash when unknown.
enum CityOrientationFormat {
    /// P29: the distance in the in-app locale (米 / 公里 in Chinese, m / km or ft / mi in English by region); unknown is a dash.
    static func distance(_ meters: Double?, locale: Locale = .current) -> String {
        guard let meters, meters.isFinite, meters >= 0 else { return "—" }
        return Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road).locale(locale))
    }
}

private struct CityOrientationTeamsSinkKey: EnvironmentKey {
    static let defaultValue: (([TeamTrailTeam]) -> Void)? = nil
}

extension EnvironmentValues {
    /// The live run map listens to the teammates the existing `TeamTrailSection` already polls (teammates only).
    /// No second poller: the map only mirrors that section's last read.
    var cityOrientationTeamsSink: (([TeamTrailTeam]) -> Void)? {
        get { self[CityOrientationTeamsSinkKey.self] }
        set { self[CityOrientationTeamsSinkKey.self] = newValue }
    }
}

/// S9 live run (Apple Maps directions pattern): a full-bleed `Map` with numbered control points,
/// the route line, teammates and the user, a maneuver banner on top, and a bottom sheet with
/// `.height(120)` / `.medium` / `.large` detents that the caller fills (`panel`).
/// Reads only `PlayRouteMapPresentation` from the run's current snapshot. It sends nothing.
@MainActor struct CityOrientationRunView<Panel: View, Channel: View>: View {
    @Bindable var model: PlayExperienceCoordinator
    @ObservedObject var location: CityOrientationLocationObserver
    let teammates: [TeamTrailTeam]
    /// Already gated by the caller: false while another presentation of the run screen is up.
    @Binding var sheetShown: Bool
    var onOpenRoute: (() -> Void)?
    var onEnd: (() -> Void)?
    let onPunch: (Int) -> Void
    @ViewBuilder var channel: () -> Channel
    @ViewBuilder var panel: () -> Panel
    /// The route's look picks the base map (MP `_applyMapLook`, `utils/map-style.js:33-42`). Nil is the MP default (black).
    var look: CYThemeLook? = nil
    /// mp-journey r3 (sweep 05:50, stop 1 blank): starts on an explicit city region so the tiles load at once (a
    /// `.userLocation` camera drew an empty beige panel until a fix arrived); the stops are fitted once they land, or,
    /// with no mapped stop, the player's first fix (MP route map: `show-location` off, centred on the route).
    @State private var camera: MapCameraPosition = CYMapRegion.defaultPosition
    @State private var cameraFitted = false
    @State private var detent: PresentationDetent = .height(152)
    /// P-053: the peek grows with Dynamic Type so the metrics row and toolbar are never clipped at accessibility sizes.
    @ScaledMetric(relativeTo: .title2) private var peekHeight: CGFloat = 152
    /// P50 (sweep 02:15 P3): a paused run adds the 已暂停 panel header (with 52 pt End button) above the metrics.
    @ScaledMetric(relativeTo: .headline) private var pausedHeaderHeight: CGFloat = 68
    private var peek: CGFloat { model.clock.phase == .paused ? peekHeight + pausedHeaderHeight : peekHeight }
    /// a11y-dt r3: teammate map marker grows with Dynamic Type, capped like Maps pins so it never covers the route.
    @ScaledMetric(relativeTo: .caption) private var teammateMarkerSize: CGFloat = 28
    /// MP `teamFollowKey`: the team the map camera follows, if any.
    @State private var followedTeamID: String?
    /// P-052: a tapped control-point marker opens its punch sheet.
    @State private var selectedStop: Int?
    /// Motion r1: the route and team trails draw on when the run map appears.
    @State private var draw = NativeR2DrawOn()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.cyThemeLook) private var envLook

    private var activeLook: CYThemeLook? { look ?? envLook }
    private var surface: CYDSSurface { CYDSSurface(look: activeLook) }
    private var mapAccent: Color { activeLook != nil ? surface.link : surface.accent }

    private var route: PlayRouteMapPresentation? {
        guard let snapshot = model.snapshot else { return nil }
        return PlayRouteMapPresentation(snapshot: snapshot)
    }
    private var currentStop: PlayRouteMapPresentation.Stop? {
        guard let route, let id = route.currentNodeID else { return nil }
        return route.stops.first { $0.id == id }
    }
    private var currentDistance: Double? {
        guard let stop = currentStop else { return nil }
        return location.distance(toLatitude: stop.coordinate?.latitude, longitude: stop.coordinate?.longitude)
    }
    /// The 50 m highlight. It only changes the banner; it never punches (MP `STATION_HIGHLIGHT_METERS`).
    private var inHighlight: Bool {
        guard let distance = currentDistance else { return false }
        return distance <= PlayArrivalPolicy.stationHighlightMeters
    }

    var body: some View {
        map
            .modifier(CityOrientationMapSkeleton())
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(alignment: .trailing, spacing: 8) {
                    banner
                    controls
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            .sensoryFeedback(.success, trigger: inHighlight, condition: CYHapticTransition.turnedOn)
            .sheet(isPresented: $sheetShown) {
                panel()
                    .presentationDetents([.height(peek), .medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                    .presentationDragIndicator(.visible)
                    // mp-journey-b r3 (sweep 23:40 `d2-play`): a standard material so the paused-run stats are not tinted by the lake under the sheet.
                    // G11: inside theme play the station half-sheet takes the look's pop-up surface (STARDUST jelly glass).
                    .cyLookSheetSurface(material: true)
                    .interactiveDismissDisabled()
            }
            // P-050: the session is owned by the play screen; leaving this view (a pushed page) or the
            // foreground does not stop it. Background reading is gated by the session's active run.
            .onAppear {
                location.start()
                if detent != .medium, detent != .large { detent = .height(peek) }
            }
            .onChange(of: peek) { old, new in
                if detent == .height(old) { detent = .height(new) }
            }
            .onDisappear {
                QuestLiveActivityCenter.shared.clearPlayContext()
                QuestLiveActivityCenter.shared.setCheckInHandler(nil)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { location.start() }
            }
            // Native r2 M4: Dynamic Island shows this run as an orientation run with the distance to the next control point.
            .onChange(of: currentDistance, initial: true) { _, meters in
                QuestLiveActivityCenter.shared.setPlayContext(mode: .orientation, nextDistanceMeters: meters, arrived: inHighlight)
            }
            // Components r1 C1: the Live Activity 打卡 button opens this stop's punch sheet (same as the arrival island).
            .onChange(of: currentStop?.id, initial: true) { _, id in
                if let id {
                    QuestLiveActivityCenter.shared.setCheckInHandler { onPunch(id) }
                } else {
                    QuestLiveActivityCenter.shared.setCheckInHandler(nil)
                }
            }
            // Native r2 M4: entering the 50 m highlight pops an arrival island whose action opens the same punch sheet.
            .onChange(of: inHighlight) { old, new in
                guard !old, new, let stop = currentStop else { return }
                // P-054: VoiceOver hears the arrival. The island announces itself; without it, post here.
                // r17 #6 (g3#8): the same words as the mini program banner, 「你到了：X」. The haptic above is the vibration.
                let arrivedTitle = appLocalized("nativeR2.city.arrived \(PlayFirstArrival.stopName(stopTitle(stop)))", locale: locale)   // Round-2: no leading stop number, same as the mini program
                if !IslandCenter.isEnabled {
                    AccessibilityNotification.Announcement(arrivedTitle).post()
                }
                IslandCenter.shared.show(IslandItem(kind: .arrival, title: .verbatim(arrivedTitle),
                                                    subtitle: .key("island.arrival.punch"),
                                                    actions: [IslandAction(title: .key("island.arrival.punch.action"),
                                                                           systemImage: "checkmark.seal", prominent: true) { onPunch(stop.id) }],
                                                    open: { onPunch(stop.id) }, lifetime: .seconds(6),
                                                    dedupeKey: "arrival.punch", startsExpanded: true))
            }
            .accessibilityIdentifier("nativeR2.city.run")
            // Dark-only screen (light-mode 12-10); a route look (paper included) keeps its own scheme.
            .environment(\.colorScheme, activeLook?.colorScheme ?? .dark)
            .preferredColorScheme(activeLook == nil ? .dark : nil)
    }

    // MARK: map

    private var map: some View {
        Map(position: $camera, selection: $selectedStop) {
            UserAnnotation()
            if let route {
                ForEach(route.segments) { segment in
                    MapPolyline(coordinates: NativeR2RoutePath.leg(coordinate(segment.start), coordinate(segment.end),
                                                                   index: route.segments.firstIndex(where: { $0.id == segment.id }) ?? 0,
                                                                   count: route.segments.count, progress: draw.progress))
                        .stroke(segmentStyle(segment, in: route),
                                style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: segmentDash(segment, in: route)))
                }
                // P-052: system Markers (Maps balloons, system contrast and size): the order as a monogram,
                // a checkmark when done, a lock when locked. Tapping one opens its punch sheet.
                ForEach(route.mappedStops) { stop in
                    if let point = stop.coordinate {
                        if stop.state == .completed {
                            Marker(stopTitle(stop), systemImage: "checkmark", coordinate: coordinate(point))
                                .tint(Color.green)
                                .tag(stop.id)
                        } else if stop.state == .locked {
                            Marker(stopTitle(stop), systemImage: "lock.fill", coordinate: coordinate(point))
                                .tint(Color.gray)
                                .tag(stop.id)
                        } else {
                            Marker(stopTitle(stop), monogram: Text(verbatim: String(stop.order)), coordinate: coordinate(point))
                                .tint(stop.state == .current ? mapAccent : Color.gray)
                                .tag(stop.id)
                        }
                    }
                }
            }
            if let stop = currentStop, let point = stop.coordinate {
                // Before the start: the 300 m start lock. During the run: the 50 m highlight.
                MapCircle(center: coordinate(point),
                          radius: model.clock.phase == .idle ? PlayArrivalPolicy.startRadiusMeters : PlayArrivalPolicy.stationHighlightMeters)
                    .foregroundStyle(mapAccent.opacity(0.15))
            }
            // MP `trail-polyline={{fmTrail}}` (index.wxml:237): the player's own walked path.
            if location.walkedPath.count > 1 {
                MapPolyline(coordinates: location.walkedPath.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) })
                    .stroke(Color.secondary, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            if NativeR2Flags.motion {
                ForEach(teammates) { team in
                    if team.points.count > 1 {
                        MapPolyline(coordinates: NativeR2RoutePath.prefix(team.points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) },
                                                                          progress: draw.progress))
                            .stroke(NativeR2RoutePath.teamColor(team.colorIndex), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            ForEach(teammates) { team in
                if let last = team.points.last {
                    Annotation(team.name, coordinate: CLLocationCoordinate2D(latitude: last.latitude, longitude: last.longitude)) {
                        Text(verbatim: teammateInitial(team))
                            .cyText(.caption, weight: .bold)
                            .foregroundStyle(surface.text)
                            .minimumScaleFactor(0.6)
                            .frame(width: min(teammateMarkerSize, 44), height: min(teammateMarkerSize, 44))
                            .cyGlass(in: Circle())
                            .accessibilityLabel(Text(verbatim: team.name))
                            .accessibilityIdentifier("nativeR2.city.teammate.\(team.id)")
                    }
                }
            }
        }
        // MP `_applyMapLook` (pages/play/utils/play-look.js:43-53): paper → light paper map, 2077 → a muted dark map,
        // black → the dark map. MapKit's dark appearance is the native black base map.
        .mapStyle(CYThemeLook.mapKind(for: activeLook) == .black
                  ? .standard(pointsOfInterest: .excludingAll)
                  : .standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, CYThemeLook.mapKind(for: activeLook) == .paper ? .light : .dark)
        // fix-r11 N-r11-2 / comp-r1 C6: no locate-me control, as in the MP (subpackageRoam/session/index.wxml:27,
        // components/cy/route-thumb/index.wxml:6 `show-location="{{false}}"`; only 开启定位 when location is off).
        .mapControls {
            MapCompass()
            MapPitchToggle()
        }
        .onAppear { fitCamera() }
        // mp-journey r3 (sweep 19:15): the route usually lands after the map appears; fit then, never the world view.
        .onChange(of: route?.mappedStops.compactMap(\.coordinate).count ?? 0) { _, _ in fitCamera() }
        .onChange(of: location.fix != nil) { _, _ in fitCamera() }
        .onChange(of: model.snapshot == nil) { _, _ in fitCamera() }
        .onChange(of: selectedStop) { _, id in
            guard let id else { return }
            selectedStop = nil
            onPunch(id)
        }
        .task(id: route?.segments.count ?? 0) { await draw.run(reduceMotion: reduceMotion) }
        // MP `_flushTrail`: each poll moves the camera to the followed team's newest point.
        .onChange(of: teammates) { _, teams in
            guard let id = followedTeamID else { return }
            if let team = teams.first(where: { $0.id == id }) { centre(on: team) } else { followedTeamID = nil }
        }
        .accessibilityChildren { spokenStops }
        .accessibilityIdentifier("nativeR2.city.map")
    }

    /// VoiceOver: a map marker says its name only. Each stop reads as a button with its number, name and state.
    private var spokenStops: some View {
        VStack {
            ForEach(route?.mappedStops ?? []) { stop in
                Button { onPunch(stop.id) } label: { Text(verbatim: "\(stop.order) · " + stopTitle(stop)) }
                    .accessibilityValue(Text(LocalizedStringKey(stop.state.labelKey)))
            }
            ForEach(teammates.filter { !$0.points.isEmpty }) { team in Text(verbatim: team.name) }
        }
    }

    /// MP `onTeamRailTap`: centre on the team's last point; the same team again stops following.
    private func follow(_ team: TeamTrailTeam) {
        if followedTeamID == team.id { followedTeamID = nil; return }
        followedTeamID = team.id
        centre(on: team)
    }
    private func centre(on team: TeamTrailTeam) {
        guard let last = team.points.last else { return }
        let center = CLLocationCoordinate2D(latitude: last.latitude, longitude: last.longitude)
        guard CYMapRegion.isValid(center) else { return }
        withAnimation(reduceMotion ? nil : CYMotion.smooth) {
            camera = .region(CYMapRegion.region(center: center, span: 0.01))
        }
    }

    private func fitCamera() {
        guard !cameraFitted, let route else { return }
        let points = route.mappedStops.compactMap(\.coordinate).map { coordinate($0) }
        if !points.isEmpty {
            cameraFitted = true
            camera = .region(CYMapRegion.boundingRegion(coordinates: points))
        } else if let fix = location.fix {
            let center = CLLocationCoordinate2D(latitude: fix.latitude, longitude: fix.longitude)
            guard CYMapRegion.isValid(center) else { return }
            cameraFitted = true
            camera = .region(CYMapRegion.region(center: center, span: 0.015))
        }
    }

    private func segmentStyle(_ segment: PlayRouteMapPresentation.Segment, in route: PlayRouteMapPresentation) -> AnyShapeStyle {
        segmentIsDone(segment, in: route) ? AnyShapeStyle(Color.secondary) : AnyShapeStyle(mapAccent)
    }
    /// Done and current legs are solid; legs further ahead are dashed (Maps' "later" style).
    private func segmentDash(_ segment: PlayRouteMapPresentation.Segment, in route: PlayRouteMapPresentation) -> [CGFloat] {
        if segmentIsDone(segment, in: route) { return [] }
        guard let index = route.stops.firstIndex(where: { $0.id == segment.id }), index + 1 < route.stops.count else { return [6, 5] }
        return route.stops[index + 1].id == route.currentNodeID ? [] : [6, 5]
    }
    private func segmentIsDone(_ segment: PlayRouteMapPresentation.Segment, in route: PlayRouteMapPresentation) -> Bool {
        guard let index = route.stops.firstIndex(where: { $0.id == segment.id }), index + 1 < route.stops.count else { return false }
        return route.stops[index].state == .completed && route.stops[index + 1].state == .completed
    }
    private func coordinate(_ value: PlayRouteMapPresentation.Coordinate) -> CLLocationCoordinate2D {
        .init(latitude: value.latitude, longitude: value.longitude)
    }
    private func stopTitle(_ stop: PlayRouteMapPresentation.Stop) -> String {
        if stop.state == .locked { return appLocalized("playRoute.lockedStop", locale: locale) }
        if let name = stop.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        return appLocalized("playRoute.unnamedStop", locale: locale)
    }
    private func teammateInitial(_ team: TeamTrailTeam) -> String {
        if !team.initial.isEmpty { return team.initial }
        return team.name.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? "·"
    }

    // MARK: banner and controls

    @ViewBuilder private var banner: some View {
        if let stop = currentStop {
            let bannerShape = RoundedRectangle(cornerRadius: activeLook?.cardRadius ?? CYDS.Radius.card, style: .continuous)
            // P-055: the banner always opens the punch sheet (it never punches by itself); the route map
            // stays one tap away in the controls below.
            Button {
                onPunch(stop.id)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: bannerSymbol)
                        .cyText(.sheetTitle)
                        .foregroundStyle(inHighlight ? CYDS.Tone.success : mapAccent)
                        .nativeR2SymbolReplace()
                        .nativeR2Bounce(inHighlight)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if model.clock.phase == .paused { CityOrientationPausedTag() }
                        if inHighlight {
                            Text("nativeR2.city.banner.arrived")
                                .cyText(.cardTitle)
                                .foregroundStyle(surface.text)
                                .cyLookTitle()
                        } else if location.access == .denied {
                            Text("nativeR2.city.banner.locationOff")
                                .cyText(.cardTitle)
                                .foregroundStyle(surface.text)
                                .cyLookTitle()
                        } else if let meters = currentDistance {
                            Text(verbatim: CityOrientationFormat.distance(meters, locale: locale))
                                .cyText(.numericTitle, weight: .bold, monospacedDigit: true)
                                .foregroundStyle(surface.text)
                                .cyLookTitle()
                                .nativeR2RollingNumber(meters)
                        } else {
                            // mp-journey r3 (16:37 sweep): no fix yet (or a paused run without coordinates). MP draws the
                            // navtop only with a real remaining distance, so the banner leads with the stop name, never "—".
                            Text(verbatim: stopTitle(stop))
                                .cyText(.cardTitle)
                                .foregroundStyle(surface.text)
                                .cyLookTitle()
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if currentDistance == nil, !inHighlight, location.access != .denied {
                            (location.signalLost ? Text("nativeR2.city.lock.noSignal") : Text("u10.template.stopNo \(stop.order)"))
                                .cyText(.bodyCompact)
                                .foregroundStyle(surface.text2)
                        } else {
                            // MP index.wxml:665 (`.navtop` title line): the target name only.
                            Text(verbatim: stopTitle(stop))
                                .cyText(.bodyCompact)
                                .foregroundStyle(surface.text2)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // MP index.wxml:600-604: 公里 · 预计 · 到达, estimated at walking pace.
                        if !inHighlight, location.access != .denied {
                            CityOrientationETAText(meters: currentDistance)
                                .cyText(.meta)
                                .foregroundStyle(surface.text2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cyGlass(in: bannerShape)
                .overlay(bannerShape.strokeBorder(mapAccent.opacity(0.14), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .environment(\.cyThemeLook, activeLook)
            .accessibilityHint(Text("nativeR2.city.banner.hint"))
            .accessibilityIdentifier("nativeR2.city.banner")
        }
    }
    private var bannerSymbol: String {
        if model.clock.phase == .paused { return "pause.circle" }
        if inHighlight { return "checkmark.circle.fill" }
        if location.access == .denied { return "location.slash" }
        return "figure.walk"
    }

    private var controls: some View {
        HStack(spacing: 8) {
            // Design pass roam (P6): teammates sharing their area sit next to the map controls.
            let followable = teammates.filter { !$0.points.isEmpty }
            if !teammates.isEmpty, followable.isEmpty {
                CityOrientationTeamStack(teams: teammates)
            } else if !teammates.isEmpty {
                // MP `.team-rail` (index.wxml:234-240, `onTeamRailTap` index.js:5925): pick a team and the map follows
                // it; pick it again to stop.
                Menu {
                    ForEach(followable) { team in
                        Button {
                            follow(team)
                        } label: {
                            if followedTeamID == team.id {
                                Label("nativeR2.city.unfollow \(team.name)", systemImage: "location.slash")
                            } else {
                                Label("nativeR2.city.follow \(team.name)", systemImage: "location")
                            }
                        }
                    }
                } label: {
                    CityOrientationTeamStack(teams: teammates)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.plain)
                .accessibilityIdentifier("nativeR2.city.teamFollow")
            }
            Spacer(minLength: 0)
            // MP pages/roam/index.wxml:150: the only location control is 开启定位, shown while location is off.
            if location.access == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: { Label("nativeR2.city.enableLocation", systemImage: "location.slash") }
                    .accessibilityIdentifier("nativeR2.city.enableLocation")
            }
            channel()
            if let onOpenRoute {
                Button(action: onOpenRoute) { Label("playRoute.open", systemImage: "map") }
                    .accessibilityIdentifier("playRoute.open")
            }
            if let onEnd, model.clock.phase != .ended {
                Button(action: onEnd) { Label("playx.run.end", systemImage: "flag.checkered") }
                    .disabled(!model.canManageRun)
                    .accessibilityIdentifier("playx.run.end")
            }
        }
        .labelStyle(.iconOnly)
        // G11: round glass icon buttons over the map (44 pt, material; the look's ink inside theme play).
        .buttonStyle(.cyGlassIcon)
    }
}

/// S9 peek row (Fitness live metrics): run clock, walked distance and points done, plus the caller's buttons.
@MainActor struct CityOrientationRunMetricsRow<Trailing: View>: View {
    @Bindable var model: PlayExperienceCoordinator
    let walkedMeters: Double
    /// design-r2-play P1: metres to the current stop; before any walking the distance cell leads with it.
    var nextStopMeters: Double? = nil
    /// P50: under the 已暂停 panel title the row sits closer to it.
    var topPadding: CGFloat = 20
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    /// Paused dims the stat values only; captions keep `.secondary` contrast (ADA 1128) and the primary (Continue) keeps
    /// full strength (P3).
    private var statsOpacity: Double { model.clock.phase == .paused ? 0.6 : 1 }
    /// mp-journey r3 (ADA 1128 `rep3-task-play`: "00:00" beside "1/3" at Stop 2 read as a contradiction): before the run
    /// starts the MP idle readouts carry no time (play/index.wxml 未开始: 章节数 / 游戏数 / 路程), so the clock cell appears
    /// once the clock runs or a paused run is restored; distance and points stay.
    private var showsClock: Bool { model.clock.phase != .idle }
    private var leadsWithNextStop: Bool { walkedMeters <= 0 && nextStopMeters != nil }

    private var doneCount: Int {
        guard let snapshot = model.snapshot else { return 0 }
        return snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
    }
    private var points: String {
        guard let snapshot = model.snapshot, !snapshot.visibleNodes.isEmpty else { return "—" }
        let done = snapshot.visibleNodes.filter { snapshot.isDone($0) }.count
        return "\(done)/\(snapshot.visibleNodes.count)"
    }

    var body: some View {
        // P-053: one row when it fits; at large Dynamic Type sizes a two-column grid, then a stack, so the
        // values never truncate or overflow the peek.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 16) {
                if showsClock { clockCell }
                distanceCell
                pointsCell
                Spacer(minLength: 0)
                trailing()
            }
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                    GridRow {
                        if showsClock { clockCell }
                        distanceCell
                    }
                    GridRow {
                        pointsCell
                    }
                }
                trailing()
            }
            VStack(alignment: .leading, spacing: 12) {
                if showsClock { clockCell }
                distanceCell
                pointsCell
                trailing()
            }
        }
        .padding(.horizontal)
        .padding(.top, topPadding)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nativeR2.city.metrics")
    }

    private var clockCell: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The run clock ticks from the monotonic anchor; pausing stops it (PlayRunClock).
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                Text(verbatim: PlayRunElapsedText.format(model.clock.elapsed(monotonicNow: ProcessInfo.processInfo.systemUptime)))
                    .cyText(.numericTitle, weight: .bold, monospacedDigit: true)
                    .foregroundStyle(surface.text)
                    .cyLookTitle()
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("playx.run.clock")
            }
            .opacity(statsOpacity)
            // P50: the panel title says 已暂停 while paused, so the caption stays 用时 (no 已暂停 … 已暂停).
            Text("nativeR2.city.metric.time")
                .cyText(.caption).foregroundStyle(surface.text2)
        }
        .fixedSize()
    }
    private var distanceCell: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: CityOrientationFormat.distance(walkedMeters > 0 ? walkedMeters : (nextStopMeters ?? 0), locale: locale))
                .cyText(.numericTitle, weight: .bold, monospacedDigit: true)
                .foregroundStyle(surface.text)
                .cyLookTitle()
                .nativeR2RollingNumber(walkedMeters > 0 ? walkedMeters : (nextStopMeters ?? 0))
                .opacity(statsOpacity)
            Text(leadsWithNextStop ? "designR2Play.city.metric.toNext" : "nativeR2.city.metric.distance")
                .cyText(.caption).foregroundStyle(surface.text2)
        }
        .accessibilityElement(children: .combine)
        .fixedSize()
    }
    private var pointsCell: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: points)
                .cyText(.numericTitle, weight: .bold, monospacedDigit: true)
                .foregroundStyle(surface.text)
                .cyLookTitle()
                .accessibilityLabel(CYFractionSpeech.label(points))
                .nativeR2RollingNumber(Double(doneCount))
                .opacity(statsOpacity)
            Text("nativeR2.city.metric.points")
                .cyText(.caption).foregroundStyle(surface.text2)
        }
        .accessibilityElement(children: .combine)
        .fixedSize()
    }
}

/// P50 (sweep 23:40 / 02:15 P3, `d2-play` paused run): a paused run changes the panel header itself, not just the icon
/// (Strava "Stopped"). 已暂停 is the panel title and 结束 sits beside it, so Resume (the metrics row's primary) and End
/// read as the two clear choices. End opens the same confirmation as the map's flag button.
@MainActor struct CityOrientationPausedPanelHeader: View {
    let canEnd: Bool
    var onEnd: (() -> Void)?
    /// MP `onRunHoldStart`: a 3 s hold ends the run with no further confirm. nil keeps the tap-and-confirm button.
    var onEndNow: (() -> Void)?
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    /// MP `.drow__hold`: the end row's fill, 0...1.
    @State private var endHold: CGFloat = 0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) {
                title
                Spacer(minLength: 8)
                endButton
            }
            VStack(alignment: .leading, spacing: 8) {
                title
                endButton
            }
        }
        .padding(.horizontal)
        .padding(.top, 20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nativeR2.city.pausedHeader")
    }

    private var title: some View {
        Label("nativeR2.city.paused", systemImage: "pause.circle.fill")
            .cyText(.cardTitle)
            .foregroundStyle(surface.text)
            .cyLookTitle()
            .accessibilityAddTraits(.isHeader)
    }

    private func endTitle(_ phase: CYHoldToEndPhase) -> LocalizedStringKey {
        switch phase {
        case .holding: return "cy.holdEnd.release"
        case .hint: return "playx.run.end.hold"
        case .idle, .completed: return "playx.run.end"
        }
    }

    /// The end row drawn like the destructive button, with the mini-program's leading-edge fill behind the label.
    private func endFace(_ phase: CYHoldToEndPhase) -> some View {
        ZStack {
            // The three labels share one width, so the row does not reflow while it is held.
            Label("playx.run.end", systemImage: "flag.checkered").hidden()
            Label("playx.run.end.hold", systemImage: "flag.checkered").hidden()
            Label("cy.holdEnd.release", systemImage: "flag.checkered").hidden()
            Label(endTitle(phase), systemImage: "flag.checkered")
        }
        .cyText(.button)
        .foregroundStyle(surface.danger)
        .lineLimit(1)
        .padding(.horizontal, CYDS.Space.x6)
        .frame(minHeight: CYDS.Size.button)
        .background {
            ZStack {
                Capsule(style: .continuous).fill(surface.raised)
                CYHoldToEndFill(progress: endHold, tint: surface.danger.opacity(0.24))
            }
            .clipShape(Capsule(style: .continuous))
        }
        .cyMotion(.snappy, value: phase)
    }

    @ViewBuilder private var endButton: some View {
        if let onEnd, let onEndNow {
            CYHoldToEnd(
                progress: $endHold,
                enabled: canEnd,
                accessibilityLabel: Text("playx.run.end"),
                accessibilityHint: Text("playx.run.end.hold"),
                onConfirmFallback: onEnd,
                onComplete: onEndNow
            ) { phase in
                endFace(phase)
            }
            .accessibilityIdentifier("playx.run.end.panel")
        } else if let onEnd {
            Button(role: .destructive, action: onEnd) {
                Label("playx.run.end", systemImage: "flag.checkered")
            }
            .buttonStyle(.cy(.destructive, fullWidth: false))
            .disabled(!canEnd)
            .accessibilityIdentifier("playx.run.end.panel")
        }
    }
}

/// S9 medium detent: the next control point with its requirement, distance and hint.
@MainActor struct CityOrientationNextStopSection: View {
    let node: PlayNode
    let snapshot: PlaySnapshot
    let distance: Double?
    let onPunch: () -> Void
    let onHint: () -> Void
    /// MP 「导航过去」 (`index.wxml:255`, `openNextStopNav` → `wx.openLocation`): the reviewed external-maps seam. Nil hides it.
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    private var themeAccent: Color { look != nil ? surface.link : surface.accent }

    var body: some View {
        Section("nativeR2.city.next") {
            Button(action: onPunch) {
                LabeledContent {
                    VStack(alignment: .trailing, spacing: 2) {
                        if let distance {
                            Text(verbatim: CityOrientationFormat.distance(distance, locale: locale))
                                .cyText(.bodyCompact, monospacedDigit: true)
                                .foregroundStyle(surface.text)
                                .contentTransition(.numericText(value: distance))
                        }
                        CityOrientationETAText(meters: distance)
                            .cyText(.caption)
                            .foregroundStyle(surface.text2)
                    }
                } label: {
                    Text(verbatim: node.playerName ?? appLocalized("playRoute.unnamedStop", locale: locale))
                        .cyText(.cardTitle)
                        .foregroundStyle(surface.text)
                        .cyLookTitle()
                    Text(LocalizedStringKey("playx.task." + PlayNodeTask.resolve(mode: snapshot.result.mode, node: node).rawValue))
                        .cyText(.meta)
                        .foregroundStyle(surface.text2)
                }
                .foregroundStyle(surface.text)
            }
            .accessibilityIdentifier("referenceTask.open")
            if let address = node.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                    .cyText(.bodyCompact)
                    .foregroundStyle(surface.text2)
            }
            if let reason = CityOrientationServerLine.lockReason(node, in: snapshot, locale: locale), snapshot.isLocked(node) {
                Label { Text(verbatim: reason) } icon: { Image(systemName: "lock") }
                    .cyText(.bodyCompact)
                    .foregroundStyle(surface.text2)
            }
            if let makeExternalMaps {
                let destination = PlatformMapDestination(name: node.playerName ?? "", address: node.addressHidden == true ? nil : node.address,
                                                         latitude: node.latitude, longitude: node.longitude)
                if destination.hasCoordinates {
                    CityOrientationNavigateRow(destination: destination, makeModel: makeExternalMaps)
                }
            }
            Button(action: onHint) {
                Label("playHUD.hint", systemImage: "lightbulb")
                    .fontDesign(look?.buttonDesign ?? .default)
                    .foregroundStyle(themeAccent)
            }
            .accessibilityIdentifier("playHUD.hint")
        }
    }
}

/// MP 「导航过去」 (`index.wxml:255`): hands the next stop to a map app (Apple Maps through MapKit, or an installed AMap /
/// Baidu Maps), after the same review dialog as every other external-maps hand-off. Gated like `PlatformExternalMapHost`.
@MainActor struct CityOrientationNavigateRow: View {
    let destination: PlatformMapDestination
    let makeModel: @MainActor () -> PlatformExternalMaps
    @State private var model: PlatformExternalMaps?
    @State private var review = false
    @Environment(\.cyThemeLook) private var look
    @Environment(\.scenePhase) private var scenePhase
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { model?.refreshApps(); review = true } label: {
                Label("im.card.navigate", systemImage: "arrow.triangle.turn.up.right.diamond")
                    .fontDesign(look?.buttonDesign ?? .default)
                    .foregroundStyle(look != nil ? surface.link : surface.accent)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .disabled(model == nil || model?.state == .gated || model?.state == .opening)
            .accessibilityIdentifier("nativeR2.city.navigate")
            // The map app did not open: say so and offer the address, as the stop sheet's map button does.
            if let model, model.state == .launchFailed || model.state == .copied || model.state == .copyFailed {
                Text(LocalizedStringKey("platform.map." + String(describing: model.state)))
                    .cyText(.meta).foregroundStyle(surface.text2)
                    .accessibilityIdentifier("nativeR2.city.navigate.state")
                if model.state != .copied {
                    Button { model.copySelectedAddress() } label: {
                        Text("platform.map.copy")
                            .foregroundStyle(look != nil ? surface.link : surface.accent)
                            .frame(minHeight: 44).contentShape(Rectangle())
                    }
                        .accessibilityIdentifier("nativeR2.city.navigate.copy")
                }
            }
        }
        .buttonStyle(.plain)
        .confirmationDialog(PlatformMapApp.reviewTitle(model?.apps ?? []), isPresented: $review, titleVisibility: .visible) {
            if let model {
                ForEach(model.apps, id: \.self) { app in
                    Button(PlatformMapApp.label(app, among: model.apps)) {
                        let selected = destination
                        Task { await model.openReviewedDestination(selected, in: app) }
                    }
                }
            }
            Button("platform.cancel", role: .cancel) {}
        } message: { Text(verbatim: destination.copyText) }
        .onAppear {
            if model == nil { model = makeModel() }
            model?.select(destination)
        }
        .onChange(of: destination) { _, next in review = false; model?.select(next) }
        .onChange(of: scenePhase) { _, next in if next == .active { model?.select(destination) } }
        .onDisappear { review = false; model?.invalidate() }
    }
}

/// S9 large detent: every control point in route order (the Fitness "Segments" list).
/// Each row keeps the station identifier `playx.node.<id>`.
@MainActor struct CityOrientationLegsSection: View {
    let route: PlayRouteMapPresentation
    /// Nil shows read-only rows (finish summary).
    var onOpen: ((Int) -> Void)? = nil
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }
    private var themeAccent: Color { look != nil ? surface.link : surface.accent }
    /// Design pass roam (P4): the live run folds punched stops into 已完成 (n); the past stays one tap away.
    @State private var showsDone = false

    private var doneStops: [PlayRouteMapPresentation.Stop] { route.stops.filter { $0.state == .completed } }
    private var openStops: [PlayRouteMapPresentation.Stop] { route.stops.filter { $0.state != .completed } }

    var body: some View {
        Section {
            if onOpen != nil {
                ForEach(openStops) { stop in stopRow(stop) }
                if !doneStops.isEmpty {
                    DisclosureGroup(isExpanded: $showsDone) {
                        ForEach(doneStops) { stop in stopRow(stop) }
                    } label: {
                        Label {
                            Text("design.roam.doneSection \(doneStops.count)")
                                .cyText(.bodyCompact)
                                .foregroundStyle(surface.text)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.green)
                        }
                    }
                    .accessibilityIdentifier("nativeR2.city.legs.done")
                }
            } else {
                ForEach(route.stops) { stop in stopRow(stop) }
            }
        } header: {
            header
        }
    }

    /// Steps header: 打卡点 · N / M with a small progress ring ("2 of 5", R-steps).
    private var header: some View {
        HStack(spacing: CYSpacing.sm) {
            Text("nativeR2.city.legs")
                .foregroundStyle(surface.text2)
            Spacer(minLength: CYSpacing.sm)
            if !route.stops.isEmpty {
                Text("design.roam.stepsProgress \(doneStops.count) \(route.stops.count)")
                    .monospacedDigit()
                    .foregroundStyle(surface.text2)
                    .contentTransition(.numericText(value: Double(doneStops.count)))
                CYRing(progress: Double(doneStops.count) / Double(route.stops.count),
                       label: "design.roam.stepsRing", tint: look != nil ? themeAccent : Color.green, diameter: 18, lineWidth: 3) {
                    EmptyView()
                }
                .accessibilityHidden(true)
            }
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func stopRow(_ stop: PlayRouteMapPresentation.Stop) -> some View {
        if let onOpen {
            Button { onOpen(stop.id) } label: { row(stop).foregroundStyle(surface.text) }
                .accessibilityIdentifier("playx.node.\(stop.id)")
        } else {
            row(stop).accessibilityIdentifier("nativeR2.city.leg.\(stop.id)")
        }
    }
    private func row(_ stop: PlayRouteMapPresentation.Stop) -> some View {
        LabeledContent {
            Text(LocalizedStringKey(stop.state.labelKey))
                .cyText(.meta)
                .foregroundStyle(stop.state == .current ? themeAccent : surface.text2)
        } label: {
            Label {
                if stop.state == .current {
                    Text(verbatim: "\(stop.order) · " + name(stop))
                        .cyText(.bodyCompact)
                        .foregroundStyle(surface.text)
                        .cyLookTitle()
                } else {
                    Text(verbatim: "\(stop.order) · " + name(stop))
                        .cyText(.bodyCompact)
                        .foregroundStyle(surface.text)
                }
            } icon: {
                Image(systemName: stop.state.symbol)
                    .foregroundStyle(stop.state == .completed ? Color.green : stop.state == .current ? themeAccent : surface.text2)
            }
        }
    }
    private func name(_ stop: PlayRouteMapPresentation.Stop) -> String {
        if stop.state == .locked { return appLocalized("playRoute.lockedStop", locale: locale) }
        if let name = stop.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        return appLocalized("playRoute.unnamedStop", locale: locale)
    }
}

/// S9 large detent: teammates sharing their coarse area (Find My people rows).
struct CityOrientationTeammatesSection: View {
    let teams: [TeamTrailTeam]
    /// Control points on the route; 0 shows the count only (comp-r1 C6 team progress).
    var total: Int = 0
    @Environment(\.cyThemeLook) private var look
    @Environment(\.teamTrailOnPage) private var trail
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    var body: some View {
        // Without the team area on the server nobody can share, so there is nothing to say about anyone.
        if trail?.model?.state.available == true {
            Section {
                ForEach(teams) { team in
                    CityOrientationTeamProgressRow(team: team, total: total)
                }
            } header: {
                Text("nativeR2.city.teammates")
                    .foregroundStyle(surface.text2)
            } footer: {
                if teams.isEmpty {
                    Text("nativeR2.city.teammates.none")
                        .foregroundStyle(surface.text2)
                }
            }
            .accessibilityIdentifier("nativeR2.city.teammates")
        }
    }
}

/// Design pass roam (P6 other people are present): up to three teammate initials in their colours and
/// "N 位队友在路上". One VoiceOver element. Reads the same `TeamTrailSection` poll as the map; sends nothing.
struct CityOrientationTeamStack: View {
    let teams: [TeamTrailTeam]
    @ScaledMetric(relativeTo: .caption) private var faceSize: CGFloat = 24
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    var body: some View {
        HStack(spacing: CYSpacing.xs) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: -8) {
                    ForEach(teams.prefix(3)) { team in
                        Text(verbatim: initial(team))
                            .cyText(.caption, weight: .bold)
                            .foregroundStyle(CYDS.Tone.onMedia)
                            .frame(width: min(faceSize, 36), height: min(faceSize, 36))
                            .background(Circle().fill(NativeR2RoutePath.teamColor(team.colorIndex)))
                            .overlay(Circle().stroke(.background, lineWidth: 2))
                    }
                }
                .accessibilityHidden(true)
            }
            Text("design.roam.teamsOnRoute \(teams.count)")
                .cyText(.meta, weight: .semibold)
                .fontDesign(look?.buttonDesign ?? .default)
                .foregroundStyle(surface.text)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CYSpacing.sm)
        .padding(.vertical, 6)
        .cyGlass(in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nativeR2.city.teamStack")
    }
    private func initial(_ team: TeamTrailTeam) -> String {
        if !team.initial.isEmpty { return team.initial }
        return team.name.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? "·"
    }
}

/// mp-journey r3 (sweep 18:30, P42): MapKit paints a bare beige plane until its first tiles arrive. The run map keeps
/// the cartographic skeleton over it for that moment, then fades it out (no fade with Reduce Motion), so stop 1 never
/// opens on an empty panel. Decorative: hidden from VoiceOver and never takes a touch.
private struct CityOrientationMapSkeleton: ViewModifier {
    @State private var tilesShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                CYMapPlaceholder(fog: false)
                    .opacity(tilesShown ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .task {
                try? await Task.sleep(for: .milliseconds(1400))
                withAnimation(reduceMotion ? nil : CYMotion.fade) { tilesShown = true }
            }
    }
}
