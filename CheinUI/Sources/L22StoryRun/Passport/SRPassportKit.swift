#if canImport(UIKit)
import CoreGraphics
import MetalKit

/// 编译好的着色器，整个 App 只编一次。编不出来就是 nil，界面退到平着的两页，流程照走。
final class SRPassportKit: @unchecked Sendable {
    enum Part: String, CaseIterable { case desk = "srPassDesk", plate = "srPassPlate", side = "srPassSide", under = "srPassUnder", front = "srPassFront", page = "srPassPage", thing = "srPassThing", tool = "srPassTool" }
    static let format = MTLPixelFormat.bgra8Unorm, samples = 4
    static let shared: SRPassportKit? = SRPassportKit()

    let device: MTLDevice, queue: MTLCommandQueue
    private let states: [Part: MTLRenderPipelineState]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: SRPassportShader.source, options: nil) else { return nil }
        var states: [Part: MTLRenderPipelineState] = [:]
        for part in Part.allCases {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: part == .thing || part == .tool ? "srPassCard" : "srPassMesh")
            d.fragmentFunction = library.makeFunction(name: part.rawValue)
            guard let color = d.colorAttachments[0], d.vertexFunction != nil, d.fragmentFunction != nil else { return nil }
            d.rasterSampleCount = Self.samples
            color.pixelFormat = Self.format
            color.isBlendingEnabled = true   // 着色器给的是乘过透明度的颜色
            color.sourceRGBBlendFactor = .one; color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha; color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            guard let state = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
            states[part] = state
        }
        self.device = device; self.queue = queue; self.states = states
    }
    func state(_ part: Part) -> MTLRenderPipelineState { states[part]! }

    /// 一张图搬到显卡上，带一层层缩小的，斜着看不闪。哪条线程都能叫。
    func texture(_ image: CGImage) -> MTLTexture? {
        let w = image.width, h = image.height
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.format, width: w, height: h, mipmapped: true)
        d.usage = .shaderRead; d.storageMode = .shared
        guard let out = device.makeTexture(descriptor: d),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data else { return nil }
        out.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: w * 4)
        if out.mipmapLevelCount > 1, let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: out); blit.endEncoding(); buffer.commit()
        }
        return out
    }
    /// 没有的那几层用它垫着。
    func blank() -> MTLTexture? {
        let out = device.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: Self.format, width: 1, height: 1, mipmapped: false))
        var clear: UInt32 = 0
        out?.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &clear, bytesPerRow: 4)
        return out
    }
}

/// 书的几块形状。x 从页的正中算，v 离中缝多远，h 离纸面多高。一个点八个数：位置、法线、在图的哪里。
struct SRPassportMeshes {
    struct Mesh { var points: MTLBuffer, indexes: MTLBuffer, count: Int }
    let desk: Mesh, page: Mesh, under: Mesh, plate: Mesh, front: Mesh, spine: Mesh, block: Mesh, shell: Mesh

    /// 城市那本是硬卡片：厚一点，纸面是平的。
    init?(device: MTLDevice, camera: SRPassportCamera, look: DGLook) {
        let W = camera.width, H = camera.height, E = camera.edge, r = W * 0.03, isCard = look == .cyber, paper = isCard ? 12.0 : 8, shell = isCard ? 6.0 : 5
        typealias P = SIMD3<Double>
        func put(_ points: [Float], _ indexes: [UInt16]) -> Mesh? {
            guard let a = device.makeBuffer(bytes: points, length: points.count * MemoryLayout<Float>.stride, options: .storageModeShared),
                  let b = device.makeBuffer(bytes: indexes, length: indexes.count * MemoryLayout<UInt16>.stride, options: .storageModeShared) else { return nil }
            return Mesh(points: a, indexes: b, count: indexes.count)
        }
        func grid(_ nu: Int, _ nv: Int, _ at: (Double, Double) -> P) -> Mesh? {
            var points: [Float] = [], indexes: [UInt16] = []
            for j in 0...nv { for i in 0...nu {
                let u = Double(i) / Double(nu), v = Double(j) / Double(nv), p = at(u, v), a = at(u + 1e-3, v) - p, b = at(u, v + 1e-3) - p
                var n = P(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
                n /= max(1e-12, (n * n).sum().squareRoot()) * (n.z < 0 ? -1 : 1)
                points += [p.x, p.y, p.z, n.x, n.y, n.z, u, v].map { Float($0) }
            } }
            for j in 0..<nv { for i in 0..<nu {
                let a = UInt16(j * (nu + 1) + i), b = a + UInt16(nu + 1)
                indexes += [a, b, a + 1, a + 1, b, b + 1]
            } }
            return put(points, indexes)
        }
        // 平的那几片横着多切几刀，软封皮才弯得过去。
        func flat(_ w: Double, _ from: Double, _ to: Double, _ h: Double) -> Mesh? { grid(1, 28) { P(($0 - 0.5) * w, from + (to - from) * $1, h) } }
        // 一片的侧面：沿着外沿走一圈。
        func rim(_ w: Double, _ h: Double, _ r: Double, _ from: Double, _ to: Double) -> Mesh? {
            var edge: [(x: Double, v: Double, a: Double, b: Double)] = (0...28).map { (-w, (h - r) * Double($0) / 28, -1, 0) }
            for i in 1...8 { let t = Double(i) / 16 * .pi; edge.append((-w + r - cos(t) * r, h - r + sin(t) * r, -cos(t), sin(t))) }
            for i in 0...8 { let t = Double(i) / 16 * .pi; edge.append((w - r + sin(t) * r, h - r + cos(t) * r, sin(t), cos(t))) }
            for i in (0..<28).reversed() { edge.append((w, (h - r) * Double(i) / 28, 1, 0)) }
            var points: [Float] = [], indexes: [UInt16] = []
            for (i, e) in edge.enumerated() {
                points += [e.x, e.v, from, e.a, e.b, 0, Double(i), 0, e.x, e.v, to, e.a, e.b, 0, Double(i), 1].map { Float($0) }
                if i > 0 { let q = UInt16(i * 2 - 2); indexes += [q, q + 1, q + 2, q + 1, q + 3, q + 2] }
            }
            return put(points, indexes)
        }
        // 纸到中缝那头陷下去，外面两个角自己翘起来一点。
        func high(_ x: Double, _ v: Double) -> Double {
            guard !isCard else { return 0 }
            func corner(_ side: Double, _ k: Double) -> Double { let u = max(0, 1 - hypot(x - side * W / 2, v - H) / (W * 0.2)); return k * u * u }
            return -6 * exp(-v / 12) + corner(-1, 3.5) + corner(1, 8)
        }
        guard let desk = flat(W * 9, -W * 6, W * 6, -paper - shell),
              let page = grid(28, 44, { a, b in let x = (a - 0.5) * W, v = pow(b, 1.8) * H - 1.4 * (1 - b); return P(x, v, high(x, max(0, v))) }),
              let under = flat(W, 0, H, 0), let plate = flat(W + E * 2, 0, H + E, -paper), let front = flat(W + E * 2, 0, H + E, -paper - shell),
              let spine = flat(W + E * 2 - 1, -7, 7, -paper - 1), let block = rim(W / 2, H, r, 0, -paper), let cover = rim(W / 2 + E, H + E, r + E, -paper, -paper - shell) else { return nil }
        self.desk = desk; self.page = page; self.under = under; self.plate = plate; self.front = front; self.spine = spine; self.block = block; self.shell = cover
    }
}
#endif
