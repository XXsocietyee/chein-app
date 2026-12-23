import CheinDesign
import Observation
import SRCore
import SRStory
import SwiftUI

/// 一站的卡片要的、主机才知道的几样。没有就不显示，不编。
public struct StoryStopExtra {
    /// 已经按语言写好的距离。
    public var distance: String?, map: AnyView?, detail: StoryStopDetail
    /// 到了以后这一站自己的话。做完以后正文里由服务器给，不再从这里拿。
    public var lines: [String]
    public init(distance: String? = nil, map: AnyView? = nil, detail: StoryStopDetail = StoryStopDetail(), lines: [String] = []) {
        self.distance = distance; self.map = map; self.detail = detail; self.lines = lines
    }
}

/// 故事页要的、但 `StoryPageView` 签名里没有的东西，由主机用 `.storyPage(…)` 从外面给。
public struct StoryPageContext {
    public enum Next: Equatable { case chapter(number: Int, name: String), ending }
    /// `cue` 指向下一章时用这个 id。
    public static let nextCue = "story.next"

    /// 这一章后面是什么。
    public var next: Next
    /// 主题名，写在「第几章」后面；空着就只写第几章。
    public var theme: String
    /// 这一章第一站是全程的第几站；这一章约几分钟（不知道就不写）。
    public var firstStop: Int
    public var minutes: Int?
    /// 全程走完了几站，服务器说的。纸本的红印照它数；不知道就不画。
    public var stopsDone: Int?
    /// 谁的哪一局。没有就不记位置。
    public var scope: StoryPlaceScope?
    public var store: any StoryPlaceStore
    /// 有一件事发出去还没回来：不催玩家做别的。
    public var busy: Bool
    public var stop: (StoryStop) -> StoryStopExtra
    /// 点了站卡上的地图或「怎么走」。
    public var onMap: (Int) -> Void
    /// 拎着骰子、拖着东西：这时不滚、不进下一章。
    public var dragging: Bool
    /// 题目或弹层盖在上面：不会自己进下一章。
    public var paused: Bool
    /// 盖满整个屏幕（到最顶上）的一层：掷骰的场地。
    public var overlay: AnyView?
    /// 盖在正文上、顶栏下面的一层：题、恢复球。返回和三样数值还看得见、点得到。
    public var cover: AnyView?
    /// 那一层现在看得见。收起来的题还留着玩家摆的东西，但不挡正文。
    public var isCovered: Bool
    /// 题正从正文里长出来，正文先藏起来。
    public var isTextHidden: Bool
    /// 有一层可以收起来时，返回先收它，不问要不要离开。
    public var onBack: (() -> Void)?
    /// 读到哪了，每滚一下写一次。放在单独一个对象里，只有看它的那层重画。
    public var scroll: StoryPageScroll?
    /// 句尾那颗没掷的骰子整个进到屏幕当中，每章每颗只报一次。宠物这时开口。
    public var onSeen: (String) -> Void
    /// 还有站没到就想进下一章：主机用现有的提示条说这一句。
    public var onNotice: (CheinCopy) -> Void

    public init(next: Next = .ending, theme: String = "", firstStop: Int = 1, minutes: Int? = nil, stopsDone: Int? = nil, scope: StoryPlaceScope? = nil, store: any StoryPlaceStore = StoryPlaceDefaults(),
                busy: Bool = false, stop: @escaping (StoryStop) -> StoryStopExtra = { _ in StoryStopExtra() }, onMap: @escaping (Int) -> Void = { _ in },
                dragging: Bool = false, paused: Bool = false, overlay: AnyView? = nil,
                cover: AnyView? = nil, isCovered: Bool = false, isTextHidden: Bool = false, onBack: (() -> Void)? = nil, scroll: StoryPageScroll? = nil,
                onSeen: @escaping (String) -> Void = { _ in }, onNotice: @escaping (CheinCopy) -> Void = { _ in }) {
        self.next = next; self.theme = theme; self.firstStop = firstStop; self.minutes = minutes; self.stopsDone = stopsDone; self.scope = scope; self.store = store; self.busy = busy; self.stop = stop; self.onMap = onMap
        self.dragging = dragging; self.paused = paused; self.overlay = overlay; self.cover = cover; self.isCovered = isCovered; self.isTextHidden = isTextHidden; self.onBack = onBack; self.scroll = scroll; self.onSeen = onSeen; self.onNotice = onNotice
    }
}

@MainActor @Observable public final class StoryPageScroll {
    /// 往下读了多少点；这一章读到几成。
    public private(set) var offset = 0.0
    public private(set) var read = 0.0
    public nonisolated init() {}
    func moved(_ offset: Double, of length: Double) { self.offset = max(0, offset); read = min(1, max(0, offset / max(1, length))) }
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
    static let die = CheinCopy(zh: "路上那颗骰子还没掷", en: "One die is still waiting to be rolled")
    static func held(_ hold: StoryHold) -> CheinCopy { if case .stop(let stop) = hold { pending(stop.name) } else { die } }
    static func rolled(_ roll: DieResult) -> CheinCopy {
        CheinCopy(zh: "掷出 \(roll.shown)，\(roll.ok ? "过了" : "没过")", en: "Rolled \(roll.shown), \(roll.ok ? "passed" : "missed")")
    }
}
