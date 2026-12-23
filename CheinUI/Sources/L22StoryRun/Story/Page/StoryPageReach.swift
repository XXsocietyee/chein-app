import SRCore
import SRQuestions  // 验收放行 S02：同一个模块里题目组的字形，题目从正文的字里长出来要用
import SRStory
import SwiftUI

/// 主机向故事页问位置：字在哪、第几站的记号在哪、刚点的骰子在哪。都是整个屏幕的坐标。
/// 由主机建一个、一直留着，放进 `StoryPageContext.reach`；故事页不在时全部答 nil 或空。
@MainActor
public final class StoryPageReach {
    let locator = StoryGlyphLocator()
    var paragraphs: () -> [String] = { [] }
    var mark: @MainActor (Int) async -> CGRect? = { _ in nil }
    var die: () -> CGRect? = { nil }

    public nonisolated init() {}

    /// 正在读的那几行，一个字一个框，给题目「字变成题」用。`top`、`bottom` 是还算露着的范围。
    public func glyphs(look: Look, scale: Double = 1, top: Double, bottom: Double) -> [QZGlyph] {
        let lines = paragraphs()
        return QZGlyph.collect(lines, size: StoryTextMetrics(look: look, pal: .standard).size * scale, top: top, bottom: bottom) { [locator] p, i in
            locator.frame(ofCharacterAt: i, in: lines[p]).map { QZRect(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height) }
        }
    }

    /// 第几站（站号）的记号现在在哪。不在屏幕当中就先滚过去，停稳了再答；这一章没有这一站是 nil。
    public func markFrame(stop id: Int) async -> CGRect? { await mark(id) }

    /// 最近点的那颗小骰子。
    public func dieFrame() -> CGRect? { die() }
}
