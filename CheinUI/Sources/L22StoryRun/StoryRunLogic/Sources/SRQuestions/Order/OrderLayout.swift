import Foundation
import SRCore

/// 排序的排版：几条拼成一张，右边留一栏给捋出来的大词。照 kinds/order/kind.js 的 lay / word。
public struct QZOrderLayout: Equatable, Sendable {
    public var left: Double, width: Double, top: Double, row: Double, fontSize: Double, lineHeight: Double
    /// 每条的字，按题面给的次序。
    public var lines: [[String]]
    /// 字从哪起；大词那一栏多宽、中线在哪（都从整张左沿算）。
    public var textX: Double, column: Double, columnX: Double
    /// 作者填了大词。没填就不留那一栏，只留工具自己的宽，右边让给字。
    public let hasWord: Bool
    static let toolColumn = 56.0
    public var height: Double { row * Double(lines.count) }
    public typealias Measure = (String, Double) -> Double

    public init(texts: [String], word: String?, hasWord: Bool = true, context: QZContext, measure: Measure) {
        self.hasWord = hasWord; left = 16; width = context.width - 32
        let n = Double(max(1, texts.count)), start = context.top + 10 + 52, room = context.bottom - start
        let most: Double = switch texts.count { case 2: 128; case 3: 112; case 4: 92; case 5: 84; case 6: 76; default: 72 }
        row = (max(24, min(most, room / n)) * 2).rounded(.down) / 2
        let framed = context.look == .cyber || context.look == .stardust, margin: Double = context.look == .cyber ? 18 : context.look == .stardust ? 15 : 10
        let letters = Double(max(1, min(4, word?.count ?? 2))), widest = min(150, (row * n / letters * 1.12).rounded())
        textX = framed ? 18 : 12
        let least = hasWord ? 88 : Self.toolColumn
        var pick: (size: Double, column: Double, lines: [[String]])?
        // 字号从大到小，大词那一栏从宽到窄；16.5 以上只要一行的。
        var size = 21.0
        while size >= 12.5, pick == nil {
            var column = hasWord ? max(88, widest) : least
            while column >= least, pick == nil {
                let space = width - column - margin - textX - 14, l = texts.map { t in Self.wrap(t, space) { measure($0, size) } }, m = l.map(\.count).max() ?? 1
                let orphan = l.contains { $0.count > 1 && $0.last!.count < 2 }
                if !(size > 16.5 && m > 1), !(size > 14.6 && orphan), Double(m) * size * 1.42 + 18 <= row, m <= 3 || size < 14.6 { pick = (size, column, l) }
                column -= 6
            }
            size -= 0.5
        }
        // 还放不下就接着缩，一个字也不切。
        var small = 12.5
        while pick == nil {
            let space = width - least - margin - textX - 14, l = texts.map { t in Self.wrap(t, space) { measure($0, small) } }
            if Double(l.map(\.count).max() ?? 1) * small * 1.42 + 6 <= row || small <= 7 { pick = (small, least, l) }
            small -= 0.5
        }
        fontSize = pick!.size; lineHeight = pick!.size * 1.42; column = pick!.column; lines = pick!.lines; columnX = width - margin - column / 2
        top = (start + max(0, room - row * n) * 0.3).rounded()
    }

    /// 一行字拆成一块一块，各自从哪起（点）。画的时候照着摆，画出来多宽就和量的一样：
    /// 网页里一个字占一个字号，标点也占满（十个字 21 号就是 210 点）；整行交给系统画，标点会被挤窄。
    public static func pieces(_ line: String, _ measure: (String) -> Double) -> [Piece] {
        var x = 0.0
        return QZText.tokens(line).map { token -> Piece in
            defer { x += measure(token) }
            return Piece(text: token, x: x)
        }
    }
    public struct Piece: Equatable, Sendable { public var text: String, x: Double }

    private static func wrap(_ t: String, _ w: Double, _ measure: (String) -> Double) -> [String] { QZText.wrap(t, w, measure).map { $0.trimmingCharacters(in: .whitespaces) } }

    /// 大词每个字占哪一段（从整张上沿算）。骑在缝上：每条缝尽量落在字的中间，不落在两个字之间。
    public func cells(_ word: String, look: Look) -> [ClosedRange<Double>] {
        let m = word.count, n = lines.count; guard m > 0 else { return [] }
        let edge: Double = look == .cyber ? 12 : look == .stardust ? 10 : 4, full = height - edge * 2, tall = max(1.5, min(2.8, full / Double(m) / column))
        var best: (score: Double, marks: [Double])?
        for q in m == 2 ? [1, 1.1, 1.2, 1.3] : [1.0] {
            for si in 0...13 {
                let s = 1 - Double(si) * 0.02, units = m == 2 ? 1 + q : Double(m), cell = min(full * s / units, column * tall / q), total = cell * units
                for oi in 0...20 {
                    let o = Double(oi) * 0.05, y = edge + (full - total) * o, z = m == 2 ? [0, cell * q, total] : (0...m).map { Double($0) * cell }
                    var ride = 0.19
                    for k in 1..<max(2, n) where n > 1 {
                        let f = Double(k) * row - y
                        ride = min(ride, zip(z, z.dropFirst()).filter { f > $0 && f < $1 }.map { min(f - $0, $1 - f) / ($1 - $0) }.max() ?? 0)
                    }
                    let score = ride * 5 + total / height * 0.5 - abs(o - 0.5) * 0.05 - (q - 1) * 0.12
                    if best == nil || score > best!.score { best = (score, z.map { $0 + y }) }
                }
            }
        }
        return zip(best!.marks, best!.marks.dropFirst()).map { $0...$1 }
    }
}
