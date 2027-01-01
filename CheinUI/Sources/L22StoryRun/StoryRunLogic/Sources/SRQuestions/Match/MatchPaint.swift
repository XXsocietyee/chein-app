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
            var out: [Line] = []
            for (i, cell) in cells.enumerated() {
                let middle = (Double(i) + 0.5) * l.row - Double(cell.lines.count - 1) / 2 * l.lineHeight + size * 0.05
                for (k, text) in cell.lines.enumerated() {
                    // 行首是左引号，往外让半个字
                    var from = x
                    if let first = text.first, "「『（《“‘".contains(first) { from -= size * 0.46 }
                    out.append(Line(text: text, x: from, baseline: middle + Double(k) * l.lineHeight + size * 0.36))
                }
            }
            return out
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
        let b = desk.board, l = b.layout, H = l.row * 2, marks = b.rows.indices.map { b.mark($0) }, done = b.isSettled && !b.isEnded
        let left = l.left * 2, seam = l.seam * 2, right = (l.left + l.sheet) * 2, shift = b.shift * 2, rows = Double(b.rows.count)
        func put(_ v: inout [Float], _ at: Int, _ list: [Double]) { for (i, x) in list.enumerated() { v[at + i] = Float(x) } }
        func row(_ m: QZMatchBoard.Mark, slide: Double, contact: Double) -> [Double] {
            let text = m.text * slide, y = contact * 2
            return [m.grow, m.near, m.bad, m.bulge, m.wet, text, y, m.lamp]
        }

        var base = [Float](repeating: 0, count: count)
        let column = seam - left, light: Double = skin.isLight ? 1 : 0, bloom = (Double(b.finaleRow ?? 0) + 0.5) * H, wideScreen = screen * 2
        put(&base, 0, [H, rows, left, seam, right, column, b.time, light, b.sweep, seam, bloom])
        put(&base, 24, [wideScreen, 0, 0, Double(map.width), Double(map.height)])
        put(&base, 29, [Double(map.coverY), QZMatchMap.coverScale / 2, Double(map.glowY), QZMatchMap.glowScale / 2])
        for (i, r) in desk.ripples.suffix(8).enumerated() { put(&base, 88 + i * 4, [r.x, r.y, r.at, r.weight]) }
        let wave = sin(b.time * 61) + sin(b.time * 37), flicker: Double = b.reduced || wave > -0.5 ? 0.85 : 0.2

        // 11 透明度、12 哪一边、13 第几行、14 字在第几行、15 缝多宽、16 闪、17 对还是错、18 19 挪到哪、20 转多少、21 拿起多少、22 23 这一块的左上角
        var sheet = base
        let x = left - 44, y = -44.0, slid = shift + b.sheetX * 2, shown: Double = done ? 1 : b.alpha
        put(&sheet, 11, [shown, 0, 0, 0, 0, flicker, 0, slid, 0, 0, 0, x, y])
        for k in b.rows.indices.prefix(6) {
            let slide = k < map.leftSlide.count ? map.leftSlide[k] : 0
            put(&sheet, 40 + k * 8, row(marks[k], slide: slide, contact: b.rows[k].contactY))
        }
        let sheetFrame = QZRect(x: x / 2, y: y / 2, width: l.seam - l.left + 60, height: rows * l.row + 50)
        var out = [QZMatchPiece(id: -1, frame: sheetFrame, values: sheet, lift: -1)]

        let hint = desk.hintStrip
        for (i, s) in b.strips.enumerated() {
            let alpha: Double = done ? (s.done ? 1 : 0) : s.alpha
            if alpha < 0.01 { continue }
            let k = b.rows.firstIndex { $0.strip == i }
            var m = QZMatchBoard.Mark(), contact = l.row / 2, gap = s.x
            if let k { m = marks[k]; contact = b.rows[k].contactY; gap += desk.strain(k) }
            let reach: Double = m.near > 0 ? 132 : 60, lift = hint == i ? max(s.lift, 0.6) : s.lift, place = Double(s.slot)
            let ox = shift + gap * 2, oy = (s.y - place * l.row) * 2, fx = seam + ox - reach, fy = s.y * 2 - 60, open = max(0, gap) * 2, own = Double(i)
            var v = base
            put(&v, 11, [alpha, 1, place, own, open, flicker, m.mode, ox, oy, s.turn, lift, fx, fy])
            put(&v, 25, [(seam + right) / 2, (place + 0.5) * H])
            put(&v, 40, row(m, slide: QZMatchMap.rightSlide, contact: contact))
            let frame = QZRect(x: fx / 2, y: fy / 2, width: (right - seam + reach + 60) / 2, height: l.row + 68)
            out.append(QZMatchPiece(id: i, frame: frame, values: v, lift: s.lift))
        }
        // 一样高的从上往下画：下一行盖住上一行投下来的影子，合成整张以后行间才干净
        func row(_ piece: QZMatchPiece) -> Int { b.strips.indices.contains(piece.id) ? b.strips[piece.id].slot : -1 }
        return out.sorted { ($0.lift, row($0)) < ($1.lift, row($1)) }
    }

    /// 成品四周留多少。
    public static func margin(_ look: Look) -> Double { look == .cyber ? 8 : 12 }
}
