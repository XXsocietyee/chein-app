import Foundation
import SRCore

/// 分类一轮的排版：上面左右两个类名，下面一句一句居中。照 kinds/sorting/kind.js 的 wrap / layout。
public struct QZSortingLayout: Equatable, Sendable {
    public struct Row: Equatable, Sendable { public var id: String, lines: [String], width: Double, top: Double, bottom: Double }
    public var left: Double, right: Double, middle: Double
    public var top: Double, bottom: Double, headHeight: Double, headLines: [[String]], fontSize: Double, rows: [Row]
    /// 类名用多大的字：平时 15，放不下时最小 12。
    public var headFont: Double
    public static let headSize = 15.0, headLeast = 12.0
    /// 看得见的下沿。放得下时就是纸的下沿；放不下时纸比它长，长出来的那截先藏在下面。
    public var view: Double
    /// 藏着多长。0 就是放得下，整套走纸都不启用。
    public var over: Double { max(0, bottom - view) }
    /// 句子不小于这个号、每句至少这么高；缩字也做不到就不缩了，按平时的大小排，纸往上走。
    public static let leastFont = 11.0, leastTap = 44.0
    /// 字、字号、是不是类名（粗一号）。
    public typealias Measure = @Sendable (String, Double, Bool) -> Double
    /// 线从哪开始。
    public var start: Double { top + headHeight }

    public init(heads: [String], items: [QZItem], context: QZContext, measure: Measure) {
        left = 24; right = context.width - 24; middle = context.width / 2; top = context.top + 18
        let names = heads.map { $0.replacingOccurrences(of: #"\s*·\s*"#, with: "\n", options: .regularExpression) }, half = context.width / 2 - 63
        func fold(_ size: Double) -> [[String]] { names.map { Self.wrap($0, half) { measure($0, size, true) }.lines } }
        func tall(_ lines: [[String]], _ size: Double) -> Double { Double(lines.map(\.count).max() ?? 1) * size * 1.4 + 28 }
        let n = Double(max(1, items.count)), all = context.bottom - top, gap = 21.0
        var size = items.count < 4 ? 20.0 : 18, set: [(lines: [String], width: Double)] = [], total = 0.0
        var head = Self.headSize, headRows = fold(Self.headSize), headTall = tall(headRows, Self.headSize)
        // 先用窄一点的行宽，放得下就用它；放不下再看宽一点的能不能少折行。放不下：句子先缩到 12（原型到这里为止），再把类名从 15 缩到 12，还不够句子接着缩。
        while true {
            total = .infinity
            var fits = false
            for width in [context.width - 158, context.width - 149] where !fits {
                let next = items.map { Self.wrap($0.text, width) { measure($0, size, false) } }
                let sum = next.reduce(0) { $0 + Double($1.lines.count) * size * 1.4 }
                if sum < total { set = next; total = sum }
                fits = headTall + total + (size > 12 ? gap : 12) * (n + 1) <= all
            }
            if fits { break }
            if size <= 12, head > Self.headLeast {
                head -= 0.5; headRows = fold(head); headTall = tall(headRows, head)
            } else if size <= 8 { break } else { size -= 0.5 }
        }
        var space = max(6, min(items.count < 4 ? 44 : 32, (all - headTall - total) / (n + 0.8)))
        // 原型缩到 12 号、类名 15 号为止，那以内一个数都不动；再往下缩的，字太小或者点不准就改成走纸。
        let least = Double(set.map { $0.lines.count }.min() ?? 1) * size * 1.4 + space
        let isLong = size < Self.leastFont || ((size < 12 || head < Self.headSize) && least < Self.leastTap)
        if isLong {
            size = items.count < 4 ? 20 : 18
            head = Self.headSize; headRows = fold(head); headTall = tall(headRows, head)
            // 不到 16，外壳照旧把题面缩小，纸多露一截（QZShellType.isTooFull）
            space = 15; total = .infinity
            for width in [context.width - 158, context.width - 149] {
                let next = items.map { Self.wrap($0.text, width) { measure($0, size, false) } }
                let sum = next.reduce(0) { $0 + Double($1.lines.count) }
                if sum < total { set = next; total = sum }
            }
            // 一两个字的句子也要有 44 高
            space = max(space, Self.leastTap - Double(set.map { $0.lines.count }.min() ?? 1) * size * 1.4)
        }
        fontSize = size; headFont = head; headLines = headRows; headHeight = headTall
        var y = top + headHeight + space * 0.35
        rows = zip(items, set).map { item, cell in
            let h = Double(cell.lines.count) * size * 1.4; defer { y += h + space }
            return Row(id: item.id, lines: cell.lines, width: cell.width, top: y, bottom: y + h)
        }
        // 最挤的时候纸边收窄一点，不伸到「继续」底下
        let end = y - space
        bottom = isLong ? end + 20 : min(end + max(20, space * 0.7), max(end + 6, context.bottom))
        view = isLong ? min(bottom, context.bottom) : bottom
    }

    /// 纸走到底时屏幕上的样子：外壳照它算宠物站哪、题往下让多少，不去管藏着的那截。
    public var seated: QZSortingLayout {
        guard over > 0 else { return self }
        var l = self
        for i in l.rows.indices { l.rows[i].top -= over; l.rows[i].bottom -= over }
        l.bottom = view
        return l
    }

    /// 只有两行时优先断在标点；多行时行数不变、各行收匀。
    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> (lines: [String], width: Double) {
        var lines = QZText.wrap(text, width, measure); let n = lines.count, chars = Array(text)
        if n == 2, !text.contains("\n"), chars.count > 5 {
            var best = min(width, measure(text) * 0.64), cut: [String]?
            for i in 3..<(chars.count - 2) where "，。；：！？、,;".contains(chars[i - 1]) && !QZText.neverFirst.contains(chars[i]) {
                let a = String(chars[..<i]), b = String(chars[i...]), w = max(measure(a), measure(b))
                if w <= best { best = w; cut = [a, b] }
            }
            if let cut { return (cut, best) }
        }
        var w = width - 8
        while n > 1, w > width * 0.5 { let next = QZText.wrap(text, w, measure); if next.count > n { break }; lines = next; w -= 8 }
        return (lines, min(width + 20, lines.map { measure($0.trimmingCharacters(in: .whitespaces)) }.max() ?? 0))
    }
}

/// 一屏放不下时，纸往上走了多少。线头、裂口、旁白聚焦的那句，都靠它留在屏上；放得下时 `y` 恒为 0。
public struct QZSortingRoll: Equatable, Sendable {
    /// 纸的上沿、看得见多高、藏着多长。
    public let top: Double, tall: Double, over: Double
    public private(set) var y = 0.0
    /// 线头到了看得见的六成，纸就往上走；往回走到两成半，纸就往下走。
    public static let high = 0.6, low = 0.25
    /// 手按着划的时候，纸一秒最多走多少、离六成每远一点快多少。
    public static let fastest = 160.0, pull = 1.4

    public init(_ l: QZSortingLayout) { top = l.top; tall = max(1, l.view - l.top); over = l.over }
    public var isOn: Bool { over > 0 }
    /// 纸上看得见的那一段：上沿、下沿。
    public var shown: (from: Double, to: Double) { (top + y, top + y + tall) }

    private func hold(_ v: Double) -> Double { min(over, max(0, v)) }
    /// 纸上的 `at` 要留在屏上，纸该走到哪；本来就在中间那一段，就不动。
    public func keeping(_ at: Double) -> Double { hold(min(at - top - Self.low * tall, max(at - top - Self.high * tall, y))) }
    /// 把一句整个露出来，放在中间偏上。
    public func showing(_ r: QZSortingLayout.Row) -> Double { hold((r.top + r.bottom) / 2 - top - tall * 0.45) }

    /// 走一步，返回走了多少。`isHeld`：手正按着划，线头跟着手，按离得多远定快慢，手停在原处也接着走；不然就追过去，`rate` 越大追得越紧。
    @discardableResult public mutating func step(_ dt: Double, to goal: Double, isHeld: Bool, reduced: Bool, rate: Double = 8) -> Double {
        guard isOn else { return 0 }
        let far = hold(goal) - y, was = y
        if reduced || abs(far) < 0.3 { y = hold(goal) }
        else if isHeld { y += max(-Self.fastest, min(Self.fastest, far * Self.pull)) * dt }
        else { y += far * (1 - exp(-dt * rate)) }
        return y - was
    }
    /// 手拖着纸走。
    public mutating func drag(_ dy: Double) { y = hold(y - dy) }
}
