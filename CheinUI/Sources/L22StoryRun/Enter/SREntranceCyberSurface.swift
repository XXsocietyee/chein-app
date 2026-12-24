#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 编译好的着色器、盖好的街、画好的料，整个 App 只做一次。做不出来就是 nil，界面退到不用显卡的画法。
final class SREntranceCyberKit: @unchecked Sendable {
    typealias Path = SREntranceCyberPath
    static let shared: SREntranceCyberKit? = SREntranceCyberKit()
    static let format = MTLPixelFormat.bgra8Unorm, samples = 4, rain = 520
    let device: MTLDevice, queue: MTLCommandQueue
    let sky: MTLRenderPipelineState, town: MTLRenderPipelineState, mirrored: MTLRenderPipelineState, floor: MTLRenderPipelineState, mirror: MTLRenderPipelineState
    let drops: MTLRenderPipelineState, puff: MTLRenderPipelineState, beam: MTLRenderPipelineState, page: MTLRenderPipelineState, leaf: MTLRenderPipelineState, leak: MTLRenderPipelineState
    /// 挡别人也被挡；只被挡；谁也不管。
    let solid: MTLDepthStencilState, behind: MTLDepthStencilState, free: MTLDepthStencilState
    let street: MTLBuffer, count: Int, drizzle: MTLBuffer, mat: MTLTexture
    let signs: [SREntranceCyberStreet.Sign], puffs: [SREntranceCyberStreet.Puff]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), device.supportsTextureSampleCount(Self.samples),
              let library = try? device.makeLibrary(source: SREntranceCyberShader.source, options: nil) else { return nil }
        func pipeline(_ vertex: String, _ fragment: String, _ samples: Int = SREntranceCyberKit.samples) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            guard let color = d.colorAttachments[0], d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            d.rasterSampleCount = samples
            d.depthAttachmentPixelFormat = .depth32Float
            color.pixelFormat = Self.format
            color.isBlendingEnabled = true
            color.sourceRGBBlendFactor = .one; color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha; color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        func depth(_ compare: MTLCompareFunction, _ writes: Bool) -> MTLDepthStencilState? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = compare; d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        guard let sky = pipeline("cyFull", "cySky"), let town = pipeline("cyTown", "cyTownLight"), let mirrored = pipeline("cyTown", "cyTownLight", 1), let floor = pipeline("cyFloor", "cyFloorLight"), let mirror = pipeline("cyFull", "cyMirror"),
              let drops = pipeline("cyRain", "cyRainLight"), let puff = pipeline("cyPuff", "cyPuffLight"), let beam = pipeline("cyBeam", "cyBeamLight"), let page = pipeline("cyPage", "cyPageLight"), let leaf = pipeline("cyLeaf", "cyLeafLight"), let leak = pipeline("cyFull", "cyLeak"),
              let solid = depth(.less, true), let behind = depth(.less, false), let free = depth(.always, false) else { return nil }
        let built = SREntranceCyberStreet()
        var random = SREntranceCyberRandom(9)
        let rain: [Float] = (0..<Self.rain * 4).map { _ in Float(random.next()) }
        guard let street = device.makeBuffer(bytes: built.vertices, length: built.vertices.count * MemoryLayout<Float>.stride, options: .storageModeShared),
              let drizzle = device.makeBuffer(bytes: rain, length: rain.count * MemoryLayout<Float>.stride, options: .storageModeShared),
              let paint = SREntranceCyberPaint(), let mat = Self.texture(paint.atlas, device, queue, isMipmapped: true) else { return nil }
        self.device = device; self.queue = queue
        self.sky = sky; self.town = town; self.mirrored = mirrored; self.floor = floor; self.mirror = mirror; self.drops = drops; self.puff = puff; self.beam = beam; self.page = page; self.leaf = leaf; self.leak = leak
        self.solid = solid; self.behind = behind; self.free = free
        self.street = street; count = built.vertices.count / SREntranceCyberStreet.stride; self.drizzle = drizzle; self.mat = mat
        signs = built.signs; puffs = built.puffs
    }

    static func texture(_ context: CGContext, _ device: MTLDevice, _ queue: MTLCommandQueue, isMipmapped: Bool) -> MTLTexture? {
        let w = context.width, h = context.height, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: isMipmapped)
        d.usage = .shaderRead; d.storageMode = .shared
        guard let out = device.makeTexture(descriptor: d), let bytes = context.data else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: context.bytesPerRow)
        if isMipmapped, let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() { blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit() }
        return out
    }
}

/// 画布。没有自己的钟，外面给一个毫秒数就画那一刻；停下来以后藏起来，只剩底下真的那一屏。
final class SREntranceCyberSurface: MTKView {
    private typealias Path = SREntranceCyberPath
    /// 票夹页切成四块，门一开就往四边让。side 是票两边那两张。
    private struct Piece { var rect: CGRect, bright: Double, rim: Double, shadow: Double }

    var ms = 0.0 { didSet { if ms != oldValue { show() } } }
    private let kit: SREntranceCyberKit, size: CGSize, ticket: CGRect, walk: Path.Walk, camera: DGCamera, gate = DispatchSemaphore(value: 2)
    private let page: MTLTexture?, leaves: MTLBuffer?, pieces: [Piece]
    private var slots = [SIMD4<Float>](repeating: .zero, count: SREntranceCyberShader.slots)
    private var pool: (color: MTLTexture, depth: MTLTexture)?

    init(kit: SREntranceCyberKit, input: SREntranceInput) {
        self.kit = kit; size = input.size; ticket = input.ticket
        walk = Path.Walk(size: input.size, ticket: input.ticket, scale: Double(min(2, input.scale)))
        camera = DGCamera(width: Double(input.size.width), height: Double(input.size.height))
        let w = Double(size.width), h = Double(size.height), half = Double(ticket.width) / 2, side = Double(((size.width - ticket.width) / 2).rounded(.up)), top = walk.top, bottom = walk.bottom
        pieces = [
            Piece(rect: CGRect(x: -w / 2, y: top - 14, width: side, height: bottom - top + 28), bright: 1, rim: 1.1, shadow: 30),
            Piece(rect: CGRect(x: w / 2 - side, y: top - 14, width: side, height: bottom - top + 28), bright: 1, rim: 1.1, shadow: 30),
            Piece(rect: CGRect(x: -w / 2, y: -h / 2, width: w, height: top - 14 + h / 2), bright: 1.6, rim: 0, shadow: 34),
            Piece(rect: CGRect(x: -w / 2, y: bottom + 14, width: w, height: h / 2 - bottom - 14), bright: 1.5, rim: 0.5, shadow: 46),
        ]
        let page = input.page, info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let context = CGContext(data: nil, width: page.width, height: page.height, bitsPerComponent: 8, bytesPerRow: page.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info)
        context?.draw(page, in: CGRect(x: 0, y: 0, width: page.width, height: page.height))
        self.page = context.flatMap { SREntranceCyberKit.texture($0, kit.device, kit.queue, isMipmapped: false) }
        // 左下角那一点当作这一页的底色
        if let context, let data = context.data {
            let p = data.advanced(by: (page.height - 1) * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            slots[42] = SIMD4(Float(p[2]), Float(p[1]), Float(p[0]), 255) / 255
        }
        let mesh = Self.leaves(half, top, bottom)
        leaves = kit.device.makeBuffer(bytes: mesh, length: mesh.count * MemoryLayout<Float>.stride, options: .storageModeShared)
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SREntranceCyberKit.format; depthStencilPixelFormat = .depth32Float; sampleCount = SREntranceCyberKit.samples
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = false
        fixed(half)
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        contentScaleFactor = min(2, window.screen.scale)
        show()
    }
    override func layoutSubviews() { super.layoutSubviews(); show() }
    private func show() {
        isHidden = ms >= Path.rest
        if !isHidden, window != nil { draw() }
    }

    // MARK: 常量

    private func put(_ i: Int, _ a: Double, _ b: Double = 0, _ c: Double = 0, _ d: Double = 0) { slots[i] = SIMD4(Float(a), Float(b), Float(c), Float(d)) }
    private func put(_ i: Int, _ hex: String, _ d: Double = 0) { let c = SRGroundRGB(hex: hex); put(i, c.r / 255, c.g / 255, c.b / 255, d) }
    private static let night = SRGroundTone.make(look: .cyber, palette: .standard)

    /// 整段不变的。
    private func fixed(_ half: Double) {
        let w = Double(size.width), h = Double(size.height)
        put(7, w, h)
        put(10, half, walk.top, walk.bottom, 28 * half / 150)
        // 掷骰那一屏上，阿蓬、它那颗、你那颗大概占多大
        let home = camera.distance(atScreenY: camera.line(0.4)), tall = 186 * Path.clamp(h / 844, 0.62, 1.05), rival = camera.project(DGGround(distance: home - 5, x: 0)), mine = camera.project(DGGround(distance: camera.distance(atScreenY: camera.line(0.93)), x: 0))
        put(19, w * 0.4, camera.line(0.4) - tall / 2, tall * 0.62, tall * 0.66)
        put(20, w * 0.75, rival.y - 2.75 * rival.scale, 4.1 * rival.scale, 4.1 * rival.scale)
        put(21, w * 0.5, mine.y - 2.05 * mine.scale, 3.1 * mine.scale, 3.1 * mine.scale)
        for (i, s) in kit.signs.enumerated() { put(22 + i, s.p.x, s.p.y, s.p.z, s.power); put(32 + i, s.color.x, s.color.y, s.color.z) }
        put(43, Double(ticket.minX) / w, Double(ticket.minY) / h, Double(ticket.width) / w, Double(ticket.height) / h)
        put(44, Self.night.accent); put(45, Self.night.accent2); put(46, Self.night.ink)
        put(14, 0, 0, 0, 1); put(15, 0, 0, 0, 1)
    }
    private func fill(_ a: Path.Air, scale: Double) {
        let w = Double(size.width), h = Double(size.height), t = ms, lens = Path.lens(at: t, size: size), gap = Path.gap(at: t), glare = Path.glare(at: t), near = walk.start / (-Path.wall - a.y)
        put(0, 0, a.y, Path.eye + a.bob, t / 1000)
        put(1, 2 * walk.focal / w, 2 * walk.focal / h, 2 * a.rise / h)
        put(2, Self.night.sky, a.calm)
        put(3, 207.0 / 255, 241.0 / 255, 242.0 / 255, a.fog)
        put(4, a.glow, a.spread, a.night, a.clear)
        put(5, Double(drawableSize.width), Double(drawableSize.height), scale, walk.focal * scale)
        put(6, lens.scale, lens.y, a.shown, 0.4 * (1 - a.calm))
        put(8, walk.y0, a.wet, a.rain, a.slant)
        put(9, gap, walk.meter, Path.eye, -Path.wall)
        put(11, gap, glare, Path.mix(1, 0.5, Path.smooth(0, 400, t)), scale * near)
        put(12, gap * near, walk.top * near, walk.bottom * near, glare * (1 - 0.55 * Path.smooth(600, 1500, t)))
        put(13, 1.1 * (1 - Path.smooth(400, 900, t)) * min(1, glare), Path.thick)
        for (i, e) in Path.ends.enumerated() { put(16 + i, e.x, e.y, Path.tilt(at: t, turn: e.turn), Path.lit(at: t, turn: e.turn)) }
    }

    // MARK: 画一帧

    override func draw(_ rect: CGRect) {
        // 显卡还没腾出手就跳过这一帧，不在主线程等
        guard bounds.width > 1, bounds.height > 1, gate.wait(timeout: .now()) == .success else { return }
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = kit.queue.makeCommandBuffer() else { gate.signal(); return }
        let air = Path.air(at: ms, walk: walk, camera: camera)
        fill(air, scale: Double(drawableSize.width / bounds.width))
        if air.wet > 0.001 { reflect(buffer) }
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        bind(encoder)
        town(encoder, air)
        if ms < Path.join, -Path.wall - air.y > walk.out { door(encoder) }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }
    private func bind(_ encoder: MTLRenderCommandEncoder) {
        slots.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return }
            encoder.setVertexBytes(base, length: bytes.count, index: 0)
            encoder.setFragmentBytes(base, length: bytes.count, index: 0)
        }
    }
    private func houses(_ encoder: MTLRenderCommandEncoder, _ state: MTLRenderPipelineState, mirror: Float) {
        var mirror = mirror
        encoder.setRenderPipelineState(state); encoder.setDepthStencilState(kit.solid)
        encoder.setVertexBuffer(kit.street, offset: 0, index: 1)
        encoder.setVertexBytes(&mirror, length: MemoryLayout<Float>.stride, index: 2)
        encoder.setFragmentBytes(&mirror, length: MemoryLayout<Float>.stride, index: 2)
        encoder.setFragmentTexture(kit.mat, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: kit.count)
    }
    /// 同一批楼倒过来，先画在一张一半大的上。
    private func reflect(_ buffer: MTLCommandBuffer) {
        let w = max(1, Int(drawableSize.width / 2)), h = max(1, Int(drawableSize.height / 2))
        if pool?.color.width != w || pool?.color.height != h {
            func made(_ format: MTLPixelFormat, _ usage: MTLTextureUsage) -> MTLTexture? {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
                d.usage = usage; d.storageMode = .private
                return kit.device.makeTexture(descriptor: d)
            }
            guard let color = made(SREntranceCyberKit.format, [.renderTarget, .shaderRead]), let depth = made(.depth32Float, .renderTarget) else { pool = nil; return }
            pool = (color, depth)
        }
        guard let pool else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = pool.color; pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.depthAttachment.texture = pool.depth; pass.depthAttachment.loadAction = .clear; pass.depthAttachment.storeAction = .dontCare; pass.depthAttachment.clearDepth = 1
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        bind(encoder)
        houses(encoder, kit.mirrored, mirror: -1)
        encoder.endEncoding()
    }

    private func town(_ encoder: MTLRenderCommandEncoder, _ air: Path.Air) {
        encoder.setRenderPipelineState(kit.sky); encoder.setDepthStencilState(kit.behind)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        let isWet = air.wet > 0.001
        if isWet, let pool {
            encoder.setRenderPipelineState(kit.mirror); encoder.setFragmentTexture(pool.color, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        encoder.setRenderPipelineState(kit.floor); encoder.setDepthStencilState(kit.solid)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        if isWet { houses(encoder, kit.town, mirror: 1) }
        encoder.setDepthStencilState(kit.behind)
        var glows: [SIMD4<Float>] = []
        func glow(_ x: Double, _ y: Double, _ z: Double, _ w: Double, _ h: Double, _ c: SIMD3<Double>, _ k: Double) {
            glows.append(SIMD4(Float(x), Float(y), Float(z), 0)); glows.append(SIMD4(Float(w), Float(h), 0, 0)); glows.append(SIMD4(Float(c.x * k), Float(c.y * k), Float(c.z * k), 0))
        }
        func isAhead(_ y: Double) -> Bool { y >= air.y + 0.4 && y >= walk.y0 }
        if isWet {
            for s in kit.signs where !s.isFloor && isAhead(s.p.y) { glow(s.p.x, s.p.y - 0.1, s.p.z, 1.5, 1.5, s.color, 0.2) }
            for s in kit.puffs where isAhead(s.p.y) { glow(s.p.x, s.p.y - 0.1, s.p.z, s.radius, s.radius, s.color, s.power) }
        }
        if air.lamp > 0.01 {
            // 灯在阿蓬头顶，走到跟前自己就出了画面
            let home = SRDuelLayout.home(camera), x = home.x / Path.units + 0.3, y = home.distance / Path.units + 0.4
            glow(x, y, 6.5, 0.16, 2.3, SIMD3(0.40, 0.34, 0.23), air.lamp)
            encoder.setRenderPipelineState(kit.beam)
            lend(encoder, Array(glows.suffix(3)), 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            glows.removeLast(3)
            glow(x, y, 6.5, 1.5, 1.2, SIMD3(0.95, 0.80, 0.58), air.lamp)
        }
        if !glows.isEmpty {
            encoder.setRenderPipelineState(kit.puff)
            lend(encoder, glows, 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: glows.count / 3)
        }
        if air.rain > 0.01 {
            encoder.setRenderPipelineState(kit.drops); encoder.setVertexBuffer(kit.drizzle, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: SREntranceCyberKit.rain * 6)
        }
    }
    private func lend(_ encoder: MTLRenderCommandEncoder, _ data: [SIMD4<Float>], _ index: Int) {
        data.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return }
            encoder.setVertexBytes(base, length: bytes.count, index: index); encoder.setFragmentBytes(base, length: bytes.count, index: index)
        }
    }

    // MARK: 门

    /// 两扇门：正面一张、朝缝的一条厚边；再加门洞上下两条。
    private static func leaves(_ half: Double, _ top: Double, _ bottom: Double) -> [Float] {
        typealias Corner = (x: Double, y: Double, z: Double, u: Double, v: Double)
        var out: [Float] = []
        func face(_ c: [Corner], _ kind: Double, _ side: Double) {
            for k in [0, 1, 2, 0, 2, 3] { let p = c[k]; out.append(contentsOf: [Float(p.x), Float(p.y), Float(p.z), Float(p.u), Float(p.v), Float(kind), Float(side)]) }
        }
        let deep = -SREntranceCyberPath.thick
        for s in [-1.0, 1.0] {
            let x0 = s < 0 ? -half : 0, x1 = s < 0 ? 0 : half, u0 = s < 0 ? 0 : 0.5, u1 = s < 0 ? 0.5 : 1
            face([(x0, top, 0, u0, 0), (x1, top, 0, u1, 0), (x1, bottom, 0, u1, 1), (x0, bottom, 0, u0, 1)], 0, s)
            face([(0, top, 0, 0, 0), (0, bottom, 0, 0, 1), (0, bottom, deep, 0, 1), (0, top, deep, 0, 0)], 1, s)
        }
        for (y, kind) in [(top, 2.0), (bottom, 3.0)] { face([(-half, y, 0, 0, 0), (half, y, 0, 0, 1), (half, y, deep, 0, 1), (-half, y, deep, 0, 0)], kind, 0) }
        return out
    }
    private func door(_ encoder: MTLRenderCommandEncoder) {
        guard let page, let leaves else { return }
        let w = Double(size.width), h = Double(size.height), g = Path.gap(at: ms), lift = Path.smooth(2, 30, g), up = min(1, g)
        encoder.setFragmentTexture(page, index: 0)
        func lay(_ rect: CGRect, _ look: SIMD4<Float>, _ at: SIMD4<Float>, _ tilt: SIMD2<Float>, _ cells: SIMD2<Float>) {
            encoder.setRenderPipelineState(kit.page)
            lend(encoder, [SIMD4(Float(rect.minX), Float(rect.minY), Float(rect.width), Float(rect.height)), look, at, SIMD4(tilt.x, tilt.y, cells.x, cells.y)], 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: Int(cells.x * cells.y) * 6)
        }
        // 每块推到哪：左右、上下、里侧翘起来多少、上沿翘起来多少
        let moves: [(x: Double, y: Double, side: Double, top: Double)] = [(-g * 0.1, 0, 20 * lift, 0), (g * 0.1, 0, -20 * lift, 0), (-g * 0.1, -g * 0.3, 0, 0), (0, g * 0.34, 0, 26 * lift)]
        let one = SIMD2<Float>(1, 1)
        func shade(_ i: Int) {
            let p = pieces[i], m = moves[i], q = CGFloat(p.shadow + 6)
            lay(p.rect.insetBy(dx: -q, dy: -q), SIMD4(2, Float(p.shadow), 0, 0), SIMD4(Float(m.x), Float(m.y), Float(0.5 * up), 1), .zero, one)
        }
        func put(_ i: Int) {
            let p = pieces[i], m = moves[i]
            lay(p.rect, SIMD4(1, 0, Float(p.bright), Float(p.rim)), SIMD4(Float(m.x), Float(m.y), Float(up), 1), SIMD2(Float(m.side), Float(m.top)), one)
        }
        encoder.setDepthStencilState(kit.solid)
        lay(CGRect(x: -w / 2 - 60, y: -h / 2 - 40, width: w + 120, height: h + 80), .zero, .zero, .zero, SIMD2(56, 30))
        encoder.setDepthStencilState(kit.free)
        shade(2); shade(3); put(2); put(3)
        encoder.setRenderPipelineState(kit.leaf); encoder.setVertexBuffer(leaves, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 24, vertexCount: 12)
        for start in [6, 18, 0, 12] { encoder.drawPrimitives(type: .triangle, vertexStart: start, vertexCount: 6) }
        shade(0); shade(1); put(0); put(1)
        encoder.setRenderPipelineState(kit.leak)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
}
#endif
