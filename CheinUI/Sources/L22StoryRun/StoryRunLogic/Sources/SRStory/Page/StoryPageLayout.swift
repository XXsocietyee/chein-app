import Foundation
import SRCore

/// 版式数字。单位点，从屏幕最顶上算起。原型画布 390 × 844。
public struct StoryPageLayout: Equatable, Sendable {
    public static let tapMin = 44.0
    /// 小程序标题从 300 起，App 去掉胶囊往上提一行。
    public static let miniProgramLead = 300.0, raised = 44.0
    public static let nextRise = 46.0, bottomLine = 40.0
    public static let dieRoll = 150.0, dieTurn = 480.0

    public var width: Double, height: Double, safeTop: Double, safeBottom: Double
    /// 系统正文字号 ÷ 17。最大的辅助字号约 3.12。
    public var type: Double

    /// 纸本的红印在罗盘右边，比距离那行字低一点。
    public var sealed: Bool
    /// 顶栏第二排（罗盘和它下面的字）有多高。
    public var hud: Double
    /// 底下的控件从屏幕底往上占多高；没有就是 0。
    public var dock: Double
    /// 「边走边听」：离底 26，高 48。宠物站着时，它的头顶大约在 150。
    public static let listenDock = 74.0, petDock = 150.0
    /// 宠物的话高过这么多，「边走边听」先让开。
    public static let tallBubble = 70.0
    /// 字碰到控件以前收住：离开 3，再用 34 淡完（stage.css）。
    public static let clear = 3.0, melt = 34.0

    public init(width: Double, height: Double, safeTop: Double, safeBottom: Double, type: Double = 1, sealed: Bool = false, dock: Double = 0, hud: Double = StoryHudLayout(scale: 1).height(hasLabel: true)) {
        self.sealed = sealed; self.dock = dock; self.hud = hud
        self.width = width; self.height = height; self.safeTop = safeTop; self.safeBottom = safeBottom
        self.type = type.isFinite && type > 0 ? type : 1
    }

    /// 字越大边越窄，留给字的地方才够；最窄 20。
    public var margin: Double { type > 1.6 ? 20 : 30 }
    public var column: Double { max(0, width - margin * 2) }
    public var lead: Double { Self.miniProgramLead - Self.raised }
    /// 章名从哪里开始：网页是宽的 58%（390 上 226.2）。横过来或很宽的屏上不超过高的三分之一多一点。
    public var titleTop: Double { max(fadeTop + 8, min(width * 0.58, height * 0.34)) }

    /// 做完一站回来，它的记号停在离屏幕顶这么远的地方。
    public static let backTop = 276.0
    /// 到站的话，最后一行的下沿停在屏幕的几成。
    public var toldBottom: Double { height * StoryArrival.rest }
    /// 还有一站没做完时，这一章就到那张卡为止：最后一样东西露在底下控件上面 44。`after` 是它自己后面已经空了多少。
    public func endSpace(after: Double) -> Double { max(0, max(dock + 44, fadeBottom) - after) }

    /// 站卡用正文完全不透明的区间。和小程序一样，离控件和渐隐区再留 8 点。
    public var stationInset: Double { max(dock + 52, fadeBottom + 8) }

    /// 横屏也给正文留出至少一行可点的空间。角落里的阿蓬和预留高度一起缩放。
    public var petHeight: Double {
        min(Self.petDock, max(44, height - safeBottom - line - 52 - Self.tapMin))
    }

    /// pages/play/utils/kit-aim.js liftPlan。按整章坐标算绝对位置，不叠加上一次的偏移。
    /// 上面还有到站对白，下面还有空白，都不算进卡高。
    public func stationOffset(top: Double, cardHeight: Double, contentHeight: Double) -> Double {
        let alignTop = top - line
        let alignBottom = top + cardHeight - (height - stationInset)
        return max(0, min(alignTop, alignBottom, contentHeight - height))
    }

    /// 顶栏占到哪里；上下的字在这几条线之间淡掉。
    public var barBottom: Double { hudTop + max(hud, sealed ? StoryHudLayout.sealBottom : 0) }
    /// 第二排的上沿：返回钮离安全区 6，再往下 47。
    public var hudTop: Double { safeTop + 6 + StoryHudLayout.below }
    public var fadeStart: Double { barBottom + Self.clear }
    public var fadeTop: Double { fadeStart + Self.melt }
    /// 底下从 `fadeEnd` 开始有字，到 `fadeBottom` 完全看清；没有控件时一直淡到屏幕底。
    public var fadeEnd: Double { dock > 0 ? dock + Self.clear : 0 }
    public var fadeBottom: Double { dock > 0 ? fadeEnd + Self.melt : 80 }
    /// 看得见字的那一段：罗盘那一排下面到底下的控件上面。
    public var seen: ClosedRange<Double> { fadeStart...max(fadeStart, height - fadeEnd) }
    /// 阅读线：顶上第一行完全看得清的地方。
    public var line: Double { fadeTop }

    /// 句尾那颗：看得见的大小，和它在句子里占的宽。占位不小于 44，点击区就压不到字。
    public var die: Double { min(34 * max(1, type), 60) }
    public var dieSlot: Double { max(Self.tapMin, die + 10) }

    /// 一章的尾巴：下一章的名字停在离屏幕底这么高的地方。
    public var tail: Double { height * 720 / 844 }
    public var nextBottom: Double { height * 392 / 844 }

    /// 这一行滑进来了没有（字开始显现）。
    public func revealed(top: Double, offset: Double) -> Bool { top - offset < height - fadeBottom }
    /// 在看得清的那一段里露出来了。
    public func visible(top: Double, height h: Double, offset: Double) -> Bool { top + h - offset > fadeTop && top - offset < height - fadeBottom }
    /// 整行都在屏幕当中：上面让出 130，下面让出 220。句尾的骰子到这里，宠物才开口。
    public func inFocus(top: Double, height h: Double, offset: Double) -> Bool { top - offset >= 130 && top + h - offset <= height - 220 }

    /// 名字的顶（视口坐标）离开始露头到停稳走了几成。`rest` 是滑到底时它的位置。
    public func progress(nextTop y: Double, rest: Double) -> Double {
        let from = height - Self.bottomLine
        guard from - rest > 1 else { return y <= rest + 1 ? 1 : 0 }
        return min(1, max(0, (from - y) / (from - rest)))
    }
}

/// 名字随手升起的样子。拦住时最多亮到一半不到，看得出还不能进。
public struct StoryNextLook: Equatable, Sendable {
    public var opacity: Double, x: Double, y: Double, turn: Double
    public init(progress p: Double, isDie: Bool, reduced: Bool) {
        let q = 1 - min(1, max(0, p))
        opacity = isDie ? 0.25 + (1 - q) * 0.75 : 0.1 + (1 - q) * 0.9
        x = isDie && !reduced ? -StoryPageLayout.dieRoll * q : 0
        y = isDie || reduced ? 0 : StoryPageLayout.nextRise * q
        turn = isDie && !reduced ? -StoryPageLayout.dieTurn * q : 0
    }
}

/// 标题自己走过去：从上一页停住的位置，到下一页标题的位置。
public enum StoryCarry {
    /// 名字在 64 高的按钮里上下居中，走的是名字，不是按钮。
    public static func nameTop(rowTop: Double, rowHeight: Double, nameHeight: Double) -> Double {
        rowTop + max(0, rowHeight - nameHeight) / 2
    }
    public static let duration = 0.76
    public static let curve = (0.5, 0.0, 0.15, 1.0)
    /// 第一章：从封面走到标题，网页是 .62 秒。
    public static let gateDuration = 0.62
    public static let gateCurve = (0.6, 0.0, 0.2, 1.0)
    /// 名字当时不在屏幕里（例如旁白直接点进来），或减弱动态，就不走，直接到位。
    public static func start(from y: Double?, to lead: Double, height: Double, reduced: Bool) -> Double {
        guard let y, !reduced, y > 60, y < height - 44 else { return 0 }
        return y - lead
    }
}

/// 封面上那行章名走到标题位置的起点：正中对正中，大小照两行字的宽度比。
public struct StoryTitleStep: Equatable, Sendable {
    public let x: Double, y: Double, scale: Double
    public init(from: (midX: Double, midY: Double, width: Double), to: (x: Double, y: Double, width: Double, height: Double)) {
        // 长章名两边换行不一样，宽度比会离谱，夹住。
        scale = to.width > 0 ? min(1.4, max(0.8, from.width / to.width)) : 1
        x = from.midX - to.width * scale / 2; y = from.midY - to.height * scale / 2
    }
}

/// 句尾那颗骰子的点击区，都是文字框里的坐标。`slot` 是句子里给它留的空位。
public enum StoryTailPlace {
    public static func hit(slotX: Double, slotWidth: Double, lineMidY: Double) -> (x: Double, y: Double, w: Double, h: Double) {
        let w = max(StoryPageLayout.tapMin, slotWidth), h = max(StoryPageLayout.tapMin, slotWidth)
        return (slotX + (slotWidth - w) / 2, lineMidY - h / 2, w, h)
    }
}

/// 旁白念的先后。数字越大越先念。
public enum StoryPageOrder: Double, CaseIterable, Sendable {
    case next = 1, body, title, bar
    public var priority: Double { rawValue }
}

public enum StoryPageNumber {
    /// 1 → 一，12 → 十二，20 → 二十。超出 1...99 用数字。
    public static func zh(_ n: Int) -> String {
        let d = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
        guard (1...99).contains(n) else { return "\(n)" }
        if n < 10 { return d[n] }
        return (n < 20 ? "" : d[n / 10]) + "十" + d[n % 10]
    }
}
