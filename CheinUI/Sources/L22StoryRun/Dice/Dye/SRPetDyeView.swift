#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 骰子照在宠物身上的光：垫在骰子下面、宠物上面的一层。自己没有钟，宠物或骰子动了才重画。
struct SRPetDyeLayer: View {
    let dice: SRDieStage
    @ObservedObject var pet: SRPetController
    @ObservedObject var win: SRWinStage
    let tone: SRGroundTone
    @State private var kit: SRWinKit?

    var body: some View {
        // 闻自己那颗时整只翻过来，光也得跟着翻。
        let isTurned = win.outside.petFlip && pet.bubble == nil && !pet.walk.isWalking
        ZStack {
            if let kit { SRPetDyeMetal(kit: kit, dice: dice, pet: pet, dark: SRPetDye.dark(look: tone.look, ground: tone.ground), isTurned: isTurned) }
        }
        .frame(width: pet.camera.width, height: pet.camera.height)
        .opacity(pet.isHandedOver ? 0 : 1).animation(nil, value: pet.isHandedOver)
        .allowsHitTesting(false).accessibilityHidden(true)
        .task { kit = await Task.detached(priority: .userInitiated) { SRWinKit.shared }.value }
    }
}

private struct SRPetDyeMetal: UIViewRepresentable {
    let kit: SRWinKit, dice: SRDieStage, pet: SRPetController, dark: Double, isTurned: Bool
    func makeUIView(context: Context) -> SRPetDyeSurface { SRPetDyeSurface(kit: kit, dice: dice, pet: pet, dark: dark) }
    func updateUIView(_ view: SRPetDyeSurface, context: Context) { if view.isTurned != isTurned { view.isTurned = isTurned; view.setNeedsDisplay() } }
    static func dismantleUIView(_ view: SRPetDyeSurface, coordinator: ()) { view.stop() }
}

final class SRPetDyeSurface: MTKView {
    private let kit: SRWinKit, dark: Double, gate = DispatchSemaphore(value: 2)
    private weak var dice: SRDieStage?
    private weak var pet: SRPetController?
    private var picture: SRWinPetPicture?
    var isTurned = false

    init(kit: SRWinKit, dice: SRDieStage, pet: SRPetController, dark: Double) {
        self.kit = kit; self.dice = dice; self.pet = pet; self.dark = dark
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SRWinKit.format
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = true   // 一帧里叫几次都只画一次
        picture = SRWinPetPicture(device: kit.device, shape: pet.shape, side: 512)
        pet.onDraw = { [weak self] in self?.setNeedsDisplay() }
        dice.onDraw = { [weak self] in self?.setNeedsDisplay() }
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        contentScaleFactor = min(2, window.screen.scale)
        setNeedsDisplay()
    }
    override func layoutSubviews() { super.layoutSubviews(); setNeedsDisplay() }

    func stop() { pet?.onDraw = nil; dice?.onDraw = nil; picture = nil; releaseDrawables() }

    override func draw(_ rect: CGRect) {
        guard window != nil, bounds.width > 1, bounds.height > 1, let dice, let pet, let picture, gate.wait(timeout: .now()) == .success else { return }
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = kit.queue.makeCommandBuffer() else { gate.signal(); return }
        let layers = pet.picture
        picture.update(layers); picture.prepare(buffer)
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        if !layers.isEmpty, !pet.isHandedOver {
            var pose = pet.pose
            if isTurned { pose.flipped.toggle() }
            let (a, b) = dice.lamps(on: pet.spot)
            let slots = SRPetDye.slots(a, b, dark: dark, pose: pose, spot: pet.spot, camera: pet.camera, pixelsPerPoint: Double(drawableSize.width / bounds.width))
            slots.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else { return }
                encoder.setVertexBytes(base, length: bytes.count, index: 0)
                encoder.setFragmentBytes(base, length: bytes.count, index: 0)
            }
            encoder.setFragmentTexture(picture.texture, index: 0)
            encoder.setRenderPipelineState(kit.dye)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }
}

extension SRDieStage {
    /// 你那颗、它那颗此刻照过来的光；没摆出来的不亮。
    func lamps(on pet: DGGround) -> (SRPetDye.Lamp, SRPetDye.Lamp) {
        let p = player.motion
        let mine = p.visible ? SRPetDye.Lamp.make(place: p.position, light: p.body.floorLight, size: 1, gain: SRPetDye.mine, pet: pet) : SRPetDye.Lamp()
        let his = rival.map { r in SRPetDye.Lamp.make(place: r.motion.position, light: r.motion.body.floorLight, size: r.motion.size, gain: SRPetDye.his, pet: pet) }
        return (mine, his ?? SRPetDye.Lamp())
    }
}
#endif
