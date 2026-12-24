#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 末世进场：票夹那一页像湿纸一样撕开，后面是雨里的路，一直走到掷骰那一屏。
/// 阿蓬、骰子、最后那片地都是底下真的那一屏，按 pose 摆；后面那层画路、雾和火，前面那层画票、纸和雨。
struct SREntranceSurvival: SREntranceScene {
    static var length: Double { SREntranceSurvivalPath.length }
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose { SREntranceSurvivalPath.pose(at: ms, in: size) }
    /// 编着色器、画底图要一会儿，票夹打开就叫。
    static func warm() { Task.detached(priority: .userInitiated) { _ = SREntranceSurvivalKit.shared } }

    private let input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare
    @State private var pictures: SREntranceSurvivalPictures?
    init(input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare) { self.input = input; self.ms = ms; self.layer = layer; self.share = share }

    var body: some View {
        ZStack {
            if let pictures {
                SREntranceSurvivalMetal(pictures: pictures, input: input, ms: ms, layer: layer, share: share)
            } else if layer.hasFront {
                // 没有显卡，或者还没备好：整页像纸一样往前飞着淡掉，时间不变。
                let away = SREntranceSurvivalPath.smooth(ms, SREntranceSurvivalPath.rips[1], SREntranceSurvivalPath.swap.to)
                Image(decorative: input.page, scale: input.scale).resizable().scaleEffect(1 + 0.6 * away).opacity(1 - away)
            }
        }
        .frame(width: input.size.width, height: input.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            // 飞起来的是整张票，书名也在上面
            let page = input.page, k = input.scale, box = input.ticket, cover = page.cropping(to: CGRect(x: box.minX * k, y: box.minY * k, width: box.width * k, height: box.height * k)) ?? input.cover
            pictures = await share.get { SREntranceSurvivalKit.shared.flatMap { SREntranceSurvivalPictures(kit: $0, page: page, cover: cover, ticket: CGRect(x: box.minX * k, y: box.minY * k, width: box.width * k, height: box.height * k)) } }
        }
    }
}

/// 着色器和底图，整个 App 只备一次。备不出来就是 nil。
final class SREntranceSurvivalKit: @unchecked Sendable {
    let device: MTLDevice, queue: MTLCommandQueue
    let world: MTLRenderPipelineState, road: MTLRenderPipelineState, paper: MTLRenderPipelineState, rain: MTLRenderPipelineState
    let solid: MTLDepthStencilState, open: MTLDepthStencilState, drops: MTLBuffer
    let noise: MTLTexture, fold: MTLTexture, shade: MTLTexture, wet: MTLTexture, tearA: MTLTexture, tearB: MTLTexture
    static let format = MTLPixelFormat.bgra8Unorm, depth = MTLPixelFormat.depth32Float
    static let shared: SREntranceSurvivalKit? = SREntranceSurvivalKit()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: SREntranceSurvivalShader.source, options: nil) else { return nil }
        /// 画到屏幕上的带深浅、会叠；画底图的原样写进去。
        func pipeline(_ vertex: String, _ fragment: String, bakes: Int = 0) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex); d.fragmentFunction = library.makeFunction(name: fragment)
            guard d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            for i in 0..<max(1, bakes) {
                guard let color = d.colorAttachments[i] else { return nil }
                color.pixelFormat = bakes > 0 ? .rgba16Float : Self.format
                guard bakes == 0 else { continue }
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .one; color.sourceAlphaBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha; color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            if bakes == 0 { d.depthAttachmentPixelFormat = Self.depth }
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        func depth(_ writes: Bool) -> MTLDepthStencilState? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = writes ? .lessEqual : .always; d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        func sheet() -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: 585, height: 1266, mipmapped: false)   // 390×844 的一倍半，和网页那几张一样
            d.usage = [.shaderRead, .renderTarget]; d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        let seed = SREntranceSurvivalBake.seed, rain = SREntranceSurvivalBake.rain()
        guard let world = pipeline("srSurvFull", "srSurvWorld"), let road = pipeline("srSurvRoad", "srSurvRoadPaint"), let paper = pipeline("srSurvPaper", "srSurvPaperPaint"), let drip = pipeline("srSurvRain", "srSurvRainPaint"),
              let tear = pipeline("srSurvFull", "srSurvTear", bakes: 2), let crease = pipeline("srSurvFull", "srSurvFold", bakes: 1), let dim = pipeline("srSurvFull", "srSurvShade", bakes: 1), let soak = pipeline("srSurvFull", "srSurvWet", bakes: 1),
              let solid = depth(true), let open = depth(false), let tearA = sheet(), let tearB = sheet(), let fold = sheet(), let shade = sheet(), let wet = sheet(),
              let numbers = device.makeBuffer(bytes: seed, length: seed.count * MemoryLayout<Float>.stride, options: .storageModeShared),
              let drops = device.makeBuffer(bytes: rain, length: rain.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let buffer = queue.makeCommandBuffer() else { return nil }
        func bake(_ state: MTLRenderPipelineState, _ to: [MTLTexture], from: [MTLTexture]) {
            let pass = MTLRenderPassDescriptor()
            for (i, one) in to.enumerated() { pass.colorAttachments[i].texture = one; pass.colorAttachments[i].loadAction = .dontCare; pass.colorAttachments[i].storeAction = .store }
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            encoder.setRenderPipelineState(state)
            encoder.setFragmentBuffer(numbers, offset: 0, index: 0)
            for (i, one) in from.enumerated() { encoder.setFragmentTexture(one, index: i) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
        bake(tear, [tearA, tearB], from: [])
        bake(crease, [fold], from: [])
        bake(dim, [shade], from: [fold, tearA, tearB])
        bake(soak, [wet], from: [fold])
        buffer.commit()
        guard let noise = Self.picture(device, queue, width: 256, height: 256, bytes: SREntranceSurvivalBake.noise()) else { return nil }
        self.device = device; self.queue = queue; self.world = world; self.road = road; self.paper = paper; self.rain = drip
        self.solid = solid; self.open = open; self.drops = drops; self.noise = noise
        self.fold = fold; self.shade = shade; self.wet = wet; self.tearA = tearA; self.tearB = tearB
    }

    static func picture(_ device: MTLDevice, _ queue: MTLCommandQueue, width: Int, height: Int, bytes: UnsafeRawPointer) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: true)
        d.usage = .shaderRead
        guard let out = device.makeTexture(descriptor: d) else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: width * 4)
        if let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() { blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit() }
        return out
    }
}

/// 这一次的票夹页和封面。
final class SREntranceSurvivalPictures: @unchecked Sendable {
    let kit: SREntranceSurvivalKit, page: MTLTexture, cover: MTLTexture

    init?(kit: SREntranceSurvivalKit, page: CGImage, cover: CGImage, ticket: CGRect) {
        func load(_ image: CGImage, without hole: CGRect? = nil) -> MTLTexture? {
            let w = image.width, h = image.height, box = CGRect(x: 0, y: 0, width: w, height: h)
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            // 封面没有、或者有透明的地方，露出来的是这一套的纸色。
            context.setFillColor(red: 0.80, green: 0.765, blue: 0.69, alpha: 1)
            context.fill(box)
            context.draw(image, in: box)
            // 票单独画一份，会飞走；页上那块抹成黑底，不然底下又露出一张
            if let hole {
                context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
                context.fill(CGRect(x: hole.minX, y: CGFloat(h) - hole.maxY, width: hole.width, height: hole.height))
            }
            return context.data.flatMap { SREntranceSurvivalKit.picture(kit.device, kit.queue, width: w, height: h, bytes: $0) }
        }
        guard let page = load(page, without: ticket), let cover = load(cover) else { return nil }
        self.kit = kit; self.page = page; self.cover = cover
    }
}

/// 透明的一层。自己没有钟，外面给一个毫秒数就画一次。
final class SREntranceSurvivalSurface: MTKView {
    private let pictures: SREntranceSurvivalPictures, gate = DispatchSemaphore(value: 2)
    private let share: SREntranceShare
    private var ms = -1.0, box = CGRect.zero, layers = SREntranceLayer.whole

    init(_ pictures: SREntranceSurvivalPictures, _ share: SREntranceShare) {
        self.pictures = pictures; self.share = share
        super.init(frame: .zero, device: pictures.kit.device)
        colorPixelFormat = SREntranceSurvivalKit.format; depthStencilPixelFormat = SREntranceSurvivalKit.depth
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); clearDepth = 1
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = true
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        sharpen()
        setNeedsDisplay()
    }

    func show(_ ms: Double, ticket: CGRect, layer: SREntranceLayer) {
        guard ms != self.ms || ticket != box || layer != layers else { return }
        self.ms = ms; box = ticket; layers = layer
        sharpen(); setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard bounds.width > 1, bounds.height > 1, box.width > 1, box.height > 1 else { return }
        // 显卡还没腾出手就下一帧再画，不在主线程等；停住的那一格也不能丢。
        guard gate.wait(timeout: .now()) == .success else { return DispatchQueue.main.async { [weak self] in self?.setNeedsDisplay() } }
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = pictures.kit.queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        if ms < SREntranceSurvivalPath.length { paint(encoder) }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
        if layers == .back { DispatchQueue.main.async { [share] in share.ready() } }
    }

    private func paint(_ encoder: MTLRenderCommandEncoder) {
        typealias Path = SREntranceSurvivalPath
        let kit = pictures.kit, size = bounds.size, shot = Path.shot(at: ms, in: size), ticket = Path.ticket(shot)
        func give(_ data: [SIMD4<Float>], _ index: Int) {
            encoder.setVertexBytes(data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, index: index)
            encoder.setFragmentBytes(data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, index: index)
        }
        give(Path.slots(shot, ticket, box: box, scale: Double(drawableSize.width / bounds.width)), 0)

        encoder.setDepthStencilState(kit.open)
        encoder.setFragmentTexture(kit.noise, index: 0)
        if ms > 0, layers.hasBack {   // 头一格整页盖着，不用画后面
            encoder.setRenderPipelineState(kit.world)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        guard layers.hasFront else { return }
        if ms >= Path.swap.from, shot.burn < 1 {
            encoder.setRenderPipelineState(kit.road)
            for (i, one) in [kit.fold, pictures.cover, kit.wet].enumerated() { encoder.setFragmentTexture(one, index: i + 1) }
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 14 * 20 * 6)
        }

        let sheets = Path.sheets(at: ms, in: size)
        if !sheets.isEmpty || ms < Path.swap.to {
            encoder.setRenderPipelineState(kit.paper)
            encoder.setDepthStencilState(kit.solid)
            for (i, one) in [kit.fold, pictures.page, kit.wet, kit.shade, kit.tearA, kit.tearB].enumerated() { encoder.setFragmentTexture(one, index: i + 1) }
            for (i, one) in [(1, kit.fold), (5, kit.tearA), (6, kit.tearB)] { encoder.setVertexTexture(one, index: i) }
            func lay(_ sheets: [[SIMD4<Float>]]) { for one in sheets { give(one, 1); encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 40 * 84 * 6) } }
            // 先远的纸，再票，最后快贴到镜头的纸。
            lay(sheets.filter { $0[0].w > 1 })
            if ms < Path.swap.to {
                give(Path.loose(shot, ticket, box: box), 1)
                encoder.setFragmentTexture(pictures.cover, index: 2)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 16 * 24 * 6)
                encoder.setFragmentTexture(pictures.page, index: 2)
            }
            lay(sheets.filter { $0[0].w < 1 })
        }

        let rain = Path.rain(at: ms)
        if rain.much > 0 {
            encoder.setRenderPipelineState(kit.rain)
            encoder.setDepthStencilState(kit.open)
            encoder.setVertexBuffer(kit.drops, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: rain.count)
        }
    }
}

private struct SREntranceSurvivalMetal: UIViewRepresentable {
    let pictures: SREntranceSurvivalPictures, input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare
    func makeUIView(context: Context) -> SREntranceSurvivalSurface { SREntranceSurvivalSurface(pictures, share) }
    func updateUIView(_ view: SREntranceSurvivalSurface, context: Context) { view.show(ms, ticket: input.ticket, layer: layer) }
    static func dismantleUIView(_ view: SREntranceSurvivalSurface, coordinator: ()) { view.releaseDrawables() }
}
#endif
