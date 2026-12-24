import Foundation
import SRCore

// 竹简的排字：先找能放下的最大字号。照 kinds/choice/kind.js 的 wrap / bal / split / layout。
// 字有多宽由外面量（界面用 CoreText，测试用估算），这里只管断行和分高度。

public struct QZChoiceBambooFont: Equatable, Sendable {
    public var size: Double, big: Bool
    public init(size: Double, big: Bool) { self.size = size; self.big = big }
}

public struct QZChoiceBambooLine: Equatable, Sendable {
    public var text: String, font: QZChoiceBambooFont, width: Double, height: Double
}

public struct QZChoiceBambooSlatLayout: Equatable, Sendable {
    public var lines: [QZChoiceBambooLine], width: Double, height: Double
    /// 展开时占的上下沿。
    public var top: Double, extent: Double
}

public struct QZChoiceBambooLayout: Equatable, Sendable {
    public var slats: [QZChoiceBambooSlatLayout]
    /// 都很短就居中，否则从 44 起左对齐。
    public var centered: Bool
    public var tight: Bool

    public typealias Measure = (String, QZChoiceBambooFont) -> Double
    /// 两头的废层厚度；压扁以后剩多高。
    public static let cap = 16.0, flat = 11.0
    static let sizes: [(size: Double, big: Bool, tight: Bool)] = [
        (50, true, false), (46, true, false), (42, true, false), (38, true, false), (34, true, false), (31, true, false), (28, true, false), (25, true, false),
        (20, false, false), (18.5, false, false), (17, false, false), (16, false, false), (15, false, false), (14, false, false), (14, false, true), (13, false, true)]

    /// 整叠从题面底下多远开始（kind.js:82）：没有提示 28；有提示就让出那几行，22 + 22 × 行数。
    public static func gap(hintLines: Int) -> Double { hintLines > 0 ? 22 + 22 * Double(hintLines) : 28 }
    /// 到屏底上 36 点止（kind.js:82）。`context.bottom` 在屏底上 44，再往下 8 点。
    static let below = 8.0
    /// 提示要占几行：14.5 号字，左右各留 28。
    public static func hintLines(_ text: String, width: Double, measure: Measure) -> Int {
        let font = QZChoiceBambooFont(size: 14.5, big: false)
        return QZText.wrap(text, width - 56) { measure($0, font) }.count
    }

    /// 多选（multi.js 开头、q-choice/index.js 的 top 和 bottom）：从题面底下 44 起，窄屏 57；到交的按钮上面 12 止。
    /// `context.bottom` 就是按钮的下沿，按钮高 52。
    public static func multiStart(_ context: QZContext, hintLines: Int) -> Double {
        context.top + max(context.width < 390 ? 57 : 44, hintLines > 0 ? 22 + 22 * Double(hintLines) : 0)
    }
    public static func multiEnd(_ context: QZContext) -> Double { context.bottom - QZShellLayout.buttonHeight - 12 }

    /// `isMulti`：不在竹片上写回应，不用给它留地方；最下面让给交的按钮。
    public init(texts: [String], context: QZContext, hintLines: Int = 0, isMulti: Bool = false, measure: Measure) {
        let start = isMulti ? Self.multiStart(context, hintLines: hintLines) : context.top + Self.gap(hintLines: hintLines)
        let end = isMulti ? Self.multiEnd(context) : context.bottom + Self.below
        let column = context.width - 92, room = max(1, end - start - Self.cap * 2)
        var chosen: [(lines: [QZChoiceBambooLine], w: Double, h: Double, need: Double)] = [], isTight = false
        for (step, s) in Self.sizes.enumerated() {
            // 回应由服务器给，提前不知道多长：先留两行的地方。
            let pad = s.tight ? 16.0 : 40.0, reply = isMulti ? 0 : s.tight ? 46.0 : 65.0, floor = s.tight ? 44.0 : 52.0
            var fits = true, total = 0.0; chosen = []; isTight = s.tight
            for text in texts {
                let (head, tail) = Self.split(text), font = QZChoiceBambooFont(size: s.size, big: s.big)
                let small = QZChoiceBambooFont(size: s.big ? max(15.5, s.size * 0.54) : s.size * 0.88, big: false)
                let first = Self.balance(head, column) { measure($0, font) }
                let rest = tail.isEmpty ? [] : Self.balance(tail, column) { measure($0, small) }
                let lines = first.map { Self.line($0, font, measure) } + rest.map { Self.line($0, small, measure) }
                if s.big {
                    if first.count > (s.size > 30 ? 1 : 2) || lines.count > 3 { fits = false }
                    // 一句话断在半截，而小一号能断在标点上：换小一号。
                    if s.size > 25, first.dropLast().contains(where: { !Self.stops.contains($0.last ?? " ") }) {
                        let parts = Self.clauses(head), f25 = QZChoiceBambooFont(size: 25, big: true)
                        if parts.count > 1, parts.allSatisfy({ measure($0, f25) <= column }) { fits = false }
                    }
                }
                let w = lines.map(\.width).max() ?? 0, h = lines.reduce(0) { $0 + $1.height }
                let need = max(h + pad, reply, floor); total += need
                chosen.append((lines, w, h, need))
            }
            if (fits && total <= room) || step == Self.sizes.count - 1 { break }
        }
        if isMulti, chosen.reduce(0, { $0 + $1.need }) > room {
            // 矮屏加长字：下面还有按钮，把每根的上下空收紧，字不缩
            let pad = max(3, (room - chosen.reduce(0) { $0 + $1.h }) / Double(max(1, chosen.count)))
            for i in chosen.indices { chosen[i].need = chosen[i].h + pad }
        }
        let sum = chosen.reduce(0) { $0 + $1.need }, squeeze = min(1, room / max(1, sum))
        let extra = max(0, min(room - sum, sum * 0.42)), height = sum * squeeze + extra
        var y = start + Self.cap + (room - height) * 0.55
        tight = isTight
        centered = chosen.allSatisfy { $0.lines.count < 3 && $0.w < 220 && ($0.lines.first?.font.big ?? false) }
        slats = chosen.map { c in
            let extent = c.need * squeeze + extra * c.need / max(1, sum); defer { y += extent }
            return QZChoiceBambooSlatLayout(lines: c.lines, width: c.w, height: c.h, top: y, extent: extent)
        }
    }

    // MARK: 断行

    static let stops: Set<Character> = ["，", "。", "；", "：", "→", "！", "？"]
    private static let clauseEnds: Set<Character> = ["→", "，", "；", "。", "："]

    private static func line(_ text: String, _ font: QZChoiceBambooFont, _ measure: Measure) -> QZChoiceBambooLine {
        QZChoiceBambooLine(text: text, font: font, width: measure(text, font), height: font.size * (font.big ? 1.16 : 1.38))
    }

    static func clauses(_ text: String) -> [String] {
        var out: [String] = [], s = ""
        for c in text { s.append(c); if clauseEnds.contains(c) { out.append(s); s = "" } }
        if !s.isEmpty { out.append(s) }
        return out
    }

    /// 行数不变的前提下，优先断在标点，再把各行收得一样长。
    static func balance(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var best = QZText.wrap(text, width, measure); let count = best.count
        guard count > 1 else { return best }
        let parts = clauses(text)
        if parts.count > 1 {
            var rows: [String] = [], s = ""
            for p in parts { if !s.isEmpty, measure(s + p) > width { rows.append(s); s = p } else { s += p } }
            rows.append(s)
            if rows.count == count, rows.allSatisfy({ measure($0) <= width + 1 }) { return rows }
        }
        var w = width
        while w > width * 0.4 { let next = QZText.wrap(text, w, measure); if next.count > count { break }; best = next; w -= 6 }
        return best
    }

    /// 「名字（说明）」「名字——说明」拆成大字和小字。
    static func split(_ text: String) -> (String, String) {
        let chars = Array(text)
        guard chars.count > 2 else { return (text, "") }
        for i in 1...min(14, chars.count - 1) {
            let rest = chars[i...]
            if (rest.first == "（" && rest.last == "）" && rest.count > 2) || (rest.count > 2 && rest.starts(with: "——")) {
                return (String(chars[..<i]), String(rest))
            }
        }
        return (text, "")
    }
}
