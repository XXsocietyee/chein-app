import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 故事页要的、但 `StoryPageView` 签名里没有的东西，由主机用 `.storyPage(…)` 从外面给。
public struct StoryPageContext {
    public enum Next: Equatable { case chapter(number: Int, name: String), ending }
    /// `cue` 指向下一章时用这个 id。
    public static let nextCue = "story.next"

    /// 这一章后面是什么。
    public var next: Next
    /// 主题名，写在「第几章」后面；空着就只写第几章。
    public var theme: String
    /// 谁的哪一局。没有就不记位置。
    public var scope: StoryPlaceScope?
    public var store: any StoryPlaceStore
    /// 现在该做的那一块的 id，由 `StoryCue` 算好传进来；同一时间最多一个。
    public var cue: String?
    /// 拎着骰子、拖着东西：这时不滚、不进下一章。
    public var dragging: Bool
    /// 题目或弹层盖在上面：不会自己进下一章。
    public var paused: Bool
    /// 盖满整个屏幕（到最顶上）的一层：掷骰的场地。
    public var overlay: AnyView?
    /// 句尾那颗没掷的骰子整个进到屏幕当中，每章每颗只报一次。宠物这时开口。
    public var onSeen: (String) -> Void
    /// 还有站没到就想进下一章：主机用现有的提示条说这一句。
    public var onNotice: (CheinCopy) -> Void

    public init(next: Next = .ending, theme: String = "", scope: StoryPlaceScope? = nil, store: any StoryPlaceStore = StoryPlaceDefaults(),
                cue: String? = nil, dragging: Bool = false, paused: Bool = false, overlay: AnyView? = nil,
                onSeen: @escaping (String) -> Void = { _ in }, onNotice: @escaping (CheinCopy) -> Void = { _ in }) {
        self.next = next; self.theme = theme; self.scope = scope; self.store = store; self.cue = cue
        self.dragging = dragging; self.paused = paused; self.overlay = overlay; self.onSeen = onSeen; self.onNotice = onNotice
    }
}

private struct StoryPageContextKey: EnvironmentKey { static var defaultValue: StoryPageContext { StoryPageContext() } }

extension EnvironmentValues {
    var storyPage: StoryPageContext {
        get { self[StoryPageContextKey.self] }
        set { self[StoryPageContextKey.self] = newValue }
    }
}

public extension View {
    func storyPage(_ context: StoryPageContext) -> some View { environment(\.storyPage, context) }
}

enum StoryPageCopy {
    static func kicker(number: Int, theme: String) -> CheinCopy {
        let tail = theme.isEmpty ? "" : " · \(theme)"
        return CheinCopy(zh: "第\(StoryPageNumber.zh(number))章\(tail)", en: "Chapter \(number)\(tail)")
    }
    static func enter(_ name: String) -> CheinCopy { CheinCopy(zh: "进入下一章：\(name)", en: "Next chapter: \(name)") }
    static let enterEnding = CheinCopy(zh: "进入结局", en: "Go to the ending")
    static let ending = CheinCopy(zh: "结局", en: "The ending")
    static func pending(_ stop: String) -> CheinCopy { CheinCopy(zh: "还有一站没到：\(stop)", en: "One stop left: \(stop)") }
    static func rolled(_ roll: DieResult) -> CheinCopy {
        CheinCopy(zh: "掷出 \(roll.shown)，\(roll.ok ? "过了" : "没过")", en: "Rolled \(roll.shown), \(roll.ok ? "passed" : "missed")")
    }
}
