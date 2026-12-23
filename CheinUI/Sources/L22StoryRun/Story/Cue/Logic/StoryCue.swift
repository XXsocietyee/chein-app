import Foundation

/// 示范动作：点、拖、滑、连。
public enum StoryCueKind: String, CaseIterable, Sendable { case tap, drag, scroll, connect }

/// 故事页此刻唯一一件要做的事。只看服务器给的状态，不猜点数和结局。
public enum StoryCue {
    public enum Target: Hashable, Sendable {
        case readOn                 // 继续往下读
        case goToStop(Int)          // 去没到的那一站
        case answerStop(Int)        // 到了，做题
        case roll(blockID: String)  // 点句尾那颗骰子
        case side(String)           // 做支线（可选）
        case nextChapter
        case openCard
    }

    public enum Phase: Equatable, Sendable {
        case act(Target)
        case waiting(stopID: Int?)  // 等服务器；nil 表示不是某一站在等
        case over                   // 局结束：只剩看纪念卡，不再示范
    }

    /// 等结果时是 nil，其余时候恰好一个。不知道读到哪里时，直接给主线上的下一件事。
    public static func current(chapter: StoryChapter, snapshot: StoryRunSnapshot, busy: Bool) -> Target? {
        current(chapter: chapter, snapshot: snapshot, busy: busy, visible: [])
    }

    /// `visible` 是此刻在屏幕里的块。要做的事还在下面，就先往下读；
    /// 支线只在它自己在屏幕里、主线那件不在时才轮到，滑过去就回到主线。
    public static func current(chapter: StoryChapter, snapshot: StoryRunSnapshot, busy: Bool, visible: Set<String>) -> Target? {
        if snapshot.finished { return .openCard }
        if busy || checkingStop(in: chapter) != nil { return nil }
        let main = mainline(chapter, snapshot)
        let seen = chapter.blocks.indices.filter { visible.contains(chapter.blocks[$0].id) }
        guard let first = seen.first, let last = seen.last else { return main?.target ?? openSide(in: chapter.blocks[...]) ?? Target.readOn }
        // 主线那件事已经在屏幕里，或者已经滑过头了：就是它。
        if let main, main.index <= last { return main.target }
        if let side = openSide(in: chapter.blocks[first...last]) { return side }
        // 下一章在最后一块的后面。支线常常就是最后一块：它还在屏幕里时先轮到它，滑过去就是下一章。
        if let main, main.index == chapter.blocks.count, last == chapter.blocks.count - 1 { return main.target }
        return .readOn
    }

    /// 结局页：读到最后一段之前是往下读，之后是看纪念卡。
    public static func current(ending: StoryEnding, snapshot: StoryRunSnapshot, busy: Bool, visible: Set<String> = []) -> Target? {
        if snapshot.finished { return .openCard }
        if busy { return nil }
        guard !visible.isEmpty, let last = ending.blocks.last else { return .openCard }
        return visible.contains(last.id) ? .openCard : .readOn
    }

    public static func phase(chapter: StoryChapter, snapshot: StoryRunSnapshot, busy: Bool, visible: Set<String> = []) -> Phase {
        if snapshot.finished { return .over }
        guard let target = current(chapter: chapter, snapshot: snapshot, busy: busy, visible: visible) else {
            return .waiting(stopID: checkingStop(in: chapter))
        }
        return .act(target)
    }

    /// 要不要动起来示范。局结束后纪念卡仍是唯一的下一步，但不再示范。
    public static func demonstrates(_ target: Target?, snapshot: StoryRunSnapshot) -> Bool { target != nil && !snapshot.finished }

    private static func checkingStop(in chapter: StoryChapter) -> Int? {
        for block in chapter.blocks { if case .stop(let stop) = block.kind, stop.state == .checking { return stop.id } }
        return nil
    }

    /// 主线：已经到了的站最先；其次按正文顺序，第一个能去的站或还没掷的骰子；都做完了是下一章。
    /// 只剩没解锁的站时返回 nil（主线此刻没有能做的）。
    private static func mainline(_ chapter: StoryChapter, _ snapshot: StoryRunSnapshot) -> (target: Target, index: Int)? {
        var next: (target: Target, index: Int)?
        var locked = false
        for (index, block) in chapter.blocks.enumerated() {
            switch block.kind {
            case .stop(let stop):
                switch stop.state {
                case .arrived: return (target: .answerStop(stop.id), index: index)
                case .open: if next == nil { next = (target: .goToStop(stop.id), index: index) }
                case .locked: locked = true
                case .checking, .done: break
                }
            case .rollEntry:
                // 没有掷骰配置，或路上那一掷已经有结果：这颗骰子不算数。
                if next == nil, snapshot.vitals != nil, snapshot.mid == nil { next = (target: .roll(blockID: block.id), index: index) }
            case .text, .image, .side, .roll: break
            }
        }
        if let next { return next }
        if locked { return nil }
        return (target: .nextChapter, index: chapter.blocks.count)
    }

    private static func openSide(in blocks: ArraySlice<StoryBlock>) -> Target? {
        for block in blocks { if case .side(let side) = block.kind, !side.done { return .side(side.id) } }
        return nil
    }
}

public extension StoryCue.Target {
    /// 用哪一种示范动作。
    var kind: StoryCueKind {
        switch self {
        case .readOn, .nextChapter: .scroll
        case .goToStop, .answerStop, .roll, .side, .openCard: .tap
        }
    }

    /// 点下去发给主机的事；往下读没有。
    var event: StoryEvent? {
        switch self {
        case .readOn: nil
        case .goToStop(let id), .answerStop(let id): .openStop(id)
        case .roll(let id): .roll(blockID: id)
        case .side(let id): .openSide(id)
        case .nextChapter: .nextChapter
        case .openCard: .openCard
        }
    }

    /// 这一块是不是当前目标。
    func points(at block: StoryBlock) -> Bool {
        switch (self, block.kind) {
        case (.goToStop(let id), .stop(let stop)), (.answerStop(let id), .stop(let stop)): id == stop.id
        case (.roll(let id), .rollEntry): id == block.id
        case (.side(let id), .side(let side)): id == side.id
        default: false
        }
    }
}
