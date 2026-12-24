#if canImport(UIKit)
import MetalKit
import SwiftUI
import UIKit

/// 纸本进场：票是一张对折的卡，翻开立起一座纸做的小镇；从镇上走进那道门，灯变成白天，停在掷骰那一屏。
/// 阿蓬和骰子是底下真的那一屏，按 pose 摆，这一层在它们站的地方擦开；地和城用掷骰屏自己的画法，换个镜头。
struct SREntrancePaper: SREntranceScene {
    static var length: Double { SREntrancePaperPath.length }
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose { SREntrancePaperPath.pose(at: ms, in: size) }
    /// 编着色器、画纸纹和地要一会儿，票夹打开就叫。
    static func warm() { warm(.standard) }
    static func warm(_ palette: DGPalette) { Task.detached(priority: .userInitiated) { _ = SREntrancePaperKit.shared?.paving(palette) } }

    /// 约定的 input 里没有这两样，建好以后再给：地是暗的还是亮的，擦开的轮廓是谁。
    var palette = DGPalette.standard, pet = DGPet.peng
    private let input: SREntranceInput, ms: Double
    @State private var pictures: SREntrancePaperPictures?
    init(input: SREntranceInput, ms: Double) { self.input = input; self.ms = ms }

    var body: some View {
        ZStack {
            if let pictures {
                SREntrancePaperMetal(pictures: pictures, input: input, ms: ms)
            } else {
                // 没有显卡，或者还没备好：整页往前走着淡掉，时间不变。
                let away = SREntrancePaperPath.smooth(ms, SREntrancePaperPath.stand, SREntrancePaperPath.hand)
                Image(decorative: input.page, scale: input.scale).resizable().scaleEffect(1 + 0.6 * away).opacity(1 - away)
            }
        }
        .frame(width: input.size.width, height: input.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            let page = input.page, cover = input.cover, colours = palette
            let made = await Task.detached(priority: .userInitiated) { SREntrancePaperKit.shared.flatMap { SREntrancePaperPictures(kit: $0, palette: colours, page: page, cover: cover) } }.value
            pictures = made
            // 轮廓要下载，不等它：没到之前先照一个椭圆擦。
            if let made, let still = await SRPetLoader.image(SRPetSource.still(pet, .stage)) { made.pet = SREntrancePaperPictures.load(made.kit, still) }
        }
    }
}

/// 着色器和纸纹，整个 App 只备一次。备不出来就是 nil。
final class SREntrancePaperKit: @unchecked Sendable {
    let base: SRGroundKit
    let sky: MTLRenderPipelineState, ground: MTLRenderPipelineState, town: MTLRenderPipelineState, times: MTLRenderPipelineState, plus: MTLRenderPipelineState
    let windows: MTLRenderPipelineState, hole: MTLRenderPipelineState, card: MTLRenderPipelineState, shade: MTLRenderPipelineState
    let solid: MTLDepthStencilState, open: MTLDepthStencilState, fibre: MTLTexture, map: MTLTexture
    static let samples = 4, depth = MTLPixelFormat.depth32Float
    static let shared: SREntrancePaperKit? = SREntrancePaperKit()
    private let lock = NSLock()
    private var grounds: [DGPalette: SRGroundAssets] = [:]

    private init?() {
        guard let base = SRGroundKit.shared, let library = try? base.device.makeLibrary(source: SREntrancePaperShader.source, options: nil) else { return nil }
        let device = base.device
        /// 画出来的乘 from，底下的乘 to；keeps 是不动这一层的透明度。
        func pipeline(_ vertex: String, _ fragment: String, from: MTLBlendFactor = .one, to: MTLBlendFactor = .oneMinusSourceAlpha, keeps: Bool = false) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex); d.fragmentFunction = library.makeFunction(name: fragment)
            guard let color = d.colorAttachments[0], d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            d.rasterSampleCount = Self.samples; d.depthAttachmentPixelFormat = Self.depth
            color.pixelFormat = SRGroundKit.format
            color.isBlendingEnabled = true
            color.sourceRGBBlendFactor = from; color.destinationRGBBlendFactor = to
            color.sourceAlphaBlendFactor = keeps ? .zero : from; color.destinationAlphaBlendFactor = keeps ? .one : to
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        func depth(_ writes: Bool) -> MTLDepthStencilState? {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = writes ? .lessEqual : .always; d.isDepthWriteEnabled = writes
            return device.makeDepthStencilState(descriptor: d)
        }
        let cast = MTLRenderPipelineDescriptor()
        cast.vertexFunction = library.makeFunction(name: "srPaperShade"); cast.depthAttachmentPixelFormat = Self.depth
        let flat = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.depth, width: 2048, height: 2048, mipmapped: false)
        flat.usage = [.renderTarget, .shaderRead]; flat.storageMode = .private
        guard cast.vertexFunction != nil, let shade = try? device.makeRenderPipelineState(descriptor: cast), let map = device.makeTexture(descriptor: flat),
              let sky = pipeline("srGroundVertex", "srPaperSky"), let ground = pipeline("srGroundVertex", "srGroundFragment"), let town = pipeline("srGroundTownVertex", "srGroundTownFragment"),
              let times = pipeline("srGroundVertex", "srPaperTimes", from: .destinationColor, to: .sourceColor, keeps: true),
              let plus = pipeline("srGroundVertex", "srPaperPlus", to: .one, keeps: true), let windows = pipeline("srGroundTownVertex", "srPaperWindows", to: .one, keeps: true),
              let hole = pipeline("srGroundVertex", "srPaperHole", from: .zero), let card = pipeline("srPaperCard", "srPaperCardPaint"),
              let solid = depth(true), let open = depth(false),
              let fibre = Self.picture(base, width: SREntrancePaperFibre.side, height: SREntrancePaperFibre.side, SREntrancePaperFibre.draw) else { return nil }
        self.base = base; self.sky = sky; self.ground = ground; self.town = town; self.times = times; self.plus = plus; self.windows = windows
        self.hole = hole; self.card = card; self.shade = shade; self.solid = solid; self.open = open; self.fibre = fibre; self.map = map
    }

    /// 掷骰屏那块地的纸和城，一种配色备一次。
    func paving(_ palette: DGPalette) -> SRGroundAssets? {
        lock.withLock {
            if let ready = grounds[palette] { return ready }
            let made = SRGroundAssets(kit: base, tone: .make(look: .paper, palette: palette), seed: 20)   // 20 是 SRGroundView 平常用的种子
            grounds[palette] = made
            return made
        }
    }

    static func picture(_ base: SRGroundKit, width w: Int, height h: Int, _ draw: (CGContext) -> Void) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: true)
        d.usage = .shaderRead
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let out = base.device.makeTexture(descriptor: d) else { return nil }
        draw(context)
        guard let bytes = context.data else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: w * 4)
        if let buffer = base.queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() { blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit() }
        return out
    }
}

/// 卡纸的纤维，四边接得上：r 大块明暗，g 细碎和一根根长毛，b 压纹。照网页的 fibre()。
enum SREntrancePaperFibre {
    static let side = 512

    static func draw(in x: CGContext) {
        guard let bytes = x.data?.bindMemory(to: UInt8.self, capacity: side * side * 4) else { return }
        let n = side
        var r = SRGroundDice(41)
        func layer(_ cells: Int, _ much: Double) -> [Double] {
            var grid: [Double] = [], out = [Double](repeating: 0, count: n * n)
            for _ in 0..<cells * cells { grid.append(r.roll()) }
            for j in 0..<n {
                let v = Double(j) / Double(n) * Double(cells), b = Int(v), t = v - Double(b), q = t * t * (3 - 2 * t), low = b * cells, high = (b + 1) % cells * cells
                for i in 0..<n {
                    let u = Double(i) / Double(n) * Double(cells), a = Int(u), s = u - Double(a), k = s * s * (3 - 2 * s), next = (a + 1) % cells
                    let top = grid[low + a] + (grid[low + next] - grid[low + a]) * k, down = grid[high + a] + (grid[high + next] - grid[high + a]) * k
                    out[j * n + i] = much * (top + (down - top) * q)
                }
            }
            return out
        }
        let big = [layer(8, 0.5), layer(32, 0.3), layer(128, 0.2)], press = [layer(16, 0.3), layer(64, 0.35), layer(170, 0.35)]
        for i in 0..<n * n {
            bytes[i * 4] = UInt8((big[0][i] + big[1][i] + big[2][i]) * 255); bytes[i * 4 + 1] = UInt8(116 + r.roll() * 24)
            bytes[i * 4 + 2] = UInt8((press[0][i] + press[1][i] + press[2][i]) * 255); bytes[i * 4 + 3] = 255
        }
        let wide = Double(n)
        for _ in 0..<1500 {
            let a = r.roll() * 6.28, l = 5 + r.roll() * 26, px = r.roll() * wide, py = r.roll() * wide, green: Double = r.roll() < 0.5 ? 40 : 230, alpha = 0.12 + r.roll() * 0.25
            x.setStrokeColor(red: 128 / 255, green: green / 255, blue: 128 / 255, alpha: alpha)
            x.setLineWidth(0.6 + r.roll() * 0.6)
            for ox in [-wide, 0, wide] {
                for oy in [-wide, 0, wide] {
                    let sx = px + ox, sy = py + oy
                    guard sx > -40, sx < wide + 40, sy > -40, sy < wide + 40 else { continue }
                    x.move(to: CGPoint(x: sx, y: sy))
                    x.addQuadCurve(to: CGPoint(x: sx + cos(a + 0.3) * l, y: sy + sin(a + 0.3) * l), control: CGPoint(x: sx + cos(a) * l * 0.5 + 3, y: sy + sin(a) * l * 0.5))
                    x.strokePath()
                }
            }
        }
    }
}

/// 这一次的票夹页、封面、地，和照封面剪出来的卡。
final class SREntrancePaperPictures: @unchecked Sendable {
    let kit: SREntrancePaperKit, ground: SRGroundAssets, page: MTLTexture, cover: MTLTexture, mesh: MTLBuffer
    @MainActor var pet: MTLTexture?
    /// mesh 里各段从第几个角到第几个角。
    let body: Range<Int>, table: Range<Int>, room: Range<Int>, lamp: Range<Int>

    init?(kit: SREntrancePaperKit, palette: DGPalette, page: CGImage, cover: CGImage) {
        var corners = SREntrancePaperCard(dye: SREntrancePaperDye(cover: cover), radius: SREntrancePaperPath.corner).corners
        func add(_ more: [SIMD4<Float>]) -> Range<Int> { let from = corners.count / 3; corners += more; return from..<corners.count / 3 }
        body = 0..<corners.count / 3
        table = add(SREntrancePaperCard.table); room = add(SREntrancePaperCard.room); lamp = add(SREntrancePaperCard.lamp)
        guard let ground = kit.paving(palette), let mesh = kit.base.device.makeBuffer(bytes: corners, length: corners.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let wallet = Self.load(kit, page),
              let front = SREntrancePaperKit.picture(kit.base, width: 800, height: 1200, { x in
                  // 没有封面、封面透明的地方，露出来的是纸本自己的底色。
                  x.setFillColor(red: 138 / 255, green: 115 / 255, blue: 80 / 255, alpha: 1)
                  x.fill(CGRect(x: 0, y: 0, width: 800, height: 1200))
                  let w = Double(cover.width), h = Double(cover.height), k = max(800 / w, 1200 / h)
                  x.draw(cover, in: CGRect(x: 400 - w * k / 2, y: 600 - h * k / 2, width: w * k, height: h * k))
              }) else { return nil }
        self.kit = kit; self.ground = ground; self.mesh = mesh; self.page = wallet; self.cover = front
    }

    static func load(_ kit: SREntrancePaperKit, _ image: CGImage) -> MTLTexture? {
        SREntrancePaperKit.picture(kit.base, width: image.width, height: image.height) { $0.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)) }
    }
}

/// 透明的一层。自己没有钟，外面给一个毫秒数就画一次。
final class SREntrancePaperSurface: MTKView {
    private let pictures: SREntrancePaperPictures, gate = DispatchSemaphore(value: 2)
    private var ms = -1.0, box = CGRect.zero

    init(_ pictures: SREntrancePaperPictures) {
        self.pictures = pictures
        super.init(frame: .zero, device: pictures.kit.base.device)
        colorPixelFormat = SRGroundKit.format; depthStencilPixelFormat = SREntrancePaperKit.depth; sampleCount = SREntrancePaperKit.samples
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); clearDepth = 1
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = true
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window { contentScaleFactor = min(2, window.screen.scale) }   // 和网页一样最多两倍
        setNeedsDisplay()
    }

    func show(_ ms: Double, ticket: CGRect) {
        guard ms != self.ms || ticket != box else { return }
        self.ms = ms; box = ticket
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard bounds.width > 1, bounds.height > 1, box.width > 1, box.height > 1 else { return }
        // 显卡还没腾出手就下一帧再画，不在主线程等；停住的那一格也不能丢。
        guard gate.wait(timeout: .now()) == .success else { return DispatchQueue.main.async { [weak self] in self?.setNeedsDisplay() } }
        guard let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = pictures.kit.base.queue.makeCommandBuffer() else { gate.signal(); return }
        let camera = SREntrancePaperPath.camera(at: ms, in: bounds.size, ticket: box), uniforms = card(camera)
        let isFront = ms < SREntrancePaperPath.hand, flaps = isFront ? SREntrancePaperCard.flaps(at: ms, in: bounds.size, ticket: box) : []
        let folds = isFront ? pictures.kit.base.device.makeBuffer(bytes: flaps, length: flaps.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared) : nil
        if let folds { shade(buffer, uniforms, folds, flaps.count / 3) }
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        if ms < SREntrancePaperPath.length {
            if SREntrancePaperPath.seen(at: ms) > 0 { inside(encoder, camera) }
            front(encoder, uniforms, folds, flaps.count / 3)
        }
        encoder.endEncoding()
        buffer.present(drawable)
        let gate = gate
        buffer.addCompletedHandler { @Sendable _ in gate.signal() }
        buffer.commit()
    }

    private func pack(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
    private func give(_ data: [SIMD4<Float>], _ encoder: MTLRenderCommandEncoder, _ index: Int) {
        encoder.setVertexBytes(data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, index: index)
        encoder.setFragmentBytes(data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, index: index)
    }

    // MARK: 卡

    private func card(_ c: SREntrancePaperPath.Camera) -> [SIMD4<Float>] {
        typealias Path = SREntrancePaperPath
        let w = Double(bounds.width), h = Double(bounds.height), f = DGCamera(width: w, height: h).focal, tilt = -c.pitch * .pi / 180, sway = Path.sway(at: ms), isFront = ms < Path.hand
        return [
            pack(0, c.y, c.z, isFront ? Path.fold(at: ms) * .pi / 180 : .pi / 2), pack(f / w, f / h, 1 - 2 * c.line / h, 0), pack(cos(tilt), sin(tilt), sway.tree, sway.cloud),
            pack(Path.lit(at: ms), isFront ? Path.cardLamp(at: ms) : Path.lamp(at: ms, z: c.z), Path.smooth(ms, 300, 1300), Path.smooth(ms, 900, 1500)),
            pack(Double(box.minX) / w, Double(box.minY) / h, Double(box.width) / w, Double(box.height) / h), pack(1, 0, 0, 0),
        ]
    }

    /// 从左上那盏灯看过去，烤一张影子。
    private func shade(_ buffer: MTLCommandBuffer, _ uniforms: [SIMD4<Float>], _ folds: MTLBuffer, _ count: Int) {
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = pictures.kit.map; pass.depthAttachment.loadAction = .clear; pass.depthAttachment.clearDepth = 1; pass.depthAttachment.storeAction = .store
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pictures.kit.shade)
        encoder.setDepthStencilState(pictures.kit.solid)
        encoder.setVertexBytes(uniforms, length: uniforms.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setVertexBuffer(pictures.mesh, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: pictures.body.lowerBound, vertexCount: pictures.body.count)
        encoder.setVertexBuffer(folds, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
        encoder.endEncoding()
    }

    /// 门框在 hand 那一刻刚好出画，之后只剩门里那盏灯。
    private func front(_ encoder: MTLRenderCommandEncoder, _ uniforms: [SIMD4<Float>], _ folds: MTLBuffer?, _ count: Int) {
        let kit = pictures.kit, seen = SREntrancePaperPath.seen(at: ms)
        func lay(_ part: Range<Int>) { encoder.drawPrimitives(type: .triangle, vertexStart: part.lowerBound, vertexCount: part.count) }
        encoder.setRenderPipelineState(kit.card)
        encoder.setDepthStencilState(kit.solid)
        give(uniforms, encoder, 0)
        for (i, one) in [pictures.page, pictures.cover, kit.fibre, kit.map].enumerated() { encoder.setFragmentTexture(one, index: i) }
        encoder.setVertexBuffer(pictures.mesh, offset: 0, index: 1)
        if folds != nil { lay(pictures.table) }
        if SREntrancePaperPath.fold(at: ms) > 1 {   // 票还平躺着，看不见门里
            if seen < 1 {
                var thin = uniforms
                thin[5] = pack(1 - seen, 0, 0, 0)
                give(thin, encoder, 0); lay(pictures.room); give(uniforms, encoder, 0)
            }
            lay(pictures.lamp)
        }
        guard let folds else { return }
        lay(pictures.body)
        encoder.setVertexBuffer(folds, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
    }

    // MARK: 门里

    private func inside(_ encoder: MTLRenderCommandEncoder, _ c: SREntrancePaperPath.Camera) {
        typealias Path = SREntrancePaperPath
        let kit = pictures.kit, ground = pictures.ground, tone = ground.tone, size = bounds.size, w = Double(size.width), h = Double(size.height), screen = DGCamera(width: w, height: h), f = screen.focal
        let pose = Path.pose(at: ms, in: size), back = Path.back(c), eye = Path.eye(c), horizon = Path.horizon(c, in: size), home = SRDuelLayout.home(screen), stand = screen.project(home)
        func color(_ c: SRGroundRGB, _ last: Double) -> SIMD4<Float> { pack(c.r / 255, c.g / 255, c.b / 255, last) }
        // 自己那颗跟着底下那一屏一起缩，灯光得照在看得见它的地方
        let row = h / 2 + pose.y + pose.scale * (screen.line(0.93) - h / 2), deep = eye * f / max(1, row - horizon), mine = SIMD2(pose.x / f * deep, back - deep)
        // 镜头还高的时候会越过城看见后面的地，让它融进天里
        let melt = Path.mix(SRGroundTexture.paperMelt, max(SRGroundTexture.paperMelt, eye * f / 50), Path.smooth(c.y, 1.7, 2.8))
        var v = [SIMD4<Float>](repeating: .zero, count: SRGroundShader.slots)
        v[0] = pack(1, 0, tone.pool, 0); v[2] = pack(0, tone.isLight ? 1 : 0, tone.sheet?.tooth ?? 0, 0)
        v[4] = color(SRGroundRGB(hex: tone.lit), -back); v[6] = pack(0, 0, 0, w); v[7] = pack(0, 0, 0, h)
        v[8] = pack(mine.x, mine.y, home.x, -home.distance); v[9] = pack(0, -9.7, 0, f)
        for i in 10..<14 { v[i] = pack(0, 0, -1, 0) }
        v[14] = pack(horizon, Double(drawableSize.height / bounds.height), eye, melt)
        v[18] = color(tone.sheet?.base ?? .black, 0); v[19] = color(SRGroundRGB(hex: tone.sky), 0)

        let tall = SRRunSetup.petTall(kind: .first, camera: screen) * stand.scale * SRPetPlace.cellHeight, rival = home.distance - 5, own = screen.distance(atScreenY: screen.line(0.93))
        let bare = max(0, abs(pose.x) + (1 - pose.scale) * w / 2, abs(pose.y) + (1 - pose.scale) * h / 2)
        let e = [
            pack(Path.day(at: ms, isLight: tone.isLight), Path.lamp(at: ms, z: c.z), tone.isLight ? 0.1 : 0.3, Path.mix(2.3, 1, Path.smooth(ms, 1500, 2600))), pack(pose.scale, pose.x, pose.y, bare),
            pack(stand.x, stand.y - tall * (0.5 - SRPetPlace.foot), tall * SRPetPlace.cellAspect / 2, tall / 2),
            pack(w / 2 + w / 4, screen.horizon + (DGCamera.eye - 2.18) * f / rival, 2.62 * f / rival, pictures.pet == nil ? 0 : 1),
            pack(w / 2, screen.horizon + (DGCamera.eye - 1.63) * f / own, 2.05 * f / own, Path.bare(at: ms)),
        ]
        give(v, encoder, 0)
        encoder.setDepthStencilState(kit.open)
        func fill(_ state: MTLRenderPipelineState) { encoder.setRenderPipelineState(state); encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3) }
        func city(_ state: MTLRenderPipelineState) {
            encoder.setRenderPipelineState(state)
            encoder.setVertexBuffer(ground.town, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: ground.townCount)
        }
        fill(kit.sky)
        for (i, one) in [ground.paper, ground.signs, ground.strands].enumerated() { encoder.setFragmentTexture(one, index: i) }
        fill(kit.ground)
        city(kit.town)
        encoder.setFragmentBytes(e, length: e.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        fill(kit.times)
        fill(kit.plus)
        if tone.isLight { city(kit.windows) }
        encoder.setFragmentTexture(pictures.pet ?? kit.fibre, index: 0)
        fill(kit.hole)
    }
}

private struct SREntrancePaperMetal: UIViewRepresentable {
    let pictures: SREntrancePaperPictures, input: SREntranceInput, ms: Double
    func makeUIView(context: Context) -> SREntrancePaperSurface { SREntrancePaperSurface(pictures) }
    func updateUIView(_ view: SREntrancePaperSurface, context: Context) { view.show(ms, ticket: input.ticket) }
    static func dismantleUIView(_ view: SREntrancePaperSurface, coordinator: ()) { view.releaseDrawables() }
}
#endif
