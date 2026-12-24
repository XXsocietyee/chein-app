#if canImport(UIKit)
import CheinAssets
import MetalKit
import UIKit

/// 编译好的着色器和网格。编译一次就够，全程共用。
@MainActor final class SRDieGPU {
    let device: MTLDevice, queue: MTLCommandQueue, die: MTLRenderPipelineState, ground: MTLRenderPipelineState, mesh: MTLBuffer, sampler: MTLSamplerState
    /// 水里的倒影：照得清的、石砖上拉糊的。编不出来就没有倒影，骰子照画。
    let twin: MTLRenderPipelineState?, smear: MTLRenderPipelineState?
    static let format = MTLPixelFormat.bgra8Unorm, samples = 4

    private static var loading: Task<SRDieGPU?, Never>?
    static func load() async -> SRDieGPU? {
        if let loading { return await loading.value }
        let t = Task { await make() }
        loading = t
        let g = await t.value
        if g == nil { loading = nil }      // 这次没成，下次进来再试
        return g
    }

    private static func make() async -> SRDieGPU? {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), device.supportsTextureSampleCount(samples) else { return nil }
        let vertices = await Task.detached(priority: .userInitiated) { SRDieMesh.vertices }.value
        guard let mesh = device.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Float>.stride, options: .storageModeShared) else { return nil }
        let s = MTLSamplerDescriptor()
        s.minFilter = .linear
        s.magFilter = .linear
        guard let sampler = device.makeSamplerState(descriptor: s) else { return nil }
        do {
            let library = try await device.makeLibrary(source: SRDieShader.source, options: nil)
            func pipeline(_ v: String, _ f: String, blends: Bool) async throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: v)
                d.fragmentFunction = library.makeFunction(name: f)
                d.rasterSampleCount = samples
                let c = d.colorAttachments[0]
                c?.pixelFormat = format
                // 骰子是实的，直接盖上去；影子的颜色已经乘过透明度，边上才不会有黑边。
                c?.isBlendingEnabled = blends
                c?.sourceRGBBlendFactor = .one
                c?.sourceAlphaBlendFactor = .one
                c?.destinationRGBBlendFactor = .oneMinusSourceAlpha
                c?.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                return try await device.makeRenderPipelineState(descriptor: d)
            }
            let die = try await pipeline(SRDieShader.vertex, SRDieShader.fragment, blends: false), ground = try await pipeline(SRDieShader.groundVertex, SRDieShader.groundFragment, blends: true)
            let twin = try? await pipeline(SRDieShader.twinVertex, SRDieShader.twinFragment, blends: true), smear = try? await pipeline(SRDieShader.twinVertex, SRDieShader.smearFragment, blends: true)
            return SRDieGPU(device: device, queue: queue, die: die, ground: ground, twin: twin, smear: smear, mesh: mesh, sampler: sampler)
        } catch {
            return nil
        }
    }

    private init(device: MTLDevice, queue: MTLCommandQueue, die: MTLRenderPipelineState, ground: MTLRenderPipelineState, twin: MTLRenderPipelineState?, smear: MTLRenderPipelineState?, mesh: MTLBuffer, sampler: MTLSamplerState) {
        self.device = device; self.queue = queue; self.die = die; self.ground = ground; self.twin = twin; self.smear = smear; self.mesh = mesh; self.sampler = sampler
    }
}

/// 每一帧：先让动作走一步，再把两颗骰子和它们脚下的影子画上去。
@MainActor final class SRDieRenderer: NSObject, MTKViewDelegate {
    private let stage: SRDieStage
    private weak var view: MTKView?
    private var gpu: SRDieGPU?, glyphs: SRDieGlyphs?, uniforms: MTLBuffer?, puddles: MTLTexture?
    private var pending: [String] = [], last: CFTimeInterval?, turn = 0, loading: Task<Void, Never>?
    private(set) var running = false
    private let gate = DispatchSemaphore(value: SRDieRenderer.frames)
    private static let frames = 3, slotSize = 512
    /// 一帧最多几包：两颗，水里再各一颗。
    private static let slots = 4

    init(stage: SRDieStage) { self.stage = stage }

    func start(_ view: MTKView) {
        self.view = view
        view.isPaused = true
        stage.rendererDidStart(self)
        loading = Task { [weak self] in
            guard let kind = self?.stage.skin.kind else { return }
            guard let gpu = await SRDieGPU.load(), let glyphs = await SRDieGlyphs.load(kind: kind, device: gpu.device),
                  let buffer = gpu.device.makeBuffer(length: Self.frames * Self.slots * Self.slotSize, options: .storageModeShared) else {
                if !Task.isCancelled { self?.stage.rendererDidFail() }
                return
            }
            guard let self, !Task.isCancelled, let view = self.view else { return }
            self.gpu = gpu
            self.glyphs = glyphs
            self.uniforms = buffer
            self.puddles = self.stage.scene?.puddles.flatMap { CheinAssets.uiImage($0)?.cgImage }.flatMap { SRGroundPuddles.texture(gpu.device, $0) }
            self.pending.forEach(glyphs.prepare)
            self.pending = []
            view.device = gpu.device
            self.running = true
            self.wake()
        }
    }

    /// 离开：停表，放掉画布、贴图、缓冲。
    func stop() {
        loading?.cancel()
        loading = nil
        running = false
        view?.isPaused = true
        view?.delegate = nil
        view?.releaseDrawables()
        view = nil
        gpu = nil; glyphs = nil; uniforms = nil; puddles = nil
        stage.rendererDidStop(self)
    }

    func wake() {
        guard running, let view, view.isPaused else { return }
        last = nil
        view.isPaused = false
    }

    func prepare(_ text: String) { if let glyphs { glyphs.prepare(text) } else { pending.append(text) } }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { wake() }

    func draw(in view: MTKView) {
        guard running, let gpu, let glyphs, let uniforms else { return }
        let now = CACurrentMediaTime(), dt = last.map { min(0.05, max(0.001, now - $0)) } ?? 1 / 120.0
        last = now
        pace(view, stage.advance(dt))
        // 显卡还没腾出手就跳过这一帧，不在主线程等。
        guard gate.wait(timeout: .now()) == .success else { return }
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let buffer = gpu.queue.makeCommandBuffer(), let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        turn = (turn + 1) % Self.frames
        var count = 0
        func load(_ u: SRDieUniform) {
            uniforms.contents().storeBytes(of: u, toByteOffset: (turn * Self.slots + count) * Self.slotSize, as: SRDieUniform.self)
            count += 1
        }
        // 两颗都是实的，各画一次：远的先画，近的盖在上面。
        let p = stage.player.motion, rival = stage.rival.flatMap { $0.motion.size > 0.001 ? $0 : nil }, isBehind = p.visible && (rival.map { p.position.z < $0.motion.position.z } ?? false)
        func loadPlayer() { load(p.body.uniform(position: p.middle, rotation: p.rotation, scale: SRDieMotion.radius * p.size, camera: stage.seen, near: p.near, height: p.body.lift * 2 * SRDieMotion.radius, slot: glyphs.slot)) }
        if isBehind { loadPlayer() }
        if let r = rival { load(r.motion.body.uniform(position: r.motion.position, rotation: r.motion.rotation, scale: r.motion.radius, camera: stage.seen, slot: glyphs.slot)) }
        if p.visible, !isBehind { loadPlayer() }
        let dice = count
        e.setFrontFacing(.counterClockwise)
        e.setVertexBuffer(gpu.mesh, offset: 0, index: 0)
        // 水里的先画，影子和骰子压在它上面。手里那颗换了镜头，水里的一律照场景那一套，才和地对得上。
        if let scene = stage.scene, let puddles, let twin = scene.isSmeared ? gpu.smear : gpu.twin {
            if let r = rival { load(r.motion.body.uniform(position: r.motion.position, rotation: r.motion.rotation, scale: r.motion.radius, camera: stage.seen, slot: glyphs.slot)) }
            if p.visible { load(p.body.uniform(position: p.middle, rotation: p.rotation, scale: SRDieMotion.radius * p.size, camera: stage.seen, slot: glyphs.slot)) }
            reflect(e, scene, puddles, twin, view, from: dice, to: count, time: stage.reduced ? 0 : now)
        }
        e.setRenderPipelineState(gpu.ground)
        for i in 0..<dice {
            let o = (turn * Self.slots + i) * Self.slotSize
            e.setVertexBuffer(uniforms, offset: o, index: 1)
            e.setFragmentBuffer(uniforms, offset: o, index: 1)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        // 二十面体是凸的，只画正面、不混，就看不见背面和后面的地；用不着深度图。
        e.setRenderPipelineState(gpu.die)
        e.setCullMode(.back)
        e.setFragmentTexture(glyphs.texture, index: 0)
        e.setFragmentSamplerState(gpu.sampler, index: 0)
        for i in 0..<dice {
            let o = (turn * Self.slots + i) * Self.slotSize
            e.setVertexBuffer(uniforms, offset: o, index: 1)
            e.setFragmentBuffer(uniforms, offset: o, index: 1)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: SRDieMesh.count)
        }
        e.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }

    /// 绕水面翻过来，正面就成了背面，所以反着剔。
    private func reflect(_ e: MTLRenderCommandEncoder, _ scene: SRScenePictures.Scene, _ puddles: MTLTexture, _ twin: MTLRenderPipelineState, _ view: MTKView, from: Int, to: Int, time: Double) {
        guard let gpu, let glyphs, let uniforms, from < to else { return }
        let box = SRScenePictures.place(scene.layers, camera: stage.seen, still: stage.reduced).whole
        let wet = scene.wet * (1 - 0.6 * min(1, max(0, stage.dusk)))
        let pack = [SIMD4<Float>(Float(box.x), Float(box.y), Float(box.width), Float(box.height)),
                    SIMD4<Float>(Float(wet), Float(view.drawableSize.width / max(1, view.bounds.width)), Float(time.truncatingRemainder(dividingBy: 900)), scene.isSmeared ? 1.5 : 1)]
        let length = pack.count * MemoryLayout<SIMD4<Float>>.stride
        e.setRenderPipelineState(twin)
        e.setCullMode(.front)
        e.setVertexBytes(pack, length: length, index: 2)
        e.setFragmentBytes(pack, length: length, index: 2)
        e.setFragmentTexture(glyphs.texture, index: 0)
        e.setFragmentTexture(puddles, index: 1)
        e.setFragmentSamplerState(gpu.sampler, index: 0)
        for i in from..<to {
            let o = (turn * Self.slots + i) * Self.slotSize
            e.setVertexBuffer(uniforms, offset: o, index: 1)
            e.setFragmentBuffer(uniforms, offset: o, index: 1)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: SRDieMesh.count)
        }
        e.setCullMode(.none)
    }

    private func pace(_ view: MTKView, _ tempo: SRDieTempo) {
        switch tempo {
        case .still: view.isPaused = true
        case .shimmer: if view.preferredFramesPerSecond != 30 { view.preferredFramesPerSecond = 30 }
        case .lively:
            let top = view.window?.windowScene?.screen.maximumFramesPerSecond ?? 60
            if view.preferredFramesPerSecond != top { view.preferredFramesPerSecond = top }
        }
    }
}
#endif
