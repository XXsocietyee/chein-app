import SRCore
import SRQuestions  // 验收放行 S02：同一个模块里题目组的字形，题目从正文的字里长出来要用
import SRStory
import SwiftUI

/// 主机向故事页问位置：字在哪、第几站的记号在哪、刚点的骰子在哪。都是整个屏幕的坐标。
/// 由主机建一个、一直留着，放进 `StoryPageContext.reach`；故事页不在时全部答 nil 或空。
@MainActor
public final class StoryPageReach {
    let locator = StoryGlyphLocator()
    var telling: () -> [String] = { [] }
    var mark: @MainActor (Int) async -> CGRect? = { _ in nil }
    var die: () -> CGRect? = { nil }
    /// 上面那两排淡完的那条线：再往上的字看不清，不拿去变成题。
    var clearTop = 0.0

    public nonisolated init() {}

    /// 这一站自己的那几句话，一个字一个框，给题目「字变成题」用；没有话就是空的，不拿别的正文顶替。`top`、`bottom` 是还算露着的范围，`top` 至少到顶上淡完的那条线。
    public func glyphs(look: Look, scale: Double = 1, top: Double = 0, bottom: Double) -> [QZGlyph] {
        let lines = telling()
        return QZGlyph.collect(lines, size: StoryTextMetrics(look: look, pal: .standard).size * scale, top: max(top, clearTop), bottom: bottom) { [locator] p, i in
            locator.frame(ofCharacterAt: i, in: lines[p]).map { QZRect(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height) }
        }
    }

    /// 做完的那一站（站号，支线是 0），行首那颗记号现在在哪。先让故事停到该停的地方再答；还没显示成做完、或者留的是写过的话，是 nil。
    public func markFrame(stop id: Int) async -> CGRect? { await mark(id) }

    /// 最近点的那颗小骰子。
    public func dieFrame() -> CGRect? { die() }
}
