import Foundation
import SRCore
import SRSkins

/// 手写体的一个字：中心在哪（从这一段的上沿算）、多大、歪多少（顺时针，弧度）。
/// 手写体比格子大一点，每个字的大小、斜度、高低都不一样；同一句每次都一样。照 kind.js 的 hand()。
public struct QZStoryStroke: Equatable, Sendable {
    public var char: String, x: Double, y: Double, size: Double, turn: Double

    private static let marks = Set("，。、；：！？）」』》】…—·,.;:!?)%（「『《【(")
    public static func all(_ r: QZStoryRun) -> [QZStoryStroke] {
        var seed = 11
        for c in r.text.unicodeScalars { seed = (seed * 31 + Int(String(c).utf16.first!)) % 99991 }
        func next() -> Double { seed = (seed * 16807 + 11) % 2147483647; return Double(seed) / 2147483647 }
        var out: [QZStoryStroke] = []
        for (i, l) in r.lines.enumerated() {
            for q in l.cells {
                let k = marks.contains(Character(q.char)) ? 1 : 1.12 + next() * 0.10
                let y = (Double(i) + 0.5) * r.lineHeight + (next() - 0.5) * 2.2, turn = (next() - 0.5) * 0.07
                out.append(QZStoryStroke(char: q.char, x: r.x + q.x + q.width / 2, y: y, size: r.size * k, turn: turn))
            }
        }
        return out
    }
}

/// 着色器只收一张图，所以噪点、晕、印刷体、手写体拼在一起。这里定怎么拼。
public struct QZStoryMap: Equatable, Sendable {
    /// 印刷体、手写体都按三倍画（手机屏的真倍数），晕一格 2 点。
    public static let printScale = 3, handScale = 3, bloomY = 516
    /// 手写体往上下各多画这么多点。
    public static let bleed = 12.0
    /// 图从页面的哪个高度起；晕和那份小数据几列几行；没写的选项从哪个高度起（上面的都是故事的字）。
    public var top: Double, columns: Int, rows: Int, split: Double
    public var width: Int, height: Int, printY: Int, handY: Int
    public var printWidth: Int { columns * 2 * Self.printScale }
    public var printHeight: Int { rows * 2 * Self.printScale }
    public var handWidth: Int { columns * 2 * Self.handScale }
    public var handHeight: Int { rows * 2 * Self.handScale }

    public init(_ runs: [QZStoryRun], width screen: Double) {
        let low = runs.map(\.y).min() ?? 0, high = runs.map { $0.y + $0.height }.max() ?? 2
        top = 2 * ((low - 26) / 2).rounded(.down); columns = Int((screen / 2).rounded(.up)); rows = max(1, Int(((high + 26 - top) / 2).rounded(.up)))
        split = high + 99; var last: Double?
        for r in runs { if case .option = r.kind { split = last.map { ($0 + r.y) / 2 } ?? top - 1; break }; last = r.y + r.height }
        printY = Self.bloomY + rows + 2; handY = printY + rows * 2 * Self.printScale + 2
        width = max(1030, columns * 2 * Self.printScale); height = handY + rows * 2 * Self.handScale
    }
}

/// 网页的字为什么比 App 粗一点、亮一点：Chrome 把字画成灰边时按字的颜色提一遍（Skia 的 SkMaskGamma；Mac 版 skia/BUILD.gn 写着 SK_GAMMA_SRGB、对比 0），系统的画法不提。
/// 原型在底图上用绿画没写的选项、白画手写体、红画正文（kind.js:72、:79）：绿和白提得多，红反而薄一点点，所以一眼看得出的是前两样。
public enum QZStoryInk {
    /// 没写的选项（#0f0）；手写体（#fff）；小标题和正文（#f00）。下标是原来的灰，值是网页的灰。
    public static let option = table(219.0 / 255), hand = table(1), body = table(109.0 / 255)

    /// `tone`：字的颜色有多亮，Skia 只留三位（绿是 219，白是 255，红是 109）。
    static func table(_ tone: Double) -> [UInt8] {
        let back = 1 - tone, ink = linear(tone), ground = linear(back)
        return (0..<256).map { i -> UInt8 in
            let a = Double(i) / 255, out = encoded(ink * a + ground * (1 - a))
            return UInt8(min(255, max(0, (255 * (out - back) / (tone - back)).rounded())))
        }
    }
    private static func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    private static func encoded(_ v: Double) -> Double { v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055 }
    public static func lift(_ bytes: [UInt8], _ table: [UInt8]) -> [UInt8] { bytes.map { table[Int($0)] } }
}

public enum QZStoryPlate {
    /// 自己画字时要说明是简体中文，不然「，。？」落在格子正中间，网页在左下角。
    public static let language = "zh-Hans"

    /// 把画好的字拼成一张灰图。
    /// - print: 印刷体，整块，三倍。hands: 每一句手写体，两倍，从那一句的上沿往上 `bleed` 起。
    public static func gray(_ map: QZStoryMap, print: [UInt8], hands: [(y: Double, height: Int, bytes: [UInt8])], look: Look) -> [UInt8] {
        let w = map.width, C = map.columns, R = map.rows
        var gray = [UInt8](repeating: 0, count: w * map.height)
        let grain = QZSpellGrain.shared, n = QZSpellGrain.side
        for y in 0..<n + 2 {
            let from = ((y + n - 1) % n) * n, to = y * w
            for x in 0..<n + 2 { let i = from + (x + n - 1) % n; gray[to + x] = UInt8(grain.cloud[i] * 255); gray[to + n + 2 + x] = UInt8(grain.speck[i] * 255) }
        }
        let pw = map.printWidth, hw = map.handWidth
        for y in 0..<map.printHeight {
            let row = Array(print[y * pw..<(y + 1) * pw]), isOption = map.top + (Double(y) + 0.5) / Double(QZStoryMap.printScale) >= map.split
            gray.replaceSubrange((map.printY + y) * w..<(map.printY + y) * w + pw, with: QZStoryInk.lift(row, isOption ? QZStoryInk.option : QZStoryInk.body))
        }
        for h in hands {
            let y0 = Int(((h.y - QZStoryMap.bleed - map.top) * Double(QZStoryMap.handScale)).rounded())
            for y in 0..<h.height where y0 + y >= 0 && y0 + y < map.handHeight {
                let to = (map.handY + y0 + y) * w, from = y * hw
                for x in 0..<hw where h.bytes[from + x] > 0 { gray[to + x] = UInt8(min(255, Int(gray[to + x]) + Int(h.bytes[from + x]))) }
            }
        }
        // 晕：先缩成一格 2 点，再糊开
        func shrink(_ from: Int, _ scale: Int, _ take: (Int) -> Bool) -> [Float] {
            let k = scale * 2, area = Float(k * k * 255); var out = [Float](repeating: 0, count: C * R)
            for y in 0..<R where take(y) { for x in 0..<C {
                var s = 0
                for v in 0..<k { let i = (from + y * k + v) * w + x * k; for u in 0..<k { s += Int(gray[i + u]) } }
                out[y * C + x] = Float(s) / area
            } }
            return out
        }
        let hand = shrink(map.handY, QZStoryMap.handScale) { _ in true }, option = shrink(map.printY, QZStoryMap.printScale) { map.top + Double($0) * 2 + 1 >= map.split }
        let gain: (Float, Float) = look == .cyber ? (520, 760) : (290, 400)
        let planes: [([Float], Float)] = [(QZSpellPlate.blur(hand, C, R, radius: 1, times: 1), gain.0), (QZSpellPlate.blur(hand, C, R, radius: 3, times: 3), gain.1), (QZSpellPlate.blur(option, C, R, radius: 2, times: 2), 400)]
        for (i, p) in planes.enumerated() {
            let x0 = i * (C + 2)
            for y in 0..<R { for x in 0..<C { gray[(QZStoryMap.bloomY + y) * w + x0 + x] = UInt8(min(255, max(0, p.0[y * C + x] * p.1))) } }
        }
        return gray
    }

    /// 城市：四倍的字收成灯管（中间 1，边上 0，半径 6.4），再缩回两倍。照 kit/mat.js 的 tube。
    /// `density`：缩回几倍。字的骨架一直按两倍找，管子按点算一样粗，只是边更细；2 就是原来那张。
    public static func tube(_ bytes: [UInt8], width w: Int, height h: Int, density: Int = 2) -> [UInt8] {
        // 找骨架的一张一点 2 格；画管子的一张比要的再大一倍，最后四格并一格
        let hw = w / 2, hh = h / 2, k = Double(density) / 2, r = 6.4 * k, reach = Int(r.rounded(.up))
        let bw = hw * density, bh = hh * density, ow = bw / 2, oh = bh / 2
        guard hw > 8, hh > 8 else { return [UInt8](repeating: 0, count: ow * oh) }
        var q = [Float](repeating: 0, count: hw * hh), o = [Float](repeating: 0, count: bw * bh)
        for y in 0..<hh { for x in 0..<hw { let i = y * 2 * w + x * 2; q[y * hw + x] = Float(Int(bytes[i]) + Int(bytes[i + 1]) + Int(bytes[i + w]) + Int(bytes[i + w + 1])) / 1020 } }
        let s = QZSpellTubes.skeleton(q, hw, hh)
        for y in 4..<hh - 4 { for x in 4..<hw - 4 where s[y * hw + x] {
            var sx = 0, sy = 0, n = 0
            for v in -4...4 { for u in -4...4 where s[(y + v) * hw + x + u] { sx += u; sy += v; n += 1 } }
            // 原来的圆心比格子中线偏半格（四倍的点），换了倍数也偏一样多，字不挪位
            let cx = ((Double(x) + Double(sx) / Double(n)) * 2 + 1.5) * k - 0.5, cy = ((Double(y) + Double(sy) / Double(n)) * 2 + 1.5) * k - 0.5
            let v0 = max(0, Int(cy) - reach - 1), v1 = min(bh - 1, Int(cy) + reach + 2), u0 = max(0, Int(cx) - reach - 1), u1 = min(bw - 1, Int(cx) + reach + 2)
            guard v0 <= v1, u0 <= u1 else { continue }
            for v in v0...v1 { for u in u0...u1 { let d = Float(1 - hypot(Double(u) - cx, Double(v) - cy) / r); if d > o[v * bw + u] { o[v * bw + u] = d } } }
        } }
        var out = [UInt8](repeating: 0, count: ow * oh)
        for y in 0..<oh { for x in 0..<ow { let i = y * 2 * bw + x * 2; out[y * ow + x] = UInt8(min(255, (o[i] + o[i + 1] + o[i + bw] + o[i + bw + 1]) / 4 * 255)) } }
        return out
    }

    public static let count = 50
    /// 0 字那一块多大 · 2 图多大 · 4 从页面哪里起 · 5 选项从哪起 · 6 印刷体几倍、从图的第几行起 · 8 手写体几倍、第几行起 · 10 晕第几行起 · 11 几列几行几行字
    /// · 14 时间 · 15 页往上走多少 · 16 纸纹 · 17 金线几成 · 18 浅底 · 19 这一块离画面顶上多远 · 20 从哪亮起 · 22 提示从哪到哪 · 24 上一句从哪到哪 · 26 起六圈水纹（x、y、时刻、多重）。
    public static func uniforms(_ s: QZStoryScene, map: QZStoryMap, isLight: Bool, offset: Double) -> [Float] {
        var u = [Double](repeating: 0, count: count)
        func put(_ at: Int, _ v: [Double]) { for (i, x) in v.enumerated() { u[at + i] = x } }
        put(0, [Double(map.columns * 2), Double(map.rows * 2), Double(map.width), Double(map.height), map.top, map.split])
        put(6, [Double(QZStoryMap.printScale), Double(map.printY), Double(QZStoryMap.handScale), Double(map.handY), Double(QZStoryMap.bloomY)])
        put(11, [Double(map.columns), Double(map.rows), Double(s.runs.reduce(0) { $0 + $1.lines.count })])
        put(14, [s.reduced ? s.stilled : s.now, s.scroll, s.paper + s.scroll, s.glow, isLight ? 1 : 0, offset, s.glowAt.x, s.glowAt.y])
        let hint = s.runs.first { $0.kind == .hint }, gilt = s.gilt.map { s.runs[$0] }
        put(22, [hint?.y ?? -9, hint.map { $0.y + $0.height } ?? -9, gilt.map { $0.y - 14 } ?? -99, gilt.map { $0.y + $0.height + 14 } ?? -99])
        for (i, r) in s.ripples.suffix(6).enumerated() { put(26 + i * 4, [r.x, r.y, r.at, r.power]) }
        return u.map { Float($0) }
    }
}

/// 画一帧要的全部：哪几段字、各是什么样子、页走到哪。做题和成品用同一份。
public struct QZStoryScene: Equatable, Sendable {
    public var runs: [QZStoryRun], tones: [QZStoryTone], look: Look, reduced: Bool, now: Double
    public var scroll = 0.0, paper = 0.0, glow = 0.0, glowAt = QZPoint(195, 400), ripples: [QZStoryBoard.Ripple] = []
    /// 第几段是上一段写好的那句：裂缝里一直填着金。
    public var gilt: Int?
    /// 不动的时候停在哪一刻：星尘的字在水里轻轻晃，做完要停在当时那一下。
    public var stilled = 0.0
}
