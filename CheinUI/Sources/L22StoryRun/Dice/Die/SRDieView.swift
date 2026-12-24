#if canImport(UIKit)
import MetalKit
import SwiftUI

/// 骰子那块透明画布。大小要和 stage.camera 的宽高一样，点才对得上。
struct SRDieView: UIViewRepresentable {
    let stage: SRDieStage

    func makeCoordinator() -> SRDieRenderer { SRDieRenderer(stage: stage) }

    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: nil)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.layer.isOpaque = false
        v.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        v.colorPixelFormat = SRDieGPU.format
        v.sampleCount = SRDieGPU.samples
        v.framebufferOnly = true
        v.enableSetNeedsDisplay = false
        v.isUserInteractionEnabled = false
        v.delegate = context.coordinator
        context.coordinator.start(v)
        return v
    }

    func updateUIView(_ view: MTKView, context: Context) { context.coordinator.wake() }

    static func dismantleUIView(_ view: MTKView, coordinator: SRDieRenderer) { coordinator.stop() }
}

/// 较量那一场直接用这个：画布、静态退路、旁白、拎和甩都在里面。
struct SRDieLayer: View {
    @ObservedObject var stage: SRDieStage
    @ObservedObject private var player: SRDieController
    /// 能不能拎；拎着的时候外面要关掉左边缘返回。
    var enabled = true
    var onHold: (Bool) -> Void = { _ in }
    /// 松手扔出去了，外面这时去问服务器要点数。给了它，旁白里也能一下掷出去。
    var onToss: (() -> Void)?
    /// 点在骰子外面。
    var onMiss: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @GestureState private var touching = false
    @State private var hand: SRDieHand?

    init(stage: SRDieStage, enabled: Bool = true, onHold: @escaping (Bool) -> Void = { _ in }, onToss: (() -> Void)? = nil, onMiss: @escaping () -> Void = {}) {
        self.stage = stage
        player = stage.player
        self.enabled = enabled
        self.onHold = onHold
        self.onToss = onToss
        self.onMiss = onMiss
    }

    var body: some View {
        ZStack {
            if stage.still { SRDieStill(stage: stage) } else { SRDieView(stage: stage) }
        }
        .contentShape(Rectangle())
        .gesture(drag, including: enabled ? .all : .none)
        .onChange(of: touching) { _, now in
            // 来电话、系统手势抢走手指时没有松手这一下，骰子自己回去。
            // 正常松手时 onEnded 会先把 hand 清掉，等一拍再看，免得抢在它前面。
            guard !now, hand != nil else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(60))
                guard !touching, hand != nil else { return }
                hand = nil
                onHold(false)
                await player.returnToHand()
            }
        }
        .onChange(of: reduceMotion, initial: true) { _, on in stage.reduced = on }
        .onChange(of: voiceOver, initial: true) { _, on in stage.demo = !on }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("骰子")
        .accessibilityValue(player.spoken)
        .accessibilityAddTraits(enabled && onToss != nil ? .isButton : [])
        .accessibilityAction { throwByTap() }
    }

    private func throwByTap() {
        guard enabled, let onToss, player.motion.canGrab else { return }
        player.toss(velocityX: 0, velocityY: 0)
        onToss()
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { g in
                let x = Double(g.location.x), y = Double(g.location.y), t = g.time.timeIntervalSinceReferenceDate
                if hand != nil {
                    _ = hand?.move(x: x, y: y, at: t)
                    player.carry(to: x, y)
                } else if player.canGrab(atX: Double(g.startLocation.x), y: Double(g.startLocation.y)) {
                    var h = SRDieHand()
                    h.begin(x: x, y: y, at: t)
                    hand = h
                    player.grab()
                    player.carry(to: x, y)
                    onHold(true)
                }
            }
            .onEnded { g in
                guard let h = hand else { if player.motion.flying { player.skip() } else { onMiss() }; return }
                hand = nil
                onHold(false)
                let t = g.time.timeIntervalSinceReferenceDate, v = h.velocity(at: t)
                if h.putsBack(x: Double(g.location.x), y: Double(g.location.y), at: t) { player.putDown(); return }
                player.toss(velocityX: v.x, velocityY: v.y)
                onToss?()
            }
    }
}

/// 没有 Metal 时的一张静态画法：同一个形状、同一套颜色、同一个朝向，不会动。
struct SRDieStill: View {
    @ObservedObject var stage: SRDieStage

    var body: some View {
        Canvas { c, _ in
            _ = stage.revision
            if let r = stage.rival?.motion, r.size > 0.001 { draw(c, r.position, r.rotation, r.radius, r.body) }
            let p = stage.player.motion
            if p.visible { draw(c, p.position, p.rotation, SRDieMotion.radius, p.body) }
        }
        .allowsHitTesting(false)
    }

    private func draw(_ c: GraphicsContext, _ at: DGVec3, _ q: SRQuat, _ R: Double, _ b: SRDieBody) {
        typealias M = SRDieMath
        let cam = stage.camera, skin = stage.skin, eye = SRDieGeometry.eye(from: at, camera: cam)
        func screen(_ v: DGVec3) -> CGPoint {
            let w = M.add(at, q.rotate(v), R), s = cam.project(DGGround(distance: -w.z, x: w.x), height: w.y)
            return CGPoint(x: s.x, y: s.y)
        }
        let foot = cam.project(DGGround(distance: -at.z, x: at.x)), wide = R * foot.scale * 2
        c.fill(Path(ellipseIn: CGRect(x: foot.x - wide / 2, y: foot.y - wide * 0.16, width: wide, height: wide * 0.32)), with: .color(Self.color(skin.shade, 0.45)))
        let lit = b[.lit] > 0.5
        for f in SRDieGeometry.faces {
            let n = q.rotate(f.normal)
            guard M.dot(n, eye) > 0.05 else { continue }
            let mine = f.number == b.face, warm = SRDieSkin.warm(face: f.number, luck: b.luck) || mine && b[.lucky] > 0.5
            var path = Path()
            path.addLines(f.corners.map { screen(SRDieGeometry.vertices[$0]) })
            path.closeSubpath()
            let shade = 0.28 * (1 - M.clamp(0.5 + 0.5 * n.y + 0.2 * n.z, 0, 1)) + (lit && !mine ? 0.18 : 0)
            let base = warm || lit && mine ? "#14110f" : skin.body
            c.fill(path, with: .color(Self.color(SRDieSkin.mix(base, "#000000", shade))))
            c.stroke(path, with: .color(Self.color(lit && mine ? b.tone : warm ? skin.luck[max(0, min(4, b.luck - 1))] : skin.edge, 0.8)), lineWidth: 1.5)
            // 只写看得正的几面，斜着的写上去也认不出。
            guard M.dot(n, eye) > 0.45 else { continue }
            let mid = M.scale(f.normal, SRDieGeometry.inner), o = screen(mid), right = M.cross(f.up, f.normal)
            let x = screen(M.add(mid, right, 0.1)), y = screen(M.add(mid, f.up, -0.1))
            var g = c
            g.concatenate(CGAffineTransform(a: (x.x - o.x) / 10, b: (x.y - o.y) / 10, c: (y.x - o.x) / 10, d: (y.y - o.y) / 10, tx: o.x, ty: o.y))
            let ink = lit && mine ? b.tone : warm ? skin.luck[max(0, min(4, b.luck - 1))] : skin.ink
            let name = mine ? b.text ?? String(f.number) : String(f.number)
            g.draw(Text(name).font(Font(SRDieGlyphs.font(kind: skin.kind, size: name.count > 2 ? 40 : 54))).foregroundColor(Self.color(ink)), at: CGPoint(x: 0, y: 4))
        }
    }

    private static func color(_ hex: String, _ opacity: Double = 1) -> Color {
        let c = SRDieSkin.rgb(hex)
        return Color(.sRGB, red: c.x, green: c.y, blue: c.z, opacity: opacity)
    }
}
#endif
