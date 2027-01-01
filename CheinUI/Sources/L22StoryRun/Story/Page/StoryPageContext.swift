import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 一站的卡片要的、主机才知道的几样。没有就不显示，不编。
public struct StoryStopExtra {
    /// 已经按语言写好的距离。
    public var distance: String?, map: AnyView?, detail: StoryStopDetail
    /// 到了以后这一站自己的话。做完以后正文里由服务器给，不再从这里拿。
    public var lines: [String]
    /// 做完的题留在故事里的那件（题目组的 `QZKeepsake`）。没有就写答案。
    public var keepsake: AnyView?
    public var choices: AnyView?
    public init(distance: String? = nil, map: AnyView? = nil, detail: StoryStopDetail = StoryStopDetail(), lines: [String] = [], keepsake: AnyView? = nil) {
        self.distance = distance; self.map = map; self.detail = detail; self.lines = lines; self.keepsake = keepsake
    }
}

/// 故事页要的、但 `StoryPageView` 签名里没有的东西，由主机用 `.storyPage(…)` 从外面给。
public struct StoryPageContext {
    public enum Next: Equatable { case chapter(number: Int, name: String), ending }
    /// `cue` 指向下一章时用这个 id。
    public static let nextCue = "story.next"

    /// 这一章后面是什么。
    public var next: Next
    public var trail: StoryTrail?
    var chapterArt: URL?
    /// 主题名，写在「第几章」后面；空着就只写第几章。
    public var theme: String
    /// 这一章的全部站，按顺序，服务器给的；正文只讲到现在这一站，后面几站要靠它。没给就用正文里有的。
    public var stops: [StoryStop]
    /// 「边走边听」。没有旁白就是 nil，不画。
    public var onListen: (() -> Void)?
    /// 站在右下角的宠物，整块画面由宠物组给；`petBubble` 是它那句话的气泡有多高。
    public var pet: AnyView?
    public var petBubble: Double
    /// 这一章第一站是全程的第几站；这一章约几分钟（不知道就不写）。
    public var firstStop: Int
    public var minutes: Int?
    /// 全程走完了几站，服务器说的。纸本的红印照它数；不知道就不画。
    public var stopsDone: Int?
    /// 谁的哪一局。没有就不记位置。
    public var scope: StoryPlaceScope?
    public var store: any StoryPlaceStore
    /// 主机要问字、站、骰子在屏幕哪里时给一个。
    public var reach: StoryPageReach?
    /// 有一件事发出去还没回来：不催玩家做别的。
    public var busy: Bool
    public var stop: (StoryStop) -> StoryStopExtra
    /// 点了「查看位置」。
    public var onMap: (Int) -> Void
    /// 拎着骰子、拖着东西：这时不滚、不进下一章。
    public var dragging: Bool
    /// 题目或弹层盖在上面：不会自己进下一章。
    public var paused: Bool
    var resuming = false
    var interruption: StoryStationPlacement.Reason?
    /// 盖满整个屏幕（到最顶上）的一层：掷骰的场地。
    public var overlay: AnyView?
    /// 盖在正文上、顶栏下面的一层：题、恢复球。返回和三样数值还看得见、点得到。
    public var cover: AnyView?
    /// 那一层现在看得见。收起来的题还留着玩家摆的东西，但不挡正文。
    public var isCovered: Bool
    /// 它正在收掉：顶栏、宠物这时就回来，不等它收完。手指还归它。
    public var isUncovering: Bool
    /// 它没有自己的底色，看得见的就是故事的背景：星星、雨照样动。
    public var isCoverClear: Bool
    /// 盖着的那一层换了整屏的底色：顶栏用这一套。nil 用主题自己的。
    public var barSkin: StorySkin?
    /// 题正从正文里长出来，正文先藏起来。
    public var isTextHidden: Bool
    /// 只藏这一站自己的那几句：它们正在题里飞着，和飞着的字同一帧换手。
    public var isToldHidden: Bool
    /// 有一层可以收起来时，返回先收它，不问要不要离开。
    public var onBack: (() -> Void)?
    /// 句尾那颗没掷的骰子整个进到屏幕当中，每章每颗只报一次。宠物这时开口。
    public var onSeen: (String) -> Void
    /// 还有站没到就想进下一章：主机用现有的提示条说这一句。
    public var onNotice: (CheinCopy) -> Void
    /// 全程一共几站；不知道就不画进度。
    public var stopsTotal: Int?
    /// 该去的那一站，可能在后面的章里。没给就用这一章里第一个没做完的。
    public var nextStop: Int?
    /// 离某一站几米；在手机正前方的哪边（度，顺时针）。不知道是 nil。
    public var meters: (Int) -> Int?, bearing: (Int) -> Double?
    /// 小雷达要的坐标、路线、朝向。没有是 nil，收起罗盘。
    public var radar: (Int) -> StoryRadarSpot?
    /// 导航卡要的下一个转弯、米数、分钟、站名。没有是 nil，卡上写得出多少写多少。
    public var guide: (Int) -> StoryNavGuide?
    /// 背包里几件。没有背包、打不开是 nil，不画那个按钮。
    public var bag: Int?, onBag: () -> Void
    /// 这一局陪着的那只，头像用；没有就不画。点它去宠物那一面。
    public var petFace: Pet?, onPet: () -> Void
    /// 封面上的章名正走过来：标题先让出来，把自己的位置报给它。走到以后换回 nil。
    public var arriving: ((CGRect) -> Void)?

    public init(next: Next = .ending, theme: String = "", firstStop: Int = 1, minutes: Int? = nil, stopsDone: Int? = nil, stops: [StoryStop] = [], onListen: (() -> Void)? = nil, pet: AnyView? = nil, petBubble: Double = 0, scope: StoryPlaceScope? = nil, store: any StoryPlaceStore = StoryPlaceDefaults(),
                reach: StoryPageReach? = nil, busy: Bool = false, stop: @escaping (StoryStop) -> StoryStopExtra = { _ in StoryStopExtra() }, onMap: @escaping (Int) -> Void = { _ in },
                dragging: Bool = false, paused: Bool = false, overlay: AnyView? = nil,
                cover: AnyView? = nil, isCovered: Bool = false, isUncovering: Bool = false, isCoverClear: Bool = false, barSkin: StorySkin? = nil, isTextHidden: Bool = false, isToldHidden: Bool = false, onBack: (() -> Void)? = nil,
                onSeen: @escaping (String) -> Void = { _ in }, onNotice: @escaping (CheinCopy) -> Void = { _ in },
                stopsTotal: Int? = nil, nextStop: Int? = nil, meters: @escaping (Int) -> Int? = { _ in nil }, bearing: @escaping (Int) -> Double? = { _ in nil },
                bag: Int? = nil, onBag: @escaping () -> Void = {}, petFace: Pet? = nil, onPet: @escaping () -> Void = {},
                radar: @escaping (Int) -> StoryRadarSpot? = { _ in nil }, guide: @escaping (Int) -> StoryNavGuide? = { _ in nil }, arriving: ((CGRect) -> Void)? = nil, trail: StoryTrail? = nil, chapterArt: URL? = nil,
                resuming: Bool = false, interruption: StoryStationPlacement.Reason? = nil) {
        self.resuming = resuming
        self.interruption = interruption
        self.chapterArt = chapterArt
        self.trail = trail
        self.radar = radar; self.guide = guide; self.arriving = arriving
        self.stopsTotal = stopsTotal; self.nextStop = nextStop; self.meters = meters; self.bearing = bearing; self.bag = bag; self.onBag = onBag; self.petFace = petFace; self.onPet = onPet
        self.next = next; self.theme = theme; self.firstStop = firstStop; self.minutes = minutes; self.stopsDone = stopsDone; self.stops = stops; self.onListen = onListen; self.pet = pet; self.petBubble = petBubble; self.scope = scope; self.store = store; self.reach = reach; self.busy = busy; self.stop = stop; self.onMap = onMap
        self.dragging = dragging; self.paused = paused; self.overlay = overlay; self.cover = cover; self.isCovered = isCovered; self.isUncovering = isUncovering; self.isCoverClear = isCoverClear; self.barSkin = barSkin; self.isTextHidden = isTextHidden; self.isToldHidden = isToldHidden; self.onBack = onBack; self.onSeen = onSeen; self.onNotice = onNotice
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
    static let noMore = CheinCopy(zh: "路线已经走完", en: "The route is finished")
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
