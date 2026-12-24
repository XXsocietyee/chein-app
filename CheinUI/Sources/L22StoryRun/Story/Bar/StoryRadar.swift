import CheinDesign
import MapKit  // 验收放行 S02：底图只能用系统地图，任务书 A2-V 第三节写明
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 罗盘长成的小地图：玩家在正中，前进的方向朝上。
/// 图、线、针按正北摆在一块底上，朝向变了只转这一块，不重画地图；玩家走动了才移图。
struct StoryRadarView: View {
    let scene: StoryRadarScene
    /// 下一站是全程的第几站，写在针上。
    let number: Int?
    /// 这一排收着、不在前台：不动。
    let isPaused: Bool
    @State private var angle: Double
    @State private var isMapReady = false
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var still

    init(scene: StoryRadarScene, number: Int?, isPaused: Bool) {
        self.scene = scene; self.number = number; self.isPaused = isPaused
        _angle = State(initialValue: scene.turn)
    }

    private var paint: StoryRadarPaint { .of(isLight: skin.isLight) }

    var body: some View {
        let rim = StoryRadarRim.of(skin)
        ZStack {
            ground.rotationEffect(.degrees(angle))
            // 前进的方向朝上，所以扇形也朝上
            StoryRadarPlayer(facing: scene.facing == nil ? nil : 0, paint: paint)
        }
        .frame(width: StoryRadarLayout.size, height: StoryRadarLayout.size)
        .overlay { shade }
        .overlay { north.rotationEffect(.degrees(angle)) }
        .overlay { StoryRadarTip().fill(skin.accent) }
        .clipShape(Circle())
        .background { Circle().fill(Color(paint.ground)).shadow(color: Color(rim.shadow), radius: rim.blur / 2, y: rim.drop) }
        .overlay { Circle().inset(by: -rim.width / 2).stroke(Color(rim.ring), lineWidth: rim.width) }
        .onChange(of: scene.turn) { _, _ in aim() }
        .onChange(of: isPaused) { _, _ in aim() }
        .accessibilityHidden(true)
    }

    private func aim() {
        guard !isPaused else { return }
        let to = StoryCompass.turn(from: angle, to: scene.turn)
        guard to != angle else { return }
        withAnimation(still ? nil : .easeOut(duration: 0.3)) { angle = to }
    }

    private var ground: some View {
        ZStack {
            #if canImport(UIKit)
            StoryRadarMap(place: StoryRadarPlace(centre: scene.player, scale: StoryRadarLayout.pointsPerMetre, width: StoryRadarLayout.ground, height: StoryRadarLayout.ground),
                          isLight: skin.isLight, isPaused: isPaused) { isMapReady = true }
            #endif
            // 图没下来以前是网页的底色
            Color(paint.ground)
                .opacity(isMapReady ? 0 : 1)
                .animation(still ? nil : .easeOut(duration: 0.25), value: isMapReady)
            StoryRadarRoad(points: scene.line, pen: StoryRadarLayout.pen, paint: paint)
            if scene.isStopNear {
                StoryRadarPin(number: number, color: Color(paint.pin), isStill: still, isPaused: isPaused)
                    .rotationEffect(.degrees(-angle))
                    .offset(x: scene.stop.x, y: scene.stop.y)
            }
        }
        .frame(width: StoryRadarLayout.ground, height: StoryRadarLayout.ground)
    }

    /// 网页的内影 0 0 18 黑 .5，换成一层现成的渐变，不用每帧模糊。
    private var shade: some View {
        let edge = StoryRadarLayout.size / 2
        let fall: [(Double, Double)] = [(27, 0), (18, 0.011), (13.5, 0.033), (9, 0.079), (4.5, 0.154), (0, 0.25)]
        let stops = fall.map { inside, alpha in
            Gradient.Stop(color: StoryPaint.dark.opacity(alpha), location: (edge - inside) / edge)
        }
        return RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: edge)
    }

    private var north: some View {
        Text(verbatim: "N").font(.system(size: 10, weight: .heavy))  // 验收放行 S10：圈上的刻字，照网页固定大小
            .foregroundStyle(StoryPaint.light)
            .fixedSize()
            .frame(width: 16, height: 16)
            .background(Color(StoryRadarPaint.north), in: Circle())
            .padding(.top, 3)
            .frame(width: StoryRadarLayout.size, height: StoryRadarLayout.size, alignment: .top)
    }
}

/// 右下角收回成罗盘的圆钮，看得见的 28，点得到的 44。
struct StoryRadarFold: View {
    let act: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let name = CheinCopy(zh: "收起地图", en: "Close the map").text(lang)
        Button(action: act) {
            StoryRadarFoldMark()
                .stroke(skin.ground, style: StrokeStyle(lineWidth: 2.2 * 16 / 24, lineCap: .round, lineJoin: .round))
                .frame(width: 16, height: 16)
                .frame(width: StoryRadarLayout.fold, height: StoryRadarLayout.fold)
                .background(skin.ink, in: Circle())
                .frame(width: StoryBarLayout.hit, height: StoryBarLayout.hit)
                .contentShape(Rectangle())
        }
        .buttonStyle(.storyPressSilent)  // 点了自己会震
        .accessibilityLabel(Text(name))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { Text(name) }
        #endif
        .accessibilityIdentifier("story.bar.radar.fold")
        .offset(x: StoryRadarLayout.foldX - StoryBarLayout.hit / 2, y: StoryRadarLayout.foldY - StoryBarLayout.hit / 2)
    }
}

/// 这一段路：外边、里面、白点。点从这一格的正中算。雷达和导航卡都用它。
struct StoryRadarRoad: View {
    let points: [StoryRadarPoint], pen: StoryRadarPen, paint: StoryRadarPaint

    var body: some View {
        ZStack {
            StoryRadarLine(points: points).stroke(Color(paint.casing), style: stroke(pen.casing))
            StoryRadarLine(points: points).stroke(Color(paint.line), style: stroke(pen.line))
            StoryRadarLine(points: points).stroke(StoryPaint.light.opacity(0.85), style: stroke(pen.dot, dash: pen.dash))
        }
    }

    private func stroke(_ width: Double, dash: [Double] = []) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash.map { CGFloat($0) })
    }
}

/// 玩家：光圈、朝着哪边的扇形（不知道就不画）、白圈里的蓝点。
struct StoryRadarPlayer: View {
    let facing: Double?, paint: StoryRadarPaint

    var body: some View {
        ZStack {
            Circle().fill(Color(StoryRadarPaint.halo).opacity(0.14)).frame(width: 52, height: 52)
            if let facing {
                StoryRadarCone()
                    .fill(RadialGradient(colors: [Color(StoryRadarPaint.halo).opacity(0.45), Color(StoryRadarPaint.halo).opacity(0)], center: .center, startRadius: 0, endRadius: 46))
                    .frame(width: 92, height: 92)
                    .rotationEffect(.degrees(facing))
            }
            Circle().fill(StoryPaint.light).frame(width: 20, height: 20).shadow(color: StoryPaint.dark.opacity(0.3), radius: 3)
            Circle().fill(Color(paint.me)).frame(width: 14, height: 14)
        }
    }
}

/// 图上的颜色，网页的 `MAPKIND`，跟主题的亮暗走。
struct StoryRadarPaint {
    let ground: RGBA, line: RGBA, casing: RGBA, pin: RGBA, me: RGBA
    static let halo = RGBA(0x1D7BF5), north = RGBA(0x111111)
    static func of(isLight: Bool) -> StoryRadarPaint {
        isLight ? StoryRadarPaint(ground: RGBA(0xF3F1EC), line: RGBA(0x1D7BF5), casing: RGBA(0x0E5CC4), pin: RGBA(0xFF3B30), me: RGBA(0x1D7BF5))
            : StoryRadarPaint(ground: RGBA(0x1C1F24), line: RGBA(0x3B95FF), casing: RGBA(0x1C5FB8), pin: RGBA(0xFF453A), me: RGBA(0x3B95FF))
    }
}

/// 圆外面一圈和影子，各主题不一样。
private struct StoryRadarRim {
    let ring: RGBA, width: Double, shadow: RGBA, blur: Double, drop: Double
    static func of(_ skin: StorySkin) -> StoryRadarRim {
        switch skin.look {
        case .paper: StoryRadarRim(ring: RGBA(0x2A1F15, 0.55), width: 3, shadow: RGBA(0x3C280A, 0.25), blur: 20, drop: 8)
        case .cyber: StoryRadarRim(ring: skin.base.accent2, width: 2, shadow: RGBA(0x19F0FF, 0.45), blur: 22, drop: 0)
        case .stardust, .survival: StoryRadarRim(ring: RGBA(0x000000, 0.45), width: 3, shadow: RGBA(0x000000, 0.35), blur: 24, drop: 10)
        }
    }
}

/// 带站号的针，针尖在这一格的正中；外面一圈往外散。
struct StoryRadarPin: View {
    let number: Int?, color: Color
    let isStill: Bool, isPaused: Bool

    var body: some View {
        ZStack {
            // 只有这一小块跟着时间画
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isStill || isPaused)) { time in
                let ring = StoryRadarLayout.pulse(at: isStill ? 0 : time.date.timeIntervalSinceReferenceDate)
                Canvas { ctx, size in
                    let box = CGRect(x: size.width / 2 - ring.radius, y: size.height / 2 - ring.radius, width: ring.radius * 2, height: ring.radius * 2)
                    ctx.stroke(Path(ellipseIn: box), with: .color(color.opacity(ring.alpha)), lineWidth: 2)
                }
            }
            StoryRadarPinMark().fill(color).shadow(color: StoryPaint.dark.opacity(0.3), radius: 4, y: 2)
            if let number {
                Text("\(number)")
                    .font(.system(size: 12, weight: .bold))  // 验收放行 S10：针上的站号，照网页固定大小
                    .foregroundStyle(StoryPaint.light)
                    .fixedSize()
                    .offset(y: -16)
            }
        }
        .frame(width: 72, height: 72)
    }
}

private struct StoryRadarPinMark: Shape {
    func path(in rect: CGRect) -> Path {
        let p = Path(ellipseIn: CGRect(x: rect.midX - 13, y: rect.midY - 29, width: 26, height: 26))
        var foot = Path()
        foot.addLines([CGPoint(x: rect.midX - 7, y: rect.midY - 9), CGPoint(x: rect.midX, y: rect.midY), CGPoint(x: rect.midX + 7, y: rect.midY - 9)])
        foot.closeSubpath()
        return p.union(foot)
    }
}

private struct StoryRadarLine: Shape {
    let points: [StoryRadarPoint]
    func path(in rect: CGRect) -> Path {
        Path { p in p.addLines(points.map { CGPoint(x: rect.midX + $0.x, y: rect.midY + $0.y) }) }
    }
}

/// 朝上的扇形，左右各 .45 弧度。
private struct StoryRadarCone: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        return Path { p in
            p.move(to: centre)
            p.addArc(center: centre, radius: 46, startAngle: .radians(-.pi / 2 - 0.45), endAngle: .radians(-.pi / 2 + 0.45), clockwise: false)
            p.closeSubpath()
        }
    }
}

/// 上沿的小三角：尖在 11，底在 20，宽 10。
private struct StoryRadarTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.addLines([CGPoint(x: rect.midX, y: rect.minY + 11), CGPoint(x: rect.midX + 5, y: rect.minY + 20), CGPoint(x: rect.midX - 5, y: rect.minY + 20)])
            p.closeSubpath()
        }
    }
}

/// 网页的向上折角，24 的格子。
private struct StoryRadarFoldMark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines([CGPoint(x: 7, y: 14), CGPoint(x: 12, y: 9), CGPoint(x: 17, y: 14)])
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 24, y: rect.height / 24))
    }
}

/// 图摆在哪：正中是哪里，一米几个点，哪边朝上，多大。`insetX`、`insetY` 是苹果的标志离图边多远，两边一样，正中才不偏。
struct StoryRadarPlace: Equatable {
    var centre: StoryGeo, scale: Double, heading = 0.0, width: Double, height: Double, insetX = 0.0, insetY = 0.0
}

#if canImport(UIKit)
/// 底下的图：不接手指，不定位。坐标原样交给 MapKit。朝前进方向时转的是地图自己的镜头，标志和「法律信息」不跟着转。
struct StoryRadarMap: UIViewRepresentable {
    let place: StoryRadarPlace, isLight: Bool, isPaused: Bool
    let onReady: () -> Void

    func makeCoordinator() -> Watcher { Watcher() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: place.width, height: place.height))
        let look = MKStandardMapConfiguration(elevationStyle: .flat)
        look.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = look
        map.isUserInteractionEnabled = false
        map.isScrollEnabled = false; map.isZoomEnabled = false; map.isRotateEnabled = false; map.isPitchEnabled = false
        map.showsCompass = false; map.showsScale = false; map.showsUserLocation = false
        map.insetsLayoutMarginsFromSafeArea = false
        map.layoutMargins = UIEdgeInsets(top: place.insetY, left: place.insetX, bottom: place.insetY, right: place.insetX)
        map.accessibilityElementsHidden = true
        map.delegate = context.coordinator
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let watcher = context.coordinator
        watcher.onReady = onReady
        let style: UIUserInterfaceStyle = isLight ? .light : .dark
        if map.overrideUserInterfaceStyle != style { map.overrideUserInterfaceStyle = style }
        guard !isPaused || watcher.place == nil, watcher.place != place else { return }
        let old = watcher.place
        watcher.place = place
        let size = CGSize(width: place.width, height: place.height)
        if map.bounds.size != size { map.frame.size = size }
        let middle = CLLocationCoordinate2D(latitude: place.centre.latitude, longitude: place.centre.longitude)
        // 镜头多高要靠正北那一下量；只是走动、转向时不用重量
        let isSameZoom = old.map { $0.scale == place.scale && $0.width == place.width && $0.height == place.height } ?? false
        if place.heading == 0 || !isSameZoom || watcher.distance == nil {
            if map.camera.heading != 0 {
                map.setCamera(MKMapCamera(lookingAtCenter: middle, fromDistance: map.camera.centerCoordinateDistance, pitch: 0, heading: 0), animated: false)
            }
            let point = MKMapPoint(middle), unit = MKMapPointsPerMeterAtLatitude(middle.latitude) / place.scale
            // 四边的留白 MapKit 自己会加回来
            let width = (place.width - place.insetX * 2) * unit, height = (place.height - place.insetY * 2) * unit
            map.setVisibleMapRect(MKMapRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height), animated: false)
            watcher.distance = map.camera.centerCoordinateDistance
        }
        if place.heading != 0, let distance = watcher.distance {
            map.setCamera(MKMapCamera(lookingAtCenter: middle, fromDistance: distance, pitch: 0, heading: place.heading), animated: false)
        }
    }

    static func dismantleUIView(_ map: MKMapView, coordinator: Watcher) {
        coordinator.onReady = nil
        map.delegate = nil
    }

    @MainActor final class Watcher: NSObject, MKMapViewDelegate {
        var place: StoryRadarPlace?, distance: CLLocationDistance?, onReady: (() -> Void)?

        func mapViewDidFinishRenderingMap(_ mapView: MKMapView, fullyRendered: Bool) { if fullyRendered { ready() } }
        func mapViewDidFinishLoadingMap(_ mapView: MKMapView) { ready() }

        /// 只报一次，躲开正在更新的这一轮。
        private func ready() {
            guard let tell = onReady else { return }
            onReady = nil
            Task { @MainActor in tell() }
        }
    }
}
#endif

#if DEBUG
private struct StoryRadarSample: View {
    var pal = Palette.standard, heading: Double?
    var body: some View {
        LazyVGrid(columns: [GridItem(), GridItem()], spacing: 30) {
            ForEach(Look.allCases, id: \.self) { look in
                if let scene = StoryRadarScene(StoryRadarSpot.sample(heading: heading)) {
                    StoryRadarView(scene: scene, number: 3, isPaused: false)
                        .padding(24)
                        .background(StorySkin(look, pal).ground)
                        .environment(\.storySkin, StorySkin(look, pal))
                }
            }
        }
    }
}

extension StoryRadarSpot {
    /// 编的一段路，在纽约的公园里，和哪条路线都没有关系：往北 82 米，再往东 58 米。
    static func sample(heading: Double? = nil) -> StoryRadarSpot {
        let from = StoryGeo(latitude: 40.7812, longitude: -73.9665)
        let turn = StoryGeo(latitude: from.latitude + 0.00074, longitude: from.longitude)
        let stop = StoryGeo(latitude: turn.latitude, longitude: turn.longitude + 0.000683)
        return StoryRadarSpot(player: from, stop: stop, route: [from, turn, stop], heading: heading)
    }
}

#Preview("雷达 四个主题") { StoryRadarSample() }
#Preview("雷达 浅色，朝东") { StoryRadarSample(pal: .white, heading: 90) }
#endif
