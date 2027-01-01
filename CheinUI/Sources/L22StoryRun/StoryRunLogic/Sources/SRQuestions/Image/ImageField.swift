import Foundation
import SRCore

/// 着色器要的场，一点一格：笔迹的距离、走到圈的哪里、这里看过多少。照 kind.js 的 seg、wet、seenStep、drips、shards。
/// 三块灰图拼成一张（左上、右上、左下），所以在哪种屏幕的色彩空间里数都不变。
public struct QZImageField: Equatable, Sendable {
    public struct Drip: Equatable, Sendable { public var x: Double, y: Double, start: Double, length: Double, width: Double, delay: Double, speed: Double, phase: Double; var isDone = false }
    public struct Shard: Equatable, Sendable { public var x: Double, y: Double, dots: [QZLoop.Dot], delay: Double, drift: Double, spin: Double, gravity: Double }

    /// 场盖住桌面上的哪一块。
    public let originX: Double, originY: Double, width: Int, height: Int
    /// 宽 `width * 2`，高 `height * 2`，一行挨一行。
    public private(set) var plane: [UInt8]
    public private(set) var isDirty = true
    /// 看过的地方还在变。
    public private(set) var isWet = false
    /// 灯管跟着手亮：1 到 0。
    public private(set) var tube = 0.0
    private var wetness: [Float], seen: [Float]
    private var x0 = Int.max, y0 = Int.max, x1 = -1, y1 = -1
    private var drawn = 0, first: QZLoop.Dot?, last: QZLoop.Dot?, isClosed = false
    private var lookedAt: QZPoint?, shards: [Shard] = [], isBreaking = false
    var drips: [Drip] = []
    let look: Look, reduced: Bool
    private var stride: Int { width * 2 }

    public init(originX: Double = 0, originY: Double = 0, width: Int, height: Int, look: Look, reduced: Bool) {
        self.originX = originX; self.originY = originY; self.width = max(4, width); self.height = max(4, height); self.look = look; self.reduced = reduced
        plane = [UInt8](repeating: 0, count: self.width * self.height * 4)
        wetness = [Float](repeating: 0, count: self.width * self.height); seen = wetness
    }

    public mutating func clean() { isDirty = false }
    /// 一格里的三个数：距离、走到哪、看过多少。
    public func cell(_ x: Int, _ y: Int) -> (stroke: UInt8, along: UInt8, seen: UInt8) {
        let i = y * stride + x
        return (plane[i], plane[i + width], plane[i + height * stride])
    }

    // MARK: 跟着桌面走

    /// 手动过、走过一帧以后都叫一次：新画的补上，合上了重描，退掉了擦净。
    mutating func follow(_ board: QZImageBoard) {
        let dots = board.stroke
        if dots.isEmpty {
            if drawn > 0 { wipe() }
        } else if board.isClosed {
            if !isClosed { close(dots) }
        } else {
            if isClosed || drawn == 0 || drawn > dots.count || first != dots[0] || last != dots[drawn - 1] { wipe(); drawn = 1; first = dots[0] }
            for k in drawn..<max(drawn, dots.count) {
                line(dots[k - 1], dots[k], 0.5, 0.5)
                if look == .paper, board.isDragging { wet(dots[k].x, dots[k].y, 12, 0.8) }
                tube = 1
            }
            drawn = dots.count; last = dots[drawn - 1]
        }
        // 镜片看到哪，哪里就算看过
        if board.lens.to > 0 {
            let p = QZPoint(board.lens.atX, board.lens.atY)
            if lookedAt != p { wet(p.x, p.y, look == .paper ? 27 : 25, 1); lookedAt = p }
        } else { lookedAt = nil }
    }

    /// 过了 `dt` 秒。
    mutating func step(_ dt: Double, _ board: QZImageBoard) {
        let isPen = board.isDragging && !board.stroke.isEmpty && !board.isClosed
        if tube > 0, !isPen { tube = max(0, tube - dt * 3) }
        if board.stage == .wrong { crumble(board.stroke, reduced ? (look == .paper ? 9 : 0.3) : board.broken) }
        dry(dt)
    }

    /// 合上的一整圈，带上每一处走到几成。
    mutating func close(_ dots: [QZLoop.Dot]) {
        wipe()
        guard dots.count > 1 else { return }
        var length = [0.0]
        for i in 1..<dots.count { length.append(length[i - 1] + hypot(dots[i].x - dots[i - 1].x, dots[i].y - dots[i - 1].y)) }
        let total = max(1e-6, length[dots.count - 1])
        for i in 1..<dots.count { line(dots[i - 1], dots[i], length[i - 1] / total, length[i] / total) }
        isClosed = true; drawn = dots.count; first = dots[0]; last = dots[dots.count - 1]; tube = 0
    }

    private mutating func wipe() { clear(); drawn = 0; first = nil; last = nil; isClosed = false; drips = []; shards = []; isBreaking = false }
    private mutating func clear() {
        // 只擦上面两块，看过的地方留着
        let end = height * stride
        plane.withUnsafeMutableBufferPointer { p in for i in 0..<end { p[i] = 0 } }
        isDirty = true
    }

    // MARK: 一笔

    mutating func line(_ a: QZLoop.Dot, _ b: QZLoop.Dot, _ pa: Double, _ pb: Double, reach: Double = 46) {
        let ax = a.x - originX, ay = a.y - originY, bx = b.x - originX, by = b.y - originY
        let left = max(0, Int(min(ax, bx) - reach)), right = min(width - 1, Int(max(ax, bx) + reach))
        let top = max(0, Int(min(ay, by) - reach)), bottom = min(height - 1, Int(max(ay, by) + reach))
        guard left <= right, top <= bottom else { return }
        let dx = bx - ax, dy = by - ay, square = dx * dx + dy * dy, L = square == 0 ? 1e-6 : square, row = stride, w = width
        plane.withUnsafeMutableBufferPointer { p in
            for y in top...bottom {
                for x in left...right {
                    var ex = Double(x) + 0.5 - ax, ey = Double(y) + 0.5 - ay
                    let t = min(1, max(0, (ex * dx + ey * dy) / L))
                    ex -= dx * t; ey -= dy * t
                    let s = (ex * ex + ey * ey).squareRoot() - (a.r + (b.r - a.r) * t), v = (1 - (s + 8) / 56) * 255, i = y * row + x
                    if v > Double(p[i]) { p[i] = UInt8(min(255, v)); p[i + w] = UInt8(min(255, max(0, (pa + (pb - pa) * t) * 255))) }
                }
            }
        }
        isDirty = true
    }

    // MARK: 看过的地方

    mutating func wet(_ px: Double, _ py: Double, _ r: Double, _ f: Double) {
        let cx = px - originX, cy = py - originY
        let left = max(0, Int(cx - r)), right = min(width - 1, Int(cx + r)), top = max(0, Int(cy - r)), bottom = min(height - 1, Int(cy + r))
        guard left <= right, top <= bottom else { return }
        for y in top...bottom {
            for x in left...right {
                let dx = Double(x) - cx, dy = Double(y) - cy, q = 1 - (dx * dx + dy * dy) / (r * r)
                if q > 0 { let i = y * width + x, v = Float(min(1, q * 1.7) * f); if v > wetness[i] { wetness[i] = v } }
            }
        }
        x0 = min(x0, left); x1 = max(x1, right); y0 = min(y0, top); y1 = max(y1, bottom)
        isWet = true
    }

    /// 药水慢慢显出来就不退；水会干；灰擦掉就没了；灯一走就暗。
    mutating func dry(_ dt: Double) {
        guard isWet, x0 <= x1, y0 <= y1 else { return }
        let look = self.look, w = width, row = stride, base = height * stride, left = x0, right = x1, top = y0, bottom = y1
        let rise = Float(1 - exp(-dt * 2.6)), step = Float(dt), isPaper = look == .paper
        var changing = false
        // 先拿出来再改，免得三块同时开着
        var damp = wetness, known = seen, sheet = plane
        wetness = []; seen = []; plane = []
        damp.withUnsafeMutableBufferPointer { S in
            known.withUnsafeMutableBufferPointer { V in
                sheet.withUnsafeMutableBufferPointer { p in
                    for y in top...bottom {
                        for x in left...right {
                            let i = y * w + x, s = S[i]
                            var v = V[i]
                            switch look {
                            case .stardust:
                                guard s > 0.004, s > v else { continue }
                                if s - v > 0.02 { changing = true }
                                v += (s - v) * rise
                            case .survival:
                                guard s > v else { continue }
                                v = s
                            case .paper, .cyber:
                                guard s > 0 || v > 0 else { continue }
                                v = s > v ? v + (s - v) * min(1, step * (isPaper ? 9 : 22)) : v - step * (isPaper ? 0.17 * (0.35 + v * 0.9) : 2.4 * (0.3 + v))
                                S[i] = max(0, s - step * (isPaper ? 0.9 : 9))
                                if v < 0.004 { v = 0 } else { changing = true }
                            }
                            V[i] = v
                            p[base + y * row + x] = UInt8(min(255, max(0, v * 255)))
                        }
                    }
                }
            }
        }
        wetness = damp; seen = known; plane = sheet
        isWet = changing; isDirty = true
        if !changing { x0 = Int.max; y0 = Int.max; x1 = -1; y1 = -1 }
    }

    // MARK: 错了怎么坏

    /// 错了 `t` 秒：纸本的墨往下淌，末世的圈断开掉下去。另两套的坏法在着色器里。
    mutating func crumble(_ stroke: [QZLoop.Dot], _ t: Double) {
        if !isBreaking {
            isBreaking = true
            if look == .paper { drips = QZImageField.drips(stroke) }
            if look == .survival { shards = QZImageField.shards(stroke) }
        }
        if !drips.isEmpty { run(t) }
        if !shards.isEmpty { fall(t) }
    }

    /// 水带着墨往下走：从圈上挑几个地方，下半圈多一些；各有各的粗细、长短、快慢。
    public static func drips(_ Q: [QZLoop.Dot]) -> [Drip] {
        guard Q.count > 2 else { return [] }
        var seed = Q[0].x * 7.3 + Q[0].y * 3.1, out: [Drip] = []
        func next() -> Double { seed = sin(seed * 12.9898 + 4.1) * 43758.5453; seed -= seed.rounded(.down); return seed }
        let low = Q.map(\.y).min() ?? 0, high = max(low + 1e-6, Q.map(\.y).max() ?? 1)
        for _ in 0..<40 where out.count < 11 {
            let p = Q[min(Q.count - 1, Int(next() * Double(Q.count)))], down = (p.y - low) / (high - low)
            if next() > 0.22 + down * 0.8 { continue }
            var isNear = false
            for d in out where abs(d.x - p.x) < 9 + next() * 8 { isNear = true; break }
            if isNear { continue }
            let b = next(), isUpper = down < 0.5
            let length: Double = (isUpper ? 20 : 14) + b * b * (isUpper ? 46 : 62)
            let delay = next() * 0.22, speed = 1.5 + next() * 1.6, phase = next() * 6
            out.append(Drip(x: p.x, y: p.y, start: p.y, length: length, width: 1 + b * 1.5, delay: delay, speed: speed, phase: phase))
        }
        return out
    }
    mutating func run(_ t: Double) {
        for k in drips.indices where !drips[k].isDone {
            let d = drips[k], u = min(1, max(0, (t - 0.1 - d.delay) * d.speed)), y = d.start + d.length * (1 - pow(1 - u, 2.4))
            if y - d.y < 0.8 { continue }
            func across(_ y: Double) -> Double { d.x + sin(y * 0.09 + d.phase) * 1.1 }
            func thick(_ y: Double) -> Double { d.width * (1.25 - 0.5 * min(1, max(0, (y - d.start) / d.length))) }
            line(.init(across(d.y), d.y, thick(d.y)), .init(across(y), y, thick(y)), 0.5, 0.5)
            drips[k].y = y
            if u >= 1 { drips[k].isDone = true; line(.init(across(y), y - 1, d.width * 1.25), .init(across(y), y + 1.5, d.width * 1.55), 0.5, 0.5) }
        }
    }

    /// 石头上的圈断成长短不一的几截，各自歪着掉。
    public static func shards(_ Q: [QZLoop.Dot]) -> [Shard] {
        guard let head = Q.first else { return [] }
        var out: [Shard] = [], i = 0, k = 0.0
        while i < Q.count - 2 {
            let n = 2 + Int(abs(sin(k * 12.9 + head.x) * 5)), P = Q[i..<min(Q.count, i + n + 1)], c = Double(P.count)
            let cx = P.reduce(0.0) { $0 + $1.x / c }, cy = P.reduce(0.0) { $0 + $1.y / c }, a = abs(sin(k * 78.2 + 3)), b = sin(k * 37.7 + 1)
            out.append(Shard(x: cx, y: cy, dots: P.map { QZLoop.Dot($0.x - cx, $0.y - cy, $0.r) }, delay: a * 0.34, drift: b * 26, spin: b * 3.4, gravity: 260 + a * 260))
            i += n; k += 1
        }
        return out
    }
    private mutating func fall(_ t: Double) {
        clear()
        for h in shards {
            let u = max(0, t - 0.14 - h.delay), a = h.spin * u * u * 1.6, c = cos(a), s = sin(a)
            let x = h.x + h.drift * u * u, y = h.y + h.gravity * u * u, e = max(0.2, 1 - u * 0.75)
            let dots = h.dots.map { QZLoop.Dot(x + $0.x * c - $0.y * s, y + $0.x * s + $0.y * c, $0.r * e) }
            for j in dots.indices.dropFirst() { line(dots[j - 1], dots[j], 0.5, 0.5, reach: 16) }
        }
    }
}

/// 原型 core.js 的 U.noise：一块云、一块颗粒，512 见方，每次都一样。
public struct QZImageGrain: Sendable {
    public static let side = 512
    public static let shared = QZImageGrain()
    public let cloud: [UInt8], speck: [UInt8]

    init() {
        let n = QZImageGrain.side
        var s = 7
        func next() -> Float { s = s * 16807 % 2147483647; return Float(Double(s) / 2147483647) }
        var white = [Float](repeating: 0, count: n * n), soft = white
        for i in white.indices { white[i] = next() }
        var c = 8, strength = 0.5, sum = 0.0
        while c <= 256 {
            var g = [Float](repeating: 0, count: c * c)
            for i in g.indices { g[i] = next() }
            let q = Double(n / c)
            for y in 0..<n {
                let gy = Double(y) / q, ya = Int(gy), yb = (ya + 1) % c
                var fy = gy - Double(ya); fy = fy * fy * (3 - 2 * fy)
                for x in 0..<n {
                    let gx = Double(x) / q, xa = Int(gx), xb = (xa + 1) % c
                    var fx = gx - Double(xa); fx = fx * fx * (3 - 2 * fx)
                    let a = Double(g[ya * c + xa]), b = Double(g[ya * c + xb]), d = Double(g[yb * c + xa]), e = Double(g[yb * c + xb])
                    let up = a + (b - a) * fx, down = d + (e - d) * fx
                    soft[y * n + x] = Float(Double(soft[y * n + x]) + strength * (up + (down - up) * fy))
                }
            }
            sum += strength; strength *= 0.56; c *= 2
        }
        cloud = soft.map { UInt8(min(1, max(0, (Double($0) / sum - 0.5) * 2.1 + 0.5)) * 255) }
        speck = white.map { UInt8(Double($0) * 255) }
    }
}
