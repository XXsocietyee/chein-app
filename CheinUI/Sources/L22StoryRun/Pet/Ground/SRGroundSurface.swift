#if canImport(UIKit)
import CheinAssets
import MetalKit
import SwiftUI
import UIKit

/// 编译好的着色器，整个 App 只编一次。编不出来就是 nil，界面退到二维画法。
final class SRGroundKit: @unchecked Sendable {
    let device: MTLDevice, queue: MTLCommandQueue, ground: MTLRenderPipelineState, town: MTLRenderPipelineState, marks: MTLRenderPipelineState, scene: MTLRenderPipelineState
    static let format = MTLPixelFormat.bgra8Unorm
    static let shared: SRGroundKit? = SRGroundKit()

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: SRGroundShader.source, options: nil) else { return nil }
        func pipeline(_ vertex: String, _ fragment: String) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            guard let color = d.colorAttachments[0], d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            color.pixelFormat = Self.format
            color.isBlendingEnabled = true // 着色器给的是乘过透明度的颜色
            color.sourceRGBBlendFactor = .one; color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha; color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let ground = pipeline("srGroundVertex", "srGroundFragment"), let town = pipeline("srGroundTownVertex", "srGroundTownFragment"), let marks = pipeline("srGroundMarkVertex", "srGroundMarkFragment"), let scene = pipeline("srGroundVertex", "srGroundSceneFragment") else { return nil }
        self.device = device; self.queue = queue; self.ground = ground; self.town = town; self.marks = marks; self.scene = scene
    }
}

/// 一块地用到的显存：纸、灯牌的条、一粒一粒的。在后台做好，一次交给画面。
final class SRGroundAssets: @unchecked Sendable {
    let tone: SRGroundTone, texture: SRGroundTexture
    let paper: MTLTexture, signs: MTLTexture, strands: MTLTexture
    let marks: MTLBuffer?, dustCount: Int, airCount: Int
    /// 纸本远处的折纸城；别的样子没有。
    let town: MTLBuffer?, townCount: Int

    init?(kit: SRGroundKit, tone: SRGroundTone, seed: UInt64) {
        let texture = SRGroundTexture.make(tone: tone, seed: seed)
        guard let paper = Self.paper(kit, tone, texture), let signs = Self.signs(kit, texture), let strands = Self.strands(kit, tone) else { return nil }
        self.tone = tone; self.texture = texture; self.paper = paper; self.signs = signs; self.strands = strands
        let corners = tone.isPaved ? SRGroundTown.corners : []
        townCount = corners.count
        var built: [SIMD4<Float>] = []
        built.reserveCapacity(corners.count * 2)
        for c in corners {
            let isLit: Float = c.isLit ? 1 : 0
            built.append(SIMD4(Float(c.x), Float(c.y), Float(c.distance), isLit))
            built.append(SIMD4(Float(c.u), Float(c.top), Float(c.id), Float(c.row)))
        }
        town = built.isEmpty ? nil : kit.device.makeBuffer(bytes: built, length: built.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared)
        // 星尘地上的细颗粒由地面着色器自己长，这里不再一粒粒摆。空中飘的排在最后，掷骰时整段不画。
        let still = texture.marks.filter { $0.kind != .air && $0.kind != .dust }, air = texture.marks.filter { $0.kind == .air }
        dustCount = still.count; airCount = air.count
        var data: [SIMD4<Float>] = []
        data.reserveCapacity((still.count + air.count) * 3)
        for m in still + air {
            data.append(SIMD4(Float(m.x), Float(m.depth), Float(m.radius), Float(m.phase)))
            data.append(SIMD4(Float(m.threshold), Float(m.weight), Float(m.speed), Float(m.kind.rawValue)))
            data.append(SIMD4(Float(m.height), Float(m.period), 0, 0))
        }
        marks = data.isEmpty ? nil : kit.device.makeBuffer(bytes: data, length: data.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared)
    }

    private static func signs(_ kit: SRGroundKit, _ texture: SRGroundTexture) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm, width: 128, height: 1, mipmapped: false)
        d.usage = .shaderRead
        guard let out = kit.device.makeTexture(descriptor: d) else { return nil }
        let profile = texture.streakProfile(count: 128)
        var bytes = [UInt8](repeating: 0, count: 256)
        for i in 0..<128 { bytes[i * 2] = UInt8(profile[0][i] * 255); bytes[i * 2 + 1] = UInt8(profile[1][i] * 255) }
        out.replace(region: MTLRegionMake2D(0, 0, 128, 1), mipmapLevel: 0, withBytes: bytes, bytesPerRow: 256)
        return out
    }

    /// 地面用的就是故事那张纸，按倒下去以后的大小铺开。
    private static func paper(_ kit: SRGroundKit, _ tone: SRGroundTone, _ texture: SRGroundTexture) -> MTLTexture? {
        guard let sheet = tone.sheet else { return blank(kit) }
        return painted(kit, width: 1024, height: 2048) { context in
            context.scaleBy(x: 1024 / SRGroundTexture.sheetWidth, y: 2048 / SRGroundTexture.sheetHeight)
            SRGroundPaper.draw(sheet, texture, in: context)
        }
    }

    /// 纤维单独一张透明的图，四边接得上。
    private static func strands(_ kit: SRGroundKit, _ tone: SRGroundTone) -> MTLTexture? {
        guard tone.isPaved, let sheet = tone.sheet else { return blank(kit) }
        let side = Int(SRGroundStrand.side)
        return painted(kit, width: side, height: side) { SRGroundPaper.draw(SRGroundStrand.all(isLight: tone.isLight), sheet, isLight: tone.isLight, in: $0) }
    }

    private static func blank(_ kit: SRGroundKit) -> MTLTexture? {
        kit.device.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false))
    }

    private static func painted(_ kit: SRGroundKit, width w: Int, height h: Int, _ draw: (CGContext) -> Void) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: true)
        d.usage = .shaderRead
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let out = kit.device.makeTexture(descriptor: d) else { return nil }
        // 翻成左上角是原点，和网页的画布一样。
        context.translateBy(x: 0, y: CGFloat(h))
        context.scaleBy(x: 1, y: -1)
        draw(context)
        guard let bytes = context.data else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: context.bytesPerRow)
        if let buffer = kit.queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit()
        }
        return out
    }
}

/// 湿的地方在哪，和场景图对着用的一张小图。没有水洼的那一套给一张空的。
enum SRGroundPuddles {
    static func texture(_ device: MTLDevice, _ image: CGImage?) -> MTLTexture? {
        let w = image?.width ?? 1, h = image?.height ?? 1, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let out = device.makeTexture(descriptor: d) else { return nil }
        if let image { context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        guard let bytes = context.data else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: context.bytesPerRow)
        return out
    }
}

/// 透明的一层。会动的时候才按帧画；不动就画一次停住；离开画面全部放掉。
final class SRGroundSurface: MTKView {
    struct Input: Equatable {
        var tone: SRGroundTone, seed: UInt64, camera: DGCamera, scroll: SRGroundScroll, light: SRGroundLight, reduced: Bool, active: Bool
        /// 底下铺着场景图：花纹不画，只叠影子、光和落水的一圈。宠物多高、此刻露出几成。
        var scene: SRScenePictures.Scene?, petHeight = 11.0, petSeen = 1.0
    }

    private let kit: SRGroundKit
    private var input: Input?, assets: SRGroundAssets?, puddles: MTLTexture?, loading: Task<Void, Never>?
    private var sceneSlots = [SIMD4<Float>](repeating: .zero, count: SRGroundShader.sceneSlots)
    private var follow = SRGroundFollow(), rivalShine = 0.0, last: CFTimeInterval = 0, isWalking = false
    private var slots = [SIMD4<Float>](repeating: .zero, count: SRGroundShader.slots)
    private var prints = [SIMD4<Float>](repeating: .zero, count: SRGroundScroll.printLimit * 3)
    private var paint = Paint()

    /// 颜色只在换主题时算一次，不在每帧里拆字符串。
    private struct Paint {
        var lit = SIMD4<Float>.zero, ink = SIMD4<Float>.zero, accent = SIMD4<Float>.zero, accent2 = SIMD4<Float>.zero, shadow = SIMD4<Float>.zero
        var paper = SIMD4<Float>.zero, sky = SIMD4<Float>.zero
        var patch = SIMD4<Float>.zero, patchAlpha = 0.0
    }

    init(kit: SRGroundKit) {
        self.kit = kit
        super.init(frame: .zero, device: kit.device)
        colorPixelFormat = SRGroundKit.format
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        isOpaque = false; backgroundColor = .clear; layer.isOpaque = false
        isUserInteractionEnabled = false; isAccessibilityElement = false; accessibilityElementsHidden = true
        framebufferOnly = true; isPaused = true; enableSetNeedsDisplay = true
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError("只从代码里建") }

    func update(_ next: Input) {
        guard next != input else { return }
        let old = input
        isWalking = old.map { $0.scroll.offset != next.scroll.offset } ?? false
        input = next
        if old?.tone != next.tone || old?.seed != next.seed || old?.scene != next.scene { load(next) }
        if old?.tone != next.tone || old?.light.dieLuminance != next.light.dieLuminance || old?.camera != next.camera { mix(next) }
        wake()
    }

    func stop() {
        loading?.cancel(); loading = nil
        isPaused = true; assets = nil; puddles = nil; input = nil; last = 0
        releaseDrawables()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { isPaused = true; last = 0 } else { wake() }
    }

    private func load(_ next: Input) {
        loading?.cancel(); loading = nil
        if let scene = next.scene {   // 有图：花纹那几张贴图一张都不做
            assets = nil; puddles = SRGroundPuddles.texture(kit.device, scene.puddles.flatMap { CheinAssets.uiImage($0)?.cgImage })
            return
        }
        puddles = nil
        let kit = self.kit, tone = next.tone, seed = next.seed
        loading = Task { [weak self] in
            let made = await Task.detached(priority: .userInitiated) { SRGroundAssets(kit: kit, tone: tone, seed: seed) }.value
            guard !Task.isCancelled, let self else { return }
            self.assets = made
            if made == nil { self.isPaused = true } else { self.wake() }
        }
    }

    private func mix(_ next: Input) {
        func color(_ c: SRGroundRGB) -> SIMD4<Float> { SIMD4(Float(c.r / 255), Float(c.g / 255), Float(c.b / 255), 0) }
        let tone = next.tone, patch = tone.patch(dieLuminance: next.light.dieLuminance)
        paint.lit = color(SRGroundRGB(hex: tone.lit)); paint.accent = color(SRGroundRGB(hex: tone.accent)); paint.accent2 = color(SRGroundRGB(hex: tone.accent2))
        // 雾天的水光是白的，不是黑字的颜色
        paint.ink = color(tone.look == .survival && tone.isLight ? .white : SRGroundRGB(hex: tone.ink))
        paint.shadow = color(SRGroundRGB(hex: tone.shadow)); paint.sky = color(SRGroundRGB(hex: tone.sky))
        if let sheet = tone.sheet { paint.paper = color(sheet.base) }
        if let road = tone.road {   // 这一层自己就是整块底：近处、远处、天
            paint.lit = color(SRGroundRGB(hex: road.near)); paint.ink = color(SRGroundRGB(hex: road.far)); paint.patch = color(SRGroundRGB(hex: road.sky)); paint.patchAlpha = 0
            return
        }
        paint.patch = color(patch.color); paint.patchAlpha = patch.alpha
    }

    private func wake() {
        guard let input, window != nil else { return }
        guard input.active else { isPaused = true; last = 0; return }
        if isMoving(input, now: CACurrentMediaTime(), settling: true) { run(input) } else { isPaused = true; enableSetNeedsDisplay = true; setNeedsDisplay() }
    }

    private func run(_ input: Input) {
        preferredFramesPerSecond = isWalking || input.light.air || !input.light.ripples.isEmpty ? 60 : 30
        enableSetNeedsDisplay = false; isPaused = false
    }

    private func isMoving(_ input: Input, now: Double, settling: Bool) -> Bool {
        guard !input.reduced else { return false }
        if input.scene != nil { return settling || input.light.rings.contains { $0.age(now: now) < 1 } }
        return input.tone.isAlive || input.light.air || settling || !input.scroll.prints.isEmpty && fading(input, now) || input.light.ripples.contains { $0.age(now: now) < 1 }
    }

    private func fading(_ input: Input, _ now: Double) -> Bool {
        input.scroll.prints.last.map { SRGroundScroll.fade($0, now: now, tone: input.tone).size > 0 } ?? false
    }

    override func draw(_ rect: CGRect) {
        guard let input, assets != nil || puddles != nil, bounds.width > 1, bounds.height > 1, let pass = currentRenderPassDescriptor, let drawable = currentDrawable,
              let buffer = kit.queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        let now = CACurrentMediaTime(), dt = last == 0 ? 0 : min(0.05, now - last)
        last = now
        let wanted = input.light.dieRests && input.light.die != nil ? (input.scene == nil ? paint.patchAlpha : 1) : 0
        // 减弱动态：光直接到位，不慢慢追。
        let shines = shine(input, input.reduced ? 100 : dt), settling = follow.step(input.reduced ? 100 : dt, die: input.light.die, patch: wanted) || shines
        fill(input, assets, now)
        if let scene = input.scene { paintScene(input, scene, encoder) } else if let assets { paintGround(input, assets, now, encoder) }
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
        if !isPaused, !isMoving(input, now: now, settling: settling) { isPaused = true; enableSetNeedsDisplay = true; last = 0 }
    }

    /// 远处那颗的光也慢半拍跟上，不一格一格跳。返回 true 是还没到。
    private func shine(_ input: Input, _ dt: Double) -> Bool {
        let goal = input.scene?.gold == nil ? 0 : input.light.rival?.shine ?? 0
        rivalShine += (goal - rivalShine) * (1 - exp(-dt * 9))
        guard abs(goal - rivalShine) < 0.004 else { return true }
        rivalShine = goal
        return false
    }

    private func paintScene(_ input: Input, _ scene: SRScenePictures.Scene, _ encoder: MTLRenderCommandEncoder) {
        let whole = SRScenePictures.place(scene.layers, camera: input.camera, still: input.reduced).whole, sun = scene.sun, floor = scene.paint.floor, glow = SRScenePictures.glow / 255
        sceneSlots[0] = SIMD4(Float(whole.x), Float(whole.y), Float(whole.width), Float(whole.height))
        sceneSlots[1] = SIMD4(Float(sun.x), Float(sun.far), Float(sun.long), Float(sun.dark))
        sceneSlots[2] = SIMD4(Float(sun.soft), Float(input.petHeight), Float(input.petSeen), Float(SRDieGeometry.radius))
        sceneSlots[3] = SIMD4(Float(floor.r * glow), Float(floor.g * glow), Float(floor.b * glow), scene.puddles == nil ? 0 : 1)
        if let rival = input.light.rival, let gold = scene.gold {
            sceneSlots[4] = SIMD4(Float(rival.spot.x), Float(-(rival.spot.distance + input.scroll.offset)), Float(rival.size), Float(rivalShine))
            sceneSlots[5] = SIMD4(Float(gold.r / 255), Float(gold.g / 255), Float(gold.b / 255), 1)
        } else { sceneSlots[4] = .zero; sceneSlots[5] = .zero }
        encoder.setRenderPipelineState(kit.scene)
        encoder.setFragmentBytes(slots, length: slots.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setFragmentBytes(sceneSlots, length: sceneSlots.count * MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setFragmentTexture(puddles, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    private func paintGround(_ input: Input, _ assets: SRGroundAssets, _ now: Double, _ encoder: MTLRenderCommandEncoder) {
        encoder.setRenderPipelineState(kit.ground)
        encoder.setFragmentBytes(slots, length: slots.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setFragmentTexture(assets.paper, index: 0)
        encoder.setFragmentTexture(assets.signs, index: 1)
        encoder.setFragmentTexture(assets.strands, index: 2)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if let town = assets.town {
            encoder.setRenderPipelineState(kit.town)
            encoder.setVertexBytes(slots, length: slots.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
            encoder.setVertexBuffer(town, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: assets.townCount)
        }

        encoder.setRenderPipelineState(kit.marks)
        encoder.setVertexBytes(slots, length: slots.count * MemoryLayout<SIMD4<Float>>.stride, index: 0)
        let steps = fillPrints(input, now)
        if steps > 0 {
            encoder.setVertexBytes(prints, length: steps * 3 * MemoryLayout<SIMD4<Float>>.stride, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: steps)
        }
        let count = assets.dustCount + (input.light.air ? assets.airCount : 0)
        if count > 0, let marks = assets.marks {
            encoder.setVertexBuffer(marks, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
        }
    }

    private func fill(_ input: Input, _ assets: SRGroundAssets?, _ now: Double) {
        let tone = assets?.tone ?? input.tone, ripples = input.scene == nil ? input.light.ripples : input.light.rings, camera = input.camera, light = input.light, scroll = input.scroll.offset
        func f(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
        func with(_ c: SIMD4<Float>, _ w: Double) -> SIMD4<Float> { SIMD4(c.x, c.y, c.z, Float(w)) }
        let kind: Double
        switch tone.look { case .stardust: kind = 0; case .paper: kind = 1; case .survival: kind = 2; case .cyber: kind = 3 }
        slots[0] = f(tone.road.map { Double(4 + $0.kind.rawValue) } ?? kind, input.reduced ? 0 : now.truncatingRemainder(dividingBy: 900), tone.pool, follow.patch)
        slots[1] = f(tone.wet, tone.rain, tone.snow, tone.sun)
        slots[2] = f(tone.neon, tone.isLight ? 1 : 0, tone.sheet?.tooth ?? 0, 0)
        slots[3] = paint.patch
        slots[4] = with(paint.lit, camera.push); slots[5] = with(paint.ink, camera.pan)
        slots[6] = with(paint.accent, camera.width); slots[7] = with(paint.accent2, camera.height)
        slots[8] = f(follow.x, -(follow.distance + scroll), light.pet.x, -(light.pet.distance + scroll))
        slots[9] = f(0, -9.7, scroll, camera.focal)
        for i in 0..<4 {
            guard !input.reduced, i < ripples.count, ripples[i].age(now: now) <= 1 else { slots[10 + i] = f(0, 0, -1, 0); continue }
            let r = ripples[i]
            slots[10 + i] = f(r.spot.x, -(r.spot.distance + scroll), r.age(now: now), r.strength)
        }
        slots[14] = f(camera.horizon, Double(drawableSize.height / bounds.height), DGCamera.eye + camera.lift, tone.isPaved ? SRGroundTexture.paperMelt : SRGroundTexture.melt)
        let ruts = assets?.texture.ruts ?? []
        for i in 0..<2 { slots[15 + i] = i < ruts.count ? f(ruts[i].x, ruts[i].half, ruts[i].sway, ruts[i].phase) : f(0, 1, 0, 0) }
        slots[17] = f(ruts.first?.bend ?? 0, 0, 0, 0)
        slots[18] = paint.paper; slots[19] = with(paint.sky, input.light.townDim)
    }

    private func fillPrints(_ input: Input, _ now: Double) -> Int {
        var count = 0
        for print in input.scroll.prints where count < SRGroundScroll.printLimit {
            // 减弱动态：脚印不慢慢化掉，留着。
            let left = SRGroundScroll.fade(print, now: input.reduced ? print.born : now, tone: input.tone)
            guard left.size > 0 else { continue }
            let c = paint.shadow
            prints[count * 3] = SIMD4(Float(print.x), Float(input.scroll.distance(of: print.at)), Float(0.26 * left.size), 0)
            prints[count * 3 + 1] = SIMD4(c.z, Float(left.alpha), 0, input.tone.look == .stardust ? 4 : 3)
            prints[count * 3 + 2] = SIMD4(0, 0, c.x, c.y)
            count += 1
        }
        return count
    }
}

struct SRGroundMetal: UIViewRepresentable {
    let kit: SRGroundKit, input: SRGroundSurface.Input
    func makeUIView(context: Context) -> SRGroundSurface { SRGroundSurface(kit: kit) }
    func updateUIView(_ view: SRGroundSurface, context: Context) { view.update(input) }
    static func dismantleUIView(_ view: SRGroundSurface, coordinator: ()) { view.stop() }
}
#endif
