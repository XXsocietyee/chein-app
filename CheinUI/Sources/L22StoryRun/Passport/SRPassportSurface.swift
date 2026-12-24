#if canImport(UIKit)
import MetalKit
import SRCore
import SwiftUI
import UIKit

/// 护照那一整屏。自己没有钟，由 SRPassportShow 叫一次画一次。画的先后照 book.js 的 shoot。
final class SRPassportSurface: MTKView {
    private let kit: SRPassportKit, gate = DispatchSemaphore(value: 2)
    private weak var show: SRPassportShow?
    private var meshes: SRPassportMeshes?, camera: SRPassportCamera?
    private var slots = [SIMD4<Float>](repeating: .zero, count: SRPassportShader.slots)

    init(kit: SRPassportKit, show: SRPassportShow) {
        self.kit = kit; self.show = show
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SRPassportKit.format; sampleCount = SRPassportKit.samples
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = false
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1, let window else { return }
        sharpen()
        show?.appear(size: bounds.size, scale: SRSharpness.scale(window.screen.scale))
    }
    override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }

    override func draw(_ rect: CGRect) {
        // 显卡还没腾出手就跳过这一帧，不在主线程等。
        guard let show, let script = show.script, let store = show.store, store.isReady, gate.wait(timeout: .now()) == .success else { return }
        if camera != script.camera { camera = script.camera; meshes = SRPassportMeshes(device: kit.device, camera: script.camera, look: script.look) }
        guard let meshes, let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = kit.queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        encoder.setFrontFacing(.counterClockwise)
        paint(encoder, script: script, store: store, meshes: meshes, pose: show.pose, clock: show.clock, still: show.isStill, hidden: show.lifted)
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }

    // MARK: 一帧

    private func paint(_ e: MTLRenderCommandEncoder, script: SRPassportScript, store: SRPassportStore, meshes M: SRPassportMeshes, pose o: SRPassportPose, clock: Double, still: Bool, hidden: Int?) {
        typealias Ease = SRPassportEase
        typealias P = SIMD3<Double>
        let c = script.camera, look = script.look, W = c.width, H = c.height, radian = SRPassportCamera.radian, sw = c.screen.width, sh = c.screen.height
        let looks = Double(DGLook.allCases.firstIndex(of: look) ?? 0), lid = o.lid * radian, light = P(-0.460, -0.620, 0.636)
        func set(_ i: Int, _ x: Double, _ y: Double, _ z: Double = 0, _ w: Double = 0) { slots[i] = SIMD4(Float(x), Float(y), Float(z), Float(w)) }
        func turn(_ t: SRPassportCamera.Turn, _ away: P) {
            for (i, q) in t.columns.enumerated() { set(i, q.x, q.y, q.z, away[i]) }
        }

        // 镜头
        let base = SRPassportCamera.turn(o.view)
        var view = base, away = P.zero
        if let f = o.fall {
            let spin = SRPassportCamera.Turn(x: P(cos(f.turn), -sin(f.turn), 0), y: P(sin(f.turn), cos(f.turn), 0), z: P(0, 0, 1))
            let lean = SRPassportCamera.Turn(x: P(1, 0, 0), y: P(0, cos(f.lean), sin(f.lean)), z: P(0, -sin(f.lean), cos(f.lean)))
            view = base * spin * lean; away = P.zero - base(P(f.x, f.y, f.high))
        }
        let scale = Ease.mix(c.shut.scale, c.open.scale, o.view) * o.zoom
        let centre = (x: Ease.mix(c.shut.x, c.open.x, o.view) + o.x, y: Ease.mix(c.shut.y, c.open.y, o.view) + o.y), bend = o.bend * radian
        set(3, sw / 2, sh / 2, SRPassportCamera.eye, scale); set(4, centre.x, centre.y, 0, 0); set(5, W / 2, H, c.edge, W * 0.03)

        // 照片的影子跟着照片走
        let q = (180 - o.lid) / (180 - SRPassportCamera.tilt), photos = store.things.indices.filter { if case .photo = store.things[$0].place.kind { true } else { false } }
        for i in 0..<2 {
            guard i < photos.count else { set(9 + i, 0, 0); continue }
            let t = store.things[photos[i]].place, d = o.drops[i], moves = look != .paper, r = t.turn * radian - d.turn
            set(9 + i, t.x + (moves ? d.x * W : 0), -(t.v + (moves ? d.y * W : 0)), t.width / 2, t.height / 2)
            if i == 0 { slots[11].x = Float(cos(r)); slots[11].y = Float(sin(r)) } else { slots[11].z = Float(cos(r)); slots[11].w = Float(sin(r)) }
            let on = photos[i] == hidden ? 0 : d.opacity
            if i == 0 { slots[12].x = Float(d.z / 260); slots[12].y = Float(on) } else { slots[12].z = Float(d.z / 260); slots[12].w = Float(on) }
        }
        // 盖章那一页不在上片上，上片就没有它们的影子
        let shots = (slots[9], slots[10])
        if o.top != 0 { slots[9] = .zero; slots[10] = .zero }
        let cast = lid + bend * 0.6, normal = P(view.x.z, view.y.z, view.z.z)
        set(13, cos(cast), sin(cast), Ease.smooth(0.62, 1, q), 1 - Ease.smooth(0.93, 1, q))
        set(14, o.sweep, o.shine, o.rain, o.flash); set(15, Double(drawableSize.width), Double(drawableSize.height), (normal * light).sum(), o.dim); set(16, 0, 1, 0, o.dark)
        set(17, 0, 1); set(19, 0, o.lamp, looks, o.isStamped ? o.soak : 0); set(20, (SRPassportCamera.seal.x - 0.5) * W, SRPassportCamera.seal.y * H, 0, SRPassportCamera.seal.r * W)
        set(21, o.landed.map { $0 / 1000 } ?? -1, o.closed.map { $0 / 1000 } ?? -1, still ? 0 : (clock / 1000).truncatingRemainder(dividingBy: 3600), still ? 0 : 1)
        set(22, sw, sh, c.title + 13, o.burst); set(23, o.fall?.x ?? 0, o.fall?.y ?? 0, o.fall?.turn ?? 0, o.fall?.high ?? 0)
        let dark: P = switch look { case .stardust: P(0.12, 0.10, 0.20); case .paper: P(0.20, 0.10, 0.22); case .survival: P(0.10, 0.09, 0.10); case .cyber: P(0.14, 0.14, 0.14) }
        set(25, dark.x, dark.y, dark.z, o.dent); set(26, o.tool.high, o.tool.shadow, o.tool.size, look == .stardust ? 0.4 : 0.62)
        let shell: P = switch look { case .stardust: P(0.075, 0.080, 0.19); case .paper: P(0.115, 0.035, 0.17); case .survival: P(0.20, 0.205, 0.12); case .cyber: P(0.05, 0.07, 0.09) }
        let edges: P = switch look { case .stardust: P(0.86, 0.90, 1); case .paper: P(0.80, 0.78, 0.86); case .survival: P(0.78, 0.68, 0.47); case .cyber: P(0.51, 0.6, 0.64) }

        func send() {
            slots.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else { return }
                e.setVertexBytes(base, length: bytes.count, index: 0); e.setFragmentBytes(base, length: bytes.count, index: 0)
            }
        }
        func draw(_ part: SRPassportKit.Part, _ mesh: SRPassportMeshes.Mesh) {
            send()
            e.setRenderPipelineState(kit.state(part)); e.setVertexBuffer(mesh.points, offset: 0, index: 1)
            e.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint16, indexBuffer: mesh.indexes, indexBufferOffset: 0)
        }
        func low() { set(6, 1, 1, 0, 1); set(8, 0, 0); slots[4].w = 0 }
        func high() { set(6, -1, cos(lid), sin(lid), 0); set(8, 0, 0); slots[4].w = Float(bend) }
        func shade(_ s: SRPassportShade?) { let s = s ?? .init(); slots[16].x = Float(s.reach); slots[16].y = Float(s.soft); slots[16].z = Float(s.deep) }
        func side(_ mesh: SRPassportMeshes.Mesh, _ colour: P, isPaper: Bool) { set(18, colour.x, colour.y, colour.z, isPaper ? 1 : 0); draw(.side, mesh) }

        /// 一页。facing：1 只画正面，-1 只画背面，0 都画。
        func page(_ spread: Int, isLow: Bool, wet: Double = 0, bright: Double = 1, facing: Double = 0) {
            guard let face = store.faces[store.book.face(spread, low: isLow)] ?? store.blank.map({ .init(ink: $0) }) else { return }
            set(17, wet, bright, facing, facing < 0 ? 1 : 0)
            let isSeal = spread == 0 && isLow
            slots[20].z = Float(!isSeal ? 1e5 : o.isStamped ? o.ink * SRPassportCamera.seal.r * W : 0)
            e.setFragmentTexture(face.ink, index: 0); e.setFragmentTexture(face.stamped ?? store.blank, index: 1)
            e.setFragmentTexture(face.glow ?? store.blank, index: 2); e.setFragmentTexture(face.shine ?? store.blank, index: 3)
            e.setFragmentTexture(look == .cyber ? store.desk : store.blank, index: 4)   // 城市的页是透明的
            draw(.page, M.page)
        }
        func card(_ place: SRPassportThing, _ texture: MTLTexture, part: SRPassportKit.Part = .thing, x: Double = 0, v: Double = 0, z: Double, turn: Double = 0, scale: Double = 1, opacity: Double, shine: Double = 0, curl: Double = 0, facing: Double = 1) {
            guard opacity > 0 else { return }
            set(7, x, v, z, facing); set(18, 0, 0, 0, opacity); slots[19].x = Float(shine)
            set(24, place.x, place.v, place.turn * radian - turn, scale); set(27, place.width, place.height, place.isLow ? 1 : -1, curl)
            e.setFragmentTexture(texture, index: 0)
            send(); e.setRenderPipelineState(kit.state(part)); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 360)
            set(7, 0, 0, 0, 1)
        }
        /// 平放在页上的小东西，跟着那一页一起动。
        func things(_ spread: Int, isLow: Bool, facing: Double) {
            guard let t = o.tally else { return }
            for (i, thing) in store.things.enumerated() where thing.place.spread == spread && spread != 0 && thing.place.isLow == isLow && i != hidden {
                let f = thing.place.fall(t)
                card(thing.place, thing.texture, v: -f.lift * 0.3, z: facing < 0 ? -2.4 - f.lift : f.lift, opacity: f.opacity, facing: facing)
            }
        }
        func half(_ spread: Int, isLow: Bool, wet: Double = 0, bright: Double = 1) {
            side(M.shell, shell, isPaper: false); set(18, shell.x, shell.y, shell.z); draw(.plate, M.plate)
            side(M.block, edges, isPaper: true)
            if look != .cyber { set(18, edges.x, edges.y, edges.z); draw(.under, M.under) }
            page(spread, isLow: isLow, wet: wet, bright: bright)
        }

        // 桌面一直躺平：半空那份位移只给书
        let shadow = SRPassportShade.cast(o.leaves, page: (W, H))
        low(); set(7, 0, 0, 0, 1); turn(base, .zero)
        e.setFragmentTexture(store.desk, index: 0); draw(.desk, M.desk)
        turn(view, away)
        set(18, shell.x, shell.y, shell.z); draw(.plate, M.spine)
        // 合上时最后那张纸压下来，底下那页跟着暗
        let closing = o.lid > SRPassportCamera.tilt + 1 ? 1 - 0.34 * Ease.smooth(150, 20, o.leaves.first?.turn ?? 180) : 1
        shade(shadow.low); half(o.low, isLow: true, wet: o.wet, bright: o.closed == nil && o.leaves.count == 1 ? closing : 1); things(o.low, isLow: true, facing: 1)
        shade(nil)

        // 上片：看得见里面就先画壳再画纸；看得见封面就反过来
        let middle = view(SRPassportCamera.fold(0, H / 2, 0, lid)) - away, wn = view(P(0, sin(lid), cos(lid))), at = middle * scale
        let isOpen = -wn.x * at.x - wn.y * at.y + wn.z * (SRPassportCamera.eye - at.z) > 0
        func cover() { set(18, shell.x, shell.y, shell.z); slots[20].z = o.isStamped ? 1 : 0; e.setFragmentTexture(store.cover, index: 0); draw(.front, M.front) }
        /// 照片和贴纸。facing 是 -1 时盖章那一页正跟着一张纸翻，它们贴在那张纸的背面。
        func stuck(facing: Double = 1) {
            var n = 0
            for (i, thing) in store.things.enumerated() where thing.place.spread == 0 {
                let isPhoto = thing.place.kind != .sticker, d = o.drops[isPhoto ? min(n, 1) : 2]
                if isPhoto { n += 1 }
                if i == hidden { continue }
                card(thing.place, thing.texture, x: d.x * W, v: d.y * W, z: facing * (d.z + (isPhoto ? 0 : 4.8)) - (facing < 0 ? 2.4 : 0), turn: d.turn, scale: d.scale, opacity: d.opacity, shine: o.shine * (isPhoto ? 0.34 : 0.12), curl: isPhoto && look != .cyber && facing > 0 ? 1 : 0, facing: facing)
            }
        }
        high()
        if isOpen {
            // 上面压着一张翻平的纸时，底下那面没有备，拿压着的那一面垫，边上不露黑线
            let under = store.faces[store.book.face(o.top, low: false)] == nil ? o.leaves.first(where: \.isResting)?.back ?? o.top : o.top
            half(under, isLow: false); if o.top == 0 { stuck() }
            for leaf in o.leaves { sheet(leaf) }
        } else {
            if o.top == 0 { stuck() }; side(M.block, edges, isPaper: true); side(M.shell, shell, isPaper: false); cover()
        }

        /// 每一张纸两面都印着东西，跟着纸一起弯。外沿走在前面时背面盖着正面，落在后面时反过来。
        func sheet(_ l: SRPassportLeaf) {
            slots[4].z = Float(l.twist / (W / 2)); slots[4].w = 0
            let photos = (slots[9], slots[10]), over = slots[13]
            slots[9] = .zero; slots[10] = .zero; slots[13] = .zero
            func face() {
                guard !l.isResting else { return }
                set(6, 1, 1, 0, 0); set(8, l.root * radian, l.bend / H, 1); page(l.front, isLow: true, facing: 1)
                e.setCullMode(.back); things(l.front, isLow: true, facing: 1); e.setCullMode(.none)
            }
            func back() {
                set(6, -1, 1, 0, 0); set(8, l.root * radian, l.bend / H, 1); shade(l.isResting ? shadow.top : nil)
                // 照片的影子落在它们贴着的那张纸上
                if l.back == 0 { (slots[9], slots[10]) = shots }
                page(l.back, isLow: false, facing: -1); slots[9] = .zero; slots[10] = .zero
                e.setCullMode(.back); things(l.back, isLow: false, facing: -1); if l.back == 0 { stuck(facing: -1) }; e.setCullMode(.none); shade(nil)
            }
            if l.bend >= 0 { face(); back() } else { back(); face() }
            slots[4].z = 0; (slots[9], slots[10]) = photos; slots[13] = over
        }

        // 章在最上面，四套各是各的一件
        guard o.tool.opacity > 0 else { return }
        low(); slots[4].x += Float(o.tool.x); slots[4].y += Float(o.tool.y)
        let R = SRPassportCamera.seal.r * W, spot = (x: (SRPassportCamera.seal.x - 0.5) * W, v: SRPassportCamera.seal.y * H)
        e.setRenderPipelineState(kit.state(.tool)); e.setFragmentTexture(store.seal ?? store.blank, index: 0)
        /// 一片。a、b、c 是哪一片要的三个数，写在各套的 tool 开头。
        func piece(_ a: Double, _ b: Double, _ c: Double, x: Double = 0, v: Double = 0, z: Double, width: Double, height: Double, scale: Double = 1, glow: Double = 0) {
            set(7, 0, 0, z, 1); set(18, a, b, c, o.tool.opacity); slots[19].x = Float(glow)
            set(24, spot.x + x, spot.v + v, 0, scale); set(27, width, height, 1, 0)
            send(); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 360)
        }
        switch look {
        case .stardust:
            for l in SRPassportLathe.layers { piece(l.radius, l.next, l.isTop ? 1 : 0, z: o.tool.z - 6 + l.high * W / 360, width: 2.1 * R, height: 2.1 * R, scale: (l.radius + 0.04) / 1.05, glow: o.tool.hot * exp(-l.high * 0.16)) }
        case .paper, .survival:
            let unit = 2 * R / 144 * o.tool.size
            for (i, p) in SRPassportCarved.pieces(lift: o.tool.lift).enumerated() { piece(Double(i), p.shear, p.pivot, x: p.x * unit, v: p.y * unit, z: 0, width: SRPassportCarved.tile * p.wide * unit, height: SRPassportCarved.tile * p.tall * unit) }
        case .cyber:
            let ink = o.isStamped ? 1.0 : 0
            piece(0, ink, 0, z: o.tool.z + 0.5, width: 0.56 * W, height: 0.56 * W)
            for i in 0..<10 { piece(1, ink, 0, z: o.tool.z + 2 + Double(i) * 1.6, width: 0.56 * W, height: 0.56 * W) }
            piece(2, ink, 0, z: o.tool.z + 18, width: 0.56 * W, height: 0.56 * W)
        }
    }
}

struct SRPassportMetal: UIViewRepresentable {
    let kit: SRPassportKit, show: SRPassportShow
    func makeUIView(context: Context) -> SRPassportSurface {
        let view = SRPassportSurface(kit: kit, show: show)
        show.surface = view
        return view
    }
    func updateUIView(_ view: SRPassportSurface, context: Context) {}
}
#endif
