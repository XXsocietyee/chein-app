#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 编译好的着色器、丝和星，整个 App 只做一次。编不出来就是 nil，退到二维画法。
final class SREntranceStardustKit: @unchecked Sendable {
    let device: MTLDevice, queue: MTLCommandQueue
    let hole: MTLRenderPipelineState, copy: MTLRenderPipelineState, dash: MTLRenderPipelineState, lamp: MTLRenderPipelineState
    let silk: MTLTexture, sky = SREntranceStardustSky()
    static let format = MTLPixelFormat.bgra8Unorm
    static let shared: SREntranceStardustKit? = SREntranceStardustKit()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: SREntranceStardustShader.source, options: nil) else { return nil }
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
        guard let hole = pipeline("srStardustFull", "srStardustHole"), let copy = pipeline("srStardustFull", "srStardustCopy"),
              let dash = pipeline("srStardustDash", "srStardustDashInk"), let lamp = pipeline("srStardustLamp", "srStardustLampInk"),
              let silk = Self.texture(device, queue, .rg8Unorm, SREntranceStardustInk.threadWidth, SREntranceStardustInk.threadHeight, SREntranceStardustInk.threads()) else { return nil }
        self.device = device; self.queue = queue; self.hole = hole; self.copy = copy; self.dash = dash; self.lamp = lamp; self.silk = silk
    }

    /// 一张带缩小版的贴图。bytes 左上角在先，一行挨一行。
    static func texture(_ device: MTLDevice, _ queue: MTLCommandQueue, _ format: MTLPixelFormat, _ width: Int, _ height: Int, _ bytes: [UInt8]) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: true)
        d.usage = .shaderRead
        guard let out = device.makeTexture(descriptor: d) else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: bytes.count / height)
        if let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit()
        }
        return out
    }

    /// 图画进 rect，取出 RGBA。
    static func pixels(_ image: CGImage, _ width: Int, _ height: Int, in rect: CGRect) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.interpolationQuality = .high
            context.draw(image, in: rect)
        }
        return bytes
    }
}

/// 透明的一层。自己没有钟，外面给一个毫秒数就画一次；到头就藏起来，露出底下真的掷骰屏。
final class SREntranceStardustSurface: MTKView {
    private let kit: SREntranceStardustKit, input: SREntranceInput, share: SREntranceShare, gate = DispatchSemaphore(value: 2)
    private let page: MTLTexture?, ring: MTLTexture?, tone: SIMD3<Double>, rays: [MTLTexture], dashes: [MTLBuffer]
    private var layers: SREntranceLayer, soft: MTLTexture?, turn = 0, ms = 0.0, slots = [SIMD4<Float>](repeating: .zero, count: SREntranceStardustShader.slots)

    init(kit: SREntranceStardustKit, input: SREntranceInput, layer layers: SREntranceLayer, share: SREntranceShare) {
        self.kit = kit; self.input = input; self.layers = layers; self.share = share
        let w = input.page.width, h = input.page.height, side = SREntranceStardustInk.coverSide, cover = input.cover
        // 后面那层只有星，用不着票夹那张图
        page = !layers.hasFront ? nil : SREntranceStardustKit.texture(kit.device, kit.queue, .rgba8Unorm, w, h, SREntranceStardustKit.pixels(input.page, w, h, in: CGRect(x: 0, y: 0, width: w, height: h)))
        let zoom = max(Double(side) / Double(cover.width), Double(side) / Double(cover.height) * 0.67), wide = Double(cover.width) * zoom, tall = Double(cover.height) * zoom
        let made = SREntranceStardustInk.ring(cover: SREntranceStardustKit.pixels(cover, side, side, in: CGRect(x: (Double(side) - wide) / 2, y: (Double(side) - tall) / 2, width: wide, height: tall)))
        ring = SREntranceStardustKit.texture(kit.device, kit.queue, .rgba8Unorm, SREntranceStardustInk.ringWidth, SREntranceStardustInk.ringHeight, made.pixels)
        tone = made.tone
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg16Float, width: SREntranceStardustRays.width, height: SREntranceStardustRays.height, mipmapped: false)
        d.usage = .shaderRead
        // 两份轮着用：上一格显卡还在读，这一格写另一份。
        rays = (0..<2).compactMap { _ in kit.device.makeTexture(descriptor: d) }
        dashes = (0..<2).compactMap { _ in kit.device.makeBuffer(length: SREntranceStardustSky.most * MemoryLayout<SREntranceStardustDash>.stride, options: .storageModeShared) }
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SREntranceStardustKit.format
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = false
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        contentScaleFactor = min(2, window.screen.scale)   // 和网页一样最多两倍，三倍时头一秒多太重
        show(ms, layers)
    }
    override func layoutSubviews() { super.layoutSubviews(); show(ms, layers) }

    func show(_ ms: Double, _ layer: SREntranceLayer) {
        self.ms = ms; layers = layer
        // 掉进洞里那一段全在前面那层，星迎面过来那一段在后面那层
        isHidden = ms >= SREntranceStardustPath.touch || layers == (ms < SREntranceStardustPath.hand ? .back : .front)
        if layers == .back { DispatchQueue.main.async { [share] in share.ready() } }
        if !isHidden, window != nil { draw() }
    }

    override func draw(_ rect: CGRect) {
        // 显卡还没腾出手就跳过这一帧，不在主线程等。
        guard bounds.width > 1, bounds.height > 1, rays.count == 2, dashes.count == 2, gate.wait(timeout: .now()) == .success else { return }
        let isFalling = ms < SREntranceStardustPath.hand
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: isFalling ? 1 : 0)
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = kit.queue.makeCommandBuffer() else { gate.signal(); return }
        turn = 1 - turn
        let scale = Double(drawableSize.width) / Double(input.size.width), rush = isFalling ? fall() : land(), stars = isFalling || layers.hasBack ? rush : []
        // 页还看得清字的时候画满；散开以后洞画一半大再放大，星和灯照样画满。
        let half = isFalling && ms >= 1300 ? softTexture() : nil
        if let half {
            let small = MTLRenderPassDescriptor()
            small.colorAttachments[0].texture = half
            small.colorAttachments[0].loadAction = .clear
            small.colorAttachments[0].storeAction = .store
            small.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            if let encoder = buffer.makeRenderCommandEncoder(descriptor: small) {
                slots[4].y = Float(Double(half.width) / Double(input.size.width))
                load(encoder)
                paintHole(encoder)
                encoder.endEncoding()
            }
        }
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        slots[4].y = Float(scale)
        load(encoder)
        if !stars.isEmpty {
            stars.withUnsafeBytes { bytes in if let base = bytes.baseAddress { dashes[turn].contents().copyMemory(from: base, byteCount: bytes.count) } }
            encoder.setRenderPipelineState(kit.dash)
            encoder.setVertexBuffer(dashes[turn], offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: stars.count)
        }
        // 第一帧就是票夹那张图，一个点都不动。
        if let still = half ?? (ms <= 0 ? page : nil) {
            encoder.setRenderPipelineState(kit.copy)
            encoder.setFragmentTexture(still, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        } else if isFalling { paintHole(encoder) }
        if slots[11].w > 0, isFalling || layers.hasBack {
            encoder.setRenderPipelineState(kit.lamp)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }

    private func load(_ encoder: MTLRenderCommandEncoder) {
        slots.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return }
            encoder.setVertexBytes(base, length: bytes.count, index: 0)
            encoder.setFragmentBytes(base, length: bytes.count, index: 0)
        }
    }

    private func paintHole(_ encoder: MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(kit.hole)
        for (i, texture) in [rays[turn], kit.silk, ring, page].enumerated() { encoder.setFragmentTexture(texture, index: i) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    private func softTexture() -> MTLTexture? {
        let w = Int(drawableSize.width / 2), h = Int(drawableSize.height / 2)
        if let soft, soft.width == w, soft.height == h { return soft }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: SREntranceStardustKit.format, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        soft = kit.device.makeTexture(descriptor: d)
        return soft
    }

    private func f(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }

    /// 掉进洞里那一段的数，给出星。
    private func fall() -> [SREntranceStardustDash] {
        let path = SREntranceStardustPath.self, smooth = path.smooth, hand = path.hand, size = input.size, ticket = CGPoint(x: input.ticket.midX, y: input.ticket.midY)
        let shot = path.shot(at: ms), lens = SREntranceStardustRays(distance: shot.distance, table: true), focal = path.lens(at: ms, ticket: ticket, in: size), hole = path.hole(at: ms, ticket: ticket, in: size)
        let table = lens.table.map { SIMD2(Float16($0.x), Float16($0.y)) }
        rays[turn].replace(region: MTLRegionMake2D(0, 0, SREntranceStardustRays.width, SREntranceStardustRays.height), mipmapLevel: 0, withBytes: table, bytesPerRow: SREntranceStardustRays.width * MemoryLayout<SIMD2<Float16>>.stride)
        let rim = smooth(0, 160, ms) * (1 - smooth(hand - 20, hand - 2, ms)), cloud = smooth(900, 2000, ms) * (1 - smooth(hand - 60, hand - 2, ms)) * min(3, pow(1 - 1 / shot.distance, -0.6))
        slots[0] = f(size.width, size.height, hole.x, hole.y)
        slots[1] = f(shot.distance, lens.hole, lens.sky, focal)
        slots[2] = f(sin(shot.tilt * .pi / 180), cos(shot.tilt * .pi / 180), shot.gone, shot.twist)
        slots[3] = f(shot.spin, shot.disc * (1 - smooth(hand - 30, hand - 2, ms)), shot.orbit * .pi / 180, focal * tan(min(lens.hole, 1.5)) / 2.598)
        slots[4] = f(shot.eat, 0, shot.shred, 1 - smooth(2450, 2600, ms))
        slots[5] = f(tone.x, tone.y, tone.z, rim)
        for (i, axis) in shot.axes.enumerated() { slots[6 + i] = f(axis.x, axis.y, axis.z, i == 0 ? cloud : 0) }
        slots[10] = .zero
        light(path.drop(at: hand, in: size), at: hole, zoom: path.mix(0.16, 1, pow(ms / hand, 2.4)), alpha: smooth(150, 700, ms))
        return kit.sky.around(ms, rays: lens, tone: tone, ticket: ticket, in: size)
    }

    /// 迎着阿蓬掉那一段的数，给出星。
    private func land() -> [SREntranceStardustDash] {
        let path = SREntranceStardustPath.self, size = input.size, drop = path.drop(at: ms, in: size), bare = path.bare(drop)
        slots[0] = f(size.width, size.height, 0, 0)
        slots[10] = f(0, 0, bare.sky, 0)
        light(drop, at: drop.lamp, zoom: 1, alpha: 1 - drop.known)
        return kit.sky.rush(ms, in: size)
    }

    /// 远得看不出是谁的时候，阿蓬只是一点光。
    private func light(_ drop: SREntranceStardustDrop, at: CGPoint, zoom: Double, alpha: Double) {
        slots[11] = f(at.x, at.y, (26 + drop.tall * 0.8) * zoom, alpha)
        slots[12] = f(1, 0.42, 0.08, 0)
    }
}

struct SREntranceStardustMetal: UIViewRepresentable {
    let kit: SREntranceStardustKit, input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare
    func makeUIView(context: Context) -> SREntranceStardustSurface { SREntranceStardustSurface(kit: kit, input: input, layer: layer, share: share) }
    func updateUIView(_ view: SREntranceStardustSurface, context: Context) { view.show(ms, layer) }
    static func dismantleUIView(_ view: SREntranceStardustSurface, coordinator: ()) { view.releaseDrawables() }
}
#endif
