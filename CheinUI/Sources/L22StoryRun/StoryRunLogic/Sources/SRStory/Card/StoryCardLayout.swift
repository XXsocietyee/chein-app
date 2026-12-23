import Foundation
import SRCore

/// 一屏放下：给安全区里的宽高，算出标题、卡、按钮各占多少。不滚动。
/// 数字照网页（390 × 844）：标题离屏幕顶 104，卡 190 到 610，按钮高 50、隔 10、左右各 24。屏幕小就先收空，再收卡。
public struct StoryCardLayout: Equatable, Sendable {
    public static let cardWidth = 300.0, cardHeight = 420.0, side = 24.0, edge = 8.0, gap = 10.0, breath = 12.0
    /// 网页的屏宽；卡在上面正好 300 宽。标题上面、标题和卡之间、卡和按钮之间各空多少（按钮下面另有 `edge` 8，所以是 30 − 8）。
    public static let webWidth = 390.0, webLead = 49.0, webAbove = 34.4, webBelow = 22.0
    /// `heading` 是标题那一块的高，字贴着它的底；`headingText` 是字自己多高。
    public var top: Double, heading: Double, headingText: Double, headingLines: Int
    public var above: Double, scale: Double, below: Double
    public var button: Double, rows: Int, paired: Bool
    public var cardHeightOnScreen: Double { Self.cardHeight * scale }
    public var buttons: Double { Double(rows) * button + Double(max(0, rows - 1)) * Self.gap }
    public var total: Double { top + heading + above + cardHeightOnScreen + below + buttons + Self.edge }

    /// `textScale` 是系统字号相对默认的倍数；`headingUnits`、`secondaryUnits` 见 `units`。
    public init(width: Double, height: Double, textScale: Double = 1, headingUnits: Double, secondaryUnits: [Double]) {
        let ts = max(0.8, textScale), inner = max(1, width - Self.side * 2)
        let lines = min(2, max(1, Int((headingUnits * 24 * ts / max(1, width - 104)).rounded(.up))))
        let head = max(44, 14.4 * ts + 6 + Double(lines) * 31.2 * ts)
        let most = min(inner / Self.cardWidth, width / Self.webWidth)
        func plan(paired: Bool) -> (Double, Double, Int) {
            let room = (paired ? (inner - Self.gap) / 2 : inner) - 24
            let deep = secondaryUnits.map { min(2, max(1, ($0 * 15 * ts / max(1, room)).rounded(.up))) }.max() ?? 1
            let button = max(50, deep * 15 * ts * 1.25 + 20), rows = 1 + (paired ? 1 : secondaryUnits.count)
            let left = height - Self.edge * 2 - head - Self.breath * 2 - Double(rows) * button - Double(rows - 1) * Self.gap
            return (min(most, max(0.1, left / Self.cardHeight)), button, rows)
        }
        let one = plan(paired: false), two = plan(paired: true)
        let pair = secondaryUnits.count == 2 && one.0 < most && two.0 > one.0
        let use = pair ? two : one
        (scale, button, rows) = use
        paired = pair; top = Self.edge; heading = head; headingText = head; headingLines = lines
        above = Self.breath; below = Self.breath
        // 多出来的地方照网页的次序分：卡和按钮之间、标题和卡之间、标题上面；再有就都留在卡和按钮之间。
        var spare = max(0, height - total)
        func take(_ most: Double) -> Double { let part = min(spare, max(0, most)); spare -= part; return part }
        below += take(Self.webBelow - Self.breath)
        above += take(Self.webAbove - Self.breath)
        heading += take(Self.webLead)
        below += spare
    }

    /// 一行字大约几个汉字宽。
    public static func units(_ text: String) -> Double { text.reduce(0) { $0 + (StoryCardWords.isWide($1) ? 1 : 0.56) } }
}
