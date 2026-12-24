import SRCore

/// 做完一站回到故事，页面停在哪。先把这一站的记号放到离顶 276（成品往那里飞），题收干净了再往下带一点：新的一段整个看得见；全程最后一站做完，带到结尾那颗骰子。
/// 只往下带，不往上；记号上面补了字、图才下来，跟着重新算。
public enum StoryPageBack {
    /// 骰子差这么一点才到头：看得清，又不算滑到底，手碰一下不会自己进结尾那一掷。
    public static let nearly = 0.9

    /// 接下来要看见的那一行。没开掷骰的主题不带，是 nil。`next` 是章尾那一行的 id。
    public static func ahead(after stop: Int, blocks: [StoryBlock], hold: StoryHold?, isLast: Bool, hasDice: Bool, next: String) -> String? {
        guard hasDice, let at = blocks.firstIndex(where: { if case .stop(let s) = $0.kind { s.id == stop } else { false } }) else { return nil }
        if isLast, hold == nil { return next }
        let rows = StoryPageFlow.rows(blocks), mark = rows.firstIndex { $0.id == blocks[at].id }
        if let mark, mark + 1 < rows.count { return rows[mark + 1].id }
        return hold == nil ? next : nil
    }

    /// 页面该滚到多少（还没夹在头尾之间）。`end` 是滚到底时的位置。
    public static func offset(mark: Double, ahead: StoryRowFrame?, isNext: Bool, end: Double, layout: StoryPageLayout) -> Double {
        let base = mark - StoryPageLayout.backTop
        guard let ahead else { return base }
        if isNext {
            let from = layout.height - StoryPageLayout.bottomLine, rest = ahead.top - end
            return max(base, ahead.top - (from - (from - rest) * nearly))
        }
        // 太长的一段：开头不许顶到顶栏后面去
        return max(base, min(ahead.top + ahead.height - (layout.height - layout.fadeBottom), ahead.top - layout.line))
    }
}
