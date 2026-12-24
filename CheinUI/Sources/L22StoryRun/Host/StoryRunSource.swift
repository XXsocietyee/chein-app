import CheinDesign
import Foundation
import SRCore
import SRQuestions
import SRStory
import SwiftUI

/// 总入口要的、掷骰接口以外的东西：主题的正文、现有的走站和答题。App 用现有的数据和接口实现它，要能被观察（`@Observable`）。
@MainActor public protocol StoryRunSource: AnyObject {
    var page: StoryRunPage { get }
    /// 重新读走站的状态。总入口在每次到站、答完题、回到前台以后会叫。
    func refresh() async
    /// 核对到没到。到了就把那一站改成 `.arrived`；没到由主机用现有的提示说。
    func arrive(_ stop: Int) async
    /// 到站以后打开的题。这一站不是七种题（拍照、罗盘、留言…）回 nil，总入口改叫 `openOther`。
    func question(_ stop: Int) -> StoryRunQuestion?
    /// 新题面收不下、或者 3 秒没起来，也叫它：用现有的画面把这一站做完。支线是 0。
    func openOther(_ stop: Int)
    /// 走现有的答题接口。逐项判的题全对以后，整份也从这里交。同一个 `request.id` 会再来一次。
    func submit(_ stop: Int, _ request: QZSession.Request) async -> QZSubmitResult
    /// 没有掷骰的局，逐项判以前先用现有的接口把这道题开起来。开过了回 true，没送到回 false。
    func begin(_ stop: Int) async -> Bool
    func hint(_ stop: Int) async -> String?
    /// 支线的题面默认由 `QZKit` 照现有配置换；它换不出来才问这里。
    func sideQuestion(_ side: SideQuestion) -> QZQuestion?
    /// 做完了一道题，题交还给故事。写过的话、最后那份答案在里面，存哪里由主机定；支线 `stop` 是 0。
    func finished(_ stop: Int, _ result: QZFinished)
    func stopExtra(_ stop: StoryStop) -> StoryStopExtra
    /// 离这一站还有几米，宠物陪着走用。没有定位给 nil。
    func metersLeft(_ stop: Int) -> Int?
    /// 这一站在手机正前方的哪边：度，顺时针。只在已经有定位、有朝向时给；没有给 nil，不为它多要权限。
    func bearing(_ stop: Int) -> Double?
    /// 小雷达要的：玩家和这一站的坐标、这一段路、手机朝向。只给手上已经有的，不为它要权限、定位、请求路线；坐标用现有地图直接能画的那一套，雷达不再换。
    func radar(_ stop: Int) -> StoryRadarSpot?
    /// 点小雷达那张导航卡要的：下一个转弯、剩余米数、分钟、站名。只给手上已经有的，不为它定位、请求路线；没有的那几样给 nil，不编。
    func guide(_ stop: Int) -> StoryNavGuide?
}

public extension StoryRunSource {
    func begin(_ stop: Int) async -> Bool { true }
    func sideQuestion(_ side: SideQuestion) -> QZQuestion? { nil }
    func stopExtra(_ stop: StoryStop) -> StoryStopExtra { StoryStopExtra() }
    func metersLeft(_ stop: Int) -> Int? { nil }
    func bearing(_ stop: Int) -> Double? { nil }
    func radar(_ stop: Int) -> StoryRadarSpot? { nil }
    func guide(_ stop: Int) -> StoryNavGuide? { nil }
}

public struct StoryRunQuestion {
    public var question: QZQuestion, missedBefore: Bool, passed: QZVerdict?, answer: QZPayload?
    /// 限时的局：把服务器的 `deadlineAt` 换成还剩几秒，放进 `question.limit`；不放就不走表。
    /// 这一站的 `nodeId`。没开掷骰、急停的局照它逐项判；不给就整份交。
    public var node: String?
    /// 打开之前服务器就说做完了，给 `passed` 和 `answer`，直接看回应。
    public init(_ question: QZQuestion, missedBefore: Bool = false, passed: QZVerdict? = nil, answer: QZPayload? = nil, node: String? = nil) {
        self.node = node; self.question = question; self.missedBefore = missedBefore; self.passed = passed; self.answer = answer
    }
}

/// 主题和走站此刻的样子。
public struct StoryRunPage {
    public var title: String, subtitle: String, kicker: String, facts: [StoryFact], firstStop: StoryFirstStop?
    /// 出发前宠物说的话，`{pet}` 换成它的名字。没有就不出「先听它说两句」。
    public var greeting: CheinCopy?
    /// 每章一张，第一章标题那一屏用；没有就只有字。
    public var chapterImages: [URL], summary: String
    /// 只有正文、图、站。没走的那条分支（HIDDEN）不放进来；正文块的 id 用 `StoryWeave.blockID(chapter:key:)`。
    public var chapters: [StoryChapter]
    /// 主题自己的结局。圆满还是遗憾由服务器的掷骰状态定，不用在这里分。
    public var ending: StoryEnding?
    /// 剧情选择里写过的话：结局和纪念卡上那一句、支线那一句。
    public var said: StorySaid?, sideSaid: StorySaid?
    /// 走站那边说这一局走完了。没开掷骰的主题才看它。
    public var isFinished: Bool
    /// 记住读到哪里用。没登录是 nil，就不记。
    public var account: String?, run: String?
    public var card: StoryCardExtras
    /// 背包、线索、提示这些现有接口读到的东西：拿到东西的提示、盖印飞进背包都看它。游玩菜单里的七张卡用 `StoryToolsSheet`。
    public var tools: StoryToolsRead?
    /// 整条路线的真地图，掷完骰子、章节封面以前放。点亮最多 4 秒，点一下跳过；玩家点「进入第一章」时叫给它的那个闭包。
    /// 没有真路线就是 nil，直接到封面。换地图只换这一处。
    public var route: (@MainActor (@escaping () -> Void) -> AnyView)?
    /// 结局讲完、翻护照以前的那一次，和上面同一张。
    public var endRoute: (@MainActor (@escaping () -> Void) -> AnyView)?

    public init(title: String, subtitle: String = "", kicker: String = "", facts: [StoryFact] = [], firstStop: StoryFirstStop? = nil, greeting: CheinCopy? = nil,
                chapterImages: [URL] = [], summary: String = "", chapters: [StoryChapter], ending: StoryEnding? = nil, said: StorySaid? = nil, sideSaid: StorySaid? = nil,
                isFinished: Bool = false, account: String? = nil, run: String? = nil, card: StoryCardExtras = StoryCardExtras(), tools: StoryToolsRead? = nil) {
        self.title = title; self.subtitle = subtitle; self.kicker = kicker; self.facts = facts; self.firstStop = firstStop; self.greeting = greeting
        self.chapterImages = chapterImages; self.summary = summary; self.chapters = chapters; self.ending = ending; self.said = said; self.sideSaid = sideSaid
        self.isFinished = isFinished; self.account = account; self.run = run; self.card = card; self.tools = tools
    }
}

/// 总入口做不了、要 App 接的几件事。
public struct StoryRunActions {
    public var leave: () -> Void, menu: () -> Void, map: (Int) -> Void, notice: (CheinCopy) -> Void
    /// 结局后「再走一次」、纪念卡存下来。不给就没有那个按钮。
    public var again: (() -> Void)?, record: (() -> Void)?
    /// 护照合上，回票夹：不带换页的动画，底下就是票夹。不给就用 leave。
    public var home: (() -> Void)?
    /// 打开背包那张卡（和游玩菜单里的背包同一张）。不给，顶栏上就没有背包按钮。
    public var bag: (() -> Void)?
    public init(leave: @escaping () -> Void, menu: @escaping () -> Void = {}, map: @escaping (Int) -> Void = { _ in }, notice: @escaping (CheinCopy) -> Void = { _ in },
                again: (() -> Void)? = nil, record: (() -> Void)? = nil, home: (() -> Void)? = nil, bag: (() -> Void)? = nil) {
        self.leave = leave; self.menu = menu; self.map = map; self.notice = notice; self.again = again; self.record = record; self.home = home; self.bag = bag
    }
}
