import Foundation
import SRCore
import SRSkins

// 连线的材料：噪点、撕口的形状、颜色、字摆在哪、每一块给着色器什么。都照 kinds/match/kind.js 和 kit/core.js，
// 只算数，不画。node/Match/check.mjs 拿原型源码现跑的结果和考题对。

/// 原型 `U.noise()`：同一个种子，每次一模一样。
public struct QZMatchGrain: Sendable {
    public static let side = 512
    /// 连着的，和一粒一粒的。0～1。
    public let cloud: [Float], speck: [Float]
    public static let shared = QZMatchGrain()

    init() {
        let n = Self.side
        var seed = 7
        func next() -> Double { seed = seed * 16807 % 2147483647; return Double(seed) / 2147483647 }
        var speck = [Float](repeating: 0, count: n * n), cloud = speck
        for i in 0..<n * n { speck[i] = Float(next()) }
        var weight = 0.5, sum = 0.0, c = 8
        while c <= 256 {
            var grid = [Double](repeating: 0, count: c * c)
            for i in 0..<c * c { grid[i] = Double(Float(next())) }
            let q = Double(n / c)
            for y in 0..<n {
                let gy = Double(y) / q, y0 = Int(gy), y1 = (y0 + 1) % c; var fy = gy - Double(y0); fy = fy * fy * (3 - 2 * fy)
                for x in 0..<n {
                    let gx = Double(x) / q, x0 = Int(gx), x1 = (x0 + 1) % c; var fx = gx - Double(x0); fx = fx * fx * (3 - 2 * fx)
                    let a = grid[y0 * c + x0], b = grid[y0 * c + x1], d = grid[y1 * c + x0], e = grid[y1 * c + x1]
                    let up = a + (b - a) * fx, down = d + (e - d) * fx
                    cloud[y * n + x] = Float(Double(cloud[y * n + x]) + weight * (up + (down - up) * fy))
                }
            }
            sum += weight; weight *= 0.56; c *= 2
        }
        for i in 0..<n * n { cloud[i] = Float(min(1, max(0, (Double(cloud[i]) / sum - 0.5) * 2.1 + 0.5))) }
        self.speck = speck; self.cloud = cloud
    }
    func at(_ x: Double, _ y: Double) -> Double { Double(cloud[(Int(y) & 511) * Self.side + (Int(x) & 511)]) }

    /// 撕口：每一行同一个形状，两头归零，上下能接。`seam` 是竖的茬口，`across` 是条的上下边。
    /// 一个数是一字节：(x/64＋0.5)×255，x 是两倍坐标。
    public func edges(_ look: Look, row: Double, width: Double) -> (seam: [UInt8], across: [UInt8]) {
        let n = 1024, h = row * 2, w = width * 2, stone = look == .survival, photo = look == .stardust
        let down: [Double] = stone ? [0, 10, -8, 5, 14, -11, -3, 9, 0] : [0, 9, -7, 3, 12, -10, -2, 8, 0]
        let along: [Double] = [2, -5, 4, -3, 6, -4, 1, 5, -6, 3, -2, 4, 0]
        let rough: Double = stone ? 7 : photo ? 5 : 13, fine: Double = stone ? 6 : photo ? 4 : 11, pace: Double = photo ? 1.2 : 4.5
        func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
        func between(_ list: [Double], _ k: Double) -> Double {
            let j = min(list.count - 2, Int(k)); var z = k - Double(j); if !stone { z = z * z * (3 - 2 * z) }
            return list[j] + (list[j + 1] - list[j]) * z
        }
        func byte(_ v: Double) -> UInt8 { UInt8(min(255, max(0, ((v / 64 + 0.5) * 255 + 0.5).rounded(.down)))) }
        var seam: [UInt8] = [], across: [UInt8] = []; seam.reserveCapacity(n); across.reserveCapacity(n)
        for i in 0..<n {
            let t = Double(i) / Double(n - 1); var a = 0.0, b = 0.0
            if look == .cyber { a = 13 * (smooth(0.27, 0.29, t) - smooth(0.71, 0.73, t)) } else {
                a = (between(down, t * 8) * (stone ? 1.35 : 1) + (at(40, t * h * pace) - 0.5) * rough) * min(1, sin(Double.pi * t) * 5)
                b = between(along, t * 12) * (photo ? 0.5 : 0.8) + (at(t * w * pace, 77) - 0.5) * fine
            }
            seam.append(byte(a)); across.append(byte(b))
        }
        return (seam, across)
    }
}

/// 着色器要的六种颜色。
public struct QZMatchInk: Equatable, Sendable {
    /// 重墨、料子、字、灌的金、朱丝栏、灯管。
    public var deep: RGBA, body: RGBA, text: RGBA, gold: RGBA, rule: RGBA, lamp: RGBA
    public init(_ skin: Skin) {
        let lt = skin.isLight, bg = skin.ground, ink = skin.ink
        deep = skin.deep; rule = skin.accent; lamp = skin.neon; gold = lt ? RGBA(0x7d5410) : skin.gold
        switch skin.look {
        case .paper: body = lt ? bg.mixed(RGBA(0xfffdf4), 0.68) : bg.mixed(RGBA(0xffffff), 0.12); text = ink
        case .survival: body = bg.mixed(ink, lt ? 0.16 : 0.17); text = lt ? ink : ink.mixed(bg, 0.05)
        case .cyber: body = RGBA(0x12141b).mixed(bg, 0.32); text = ink.mixed(bg, 0.12)
        case .stardust: body = RGBA(0xf2efe8).mixed(bg, lt ? 0 : 0.05); text = ink
        }
    }
}

/// 那张灰图怎么摆：噪点、撕口、字、字的晕。单位是图里的像素。
public struct QZMatchMap: Equatable, Sendable {
    public struct Line: Equatable, Sendable { public var text: String, x: Double, baseline: Double }
    /// 字按三倍画，晕按一倍画。
    public static let coverScale = 3.0, glowScale = 1.0
    public static let seamY = 514, acrossY = 517
    public var width: Int, height: Int, coverY: Int, coverWidth: Int, coverHeight: Int, glowY: Int, glowWidth: Int, glowHeight: Int
    /// 每一行字落在哪（点）：左半边是左边各行，右半边是右边各条，一条占一行。
    public var lines: [Line]
    /// 长合时字往茬口走多远（两倍坐标）。
    public var leftSlide: [Double]
    public static let rightSlide = -14.0

    public init(_ l: QZMatchLayout, _ look: Look) {
        let half = l.seam - l.left, rows = max(l.leftCells.count, l.rightCells.count), tall = Double(rows) * l.row
        coverWidth = Int((half * 2 * Self.coverScale).rounded(.up)); coverHeight = Int((tall * Self.coverScale).rounded(.up))
        glowWidth = Int((half * 2 * Self.glowScale).rounded(.up)); glowHeight = Int((tall * Self.glowScale).rounded(.up))
        coverY = 520; glowY = coverY + coverHeight + 2
        width = max(1030, coverWidth); height = glowY + glowHeight
        let pad: Double = switch look { case .paper: 25; case .cyber: 20; default: 16 }, size = l.fontSize
        func place(_ cells: [QZMatchLayout.Cell], _ x: Double) -> [Line] {
            cells.enumerated().flatMap { i, cell in cell.lines.enumerated().map { k, text in
                // 行首是左引号，往外让半个字
                let hang = text.first.map { "「『（《“‘".contains($0) } ?? false ? size * 0.46 : 0
                let middle = (Double(i) + 0.5) * l.row + (Double(k) - Double(cell.lines.count - 1) / 2) * l.lineHeight + size * 0.05
                return Line(text: text, x: x - hang, baseline: middle + size * 0.36)
            } }
        }
        lines = place(l.leftCells, pad) + place(l.rightCells, half + 19)
        leftSlide = l.leftCells.map { max(0, (half - 17 - $0.width - pad) * 2) }
    }
}

/// 一块料子：左边整张，或者右边一条。`frame` 的 y 从第一行上沿算；`values` 给着色器，每一格的意思见 `fill`。
public struct QZMatchPiece: Identifiable, Equatable, Sendable {
    /// -1 是左边整张，其余是第几条。
    public var id: Int, frame: QZRect, values: [Float], lift: Double
    public static let count = 120

    /// 从下到上。
    public static func all(_ desk: QZMatchDesk, map: QZMatchMap, skin: Skin, screen: Double) -> [QZMatchPiece] {
        let b = desk.board, l = b.layout, H = l.row * 2, marks = b.rows.indices.map(b.mark), done = b.isSettled
        var base = [Float](repeating: 0, count: count)
        func put(_ v: inout [Float], _ at: Int, _ list: [Double]) { for (i, x) in list.enumerated() { v[at + i] = Float(x) } }
        put(&base, 0, [H, Double(b.rows.count), l.left * 2, l.seam * 2, (l.left + l.sheet) * 2, (l.seam - l.left) * 2, b.time, skin.isLight ? 1 : 0,
                       b.sweep, l.seam * 2, (Double(b.finaleRow ?? 0) + 0.5) * H])
        let flicker = b.reduced || sin(b.time * 61) + sin(b.time * 37) > -0.5 ? 0.85 : 0.2
        put(&base, 24, [screen * 2, 0, 0, Double(map.width), Double(map.height), Double(map.coverY), QZMatchMap.coverScale / 2, Double(map.glowY), QZMatchMap.glowScale / 2])
        for (i, r) in desk.ripples.suffix(8).enumerated() { put(&base, 88 + i * 4, [r.x, r.y, r.at, r.weight]) }
        func row(_ m: QZMatchBoard.Mark, slide: Double, contact: Double) -> [Double] { [m.grow, m.near, m.bad, m.bulge, m.wet, m.text * slide, contact * 2, m.lamp] }

        var sheet = base
        let x = (l.left - 22) * 2, y = -44.0
        // 11 透明度、12 哪一边、13 第几行、14 字在第几行、15 缝多宽、16 闪、17 对还是错、18 挪到哪、20 转多少、21 拿起多少、22 这一块的左上角
        put(&sheet, 11, [done ? 1 : b.alpha, 0, 0, 0, 0, flicker, 0, (b.shift + b.sheetX) * 2, 0, 0, 0, x, y])
        for k in b.rows.indices.prefix(6) { put(&sheet, 40 + k * 8, row(marks[k], slide: k < map.leftSlide.count ? map.leftSlide[k] : 0, contact: b.rows[k].contactY)) }
        var out = [QZMatchPiece(id: -1, frame: QZRect(x: x / 2, y: y / 2, width: l.seam - l.left + 60, height: (Double(b.rows.count) * H + 100) / 2), values: sheet, lift: -1)]

        let hint = desk.hintStrip
        for (i, s) in b.strips.enumerated() {
            let alpha = done ? (s.done ? 1 : 0) : s.alpha; if alpha < 0.01 { continue }
            let k = b.rows.firstIndex { $0.strip == i }, m = k.map { marks[$0] } ?? QZMatchBoard.Mark(), at = Double(s.slot)
            let sx = s.x + (k.map(desk.strain) ?? 0), wide = m.near > 0 ? 132.0 : 60, lift = hint == i ? max(s.lift, 0.6) : s.lift
            let fx = (l.seam + b.shift + sx) * 2 - wide, fy = s.y * 2 - 60
            var v = base
            put(&v, 11, [alpha, 1, at, Double(i), max(0, sx) * 2, flicker, m.mode, (b.shift + sx) * 2, (s.y - at * l.row) * 2, s.turn, lift, fx, fy])
            put(&v, 25, [l.seam + l.left + l.sheet, (at + 0.5) * H])
            put(&v, 40, row(m, slide: QZMatchMap.rightSlide, contact: k.map { b.rows[$0].contactY } ?? l.row / 2))
            out.append(QZMatchPiece(id: i, frame: QZRect(x: fx / 2, y: fy / 2, width: l.left + l.sheet - l.seam + (wide + 60) / 2, height: (H + 136) / 2), values: v, lift: s.lift))
        }
        return out.enumerated().sorted { ($0.element.lift, $0.offset) < ($1.element.lift, $1.offset) }.map(\.element)
    }

    /// 成品四周留多少。
    public static func margin(_ look: Look) -> Double { look == .cyber ? 8 : 12 }
}
