import Foundation

/// 一屏放下：给安全区里的宽高，算出标题、卡、按钮各占多少。不滚动，顶上不留空。
public struct StoryCardLayout: Equatable, Sendable {
    public static let cardWidth = 300.0, cardHeight = 420.0, side = 24.0, edge = 8.0, gap = 10.0, breath = 12.0
    public var top: Double, heading: Double, headingLines: Int
    public var above: Double, scale: Double, below: Double
    public var button: Double, rows: Int, paired: Bool
    public var cardHeightOnScreen: Double { Self.cardHeight * scale }
    public var buttons: Double { Double(rows) * button + Double(max(0, rows - 1)) * Self.gap }
    public var total: Double { top + heading + above + cardHeightOnScreen + below + buttons + Self.edge }

    /// `textScale` 是系统字号相对默认的倍数；`headingUnits`、`secondaryUnits` 见 `units`。
    public init(width: Double, height: Double, textScale: Double = 1, headingUnits: Double, secondaryUnits: [Double]) {
        let ts = max(0.8, textScale), inner = max(1, width - Self.side * 2)
        let lines = min(2, max(1, Int((headingUnits * 22 * ts / max(1, width - 104)).rounded(.up))))
        let head = max(44, 12 * ts * 1.25 + 6 + Double(lines) * 22 * ts * 1.25)
        func plan(paired: Bool) -> (Double, Double, Int) {
            let room = (paired ? (inner - Self.gap) / 2 : inner) - 24
            let deep = secondaryUnits.map { min(2, max(1, ($0 * 17 * ts / max(1, room)).rounded(.up))) }.max() ?? 1
            let button = max(52, deep * 17 * ts * 1.25 + 20), rows = 1 + (paired ? 1 : secondaryUnits.count)
            let left = height - Self.edge * 2 - head - Self.breath * 2 - Double(rows) * button - Double(rows - 1) * Self.gap
            return (min(inner / Self.cardWidth, max(0.1, left / Self.cardHeight)), button, rows)
        }
        let one = plan(paired: false), two = plan(paired: true)
        let pair = secondaryUnits.count == 2 && one.0 < 1 && two.0 > one.0
        let use = pair ? two : one
        (scale, button, rows) = use
        paired = pair; top = Self.edge; heading = head; headingLines = lines
        above = Self.breath; below = Self.breath
        let spare = max(0, height - total)
        above += spare / 2; below += spare / 2
    }

    /// 一行字大约几个汉字宽。
    public static func units(_ text: String) -> Double { text.reduce(0) { $0 + (StoryCardWords.isWide($1) ? 1 : 0.56) } }
}
