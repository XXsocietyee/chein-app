import CheinAssets
import SwiftUI

/// 第 1 层：地。故事那张底图留在它后面，它只往上加纹理、光和影。
/// 湿地上宠物的倒影是一个插槽：把宠物那一层（铺满全屏、按同一个镜头摆好的）原样传进来，这里负责翻过来、压淡、往下化掉。
public struct SRGroundView<Reflection: View>: View {
    private let tone: SRGroundTone, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight, reflection: Reflection
    private var scene: SRGroundPicture?
    @State private var loaded: SRGroundPicture?
    @State private var photos: [CGImage] = []
    private var seed: UInt64 = 20, petHeight = 11.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    #if canImport(UIKit)
    @State private var kit: SRGroundKit?
    #endif
    @State private var isPlain = false

    public init(look: DGLook, palette: DGPalette, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight, @ViewBuilder reflection: () -> Reflection) {
        self.init(tone: .make(look: look, palette: palette), camera: camera, scroll: scroll, light: light, reflection: reflection)
    }

    /// 发布者新配的颜色走这里，tone 用 SRGroundTone.make(look:base:ink:) 做。
    public init(tone: SRGroundTone, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight, @ViewBuilder reflection: () -> Reflection) {
        self.tone = tone; self.camera = camera; self.scroll = scroll; self.light = light; self.reflection = reflection()
    }

    /// 宠物有几个单位高，倒影到多远化完。
    public func petHeight(_ units: Double) -> Self { var copy = self; copy.petHeight = units; return copy }
    /// 换一地的纹理。
    public func groundSeed(_ value: UInt64) -> Self { var copy = self; copy.seed = value; return copy }

    /// The dice scene uses all four sets. Pet mode keeps its own lunar ground.
    func picture(_ palette: DGPalette) -> Self {
        var copy = self
        copy.scene = SRGroundPicture(look: tone.look, palette: palette)
        return copy
    }

    private var ready: Bool { scene != nil && loaded == scene && photos.count == 3 }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            if let scene, ready {
                let layers = scene.boxes(camera)
                ForEach(0..<3, id: \.self) { index in
                    let box = layers[index]
                    Image(decorative: photos[index], scale: 1).resizable()
                        .frame(width: box.width, height: box.height)
                        .offset(x: box.x, y: box.y)
                        .frame(width: camera.width, height: camera.height, alignment: .topLeading)
                        .clipped()
                        .transition(.opacity)
                }
                Color.black.opacity(light.townDim).frame(width: camera.width, height: camera.height)
            }
            // Retain the animated light, texture and footprint layer. If any image
            // is missing the original renderer remains fully visible.
            ground.opacity(ready ? 0.16 : 1)
            if tone.wet > 0.3 { mirrored }
            if !light.air { SRGroundTopShade(tone: tone) }
        }
        .frame(width: camera.width, height: camera.height)
        .animation(reduced ? nil : .easeInOut(duration: 0.4), value: ready)
        .task(id: scene) { await loadScene() }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await prepare() }
    }

    private func loadScene() async {
        guard let scene, scene != loaded else { return }
        let urls = scene.urls
        guard urls.count == 3 else { return }
        // Wait for the complete set before replacing the fallback. The shared
        // loader caches the same URLs for the next roll and the pet screen.
        let loader = CheinImagePipeline.shared
        async let far = loader.image(.remote(urls[0]), points: .zero, scale: 0)
        async let middle = loader.image(.remote(urls[1]), points: .zero, scale: 0)
        async let near = loader.image(.remote(urls[2]), points: .zero, scale: 0)
        guard let a = await far, let b = await middle, let c = await near, !Task.isCancelled else { return }
        photos = [a, b, c]
        loaded = scene
    }

    private func prepare() async {
        #if canImport(UIKit)
        let made = await Task.detached(priority: .userInitiated) { SRGroundKit.shared }.value
        kit = made; isPlain = made == nil
        #else
        isPlain = true
        #endif
    }

    @ViewBuilder private var ground: some View {
        #if canImport(UIKit)
        if let kit {
            SRGroundMetal(kit: kit, input: .init(tone: tone, seed: seed, camera: camera, scroll: scroll, light: light, reduced: reduced, active: phase != .background))
        } else if isPlain { SRGroundPlain(tone: tone, seed: seed, camera: camera, scroll: scroll.offset, light: light) }
        #else
        if isPlain { SRGroundPlain(tone: tone, seed: seed, camera: camera, scroll: scroll.offset, light: light) }
        #endif
    }

    private var mirrored: some View {
        let foot = camera.project(light.pet), length = max(1, petHeight * foot.scale)
        // 离脚越远越淡，网页是 (1-h) 的 1.5 次方。
        let stops = (0...8).map { i in
            let h = Double(i) / 8
            return Gradient.Stop(color: .black.opacity(pow(1 - h, 1.5)), location: h)
        }
        return reflection
            .frame(width: camera.width, height: camera.height)
            .scaleEffect(x: 1, y: -1, anchor: UnitPoint(x: 0.5, y: foot.y / camera.height))
            .mask(alignment: .topLeading) {
                LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                    .frame(width: camera.width, height: length)
                    .offset(y: foot.y)
            }
            .opacity(0.34 * tone.wet)
    }
}

public extension SRGroundView where Reflection == EmptyView {
    init(look: DGLook, palette: DGPalette, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight) {
        self.init(look: look, palette: palette, camera: camera, scroll: scroll, light: light) { EmptyView() }
    }
    init(tone: SRGroundTone, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight) {
        self.init(tone: tone, camera: camera, scroll: scroll, light: light) { EmptyView() }
    }
}

/// 顶栏的字压在亮天上看不清：头顶那一条往反方向压一点。本来就看得清的不压。
struct SRGroundTopShade: View {
    let tone: SRGroundTone
    @State private var isOn = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let shade = tone.topShade(), color = shade.color.color
        if shade.alpha > 0 {
            LinearGradient(stops: [.init(color: color.opacity(shade.alpha), location: 0), .init(color: color.opacity(shade.alpha), location: 96.0 / 190), .init(color: color.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 190)
                .opacity(isOn || reduced ? 1 : 0)
                .animation(reduced ? nil : .easeInOut(duration: 0.36), value: isOn)
                .onAppear { isOn = true }
        }
    }
}

/// 没有 Metal 时的画法：同一份纹理数据，用 Canvas 摆一张静止的地，流程照走。
struct SRGroundPlain: View {
    let tone: SRGroundTone, seed: UInt64, camera: DGCamera, scroll: Double, light: SRGroundLight
    @State private var texture: SRGroundTexture?

    var body: some View {
        Canvas { context, size in
            guard let texture else { return }
            if let road = tone.road {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(SRGroundRGB(hex: road.sky).color))
                context.fill(Path(CGRect(x: 0, y: camera.horizon, width: size.width, height: size.height - camera.horizon)),
                             with: .linearGradient(Gradient(colors: [SRGroundRGB(hex: road.sky).color, SRGroundRGB(hex: road.far).color, SRGroundRGB(hex: road.near).color]), startPoint: CGPoint(x: 0, y: camera.horizon), endPoint: CGPoint(x: 0, y: size.height)))
                return
            }
            let ink = SRGroundRGB(hex: tone.ink).color, lit = SRGroundRGB(hex: tone.lit).color
            if tone.look == .paper { lines(texture, context) }
            if tone.look == .cyber { slabs(context); signs(texture, context) }
            for rut in texture.ruts { ribbon(rut, context) }
            if let die = light.die {
                pool(context, die, 5, lit, tone.pool)
                let patch = tone.patch(dieLuminance: light.dieLuminance)
                if light.dieRests, patch.alpha > 0 { pool(context, die, 3.6, patch.color.color, patch.alpha) }
            }
            pool(context, light.pet, 9, lit, tone.pool * 0.9)
            for spot in texture.visible(camera: camera, scroll: scroll, light: 0.7) {
                let r = spot.radius, rect = CGRect(x: spot.x - r, y: spot.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color((tone.snow > 0 ? Color.white : ink).opacity(spot.alpha * 0.8)))
            }
        }
        .task(id: tone) { texture = SRGroundTexture.make(tone: tone, seed: seed) }
    }

    private func at(_ distance: Double, _ x: Double) -> CGPoint {
        let p = camera.project(DGGround(distance: distance, x: x))
        return CGPoint(x: p.x, y: p.y)
    }

    private func pool(_ context: GraphicsContext, _ spot: DGGround, _ reach: Double, _ color: Color, _ alpha: Double) {
        let p = camera.project(spot), rx = reach * p.scale, ry = max(4, rx * DGCamera.eye / max(1, spot.distance - camera.push))
        var layer = context
        layer.translateBy(x: p.x, y: p.y); layer.scaleBy(x: 1, y: ry / rx)
        layer.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)),
                   with: .radialGradient(Gradient(colors: [color.opacity(alpha), color.opacity(alpha * 0.45), color.opacity(0)]), center: .zero, startRadius: 0, endRadius: rx))
    }

    private func fade(_ y: Double) -> Double { SRGroundTexture.fade(atScreenY: y, camera: camera) }

    private func lines(_ texture: SRGroundTexture, _ context: GraphicsContext) {
        let ruled = !texture.rules.isEmpty, color = ruled ? SRGroundRGB(178, 46, 36).color : tone.isLight ? Color.black : Color.white
        let rules: [Double] = ruled ? texture.rules : [0]
        for sheet in -3...3 {
            for rule in rules {
                let x = (rule - SRGroundTexture.sheetWidth / 2) / 62.2 + Double(sheet) * SRGroundTexture.sheetWidth / 62.2
                var path = Path(); path.move(to: at(9 + camera.push, x)); path.addLine(to: at(70 + camera.push, x))
                context.stroke(path, with: .linearGradient(Gradient(colors: [color.opacity(ruled ? 0.4 : 0.1), color.opacity(0)]), startPoint: CGPoint(x: 0, y: camera.height), endPoint: CGPoint(x: 0, y: camera.horizon + 30)), lineWidth: 1)
            }
        }
        guard texture.crease > 0 else { return }
        for i in 0..<4 {
            let d = 9.7 + (Double(i) + 1) * texture.crease - scroll.truncatingRemainder(dividingBy: texture.crease), p = at(d, 0)
            var path = Path(); path.move(to: CGPoint(x: 0, y: p.y)); path.addLine(to: CGPoint(x: camera.width, y: p.y))
            context.stroke(path, with: .color(color.opacity(0.1 * fade(p.y))), lineWidth: 1)
        }
    }

    private func slabs(_ context: GraphicsContext) {
        let shift = scroll.truncatingRemainder(dividingBy: 6.2)
        for row in 0..<16 {
            let near = 6.2 + Double(row) * 3.1 - shift, far = near + 3.1, p = at(near, 0)
            guard near - camera.push > 1 else { continue }
            var path = Path(); path.move(to: CGPoint(x: 0, y: p.y)); path.addLine(to: CGPoint(x: camera.width, y: p.y))
            for column in -6...6 {
                let x = (Double(column) + (row % 2 == 0 ? 0 : 0.5)) * 4.6
                path.move(to: at(near, x)); path.addLine(to: at(far, x))
            }
            context.stroke(path, with: .color(.black.opacity(0.5 * fade(p.y))), lineWidth: 1.2)
        }
    }

    private func signs(_ texture: SRGroundTexture, _ context: GraphicsContext) {
        let top = camera.horizon + 10, bottom = camera.horizon + 190
        for s in texture.streaks {
            let x = camera.width / 2 + s.x * camera.focal, half = s.half * camera.focal
            let c = SRGroundRGB(hex: s.second ? tone.accent2 : tone.accent).color, a = tone.neon * s.strength * 0.5 * (0.25 + 0.75 * tone.wet)
            context.fill(Path(CGRect(x: x - half, y: top, width: half * 2, height: bottom - top)),
                         with: .linearGradient(Gradient(colors: [c.opacity(0), c.opacity(a), c.opacity(0)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        }
    }

    private func ribbon(_ rut: SRGroundRut, _ context: GraphicsContext) {
        let depths = stride(from: 9.0, through: 80, by: 3).map { $0 + camera.push }
        var path = Path()
        for (i, d) in depths.enumerated() { let p = at(d, rut.center(at: d + scroll) - rut.half); if i == 0 { path.move(to: p) } else { path.addLine(to: p) } }
        for d in depths.reversed() { path.addLine(to: at(d, rut.center(at: d + scroll) + rut.half)) }
        path.closeSubpath()
        context.fill(path, with: .linearGradient(Gradient(colors: [Color.black.opacity(0.12), Color.black.opacity(0)]), startPoint: CGPoint(x: 0, y: camera.height), endPoint: CGPoint(x: 0, y: camera.horizon + 20)))
    }
}
