import Foundation
import SRCore

/// 城市的灯管字：字收成一根管子，手碰到哪一段，电就从那儿往两头跑。照 kit/mat.js 的 tube、comps、run、strike、fail、strikeAll、light。
/// 断在空缺口上的管子通不了电：亮一下、闪几下就灭（kind.js 的 near）。填上以后通了就一直亮，再灭只在服务器说错以后。
public struct QZSpellTubes: Equatable, Sendable {
    /// 连着的一段管子。`px` 是半倍像素里的位置，`reach` 是电跑到这儿要走多远。
    struct Part: Equatable, Sendable {
        var px: [Int], reach: [Float] = [], speed = 420.0, end = 0.0, start = -999.0, die = -1.0
        /// 断在空缺口上；有一截在缺口里。
        var isOpen = false, isInside = true
        /// 落在缺口里的有几点；没有残字的缺口整格都算。
        var inner = 0
        var isOn: Bool { start > -100 }
    }
    /// 字那一块（一格 2 像素）、整个画面（一格 8 像素）。
    let width: Int, height: Int, columns: Int, rows: Int, left: Int, top: Int
    private(set) var cells: [[Part]]

    /// 缺口里的管子通了电的占几成。碰到一点整段就算；一根管子都没有就算满。
    func lit(_ i: Int) -> Double {
        guard cells.indices.contains(i) else { return 1 }
        let all = cells[i].reduce(0) { $0 + $1.inner }
        return all == 0 ? 1 : Double(cells[i].reduce(0) { $0 + ($1.isOn ? $1.inner : 0) }) / Double(all)
    }

    public init(plate: QZSpellPlate) {
        let size = QZSpellDesk.frameSize(plate.layout, .cyber)
        width = plate.inW / 2; height = plate.inH / 2; columns = size.columns; rows = size.rows; left = plate.inX / 2; top = plate.inY / 2
        cells = [[Part]](repeating: [], count: plate.letters.count)
    }

    // MARK: 字

    /// 换了一格的字：这一格的管子重新算。残字原来亮着的一大半还在、又没断着，就接着亮。
    public mutating func set(_ i: Int, tube: [Float], plate: QZSpellPlate, now: Double = 0) {
        guard cells.indices.contains(i) else { return }
        let side = plate.cellW, half = side / 2, tall = plate.cellH / 2, (x0, y0) = plate.origin(i)
        guard tube.count == side * plate.cellH else { cells[i] = []; return }
        let inside = plate.inside(i), isEmpty = plate.letters[i] == nil
        var lit: Set<Int> = []
        if inside != nil { for p in cells[i] where p.isOn && p.die < 0 && p.start <= now { lit.formUnion(p.px) } }
        /// 离空缺口两格以内。
        func isNear(_ x: Int, _ y: Int, _ gap: [Bool]) -> Bool {
            for v in stride(from: y - 2, through: y + 2, by: 2) where v >= 0 && v < tall {
                for u in stride(from: x - 2, through: x + 2, by: 2) where u >= 0 && u < half && gap[v * 2 * side + u * 2] { return true }
            }
            return false
        }
        var open = [Bool](repeating: false, count: half * tall)
        for y in 0..<tall { for x in 0..<half { open[y * half + x] = tube[y * 2 * side + x * 2] > 0.12 } }
        var parts: [Part] = []
        for s in open.indices where open[s] {
            open[s] = false
            var px = [s], head = 0
            while head < px.count {
                let p = px[head], x = p % half, y = p / half; head += 1
                for v in max(0, y - 1)...min(tall - 1, y + 1) { for u in max(0, x - 1)...min(half - 1, x + 1) where open[v * half + u] { open[v * half + u] = false; px.append(v * half + u) } }
            }
            guard px.count >= 26 else { continue }
            var part = Part(px: px.map { ($0 / half + y0 / 2) * width + $0 % half + x0 / 2 })
            part.inner = px.count
            if let gap = inside {
                part.isOpen = isEmpty && px.contains { isNear($0 % half, $0 / half, gap) }
                part.inner = px.filter { gap[$0 / half * 2 * side + $0 % half * 2] }.count; part.isInside = part.inner > 0
                if !part.isOpen, part.px.filter({ lit.contains($0) }).count * 2 > px.count { part.start = max(0, now - 9) }
            }
            parts.append(part)
        }
        cells[i] = parts
    }

    /// 笔画收成一根中线。
    static func skeleton(_ a: [Float], _ w: Int, _ h: Int) -> [Bool] {
        var b = a.map { $0 > 0.5 }
        for x in 0..<w { b[x] = false; b[(h - 1) * w + x] = false }
        for y in 0..<h { b[y * w] = false; b[y * w + w - 1] = false }
        var changed = true
        while changed {
            changed = false
            for pass in 0..<2 {
                var drop: [Int] = []
                for y in 1..<h - 1 {
                    for x in 1..<w - 1 {
                        let i = y * w + x; guard b[i] else { continue }
                        let p2 = b[i - w], p3 = b[i - w + 1], p4 = b[i + 1], p5 = b[i + w + 1], p6 = b[i + w], p7 = b[i + w - 1], p8 = b[i - 1], p9 = b[i - w - 1]
                        let ring = [p2, p3, p4, p5, p6, p7, p8, p9, p2]
                        var n = 0, turns = 0
                        for k in 0..<8 { if ring[k] { n += 1 } else if ring[k + 1] { turns += 1 } }
                        if n < 2 || n > 6 || turns != 1 { continue }
                        if pass == 1 ? (p2 && p4 && p8) || (p2 && p6 && p8) : (p2 && p4 && p6) || (p4 && p6 && p8) { continue }
                        drop.append(i)
                    }
                }
                if !drop.isEmpty { changed = true }
                for i in drop { b[i] = false }
            }
        }
        return b
    }

    /// 字 → 灯管截面：中间 1，边上 0。
    static func tube(_ a: [Float], width side: Int, height high: Int) -> [Float] {
        let r = max(5, min(8.5, Double(side) * 0.03)), half = side / 2, tall = high / 2
        var o = [Float](repeating: 0, count: side * high)
        guard half > 8, tall > 8, a.count == o.count else { return o }
        var q = [Float](repeating: 0, count: half * tall)
        for y in 0..<tall { for x in 0..<half { let i = y * 2 * side + x * 2; q[y * half + x] = (a[i] + a[i + 1] + a[i + side] + a[i + side + 1]) / 4 } }
        let s = skeleton(q, half, tall), reach = Int(r.rounded(.up))
        for y in 4..<tall - 4 {
            for x in 4..<half - 4 where s[y * half + x] {
                // 中线抖，取附近的平均
                var sx = 0, sy = 0, n = 0
                for v in -4...4 { for u in -4...4 where s[(y + v) * half + x + u] { sx += u; sy += v; n += 1 } }
                let cx = (Double(x) + Double(sx) / Double(n)) * 2 + 1, cy = (Double(y) + Double(sy) / Double(n)) * 2 + 1
                let v0 = max(0, Int(cy) - reach - 1), v1 = min(high - 1, Int(cy) + reach + 2), u0 = max(0, Int(cx) - reach - 1), u1 = min(side - 1, Int(cx) + reach + 2)
                guard v0 <= v1, u0 <= u1 else { continue }
                for v in v0...v1 { for u in u0...u1 {
                    let d = Float(1 - hypot(Double(u) - cx, Double(v) - cy) / r)
                    if d > o[v * side + u] { o[v * side + u] = d }
                } }
            }
        }
        return o
    }

    // MARK: 电

    /// 从第 `s` 个像素往两头跑。
    private func run(_ part: Part, from s: Int, at now: Double) -> Part {
        var p = part, index: [Int: Int] = [:]
        index.reserveCapacity(p.px.count)
        for (i, q) in p.px.enumerated() { index[q] = i }
        var a = [Float](repeating: -1, count: p.px.count), queue = [s], head = 0, far: Float = 0
        a[s] = 0
        while head < queue.count {
            let i = queue[head]; head += 1
            for v in -1...1 { for u in -1...1 {
                guard let z = index[p.px[i] + v * width + u], a[z] < 0 else { continue }
                a[z] = a[i] + (u != 0 && v != 0 ? 1.4 : 1); far = max(far, a[z]); queue.append(z)
            } }
        }
        p.reach = a; p.speed = max(420, Double(far) / 0.6); p.end = Double(far) / p.speed; p.start = now; p.die = p.isOpen ? now + p.end + 0.35 : -1
        return p
    }

    /// 离这一点最近的像素，和多远（像素）。x、y 是画面里的两倍像素。
    private func nearest(_ part: Part, _ x: Double, _ y: Double) -> (index: Int, distance: Double) {
        var best = (index: 0, distance: Double.infinity)
        for (i, q) in part.px.enumerated() {
            let d = hypot(Double(q % width + left) * 2 - x, Double(q / width + top) * 2 - y)
            if d < best.distance { best = (i, d) }
        }
        return best
    }

    /// 手碰到：半径 17 点以内还没亮的那几段通电。
    public mutating func strike(x: Double, y: Double, now: Double) {
        for c in cells.indices { for k in cells[c].indices where !cells[c][k].isOn {
            let hit = nearest(cells[c][k], x, y)
            if hit.distance < 34 { cells[c][k] = run(cells[c][k], from: hit.index, at: now) }
        } }
    }
    /// 离这一点最近、还没亮的那段灯管里，近旁的一小截，由近到远。只给示范画一下，不通电。
    func near(_ cell: Int, x: Double, y: Double, reach: Double) -> [Int] {
        guard cells.indices.contains(cell) else { return [] }
        var best: (part: Part, distance: Double)?
        for p in cells[cell] where !p.isOn && p.isInside { let d = nearest(p, x, y).distance; if d < best?.distance ?? .infinity { best = (p, d) } }
        guard let best else { return [] }
        return best.part.px.map { (px: $0, far: hypot(Double($0 % width + left) * 2 - x, Double($0 / width + top) * 2 - y)) }
            .filter { $0.far < best.distance + reach }.sorted { $0.far < $1.far }.map(\.px)
    }
    /// 答对：还没亮的从手指那儿由近到远全亮。
    public mutating func strikeAll(x: Double, y: Double, now: Double) {
        for c in cells.indices { for k in cells[c].indices {
            if !cells[c][k].isOpen { cells[c][k].die = -1 }
            guard !cells[c][k].isOn else { continue }
            let hit = nearest(cells[c][k], x, y)
            cells[c][k] = run(cells[c][k], from: hit.index, at: now + hit.distance / (Double(columns) * 8 * 1.4))
        } }
    }
    /// 静态的示范：断着的也先亮着。
    mutating func hold() { for c in cells.indices { for k in cells[c].indices { cells[c][k].die = -1 } } }
    /// 答错：这几格缺口里的闪几下灭掉，先后差一点点。
    public mutating func fail(_ wrong: Set<Int>, now: Double) {
        for c in cells.indices where wrong.contains(c) { for k in cells[c].indices where cells[c][k].isOn && cells[c][k].isInside {
            let j = Double(c * 7 + k) * 0.618
            cells[c][k].die = now + (j - j.rounded(.down)) * 0.25
        } }
    }
    /// 直接全亮：做完了、成品。
    public mutating func finish() { for c in cells.indices { for k in cells[c].indices { cells[c][k].start = 0; cells[c][k].reach = []; cells[c][k].end = 0; cells[c][k].die = -1 } } }
    /// 这几格缺口里的直接灭着。
    mutating func dark(_ some: Set<Int>) { for c in cells.indices where some.contains(c) { for k in cells[c].indices where cells[c][k].isInside { cells[c][k].start = -999; cells[c][k].reach = []; cells[c][k].die = -1 } } }
    /// 全灭掉。
    public mutating func dark() { for c in cells.indices { for k in cells[c].indices { cells[c][k].start = -999; cells[c][k].reach = []; cells[c][k].die = -1 } } }
    /// 灭透了的收掉，再碰才会亮。
    public mutating func step(_ now: Double) { for c in cells.indices { for k in cells[c].indices where cells[c][k].die >= 0 && now - cells[c][k].die > 0.75 { cells[c][k].start = -999; cells[c][k].die = -1; cells[c][k].reach = [] } } }

    public func isMoving(_ now: Double) -> Bool { cells.contains { $0.contains { $0.isOn && (now - $0.start < $0.end + 0.5 || $0.die >= 0) } } }

    /// 这一刻的亮度：先是灯管，再是近处、远处两层光晕。
    public func frame(_ now: Double, also: ArraySlice<Int> = []) -> [UInt8] {
        let lit = width * height, wide = columns * rows
        var out = [UInt8](repeating: 0, count: lit + wide * 2), glow = [Float](repeating: 0, count: wide)
        for c in cells.indices { for (k, p) in cells[c].enumerated() where p.isOn {
            let t = now - p.start
            var all = 1.0
            if p.die >= 0, now > p.die {
                let e = now - p.die
                if e > 0.75 { continue }
                all = sin(e * 90 + Double(c * 5 + k)) + sin(e * 57) > -0.2 + e * 1.6 ? 1 - e * 0.7 : 0.06
            }
            for (i, q) in p.px.enumerated() {
                var b = all
                if !p.reach.isEmpty {
                    let r = Double(p.reach[i]), d = t - r / p.speed
                    if d < 0 { continue }
                    // 刚通电闪一下
                    if d < 0.22, sin(d * 130 + r * 0.02) <= -0.3 { b *= 0.35 }
                }
                out[q] = UInt8(b * 255)
                let gx = (q % width + left) >> 2, gy = (q / width + top) >> 2
                if gx < columns, gy < rows { glow[gy * columns + gx] += Float(b) }
            }
        } }
        for q in also where q < lit {
            out[q] = 255
            let gx = (q % width + left) >> 2, gy = (q / width + top) >> 2
            if gx < columns, gy < rows { glow[gy * columns + gx] += 1 }
        }
        let near = QZSpellPlate.blur(glow.map { min(1, $0 / 7) }, columns, rows, radius: 2, times: 2), far = QZSpellPlate.blur(near, columns, rows, radius: 9, times: 2)
        for i in 0..<wide { out[lit + i] = UInt8(min(255, max(0, near[i] * 330))); out[lit + wide + i] = UInt8(min(255, max(0, far[i] * 560))) }
        return out
    }
}
