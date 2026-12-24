import Foundation
import SRCore

/// 外壳的版式。数字来自原型 core.css、core.js 的 read()；原型是 390 × 844，上面让 47、下面让 34，
/// 这里都改成从安全区算起，所以同一台手机上和原型一点不差。
public struct QZShellLayout: Equatable, Sendable {
    public var width: Double, height: Double, safeTop: Double, safeBottom: Double
    public init(width: Double = 390, height: Double = 844, safeTop: Double = 47, safeBottom: Double = 34) {
        self.width = width; self.height = height; self.safeTop = safeTop; self.safeBottom = safeBottom
    }

    public static let side: Double = 28
    public static let buttonHeight: Double = 52
    /// 回复长到脚下没地方时，宠物站到「继续」右边，按钮让开这么宽。
    public static let buttonInsetForPet: Double = 98

    public var questionTop: Double { safeTop + 75 }
    /// 题面最多占到哪：再长就缩小字，不挤掉下面的题。
    public var questionMaxHeight: Double { height * 0.2 }
    public var hintX: Double { 62 }
    public var hintY: Double { safeTop + 3 }
    public var buttonBottom: Double { max(20, safeBottom + 10) }
    public var buttonTop: Double { height - buttonBottom - QZShellLayout.buttonHeight }
    /// 题能画到哪：做题时「继续」还没出来，画到它的下沿。
    public var bodyBottom: Double { height - buttonBottom }
    /// 每种题的底线比「继续」的下沿再低多少，照各自 kind.js 里的那个数：连线 812，分类 806，排序 804，选字的盘离底 40，句号 804，选图 806，其余 800。
    public static func slack(_ kind: QZKind, isDot: Bool) -> Double {
        switch kind {
        case .match: 12
        case .sorting, .image: 6
        case .order, .spell: 4
        case .choice: isDot ? 4 : 0
        case .story: 0
        }
    }
    /// 题面底边往下：10 点开始放反馈，一两行，44 点高。
    public static let messageGap: Double = 10
    public static let messageHeight: Double = 44
    public var readTop: Double { safeTop + 65 }

    public struct Reading: Equatable, Sendable {
        public var x: Double, y: Double, scale: Double, replyTop: Double
        public init(x: Double, y: Double, scale: Double, replyTop: Double) { self.x = x; self.y = y; self.scale = scale; self.replyTop = replyTop }
    }

    /// 做完以后成品停在哪、缩多少，回应从哪开始。`replyHeight` 是 0 就是没有回应。
    /// `art` 是成品自己画出来多宽：它不到整屏宽时，按它算要不要缩，不按那张整屏宽的底。
    public func reading(item: QZRect, replyHeight: Double, art: Double? = nil) -> Reading {
        let has = replyHeight > 0
        let room = height - (safeBottom + 82) - readTop - (has ? replyHeight + 24 : 0)
        let k = max(0.5, min(1, min(room / max(1, item.height), (width - 24) / max(1, art ?? item.width))))
        let y = has ? readTop : max(readTop, (height - (safeBottom + 82) - item.height * k) / 2)
        return Reading(x: (width - item.width * k) / 2, y: y, scale: k, replyTop: readTop + item.height * k + 24)
    }

    /// 没有成品时回应从题面的位置开始。
    public var replyTopAlone: Double { questionTop }
    public var replyBottomInset: Double { safeBottom + 78 }

    /// 飞回故事：成品的左上角和缩放，对准故事里那一处。
    public static func landing(item: QZRect, slot: QZRect) -> Reading {
        Reading(x: slot.x, y: slot.y, scale: slot.width / max(1, item.width), replyTop: 0)
    }
}

/// 时间表，秒。
public enum QZShellTime {
    /// 题面、题、提示一起显出来。
    public static let fadeDelay: Double = 0.2
    public static let fade: Double = 0.3
    /// 故事的字退下去。
    public static let storyFade: Double = 0.3
    /// 答错：东西自己先让人看出错，再过这么久才说话。
    public static let wrongReplyDelay: Double = 0.7
    /// 每种题、每种材料出错的样子长短不一，照各自 kind.js。
    public static func wrongReplyDelay(_ kind: QZKind, _ look: Look) -> Double {
        switch kind {
        case .match: look == .cyber ? 0.8 : 0.6
        case .sorting: 0.5
        case .image: 0.85
        case .spell where look == .cyber: 1.1
        // 裂缝先开完
        case .order: switch look { case .paper: 1.35; case .stardust: 1.3; case .cyber: 0.55; case .survival: 0.3 }
        default: wrongReplyDelay
        }
    }
    public static let lift: Double = 0.7
    public static func replyDelay(_ line: Int) -> Double { 0.45 + Double(line) * 0.28 }
    public static let replyFade: Double = 0.6
    public static let buttonDelay: Double = 0.9
    public static let buttonFade: Double = 0.4
    /// 飞回去：外壳其他东西先退，成品落到位再收掉。
    public static let endFade: Double = 0.25
    public static let landed: Double = 0.62
    /// 飞的那条曲线有 0.7 秒长，网页在 0.62 秒时就收掉了，尾巴看不见。
    public static let flight: Double = 0.7
    public static let leave: Double = 0.4
    /// 得星比回应晚一点。
    public static let star: Double = 0.65
    /// 题的画面一直没报「收尾演完了」：过这么久外壳自己往下走，玩家不会卡住。原型没有这一条。
    public static let settleLimit: Double = 8

    public static func replyLines(_ text: String) -> [String] {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
