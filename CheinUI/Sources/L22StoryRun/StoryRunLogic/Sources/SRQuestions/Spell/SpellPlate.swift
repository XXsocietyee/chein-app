import Foundation
import SRCore
import SRSkins

/// 一个字的墨形从哪来。界面用 CoreText，测试用假的。
public protocol QZSpellInk {
    /// 居中撑满一格的字，0 到 1，从左上角起一行一行排，共 `width * height` 个。
    func ink(_ char: String, width: Int, height: Int, stretch: Bool) -> [Float]
}

/// 字撑多大：照 kit/mat.js 的 glyph。`stretch` 是灯管字，再撑满一点。
public enum QZSpellFit {
    /// 先按格高的九成写。
    public static let size = 0.9
    public static func scale(inkWidth: Double, inkHeight: Double, width: Double, height: Double, stretch: Bool) -> (x: Double, y: Double) {
        guard inkWidth > 0, inkHeight > 0 else { return (1, 1) }
        let k = min(1.25, width * 0.84 / inkWidth, height * 0.84 / inkHeight)
        return stretch ? (min(k * 1.06, width * 0.88 / inkWidth), min(k * 1.06, height * 0.9 / inkHeight)) : (k, k)
    }
}

/// 两张 512 的噪点：一张连着的，一张一粒一粒的。种子和算法照 kit/core.js 的 noise，出来的数一样。
public struct QZSpellGrain: Sendable {
    public static let side = 512
    public static let shared = QZSpellGrain()
    public let cloud: [Float], speck: [Float]
    /// 原型的 U.fb：取整，不插值。
    func cloud(_ x: Double, _ y: Double) -> Float { cloud[(Int(y) & 511) * Self.side + (Int(x) & 511)] }
    init() {
        let n = Self.side
        var seed = 7
        func next() -> Double { seed = (seed * 16807) % 2147483647; return Double(seed) / 2147483647 }
        var speck = [Float](repeating: 0, count: n * n), cloud = [Double](repeating: 0, count: n * n)
        for i in 0..<n * n { speck[i] = Float(next()) }
        var c = 8, amp = 0.5, sum = 0.0
        while c <= 256 {
            var g = [Double](repeating: 0, count: c * c)
            for i in 0..<c * c { g[i] = next() }
            let q = Double(n) / Double(c)
            for y in 0..<n {
                let gy = Double(y) / q, y0 = Int(gy), y1 = (y0 + 1) % c
                var fy = gy - Double(y0); fy = fy * fy * (3 - 2 * fy)
                for x in 0..<n {
                    let gx = Double(x) / q, x0 = Int(gx), x1 = (x0 + 1) % c
                    var fx = gx - Double(x0); fx = fx * fx * (3 - 2 * fx)
                    let a = g[y0 * c + x0], b = g[y0 * c + x1], d = g[y1 * c + x0], e = g[y1 * c + x1]
                    let top = a + (b - a) * fx, low = d + (e - d) * fx
                    cloud[y * n + x] += amp * (top + (low - top) * fy)
                }
            }
            sum += amp; amp *= 0.56; c *= 2
        }
        self.speck = speck
        self.cloud = cloud.map { Float(min(1, max(0, ($0 / sum - 0.5) * 2.1 + 0.5))) }
    }
}

/// 着色器要的那张灰图，和匾在两倍像素里的位置。换一个字只重写那一格。
public struct QZSpellPlate: Sendable {
    /// 缺口最多画几个；`uniforms` 一共几格。
    public static let gapLimit = 12, uniformCount = 172
    static let inkY = 516, bloomPad = 12

    public let width: Int, height: Int, layout: QZSpellLayout, look: Look
    /// 灰图，一格一个字节。
    public private(set) var gray: [UInt8]
    /// 每一格现在写的是什么；nil 是空着的缺口。
    public private(set) var letters: [String?]
    /// 字那一块：左上角和大小；一格多大。都是两倍像素。
    let inX: Int, inY: Int, inW: Int, inH: Int, cellW: Int, cellH: Int
    /// 残字另放一块，和字那一块一样大；没有残字就没有这一块。
    let stubY: Int
    let bloomY: Int, bloomW: Int, bloomH: Int
    /// 匾上看得见的墨：缺口里是放上去的字，外面是残字。
    private var cover: [Float]
    /// 每一格的残字（灯管字已经是管子）、缺口里外、服务器切掉的那一块。没有残字的格子不在里面。
    private struct Rest: Sendable { var ink: [Float], inside: [Bool], cut: [Bool] }
    /// 判对以后：残字和放上去的字是同一个字了，整格换成完整的字，灯管的断口才收得干净。
    public private(set) var isJoined = false
    private var rests: [Int: Rest] = [:], unwritten: Set<Int> = []

    public init(layout: QZSpellLayout, look: Look) {
        self.layout = layout; self.look = look
        let frames = layout.cells.map(\.frame), c = layout.canvas
        let x0 = frames.map(\.x).min() ?? 0, y0 = frames.map(\.y).min() ?? 0, x1 = frames.map { $0.x + $0.width }.max() ?? 1, y1 = frames.map { $0.y + $0.height }.max() ?? 1
        inX = Int(((x0 - c.x) * 2).rounded()); inY = Int(((y0 - c.y) * 2).rounded())
        inW = max(2, Int(((x1 - x0) * 2).rounded())); inH = max(2, Int(((y1 - y0) * 2).rounded())); cellW = Int(((frames.first?.width ?? 1) * 2).rounded()); cellH = Int(((frames.first?.height ?? 1) * 2).rounded())
        let hasStub = layout.cells.contains { $0.stub != nil }
        stubY = Self.inkY + inH + 2
        bloomY = stubY + (hasStub ? inH + 2 : 0); bloomW = inW / 4 + Self.bloomPad * 2; bloomH = look == .stardust ? inH / 4 + Self.bloomPad * 2 : 0
        width = max(1030, inW + 2, bloomW + 2); height = bloomY + bloomH + 2
        gray = [UInt8](repeating: 0, count: width * height)
        cover = [Float](repeating: 0, count: inW * inH)
        letters = [String?](repeating: nil, count: layout.cells.count)
        let across = cellW, down = cellH, neon = look == .cyber
        for (i, c) in layout.cells.enumerated() {
            guard let stub = c.stub else { continue }
            var ink = stub.ink(width: across, height: down, stretch: neon)
            if neon { ink = QZSpellTubes.tube(ink, width: across, height: down) }
            let gap = QZSpellGap(layout, i)
            var inside = [Bool](repeating: false, count: across * down), cut = inside
            for y in 0..<down { for x in 0..<across {
                inside[y * across + x] = gap.far(gap.x + x, gap.y + y) < 1
                cut[y * across + x] = stub.isCut(x, y, width: across, height: down, stretch: neon)
            } }
            rests[i] = Rest(ink: ink, inside: inside, cut: cut)
            unwritten.insert(i)
        }
        // 噪点两块，四边各多一圈，头尾才接得上
        let grain = QZSpellGrain.shared, n = QZSpellGrain.side
        for y in 0..<n + 2 {
            let from = ((y + n - 1) % n) * n, to = y * width
            for x in 0..<n + 2 {
                let i = from + (x + n - 1) % n
                gray[to + x] = UInt8(grain.cloud[i] * 255); gray[to + n + 2 + x] = UInt8(grain.speck[i] * 255)
            }
        }
    }

    /// 一格在字那一块里的左上角。
    func origin(_ i: Int) -> (x: Int, y: Int) {
        let f = layout.cells[i].frame
        return (Int(((f.x - layout.canvas.x) * 2).rounded()) - inX, Int(((f.y - layout.canvas.y) * 2).rounded()) - inY)
    }

    /// 这一格现在的墨形（灯管字是管子）。
    public func ink(of i: Int) -> [Float] {
        let (x0, y0) = origin(i)
        var a: [Float] = []
        a.reserveCapacity(cellW * cellH)
        for y in 0..<cellH { a.append(contentsOf: cover[((y0 + y) * inW + x0)..<((y0 + y) * inW + x0 + cellW)]) }
        return a
    }
    /// 这一格哪些像素在缺口里；没有残字的格子是 nil，整格都归放上去的字。
    func inside(_ i: Int) -> [Bool]? { rests[i]?.inside }

    /// 把字写进去。返回变了的那几格和它们的墨形（灯管字已经收成管子）。
    public mutating func write(_ next: [String?], _ maker: some QZSpellInk, joined: Bool = false) -> [Int: [Float]] {
        if joined != isJoined { isJoined = joined; unwritten.formUnion(rests.keys) }
        var out: [Int: [Float]] = [:]
        for i in letters.indices where i < next.count && (next[i] != letters[i] || unwritten.contains(i)) {
            letters[i] = next[i]; unwritten.remove(i)
            var a = [Float](repeating: 0, count: cellW * cellH)
            if let char = next[i], !char.isEmpty {
                let got = maker.ink(char, width: cellW, height: cellH, stretch: look == .cyber)
                if got.count == a.count { a = got }
                if look == .cyber { a = QZSpellTubes.tube(a, width: cellW, height: cellH) }
            }
            let (x0, y0) = origin(i)
            let rest = rests[i], whole = joined && next[i] != nil
            for y in 0..<cellH {
                for x in 0..<cellW {
                    let p = y * cellW + x, v = a[p]
                    gray[(Self.inkY + y0 + y) * width + x0 + x] = UInt8(min(1, max(0, v)) * 255)
                    if let rest {
                        // 毛边往里缩的地方，残字已经被切掉了，拿放上去的字补，笔画才接得上
                        let out = whole ? v : rest.cut[p] ? max(rest.ink[p], v) : rest.ink[p]
                        gray[(stubY + y0 + y) * width + x0 + x] = UInt8(min(1, max(0, out)) * 255)
                        if !rest.inside[p] { a[p] = out }
                    }
                    cover[(y0 + y) * inW + x0 + x] = a[p]
                }
            }
            out[i] = a
        }
        if !out.isEmpty, look == .stardust { bloom() }
        return out
    }

    /// 示范的手走哪一行：看得见的墨最多的那一行，擦过去才带得出字。一点墨都没有就是 nil。和网页一样隔六行看一次。
    public var handRow: Double? {
        let b = layout.board, px = Int(((b.x - layout.canvas.x) * 2).rounded()) - inX, py = Int(((b.y - layout.canvas.y) * 2).rounded()) - inY
        let pw = b.width * 2, ph = Int((b.height * 2).rounded()), from = px + Int(pw * 0.2), to = Double(px) + pw * 0.84
        var best: Float = 0, row: Int?
        for y in stride(from: py + 48, to: py + ph - 48, by: 6) {
            var sum: Float = 0
            for k in stride(from: -16, through: 16, by: 8) where y + k >= 0 && y + k < inH {
                for x in stride(from: from, to: inW, by: 3) where x >= 0 && Double(x) < to { sum += cover[(y + k) * inW + x] }
            }
            if sum > best { best = sum; row = y }
        }
        return row.map { layout.canvas.y + Double($0 + inY) / 2 }
    }

    /// 示范擦开哪一角：格子里靠边一圈八处，挑墨最多的那处，露得出字的一角。没墨就在正中。页面坐标。
    func corner(_ i: Int) -> QZPoint {
        let f = layout.cells[i].frame, (x0, y0) = origin(i), r = Int(0.27 * Double(min(cellW, cellH))), cx = x0 + cellW / 2, cy = y0 + cellH / 2
        var best = (x: cx, y: cy), most: Float = 0
        for k in 0..<8 {
            let a = Double(k) * .pi / 4, px = cx + Int(cos(a) * Double(cellW) * 0.2), py = cy + Int(sin(a) * Double(cellH) * 0.19)
            var sum: Float = 0
            for y in stride(from: -r, through: r, by: 4) { for x in stride(from: -r, through: r, by: 4) {
                let u = px + x, v = py + y
                guard x * x + y * y < r * r * 3 / 5, u >= x0, u < x0 + cellW, v >= y0, v < y0 + cellH else { continue }
                sum += cover[v * inW + u]
            } }
            if sum > most { most = sum; best = (px, py) }
        }
        return QZPoint(f.x + Double(best.x - x0) / 2, f.y + Double(best.y - y0) / 2)
    }

    /// 相纸上字的晕：四分之一大，糊三遍。
    private mutating func bloom() {
        var q = [Float](repeating: 0, count: bloomW * bloomH)
        for y in 0..<inH / 4 { for x in 0..<inW / 4 { q[(y + Self.bloomPad) * bloomW + x + Self.bloomPad] = cover[y * 4 * inW + min(inW - 1, x * 4 + 1)] } }
        q = Self.blur(q, bloomW, bloomH, radius: 4, times: 3)
        for y in 0..<bloomH { for x in 0..<bloomW { gray[(bloomY + y) * width + x] = UInt8(min(1, max(0, q[y * bloomW + x])) * 255) } }
    }

    static func blur(_ from: [Float], _ w: Int, _ h: Int, radius r: Int, times: Int) -> [Float] {
        var a = from, b = from
        let k = Float(2 * r + 1)
        for _ in 0..<times {
            for y in 0..<h {
                var s: Float = 0
                for x in -r...r { s += a[y * w + min(w - 1, max(0, x))] }
                for x in 0..<w { b[y * w + x] = s / k; s += a[y * w + min(w - 1, x + r + 1)] - a[y * w + max(0, x - r)] }
            }
            for x in 0..<w {
                var s: Float = 0
                for y in -r...r { s += b[min(h - 1, max(0, y)) * w + x] }
                for y in 0..<h { a[y * w + x] = s / k; s += b[min(h - 1, y + r + 1) * w + x] - b[max(0, y - r) * w + x] }
            }
        }
        return a
    }

    // MARK: 给着色器的数

    /// 每一格：0 画面大小 · 2 从哪长合 · 4 匾 · 8 衬纸 · 12 时间 · 13 长合几成 · 14 摊开几成 · 15 浅底 · 16 等回执的明暗 · 17 几个缺口 · 18 图的大小
    /// · 20 字那一块 · 24 字从图的第几行起 · 25 晕从第几行起 · 26 一格多大 · 28 痕迹（光晕）几列几行 · 30 没有残字的空缺口，城市里边多亮 · 31 残字从第几行起
    /// · 32 起八圈水纹（x、y、时刻、多重）· 64 起每个缺口八格（x、y、偏、偏、第几格、补上没有、错开 x、错开 y）· 160 起每个缺口有没有残字。
    public func uniforms(_ desk: QZSpellDesk, isLight: Bool) -> [Float] {
        var u = [Double](repeating: 0, count: Self.uniformCount)
        let c = layout.canvas, board = desk.board
        func put(_ at: Int, _ v: [Double]) { for (i, x) in v.enumerated() { u[at + i] = x } }
        func box(_ f: QZRect) -> [Double] { [(f.x - c.x) * 2, (f.y - c.y) * 2, f.width * 2, f.height * 2] }
        let size = QZSpellDesk.frameSize(layout, look)
        put(0, [c.width * 2, c.height * 2, (board.healFrom.x - c.x) * 2, (board.healFrom.y - c.y) * 2]); put(4, box(layout.board)); put(8, box(layout.sheet))
        put(12, [board.time, board.heal, desk.unfold, isLight ? 1 : 0, desk.pulse])
        put(18, [Double(width), Double(height), Double(inX), Double(inY), Double(inW), Double(inH), Double(Self.inkY), Double(bloomY), Double(cellW), Double(cellH), Double(size.columns), Double(size.rows), 0.5, Double(stubY)])
        for (i, r) in desk.ripples.suffix(8).enumerated() { put(32 + i * 4, [r.x, r.y, r.at, r.weight]) }
        var n = 0
        for (i, cell) in layout.cells.enumerated() where cell.isGap && n < Self.gapLimit {
            let f = cell.frame, o = QZSpellGap.offset(cell, i), bad = desk.bad(i)
            put(64 + n * 8, [(f.x - c.x) * 2, (f.y - c.y) * 2, o.0, o.1, Double(i), board.filled[i] == nil ? 0 : 1, bad * f.width * 0.14, bad * f.height * -0.1])
            u[160 + n] = cell.stub == nil ? 0 : 1
            n += 1
        }
        u[17] = Double(n)
        return u.map { Float($0) }
    }
}

/// 选字自己的几种颜色，照 mat.js 和 kind.css。
public struct QZSpellTint: Equatable, Sendable {
    /// 匾和纸的底。
    public var plate: RGBA
    /// 长合的那道边；城市是灯管。
    public var join: RGBA
    /// 字块：底、字、边。
    public var tile: RGBA, letter: RGBA, edge: RGBA, edgeWidth: Double, corner: Double
    /// 城市灯牌的边框。
    public static let sign = RGBA(0x7fd4ff)
    public init(_ s: Skin) {
        let light = s.isLight
        switch s.look {
        case .paper: plate = light ? s.ground.mixed(RGBA(0xfffdf4), 0.62) : s.ground.mixed(RGBA(0xffffff), 0.10)
        case .stardust: plate = RGBA(0xf6f4ee).mixed(s.ground, light ? 0 : 0.05)
        case .survival, .cyber: plate = RGBA(0x101219).mixed(light ? RGBA(0x2a2c36) : s.ground, 0.3)
        }
        join = s.look == .cyber ? s.neon : s.gold
        switch s.look {
        case .paper: tile = plate; letter = s.deep; edge = RGBA(0, 0); edgeWidth = 0; corner = 1
        case .stardust: tile = RGBA(0x1b1b1b); letter = RGBA(0xf6f4ee); edge = letter; edgeWidth = 3; corner = 0
        case .survival: tile = s.deep; letter = s.ground; edge = RGBA(0, 0); edgeWidth = 0; corner = 3
        case .cyber: tile = RGBA(0x14161f); letter = s.neon; edge = RGBA(0xffffff, 0.16); edgeWidth = 1; corner = 6
        }
    }
}
