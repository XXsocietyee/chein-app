import SwiftUI
import CheinDesign
import CheinAssets

extension View {
    /// English copy wraps onto the next line instead of clipping a word.
    func l03Fit() -> some View {
        fixedSize(horizontal: false, vertical: true)
    }
}

struct L03Ambient: View {
    var body: some View {
        ZStack {
            CheinColor.ground
            RadialGradient(
                colors: [CheinColor.accent.opacity(0.30), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 7
            )
            RadialGradient(
                colors: [CheinColor.warning.opacity(0.22), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 6
            )
        }
        .ignoresSafeArea()
    }
}

struct L03Viewport {
    var x: Double = 0
    var y: Double = 0
    var w: Double = 1
    var h: Double = 1
    static let full = L03Viewport()
}

/// The prototype's map colours (`.§street`, `.§blk`, `.§river`, fog pattern, glow, route walk).
enum L03MapInk {
    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }
    static let street = rgb(43, 47, 54)
    static let block = rgb(22, 24, 28)
    static let river = rgb(18, 42, 64)
    static let riverDash = rgb(28, 61, 92)
    static let fog = rgb(42, 45, 51)
    static let fogDotA = rgb(58, 62, 70)
    static let fogDotB = rgb(51, 54, 61)
    static let glow = rgb(255, 196, 77, 0.13)
    static let label = rgb(255, 255, 255, 0.22)
    static let labelLit = rgb(255, 226, 150, 0.85)
    static let routeBase = rgb(255, 255, 255, 0.35)
    static let walk = rgb(255, 214, 10)
    static let pinDone = rgb(255, 214, 10)
}

/// The prototype's 400×800 city drawing: a 4×6 grid of jittered quads (`RJ.geo`).
enum L03Geo {
    static let width: Double = 400
    static let height: Double = 800
    static let vertices: [[CGPoint]] = {
        var rows: [[CGPoint]] = []
        for j in 0...6 {
            var row: [CGPoint] = []
            for i in 0...4 {
                let edge = i == 0 || i == 4 || j == 0 || j == 6
                let jx: Double = edge ? 0 : Double((i * 37 + j * 91) % 23 - 11) * 2.2
                let jy: Double = edge ? 0 : Double((i * 53 + j * 29) % 19 - 9) * 2.4
                let x: Double = (Double(i) * width / 4 + jx).rounded()
                let y: Double = (Double(j) * height / 6 + jy).rounded()
                row.append(CGPoint(x: x, y: y))
            }
            rows.append(row)
        }
        return rows
    }()

    /// District `d<n>` polygon in world units.
    static func quad(_ id: String) -> [CGPoint] {
        guard let n = Int(id.dropFirst()), n >= 0, n < 24 else { return [] }
        let i = n % 4
        let j = n / 4
        let v = vertices
        return [v[j][i], v[j][i + 1], v[j + 1][i + 1], v[j + 1][i]]
    }

    static func centre(_ id: String) -> CGPoint {
        let pts = quad(id)
        guard !pts.isEmpty else { return .zero }
        let sx: CGFloat = pts.reduce(0) { $0 + $1.x }
        let sy: CGFloat = pts.reduce(0) { $0 + $1.y }
        return CGPoint(x: sx / 4, y: sy / 4)
    }
}

/// Maps world units onto the view like SVG `preserveAspectRatio="xMidYMid slice"`.
struct L03MapFit {
    let scale: CGFloat
    let dx: CGFloat
    let dy: CGFloat

    init(viewport: L03Viewport, size: CGSize) {
        let vx = CGFloat(viewport.x * L03Geo.width)
        let vy = CGFloat(viewport.y * L03Geo.height)
        let vw = CGFloat(viewport.w * L03Geo.width)
        let vh = CGFloat(viewport.h * L03Geo.height)
        let s: CGFloat = max(size.width / max(vw, 1), size.height / max(vh, 1))
        scale = s
        dx = (size.width - vw * s) / 2 - vx * s
        dy = (size.height - vh * s) / 2 - vy * s
    }

    func world(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x * scale + dx, y: p.y * scale + dy)
    }

    /// Normalised (0…1 of the 400×800 drawing) to view points.
    func unit(_ x: Double, _ y: Double) -> CGPoint {
        world(CGPoint(x: x * L03Geo.width, y: y * L03Geo.height))
    }
}

struct L03Map: View {
    var lit: Set<String> = []
    var showFog = true
    var showLabels = true
    var showRoute = false
    var routeProgress: Double = 0
    var pins: [L03POI] = []
    var showPins = true
    var pinLabels = false
    var done: Set<String> = []
    var dot: (Double, Double)?
    var dimDot = false
    var runners: [L03Runner] = []
    var teams: [L03Team] = []
    var clusters: [L03Cluster] = []
    var viewport = L03Viewport.full
    /// Live drifting mist instead of the dotted district fog (prototype zz-mist.js on roam-session / roam-map).
    var mist = false
    /// The POI the walker just reached: its pin pulses until checked in (prototype `.pin.arrive`).
    var arriving: String? = nil
    var onPin: (L03POI) -> Void = { _ in }
    var onRunner: (L03Runner) -> Void = { _ in }
    var onTeam: (L03Team) -> Void = { _ in }
    var onCluster: (L03Cluster) -> Void = { _ in }
    @Environment(\.cheinLang) private var lang

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let fit = L03MapFit(viewport: viewport, size: size)
            ZStack {
                Canvas { context, canvasSize in
                    draw(context: &context, fit: L03MapFit(viewport: viewport, size: canvasSize), size: canvasSize)
                }
                .animation(CheinMotion.glass, value: lit)
                .accessibilityHidden(true)
                if showLabels {
                    ForEach(L03Data.districts) { district in
                        let on = !showFog || lit.contains(district.id)
                        Text(district.name.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(on ? L03MapInk.labelLit : L03MapInk.label)
                            .lineLimit(1)
                            .fixedSize()
                            .scaleEffect(fit.scale)
                            .position(fit.world(L03Geo.centre(district.id)))
                            .animation(CheinMotion.glass, value: on)
                            .allowsHitTesting(false)
                    }
                }
                if mist, showFog {
                    L03MistLayer(holes: mistHoles(fit), radius: 46)
                }
                if clusters.isEmpty, showPins {
                    ForEach(pins) { poi in
                        Button { onPin(poi) } label: {
                            pinFace(poi, scale: fit.scale)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .background { if arriving == poi.id { L03ArrivePulse() } }
                        }
                        .buttonStyle(L03L03MapPressStyle())
                        .position(fit.unit(poi.x, poi.y))
                        .accessibilityLabel(poi.name.text(lang) + (done.contains(poi.id) ? L03Text.checkedSuffix.text(lang) : ""))
                    }
                }
                ForEach(clusters) { cluster in
                    Button { onCluster(cluster) } label: {
                        Text("\(cluster.count)")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                            .overlay(Capsule().stroke(CheinColor.textPrimary, lineWidth: L03Measure.tight / 2))
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .position(point(cluster.x, cluster.y, size))
                    .accessibilityLabel(clusterLabel(cluster))
                }
                ForEach(runners) { runner in
                    Button { onRunner(runner) } label: {
                        L03RunnerPin(runner: runner)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .position(point(runner.x, runner.y, size))
                    .accessibilityLabel(runner.name.text(lang))
                }
                ForEach(teams) { team in
                    Button { onTeam(team) } label: {
                        ZStack {
                            Circle()
                                .fill(CheinColor.accent.opacity(0.25))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            Text("\(team.faces)")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                                .background(CheinColor.accent, in: Circle())
                                .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: L03Measure.tight / 4))
                        }
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .position(fit.unit(team.x, team.y))
                    .accessibilityLabel(team.name.text(lang))
                }
                if let dot {
                    L03MapDot(scale: fit.scale)
                        .opacity(dimDot ? 0.2 : 1)
                        .animation(CheinMotion.press, value: dimDot)
                        .position(fit.unit(dot.0, dot.1))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        .background(L03MapInk.street)
        .clipped()
    }

    /// Prototype `roamMap()` seed: five points around each lit district, the walked route every 2 %, and the dot.
    private func mistHoles(_ fit: L03MapFit) -> [CGPoint] {
        var out: [CGPoint] = []
        for district in L03Data.districts where lit.contains(district.id) {
            let quad = L03Geo.quad(district.id).map { fit.world($0) }
            guard !quad.isEmpty else { continue }
            let xs = quad.map(\.x)
            let ys = quad.map(\.y)
            let bw: CGFloat = (xs.max() ?? 0) - (xs.min() ?? 0)
            let bh: CGFloat = (ys.max() ?? 0) - (ys.min() ?? 0)
            let c = fit.world(L03Geo.centre(district.id))
            for a in 0..<5 {
                let ang = Double(a) * 1.3
                out.append(CGPoint(x: c.x + CGFloat(cos(ang)) * bw * 0.25, y: c.y + CGFloat(sin(ang)) * bh * 0.25))
            }
        }
        if showRoute {
            let pts = L03Data.liveRoute
            let walked = max(0, min(1, routeProgress))
            var f = 0.0
            while f <= walked, pts.count > 1 {
                let scaled = f * Double(pts.count - 1)
                let i = min(pts.count - 2, Int(scaled))
                let local = scaled - Double(i)
                let a = pts[i]
                let b = pts[i + 1]
                out.append(fit.unit(a.0 + (b.0 - a.0) * local, a.1 + (b.1 - a.1) * local))
                f += 0.02
            }
        }
        if let dot { out.append(fit.unit(dot.0, dot.1)) }
        return out
    }

    private func clusterLabel(_ cluster: L03Cluster) -> String {
        if lang == .en {
            return "\(cluster.name.text(lang)), \(cluster.count) stops, tap to enlarge"
        }
        return "\(cluster.name.text(lang))，\(cluster.count) 个据点，点开放大"
    }

    /// Screen-percentage overlays (runners, clusters) sit on the view, not the drawing — prototype `left:x%;top:y%`.
    private func point(_ x: Double, _ y: Double, _ size: CGSize) -> CGPoint {
        CGPoint(x: x * size.width, y: y * size.height)
    }

    private func pinFace(_ poi: L03POI, scale: CGFloat) -> some View {
        let s: CGFloat = min(max(scale, 0.7), 1.6)
        let isDone = done.contains(poi.id)
        return VStack(spacing: 0) {
            if pinLabels {
                Text(poi.name.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .l03Fit()
                    .shadow(color: CheinColor.primaryText, radius: 0, x: 0, y: 1)
                    .shadow(color: CheinColor.primaryText, radius: 1.5)
                    .frame(maxWidth: CheinSpace.rowHeight * 2)
            }
            ZStack {
                Circle()
                    .fill(CheinColor.primaryFill.opacity(0.12))
                    .frame(width: 34 * s, height: 34 * s)
                Circle()
                    .fill(isDone ? L03MapInk.pinDone : L03Paint.color(poi.tone))
                    .frame(width: 22 * s, height: 22 * s)
                    .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 2.5 * s))
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .heavy))
                        .foregroundStyle(CheinColor.primaryText)
                        .scaleEffect(s * 0.85)
                } else {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: 6.8 * s, height: 6.8 * s)
                }
            }
        }
    }

    private func polygon(_ pts: [CGPoint], _ fit: L03MapFit) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: fit.world(first))
        for p in pts.dropFirst() { path.addLine(to: fit.world(p)) }
        path.closeSubpath()
        return path
    }

    private func draw(context: inout GraphicsContext, fit: L03MapFit, size: CGSize) {
        let s = fit.scale
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(L03MapInk.street))
        let gap = StrokeStyle(lineWidth: 5 * s, lineJoin: .round)
        // blocks
        for district in L03Data.districts {
            let path = polygon(L03Geo.quad(district.id), fit)
            context.fill(path, with: .color(L03MapInk.block))
            context.stroke(path, with: .color(L03MapInk.street), style: gap)
        }
        // river
        var river = Path()
        river.move(to: fit.world(CGPoint(x: -10, y: 318)))
        river.addCurve(to: fit.world(CGPoint(x: 210, y: 352)), control1: fit.world(CGPoint(x: 80, y: 300)), control2: fit.world(CGPoint(x: 140, y: 360)))
        river.addCurve(to: fit.world(CGPoint(x: 410, y: 330)), control1: fit.world(CGPoint(x: 280, y: 344)), control2: fit.world(CGPoint(x: 330, y: 300)))
        context.stroke(river, with: .color(L03MapInk.river), lineWidth: 24 * s)
        context.stroke(river, with: .color(L03MapInk.riverDash), style: StrokeStyle(lineWidth: 2 * s, dash: [6 * s, 8 * s]))
        // glow on lit districts, dotted fog on the rest
        var fogPath = Path()
        for district in L03Data.districts {
            let path = polygon(L03Geo.quad(district.id), fit)
            if !showFog || lit.contains(district.id) {
                context.fill(path, with: .color(L03MapInk.glow))
            } else {
                fogPath.addPath(path)
            }
        }
        if showFog, !mist, !fogPath.isEmpty {
            context.drawLayer { layer in
                layer.opacity = 0.92
                layer.fill(fogPath, with: .color(L03MapInk.fog))
                layer.clip(to: fogPath)
                let cell: CGFloat = 14 * s
                let origin = fit.world(.zero)
                var startX = origin.x.truncatingRemainder(dividingBy: cell)
                if startX > 0 { startX -= cell }
                var startY = origin.y.truncatingRemainder(dividingBy: cell)
                if startY > 0 { startY -= cell }
                var dotsA = Path()
                var dotsB = Path()
                var y = startY
                while y < size.height {
                    var x = startX
                    while x < size.width {
                        dotsA.addEllipse(in: CGRect(x: x + 3 * s - 1.1 * s, y: y + 4 * s - 1.1 * s, width: 2.2 * s, height: 2.2 * s))
                        dotsB.addEllipse(in: CGRect(x: x + 10 * s - 1.4 * s, y: y + 10 * s - 1.4 * s, width: 2.8 * s, height: 2.8 * s))
                        x += cell
                    }
                    y += cell
                }
                layer.fill(dotsA, with: .color(L03MapInk.fogDotA))
                layer.fill(dotsB, with: .color(L03MapInk.fogDotB))
                layer.stroke(fogPath, with: .color(L03MapInk.street), style: gap)
            }
        }
        guard showRoute else { return }
        let pts = L03Data.liveRoute.map { fit.unit($0.0, $0.1) }
        stroke(pts, through: 1, color: L03MapInk.routeBase, style: StrokeStyle(lineWidth: 4 * s, lineCap: .round, lineJoin: .round, dash: [2 * s, 9 * s]), glow: false, context: &context)
        stroke(pts, through: routeProgress, color: L03MapInk.walk, style: StrokeStyle(lineWidth: 6 * s, lineCap: .round, lineJoin: .round), glow: true, context: &context)
    }

    private func stroke(_ pts: [CGPoint], through progress: Double, color: Color, style: StrokeStyle, glow: Bool, context: inout GraphicsContext) {
        guard pts.count > 1 else { return }
        var lengths: [CGFloat] = [0]
        for index in 1..<pts.count {
            let dx = pts[index].x - pts[index - 1].x
            let dy = pts[index].y - pts[index - 1].y
            lengths.append(lengths[index - 1] + (dx * dx + dy * dy).squareRoot())
        }
        let total = lengths.last ?? 1
        let limit = total * CGFloat(max(0, min(1, progress)))
        if limit <= 0 { return }
        var path = Path()
        path.move(to: pts[0])
        for index in 1..<pts.count {
            if lengths[index] <= limit {
                path.addLine(to: pts[index])
            } else {
                let span = lengths[index] - lengths[index - 1]
                let t = span == 0 ? 0 : (limit - lengths[index - 1]) / span
                let x = pts[index - 1].x + (pts[index].x - pts[index - 1].x) * t
                let y = pts[index - 1].y + (pts[index].y - pts[index - 1].y) * t
                path.addLine(to: CGPoint(x: x, y: y))
                break
            }
        }
        if glow {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: color.opacity(0.6), radius: 6))
                layer.stroke(path, with: .color(color), style: style)
            }
        } else {
            context.stroke(path, with: .color(color), style: style)
        }
    }
}

/// The walker: blue dot with a white ring and a pulse (prototype `.§dot` + `.§dotpulse`).
struct L03MapDot: View {
    var scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        let s: CGFloat = min(max(scale, 0.7), 1.6)
        return ZStack {
            Circle()
                .fill(CheinColor.accent.opacity(0.25))
                .frame(width: 40 * s, height: 40 * s)
                .scaleEffect(reduceMotion ? 1 : (pulse ? 1.6 : 0.4))
                .opacity(reduceMotion ? 1 : (pulse ? 0 : 1))
            Circle()
                .fill(CheinColor.accent)
                .frame(width: 16 * s, height: 16 * s)
                .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 3 * s))
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CheinMotion.sheet.speed(0.5).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

struct L03HexBadge: View {
    var symbol: String
    var gold = false

    var body: some View {
        ZStack {
            L03HexShape().fill(gold ? CheinColor.warning : CheinColor.secondaryFill)
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(gold ? CheinColor.primaryText : CheinColor.textPrimary)
        }
        .frame(width: CheinSpace.sectionTop, height: CheinSpace.titleToContent + CheinRadius.s)
        .accessibilityHidden(true)
    }
}

struct L03HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.5, y: 0))
        path.addLine(to: CGPoint(x: w, y: h * 0.25))
        path.addLine(to: CGPoint(x: w, y: h * 0.75))
        path.addLine(to: CGPoint(x: w * 0.5, y: h))
        path.addLine(to: CGPoint(x: 0, y: h * 0.75))
        path.addLine(to: CGPoint(x: 0, y: h * 0.25))
        path.closeSubpath()
        return path
    }
}

/// The app-wide pin sheet (`rjpoi`): spot page, maps, and a city fortune.
struct L03RoamPinSheet: View {
    let poi: L03POI
    var onClose: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var castTaps = 0
    @State private var menu: L03Menu?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: poi.name.text(lang), close: onClose)
                .l03HeaderDrag()
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Text(poi.kind.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L03Paint.color(poi.tone))
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                Text(poi.sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                    onClose()
                    chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                }
                CheinButton(L03Text.navigate.text(lang)) {
                    menu = L03Menu(
                        title: CheinCopy(zh: "导航到\(poi.name.zh)", en: "Navigate to \(poi.name.en)"),
                        items: [
                            .init(title: L03Text.apple, destructive: false) { onClose(); chrome.say(L03Text.openApple, lang) },
                            .init(title: L03Text.amap, destructive: false) { onClose(); chrome.say(L03Text.openAmap, lang) },
                            .init(title: L03Text.tencent, destructive: false) { onClose(); chrome.say(L03Text.openTencent, lang) }
                        ]
                    )
                }
            }
            Button {
                castTaps += 1
                onClose()
                chrome.go(CheinLink.to("city-stamp"))
            } label: {
                HStack(spacing: L03Measure.tight) {
                    Image(systemName: "camera")
                    Text(L03Text.cast.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .l03Fit()
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L03L03MapPressStyle())
            .cheinHaptic(.medium, trigger: castTaps)
        }
        .padding(CheinSpace.side)
        .overlay {
            if let menu {
                L03PopMenuBox(menu: menu) { self.menu = nil }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

/// Prototype share sheet. A tap reports the outcome, never the button name.
struct L03ShareSheet: View {
    var onClose: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    private var actions: [(CheinCopy, String, CheinCopy)] {
        [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left", CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
            (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
            (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
            (CheinCopy(zh: "生成海报", en: "Create poster"), "camera", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Press and hold to save.")),
            (CheinCopy(zh: "保存图片", en: "Save image"), "arrow.down", L03Text.savedAlbum)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.share.text(lang), close: onClose)
                .l03HeaderDrag()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                        Button {
                            onClose()
                            chrome.say(action.2, lang)
                        } label: {
                            VStack(spacing: L03Measure.tight) {
                                Image(systemName: action.1)
                                    .font(.chein(.body, weight: .semibold))
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                                Text(action.0.text(lang))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .l03Fit()
                                    .frame(width: CheinSpace.rowHeight)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L03L03MapPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct L03MapList: View {
    var pois: [L03POI]
    var status: (L03POI) -> String
    var done: Set<String>
    var runners: [L03Runner]
    var lit: Set<String>
    var onPOI: (L03POI) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.pins.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            ForEach(pois) { poi in
                Button { onPOI(poi) } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        Circle().fill(L03Paint.color(poi.tone)).frame(width: CheinRadius.s, height: CheinRadius.s)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(poi.name.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(poi.kind.text(lang) + " · " + status(poi))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        if done.contains(poi.id) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.success)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L03L03MapPressStyle())
                .accessibilityLabel(poi.name.text(lang))
            }
            Text(L03Text.people.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .padding(.top, CheinSpace.side)
            ForEach(runners) { runner in
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    // Prototype ro-list: 26 pt round avatar.
                    L03Face(path: runner.avatar, size: CheinSpace.titleToContent + 2)
                    VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                        Text(runner.name.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                        Text(runnerLine(runner))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l03Fit()
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: CheinHit.minimum)
            }
            Text(L03Text.blocksLit.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .padding(.top, CheinSpace.side)
            Text(litText)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
    }

    private func runnerLine(_ runner: L03Runner) -> String {
        let meters = L03Data.approxMeters(runnerXPercent: runner.x * 100)
        let about = CheinCopy(zh: "约 ", en: "About ").text(lang)
        return "\(about)\(meters)\(L03Text.metersUnit.text(lang)) · \(runner.note.text(lang))"
    }

    private var litText: String {
        let names = L03Data.names(in: lit, lang: lang)
        if names.isEmpty { return L03Text.noneYet.text(lang) }
        return names.joined(separator: lang == .en ? ", " : "、")
    }
}

/// Touch-down. The scale follows CheinPressStyle; the timing is CheinMotion.press.
struct L03L03MapPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L03DragActions {
    var changed: (CGFloat) -> Void = { _ in }
    var ended: (CGFloat) -> Void = { _ in }
}

private struct L03MapDragKey: EnvironmentKey {
    static let defaultValue = L03DragActions()
}

extension EnvironmentValues {
    var l03Drag: L03DragActions {
        get { self[L03MapDragKey.self] }
        set { self[L03MapDragKey.self] = newValue }
    }
}

extension View {
    /// The sheet header follows the finger, same as the grabber.
    func l03HeaderDrag() -> some View {
        modifier(L03HeaderDrag())
    }

    /// Glass materialises with CheinMotion.glass.
    func l03GlassIn() -> some View {
        modifier(L03MapGlassIn())
    }

    /// A card settles with CheinMotion.push. `stagger` is the prototype delay in seconds.
    func l03Settle(stagger: Double = 0) -> some View {
        modifier(L03SettleModifier(stagger: stagger))
    }

    /// Edge swipe pops with swipeBackFinish, or returns with swipeBackCancel.
    func l03EdgeBack(enabled: Bool) -> some View {
        modifier(L03EdgeBack(enabled: enabled))
    }
}

private struct L03HeaderDrag: ViewModifier {
    @Environment(\.l03Drag) private var drag

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { drag.changed($0.translation.height) }
                .onEnded { drag.ended($0.predictedEndTranslation.height) }
        )
    }
}

private struct L03SettleModifier: ViewModifier {
    var stagger: Double
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown ? 1 : 0.86)
            .opacity(shown ? 1 : 0)
            .onAppear { shown = true }
            .animation(CheinMotion.push.delay(stagger), value: shown)
    }
}

private struct L03MapGlassIn: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0.6)
            .scaleEffect(shown ? 1 : 0.92)
            .onAppear { shown = true }
            .animation(CheinMotion.glass, value: shown)
    }
}

private struct L03EdgeBack: ViewModifier {
    var enabled: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: enabled ? max(0, drag) : 0)
            .animation(edgeAnimation, value: drag)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, next in width = next }
                        .allowsHitTesting(false)
                }
            )
            .overlay(alignment: .leading) {
                if enabled {
                    Color.clear
                        .frame(width: CheinSpace.titleToContent)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    dragging = true
                                    drag = max(0, value.translation.width)
                                }
                                .onEnded { value in
                                    dragging = false
                                    let limit = width * 0.5
                                    if value.predictedEndTranslation.width > limit, width > 0 {
                                        drag = width
                                        chrome.pop()
                                    } else {
                                        drag = 0
                                    }
                                }
                        )
                }
            }
    }

    private var edgeAnimation: Animation? {
        guard enabled, !dragging else { return nil }
        return drag > width * 0.5 ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel
    }
}

/// A prototype sheet: CheinMotion.sheet, finger-following grabber and header, scrim fades with the drag.
struct L03DragSheet<Content: View>: View {
    var tall: Bool
    var covered: Bool
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var presented = false
    @State private var height: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let sheetHeight = geo.size.height * (tall ? 0.92 : 0.62)
            ZStack(alignment: .bottom) {
                CheinColor.ground
                    .opacity(scrim(sheetHeight))
                    .ignoresSafeArea()
                    .onTapGesture { finish(sheetHeight, sheetHeight) }
                VStack(spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop, height: L03Measure.tight / 2)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .accessibilityLabel(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang))
                        .gesture(finger)
                    content()
                }
                .frame(maxWidth: .infinity, maxHeight: sheetHeight, alignment: .top)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
                .offset(y: presented ? drag : sheetHeight)
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .offset(y: covered ? L03Measure.tight : 0)
            }
            .onAppear {
                height = sheetHeight
                presented = true
            }
            .animation(dragging ? nil : CheinMotion.sheet, value: drag)
            .animation(dragging ? nil : CheinMotion.sheet, value: presented)
            .animation(CheinMotion.sheet, value: covered)
            .environment(\.l03Drag, L03DragActions(
                changed: { next in
                    guard !covered else { return }
                    dragging = true
                    drag = next
                },
                ended: { predicted in
                    guard !covered else { return }
                    finish(predicted, sheetHeight)
                }
            ))
            .allowsHitTesting(!covered)
        }
    }

    @Environment(\.cheinLang) private var lang

    private var finger: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard !covered else { return }
                dragging = true
                drag = value.translation.height
            }
            .onEnded { value in
                guard !covered else { return }
                finish(value.predictedEndTranslation.height, height)
            }
    }

    private func scrim(_ sheetHeight: CGFloat) -> Double {
        guard presented else { return 0 }
        let travel = max(sheetHeight, 1)
        let progress = max(CGFloat(0), CGFloat(1) - max(0, drag) / travel)
        return Double(progress) * 0.5
    }

    private func finish(_ predicted: CGFloat, _ sheetHeight: CGFloat) {
        dragging = false
        if predicted > sheetHeight * 0.5 {
            drag = sheetHeight
            Task {
                try? await Task.sleep(for: .milliseconds(330))
                onDismiss()
            }
        } else {
            drag = 0
        }
    }
}

struct L03SheetStack<Item: Identifiable, Content: View>: View {
    var items: [Item]
    var tall: (Item) -> Bool
    var onPop: () -> Void
    @ViewBuilder var content: (Item) -> Content

    var body: some View {
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                L03DragSheet(tall: tall(item), covered: index < items.count - 1, onDismiss: onPop) {
                    content(item)
                }
                .zIndex(Double(index))
            }
        }
    }
}

/// A small menu grows with CheinMotion.pop.
struct L03PopMenuBox: View {
    let menu: L03Menu
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(open ? 0.08 : 0)
                .ignoresSafeArea()
                .onTapGesture { shut() }
            VStack(alignment: .leading, spacing: 0) {
                if let title = menu.title {
                    Text(title.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinHit.minimum)
                }
                ForEach(menu.items) { item in
                    Button {
                        shut()
                        item.action()
                    } label: {
                        Text(item.title.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                            .l03Fit()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
                Button {
                    shut()
                } label: {
                    Text(L03Text.cancel.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            .frame(maxWidth: CheinSpace.fieldHeight * 4)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .scaleEffect(open ? 1 : 0.3, anchor: .top)
            .opacity(open ? 1 : 0)
        }
        .onAppear { open = true }
        .animation(CheinMotion.pop, value: open)
    }

    private func shut() {
        open = false
        Task {
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
        }
    }
}

struct L03Confirm: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let destructive: Bool
    let action: () -> Void
}

/// A dialog settles with CheinMotion.pop. Confirm and cancel are real buttons.
struct L03ConfirmBox: View {
    let confirm: L03Confirm
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var open = false
    @State private var taps = 0

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(open ? 0.5 : 0)
                .ignoresSafeArea()
                .onTapGesture { shut(run: false) }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(confirm.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                if let message = confirm.message {
                    Text(message.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                }
                Button {
                    taps += 1
                    shut(run: true)
                } label: {
                    Text(confirm.confirm.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(confirm.destructive ? CheinColor.destructive : CheinColor.primaryFill, in: Capsule())
                        .foregroundStyle(confirm.destructive ? CheinColor.textPrimary : CheinColor.primaryText)
                }
                .buttonStyle(L03L03MapPressStyle())
                .cheinHaptic(confirm.destructive ? .warning : .success, trigger: taps)
                Button {
                    shut(run: false)
                } label: {
                    Text(L03Text.cancel.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .padding(CheinSpace.side)
            .scaleEffect(open ? 1 : 1.08)
            .opacity(open ? 1 : 0)
        }
        .onAppear { open = true }
        .animation(CheinMotion.pop, value: open)
    }

    private func shut(run: Bool) {
        open = false
        let action = confirm.action
        Task {
            try? await Task.sleep(for: .milliseconds(360))
            onClose()
            if run { action() }
        }
    }
}

struct L03LiveGlass: View {
    let symbol: String
    let label: String
    var badge: String?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        Text(badge)
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, L03Measure.tight)
                            .background(CheinColor.accent, in: Capsule())
                    }
                }
        }
        .buttonStyle(L03L03MapPressStyle())
        .foregroundStyle(CheinColor.textPrimary)
        .background(.ultraThinMaterial, in: Circle())
        .l03GlassIn()
        .accessibilityLabel(label)
        .cheinHaptic(.light, trigger: taps)
    }
}

/// Expanding ring under an arrived pin, repeating until the check-in lands.
struct L03ArrivePulse: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false

    var body: some View {
        Circle()
            .stroke(CheinColor.warning, lineWidth: 3)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .scaleEffect(out ? 1.5 : 0.7)
            .opacity(out ? 0 : 0.9)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.repeatForever(autoreverses: false)) { out = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Prototype `noiseTex()` (zz-mist.js): 96×192 fbm value noise, cool blue-grey, alpha 150…245.
enum L03MistNoise {
    nonisolated(unsafe) static let image: CGImage? = {
        let w = 96
        let h = 192
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        func rnd(_ x: Double, _ y: Double, _ s: Double) -> Double {
            let n = sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
            return n - n.rounded(.down)
        }
        func vn(_ x: Double, _ y: Double, _ s: Double) -> Double {
            let xi = x.rounded(.down)
            let yi = y.rounded(.down)
            let xf = x - xi
            let yf = y - yi
            let u = xf * xf * (3 - 2 * xf)
            let v = yf * yf * (3 - 2 * yf)
            let a = rnd(xi, yi, s)
            let b = rnd(xi + 1, yi, s)
            let c = rnd(xi, yi + 1, s)
            let d = rnd(xi + 1, yi + 1, s)
            return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
        }
        for y in 0..<h {
            for x in 0..<w {
                var f = 0.0
                var amp = 0.55
                var fr = 1.0 / 22.0
                for o in 0..<4 {
                    f += amp * vn(Double(x) * fr, Double(y) * fr, Double(o))
                    amp *= 0.5
                    fr *= 2.1
                }
                let v = max(0, min(1, (f - 0.25) * 1.6))
                let alpha = (150 + v * 95) / 255
                let i = (y * w + x) * 4
                bytes[i] = UInt8(min(255, (150 + v * 70) * alpha))
                bytes[i + 1] = UInt8(min(255, (158 + v * 70) * alpha))
                bytes[i + 2] = UInt8(min(255, (176 + v * 66) * alpha))
                bytes[i + 3] = UInt8(min(255, alpha * 255))
            }
        }
        let space = CGColorSpaceCreateDeviceRGB()
        let made: CGImage? = bytes.withUnsafeMutableBytes { raw -> CGImage? in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        return made
    }()
}

/// The drifting mist over the live map (prototype `P.mist`): dark wash, two noise layers sliding sideways,
/// soft holes where the walker has been.
struct L03MistLayer: View {
    /// Points already cleared, in view coordinates.
    var holes: [CGPoint]
    var radius: CGFloat = 46
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t: Double = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
                draw(context: &context, size: size, t: t)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(context: inout GraphicsContext, size: CGSize, t: Double) {
        let w = size.width
        let h = size.height
        let holes = self.holes
        let radius = self.radius
        context.drawLayer { layer in
            layer.fill(Path(CGRect(origin: .zero, size: size)), with: .color(L03MapInk.rgb(18, 20, 28, 0.55)))
            if let cg = L03MistNoise.image {
                let tex = Image(decorative: cg, scale: 1)
                let dx: CGFloat = CGFloat((t * 6).truncatingRemainder(dividingBy: Double(max(w, 1))))
                let dy: CGFloat = CGFloat(sin(t * 0.2) * 12)
                layer.opacity = 0.85
                layer.draw(tex, in: CGRect(x: -dx, y: dy - 20, width: w * 1.6, height: h * 1.1))
                layer.draw(tex, in: CGRect(x: w * 1.6 - dx, y: dy - 20, width: w * 1.6, height: h * 1.1))
                layer.opacity = 0.5
                layer.draw(tex, in: CGRect(x: dx * 0.6 - w * 0.4, y: -dy, width: w * 1.4, height: h * 1.05))
                layer.opacity = 1
            }
            layer.blendMode = .destinationOut
            for (index, p) in holes.enumerated() {
                let rad: CGFloat = radius * (0.85 + 0.3 * CGFloat((index * 37) % 10) / 10)
                let stops: [Gradient.Stop] = [
                    .init(color: CheinColor.primaryText.opacity(0.95), location: 0),
                    .init(color: CheinColor.primaryText.opacity(0.6), location: 0.6),
                    .init(color: CheinColor.primaryText.opacity(0), location: 1)
                ]
                let rect = CGRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2)
                layer.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(stops: stops), center: p, startRadius: rad * 0.25, endRadius: rad))
            }
        }
    }
}

/// "城市点亮" progress ring (prototype `.gp-mist-ring`): 76 pt dark glass disc, teal arc.
struct L03MistRing: View {
    var pct: Double
    @Environment(\.cheinLang) private var lang
    @State private var tick = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.primaryFill.opacity(0.16), lineWidth: 4)
                .padding(4 + 2)
            Circle()
                .trim(from: 0, to: min(1, pct / 100))
                .stroke(L03MapInk.rgb(127, 212, 198), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(4 + 2)
            VStack(spacing: 1) {
                Text(String(format: "%.1f%%", pct))
                    .font(.chein(.footnote, weight: .heavy).width(.condensed))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "City lit" : "城市点亮")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: 76, height: 76)
        .background(L03MapInk.rgb(16, 16, 20, 0.62), in: Circle())
        .background(.ultraThinMaterial, in: Circle())
        .shadow(color: CheinColor.primaryText.opacity(0.35), radius: 12, y: 8)
        .scaleEffect(tick ? 1.08 : 1)
        .onChange(of: Int(pct)) { _, _ in
            withAnimation(CheinMotion.pop) { tick = true }
            Task {
                try? await Task.sleep(for: .milliseconds(220))
                withAnimation(CheinMotion.pop) { tick = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang == .en ? String(format: "City lit %.1f%%", pct) : String(format: "城市点亮 %.1f%%", pct))
    }
}
