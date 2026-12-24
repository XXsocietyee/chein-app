#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 编译好的着色器，整个 App 只编一次。编不出来就是 nil，界面退到二维画法，流程照走。
final class SRWinKit: @unchecked Sendable {
    let device: MTLDevice, queue: MTLCommandQueue
    let scene: MTLRenderPipelineState, fan: MTLRenderPipelineState, air: MTLRenderPipelineState
    let steps: MTLRenderPipelineState, dust: MTLRenderPipelineState, puff: MTLRenderPipelineState, pet: MTLRenderPipelineState, dye: MTLRenderPipelineState
    static let format = MTLPixelFormat.bgra8Unorm
    static let shared: SRWinKit? = SRWinKit()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: SRWinShader.source, options: nil) else { return nil }
        func pipeline(_ vertex: String, _ fragment: String) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            guard let color = d.colorAttachments[0], d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            color.pixelFormat = Self.format
            color.isBlendingEnabled = true // 着色器给的是乘过透明度的颜色，光是只加不盖
            color.sourceRGBBlendFactor = .one; color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha; color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let scene = pipeline("srWinFull", "srWinScene"), let fan = pipeline("srWinFull", "srWinFan"), let air = pipeline("srWinFull", "srWinAir"),
              let steps = pipeline("srWinStep", "srWinStepLight"), let dust = pipeline("srWinDust", "srWinDustLight"), let puff = pipeline("srWinPuff", "srWinPuffLight"), let pet = pipeline("srWinPet", "srWinPetLight"), let dye = pipeline("srWinPet", "srWinDye") else { return nil }
        self.device = device; self.queue = queue
        self.scene = scene; self.fan = fan; self.air = air; self.steps = steps; self.dust = dust; self.puff = puff; self.pet = pet; self.dye = dye
    }

    /// 尘 900 粒往四面八方，雪 620 粒贴着地往外掀；纸和城市没有。
    func grains(_ look: DGLook) -> (buffer: MTLBuffer, count: Int)? {
        guard look == .stardust || look == .survival else { return nil }
        let snow = look == .survival, count = snow ? 620 : 900
        var random = DGRandom(seed: 20), data: [SIMD4<Float>] = []
        func u() -> Double { Double.random(in: 0..<1, using: &random) }
        data.reserveCapacity(count * 2)
        for _ in 0..<count {
            let a = u() * 2 * .pi, y = snow ? 0 : u() * 2 - 1, c = (1 - y * y).squareRoot()
            data.append(SIMD4(Float(cos(a) * c), Float(y), Float(sin(a) * c), 0))
            data.append(SIMD4(Float(snow ? pow(u(), 1.5) : 0.25 + 0.75 * u().squareRoot()), Float(u()), Float(u()), Float(u())))
        }
        guard let buffer = device.makeBuffer(bytes: data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared) else { return nil }
        return (buffer, count)
    }
}

/// 透明的一层。自己没有钟，由 SRWinStage 叫一次画一次；没在演就藏起来。
final class SRWinSurface: MTKView {
    enum Part { case back, front }
    /// 四边多画一圈：镜头往后弹那一下，边上不露。
    static let bleed = 28.0

    private let kit: SRWinKit, part: Part, gate = DispatchSemaphore(value: 2)
    private var grains: (buffer: MTLBuffer, count: Int)?
    private weak var stage: SRWinStage?

    init(kit: SRWinKit, part: Part, stage: SRWinStage) {
        self.kit = kit; self.part = part; self.stage = stage
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SRWinKit.format
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = false; isHidden = true
        if part == .front { grains = kit.grains(stage.look) }
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        contentScaleFactor = min(2, window.screen.scale)   // 光是糊的，两倍就够，省一半多的显卡
        stage?.redraw()
    }
    override func layoutSubviews() { super.layoutSubviews(); stage?.redraw() }

    func stop() { stage?.remove(self); stage = nil; grains = nil; releaseDrawables() }

    /// 画一帧；stage 没东西可画就擦干净、藏起来。
    func show(_ isOn: Bool) {
        guard isOn || !isHidden, window != nil else { return }
        draw()
        isHidden = !isOn
    }

    override func draw(_ rect: CGRect) {
        // 显卡还没腾出手就跳过这一帧，不在主线程等。
        guard bounds.width > 1, bounds.height > 1, gate.wait(timeout: .now()) == .success else { return }
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable,
              let buffer = kit.queue.makeCommandBuffer() else { gate.signal(); return }
        let picture = stage?.light == nil ? nil : stage?.petTexture(kit.device, buffer)
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        if let stage, let light = stage.light, let picture {
            encoder.setFragmentTexture(picture, index: 0)
            stage.fill(pixelsPerPoint: Double(drawableSize.width / bounds.width))
            stage.slots.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else { return }
                encoder.setVertexBytes(base, length: bytes.count, index: 0)
                encoder.setFragmentBytes(base, length: bytes.count, index: 0)
            }
            if part == .back { back(encoder, stage, light) } else { front(encoder, stage, light) }
        }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }

    private func back(_ encoder: MTLRenderCommandEncoder, _ stage: SRWinStage, _ light: SRWinLight) {
        encoder.setRenderPipelineState(kit.scene)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if light.steps > 0.004, !stage.stones.isEmpty {
            encoder.setRenderPipelineState(kit.steps)
            stage.stones.withUnsafeBytes { bytes in if let base = bytes.baseAddress { encoder.setVertexBytes(base, length: bytes.count, index: 1) } }
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: stage.stones.count)
        }
        if light.fan > 0.01 {
            encoder.setRenderPipelineState(kit.fan)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        // 掷出 20：光从骰子后面往外散，不盖数字。
        if light.isTwenty { air(encoder, light) }
    }

    private func front(_ encoder: MTLRenderCommandEncoder, _ stage: SRWinStage, _ light: SRWinLight) {
        if stage.paintsPet(light) {
            encoder.setRenderPipelineState(kit.pet)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        if (0...0.6).contains(light.rivalPuff) || (0...0.6).contains(light.petPuff) {
            encoder.setRenderPipelineState(kit.puff)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 4)
        }
        if light.dust > 0.004, light.since > 0, let grains {
            encoder.setRenderPipelineState(kit.dust)
            encoder.setVertexBuffer(grains.buffer, offset: 0, index: 1)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: grains.count)
        }
        if !light.isTwenty { air(encoder, light) }
    }

    private func air(_ encoder: MTLRenderCommandEncoder, _ light: SRWinLight) {
        guard light.core > 0.004 || light.veil > 0.004 else { return }
        encoder.setRenderPipelineState(kit.air)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
}

struct SRWinMetal: UIViewRepresentable {
    let kit: SRWinKit, part: SRWinSurface.Part, stage: SRWinStage
    func makeUIView(context: Context) -> SRWinSurface {
        let view = SRWinSurface(kit: kit, part: part, stage: stage)
        stage.add(view)
        return view
    }
    func updateUIView(_ view: SRWinSurface, context: Context) {}
    static func dismantleUIView(_ view: SRWinSurface, coordinator: ()) { view.stop() }
}
#endif
