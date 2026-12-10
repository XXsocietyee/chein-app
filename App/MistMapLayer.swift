import SwiftUI
import MapKit
import CoreGraphics
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// 迷雾 Mist v2 map drawing (`mist.js` `draw`): opaque drifting fog with a narrow band cut along every walked path and
// every closed loop cut out whole, the lights of finds through it, uncovered finds as stickers, and the map effects
// the owner kept (the light sweep along a finished street, the inward fill of a closed loop, the pickup ring).
// Drawn above the live marker map inside its `MapReader`, so it follows the camera; never hit-testable.

/// The live map plus the Mist layer. Same shape as `RoamLiveFogHost`.
struct MistMapHost<Ground: View>: View {
    @ObservedObject var mist: MistSessionModel
    let fogOn: Bool
    let ground: Ground
    @State private var cameraRevision = 0

    init(mist: MistSessionModel, fogOn: Bool, @ViewBuilder ground: () -> Ground) {
        self.mist = mist
        self.fogOn = fogOn
        self.ground = ground()
    }

    var body: some View {
        GeometryReader { geometry in
            MapReader { proxy in
                ground
                    .onMapCameraChange(frequency: .continuous) { _ in cameraRevision &+= 1 }
                    .overlay {
                        MistMapOverlay(mist: mist, fogOn: fogOn, proxy: proxy, size: geometry.size,
                                       origin: geometry.frame(in: .global).origin, cameraRevision: cameraRevision)
                    }
            }
        }
    }
}

private struct MistMapOverlay: View {
    @ObservedObject var mist: MistSessionModel
    let fogOn: Bool
    let proxy: MapProxy
    let size: CGSize
    /// This view's origin in global space (the pocket counter's position is global).
    let origin: CGPoint
    let cameraRevision: Int
    @State private var cache = MistFogGeometryCache()
    @QuestifyReduceMotion private var reduceMotion

    private func viewport() -> FogMercatorWindow? {
        guard let nw = proxy.convert(.zero, from: .local),
              let se = proxy.convert(CGPoint(x: size.width, y: size.height), from: .local),
              let a = RoamCoordinate(latitude: nw.latitude, longitude: nw.longitude),
              let b = RoamCoordinate(latitude: se.latitude, longitude: se.longitude) else { return nil }
        return FogWindowGeometry.viewport(northWest: a, southEast: b, pointSize: size)
    }

    var body: some View {
        let _ = cameraRevision
        if let viewport = viewport(), let engine = mist.engine {
            let still = reduceMotion || FogPowerState.constrained
            ZStack {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: still)) { context in
                    MistFogCanvas(engine: engine, cache: cache.resolve(engine: engine, revision: mist.fogRevision),
                                  viewport: viewport, fogOn: fogOn, effects: mist.effects, uncoverTimes: mist.uncoverTimes,
                                  now: context.date, animated: !still)
                }
                ForEach(mist.flights) { flight in
                    MistFlightView(find: flight.find,
                                   start: FogWindowGeometry.point(latitude: flight.find.geo.lat, longitude: flight.find.geo.lng,
                                                                  in: viewport, pointSize: size),
                                   target: CGPoint(x: mist.pocketTarget.x - origin.x, y: mist.pocketTarget.y - origin.y)) {
                        mist.flightLanded(flight.id)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .accessibilityIdentifier("roam.mist.layer")
        }
    }
}

/// Mercator coordinates of everything the fog needs, rebuilt only when the walk or the ledger changed.
final class MistFogGeometryCache {
    struct Line { let xs: [Double]; let ys: [Double]; let minX, minY, maxX, maxY: Double }
    private(set) var revision = -1
    private(set) var bands: [Line] = []
    private(set) var loops: [Line] = []
    private(set) var trail: Line?
    private(set) var streetDots: [(x: Double, y: Double)] = []

    func resolve(engine: MistEngine, revision: Int) -> MistFogGeometryCache {
        guard revision != self.revision else { return self }
        self.revision = revision
        var lines = engine.ledger.bands.map(Self.line)
        if let walk = engine.walk {
            let starts = walk.segmentStarts + [walk.trackGeo.count]
            for k in 0..<(starts.count - 1) where starts[k] < starts[k + 1] {
                lines.append(Self.line(Array(walk.trackGeo[starts[k]..<starts[k + 1]])))
            }
            trail = Self.line(Array(walk.trackGeo.suffix(260)))
        } else {
            trail = nil
        }
        bands = lines
        loops = engine.ledger.loops.map(Self.line)
        streetDots = engine.completedStreetSamples.map { (x: FogMercatorWindow.x(longitude: $0.lng), y: FogMercatorWindow.y(latitude: $0.lat)) }
        return self
    }

    static func line(_ geos: [MistGeo]) -> Line {
        let xs = geos.map { FogMercatorWindow.x(longitude: $0.lng) }, ys = geos.map { FogMercatorWindow.y(latitude: $0.lat) }
        return Line(xs: xs, ys: ys, minX: xs.min() ?? 0, minY: ys.min() ?? 0, maxX: xs.max() ?? 0, maxY: ys.max() ?? 0)
    }
}

/// The 256-point cloud tile (`cloud`): 46 soft blobs on the fog base colour, wrapping at the edges. Made once.
enum MistCloudTile {
    static let side = 256
    static let image: CGImage? = {
        let side = MistCloudTile.side
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let base = CYMist.fog
        ctx.setFillColor(CGColor(red: base.r, green: base.g, blue: base.b, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        var rnd = MistRandom()
        let space = CGColorSpaceCreateDeviceRGB()
        for i in 0..<46 {
            let x = rnd.next() * Double(side), y = rnd.next() * Double(side), r = 26 + rnd.next() * 60
            let tint = i % 2 == 1 ? CYMist.cloudLight : CYMist.cloudDark
            let colors = [CGColor(red: tint.r, green: tint.g, blue: tint.b, alpha: 0.5), CGColor(red: 0, green: 0, blue: 0, alpha: 0)] as CFArray
            guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { continue }
            for (ox, oy) in [(0.0, 0.0), (Double(side), 0.0), (-Double(side), 0.0), (0.0, Double(side)), (0.0, -Double(side))] {
                let c = CGPoint(x: x + ox, y: y + oy)
                ctx.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
            }
        }
        return ctx.makeImage()
    }()
}

private struct MistFogCanvas: View {
    let engine: MistEngine
    let cache: MistFogGeometryCache
    let viewport: FogMercatorWindow
    let fogOn: Bool
    let effects: [MistTimedEffect]
    let uncoverTimes: [String: Date]
    let now: Date
    let animated: Bool

    private static func easeOut(_ q: Double) -> Double { 1 - pow(1 - q, 3) }
    /// `backOut` with c = 1.9 (map drawing only: an uncovered find popping into view).
    private static func backOut(_ q: Double) -> Double { let c = 1.9; return 1 + (c + 1) * pow(q - 1, 3) + c * pow(q - 1, 2) }

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
            let vp = viewport
            let sx = Double(size.width) / max(vp.width, 1), sy = Double(size.height) / max(vp.height, 1)
            let ppm = 1 / max(vp.metersPerPixel, 0.0001)
            func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (x - vp.minX) * sx, y: (vp.maxY - y) * sy) }
            func ptg(_ g: MistGeo) -> CGPoint { pt(FogMercatorWindow.x(longitude: g.lng), FogMercatorWindow.y(latitude: g.lat)) }
            let margin = 60 * ppm / min(sx, sy)
            func visible(_ l: MistFogGeometryCache.Line) -> Bool {
                !(l.maxX < vp.minX - margin || l.minX > vp.maxX + margin || l.maxY < vp.minY - margin || l.minY > vp.maxY + margin)
            }
            func path(_ l: MistFogGeometryCache.Line, close: Bool = false) -> Path {
                var p = Path()
                for i in l.xs.indices {
                    let q = pt(l.xs[i], l.ys[i])
                    if i == 0 { p.move(to: q); p.addLine(to: CGPoint(x: q.x + 0.01, y: q.y)) } else { p.addLine(to: q) }
                }
                if close { p.closeSubpath() }
                return p
            }
            let t = now.timeIntervalSinceReferenceDate

            // Completed streets glow softly under everything.
            var dots = Path()
            for d in cache.streetDots {
                let q = pt(d.x, d.y)
                guard q.x > -20, q.y > -20, q.x < size.width + 20, q.y < size.height + 20 else { continue }
                dots.addEllipse(in: CGRect(x: q.x - 2.2, y: q.y - 2.2, width: 4.4, height: 4.4))
            }
            ctx.fill(dots, with: .color(CYMist.sign.swiftUIColor.opacity(0.55)))

            // This walk's trail: a soft line with a bright core.
            if let trail = cache.trail, trail.xs.count > 1 {
                let p = path(trail)
                ctx.stroke(p, with: .color(CYMist.me.swiftUIColor.opacity(0.20)), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                ctx.stroke(p, with: .color(CYMist.me.swiftUIColor.opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }

            // Fog: opaque, slowly drifting; the path cuts a narrow band, a closed loop cuts its inside.
            if fogOn {
                let freshLoops = effects.compactMap { e -> [MistGeo]? in
                    if case let .flood(loop) = e.effect, now.timeIntervalSince(e.start) < CYMist.Time.floodCut { return loop.polygon }
                    return nil
                }
                var fog = ctx
                fog.opacity = CYMist.fogOpacity
                fog.drawLayer { layer in
                    let full = CGRect(origin: .zero, size: size)
                    if let tile = MistCloudTile.image {
                        let side = CGFloat(MistCloudTile.side)
                        let ox = CGFloat(((animated ? t * 1000 / CYMist.Time.driftX : 0) - vp.minX * sx * 0.6).truncatingRemainder(dividingBy: Double(side)))
                        let oy = CGFloat(((animated ? t * 1000 / CYMist.Time.driftY : 0) + vp.maxY * sy * 0.6).truncatingRemainder(dividingBy: Double(side)))
                        let image = layer.resolve(Image(decorative: tile, scale: 1))
                        var y = -side - oy
                        while y < size.height {
                            var x = -side - ox
                            while x < size.width { layer.draw(image, in: CGRect(x: x, y: y, width: side, height: side)); x += side }
                            y += side
                        }
                    } else {
                        layer.fill(Path(full), with: .color(CYMist.fog.swiftUIColor))
                    }
                    layer.blendMode = .destinationOut
                    var band = Path()
                    for line in cache.bands where visible(line) { band.addPath(path(line)) }
                    // The mini-program's measured profile of the prototype's stamps (`BAND_LAYERS`): clear to 23 m from the
                    // path, gone by 29.6 m. One stroke at the middle of that edge, blurred across it.
                    let edgeMid = (MistRules.bandClearMeters + MistRules.bandFadeMeters) / 2
                    let edgeSoft = (MistRules.bandFadeMeters - MistRules.bandClearMeters) / 3
                    var soft = layer
                    soft.addFilter(.blur(radius: CGFloat(edgeSoft * ppm)))
                    soft.stroke(band, with: .color(.black),
                                style: StrokeStyle(lineWidth: CGFloat(edgeMid * 2 * ppm), lineCap: .round, lineJoin: .round))
                    for loop in cache.loops where visible(loop) {
                        let p = path(loop, close: true)
                        if freshLoops.contains(where: { $0.count == loop.xs.count }) { continue }
                        layer.fill(p, with: .color(.black))
                        layer.stroke(p, with: .color(.black), style: StrokeStyle(lineWidth: CGFloat(26 * ppm), lineCap: .round, lineJoin: .round))
                    }
                }
            }

            // Map effects that play out (skipped under Reduce Motion).
            if animated {
                for e in effects {
                    let q = (now.timeIntervalSince(e.start)) / e.duration
                    guard q >= 0, q <= 1 else { continue }
                    switch e.effect {
                    case let .flood(loop):
                        let poly = MistFogGeometryCache.line(loop.polygon)
                        let p = path(poly, close: true)
                        let c = ptg(loop.centre)
                        let r = CGFloat((loop.radius + 40) * ppm)
                        let inner = CGFloat(max(0, 1 - Self.easeOut(min(1, q * 1.5)))) * r
                        var clip = ctx
                        clip.clip(to: p)
                        clip.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                            Gradient(stops: [.init(color: .white.opacity(0), location: 0),
                                             .init(color: .white.opacity(0.75 * (1 - q)), location: 0.35),
                                             .init(color: .white.opacity(0.95 * (1 - q)), location: 1)]),
                            center: c, startRadius: inner, endRadius: r + 1))
                        ctx.stroke(p, with: .color(.white.opacity(1 - q)), lineWidth: CGFloat(3 + 10 * (1 - q)))
                    case let .ring(geo, color):
                        let c = ptg(geo)
                        let r = 8 + Self.easeOut(q) * 34
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                   with: .color(color.swiftUIColor.opacity(1 - q)), lineWidth: CGFloat(3 * (1 - q) + 0.5))
                    case let .sweep(samples, origin):
                        let reach = Self.easeOut(q) * 1300
                        let o = engine.plane.point(origin)
                        var p = Path()
                        for s in samples {
                            let d = engine.plane.point(s).distance(to: o)
                            guard d <= reach else { continue }
                            let c = ptg(s)
                            let head: CGFloat = d > reach - 90 ? 4.2 : 2.6
                            p.addEllipse(in: CGRect(x: c.x - head, y: c.y - head, width: head * 2, height: head * 2))
                        }
                        ctx.fill(p, with: .color(.white.opacity(0.95 * (1 - q * q))))
                    case let .label(geo, text):
                        let rise = CGFloat(q * 34)
                        let k = q < 0.2 ? Self.backOut(q / 0.2) : 1
                        var label = ctx
                        label.opacity = q < 0.7 ? 1 : (1 - q) / 0.3
                        label.draw(Text(verbatim: text).font(.headline.weight(.heavy)).foregroundStyle(.white),
                                   at: CGPoint(x: ptg(geo).x, y: ptg(geo).y - 20 - rise))
                        _ = k
                    }
                }
            }

            // Lights through the fog: the nearest five within 170 m, breathing.
            var light = ctx
            light.blendMode = .plusLighter
            let zoom = max(0.7, min(1.6, ppm))
            for (find, closeness) in engine.glows() {
                let c = ptg(find.geo)
                let pulse = animated ? 0.7 + 0.3 * sin(t * 1000 / CYMist.Time.breath + find.geo.lng * 10_000) : 0.85
                let r = CGFloat((22 + closeness * 20) * zoom)
                let tint = CYMist.color(of: find).swiftUIColor
                light.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .radialGradient(
                    Gradient(stops: [.init(color: .white.opacity(0.9 * pulse), location: 0),
                                     .init(color: tint.opacity(0.72 * pulse), location: 0.2),
                                     .init(color: tint.opacity(0), location: 1)]),
                    center: c, startRadius: 0, endRadius: r))
            }

            // Finds a loop has uncovered: stickers until picked.
            for find in engine.spotFinds {
                let c = ptg(find.geo)
                guard c.x > -30, c.y > -30, c.x < size.width + 30, c.y < size.height + 30 else { continue }
                var k = 1.0
                if let at = uncoverTimes[find.id] {
                    let q = now.timeIntervalSince(at) / CYMist.Time.uncoverPop
                    if q < 0 { continue }
                    if animated, q < 1 { k = Self.backOut(q) }
                }
                let bob = animated ? sin(t * 2 + find.geo.lat * 10_000) * 1.5 : 0
                let r = CGFloat(max(0.1, 10 * k))
                let center = CGPoint(x: c.x, y: c.y + bob)
                let color = CYMist.color(of: find)
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - r - 2.5, y: center.y - r - 2.5, width: (r + 2.5) * 2, height: (r + 2.5) * 2)),
                         with: .color(CYMist.paper.swiftUIColor))
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .color(color.swiftUIColor))
                var glyph = ctx.resolve(Image(find.glyphAsset).renderingMode(.template))
                glyph.shading = .color(CYMist.ink(on: color))
                ctx.draw(glyph, in: CGRect(x: center.x - r * 0.8, y: center.y - r * 0.8, width: r * 1.6, height: r * 1.6))
            }

            // 信: an arrow around the walker pointing at the signal (never a map marker).
            if let signal = engine.signalGeo, let me = engine.me {
                let here = ptg(engine.plane.geo(me)), there = ptg(signal)
                let a = atan2(there.y - here.y, there.x - here.x)
                let r = 46 + (animated ? sin(t * 1000 / 300) * 3 : 0)
                var arrow = Path()
                arrow.move(to: CGPoint(x: 0, y: -9)); arrow.addLine(to: CGPoint(x: 7, y: 7))
                arrow.addLine(to: CGPoint(x: 0, y: 3)); arrow.addLine(to: CGPoint(x: -7, y: 7)); arrow.closeSubpath()
                let transform = CGAffineTransform(rotationAngle: a + .pi / 2)
                    .concatenating(CGAffineTransform(translationX: here.x + cos(a) * r, y: here.y + sin(a) * r))
                let placed = arrow.applying(transform)
                ctx.fill(placed, with: .color(CYMist.letter.swiftUIColor))
                ctx.stroke(placed, with: .color(.white), lineWidth: 2)
            }
        }
    }
}

/// A picked find springs up from its spot, then into the pocket counter (owner decision 2026-12-05: the sticker
/// moves on a spring; no sparks). The counter bumps when it lands.
private struct MistFlightView: View {
    let find: MistFind
    let start: CGPoint
    let target: CGPoint
    let landed: () -> Void
    @State private var stage = 0

    var body: some View {
        CYMistSticker(glyph: find.glyphAsset, color: CYMist.color(of: find), size: 36)
            .scaleEffect(stage == 0 ? 0.2 : (stage == 1 ? 1.35 : 0.4))
            .opacity(stage == 0 ? 0 : 1)
            .position(stage == 2 ? target : CGPoint(x: start.x, y: start.y - (stage == 1 ? 28 : 0)))
            .task {
                CYMotion.animate(.celebrate, reduceMotion: false) { stage = 1 }
                try? await Task.sleep(for: .seconds(CYMist.Time.flightPop))
                guard !Task.isCancelled else { return }
                CYMotion.animate(.morph, reduceMotion: false) { stage = 2 }
                try? await Task.sleep(for: .seconds(CYMist.Time.flightTravel))
                landed()
            }
    }
}
