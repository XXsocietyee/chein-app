import Foundation
import SRCore

/// 宠物站哪：离屏幕右边、底边多远（点，可以是负的），多大，往下藏多少。
public struct QZPetSpot: Equatable, Sendable {
    public var right: Double, bottom: Double, scale: Double, sink: Double
    public init(right: Double = 4, bottom: Double = 0, scale: Double = 0.9, sink: Double = 46) {
        self.right = right; self.bottom = bottom; self.scale = scale; self.sink = sink
    }
}

/// 宠物来一趟：什么时候说、说什么、什么时候走。对和错是两种来法（原型 proto/run/src/buddy.js）。
public struct QZPetVisit: Equatable, Sendable {
    public enum Entrance: String, Equatable, Sendable {
        /// 从右边走进来，0.62 秒，匀速。
        case fromRight
        /// 从底下探出来，0.5 秒，带回弹。
        case fromBelow
    }
    public var entrance: Entrance, spot: QZPetSpot, act: PetAct, cue: PetCue?
    /// 空就不说话。`{pet}` 已经换成名字。
    public var line: String
    /// 从进来那一刻算：几秒后说、说多久、几秒后走（nil 不走，一直陪到点「继续」）。
    public var sayAt: Double, saySeconds: Double, leaveAt: Double?
    /// 点它就给提示。
    public var offersHint: Bool
    /// 「继续」要让开右边。
    public var asideButton: Bool
}

public enum QZShellPet {
    public static let hintLine = "我闻到一条线索"
    public static let lastHeartLine = "只剩一颗心了，慢慢来。"

    /// 各题的台词和等待，照 proto/kinds/*/pet.js。各题自己的 petCue 到位后由组长在 QZQuestionBody 里接上，这份就是同一份数。
    public static func cue(_ kind: QZKind) -> QZPetCue {
        switch kind {
        case .choice: QZPetCue(right: ["我也想选它！", "嘿，跟我想的一样。", "就是它，我刚要说。"], rightAfterMiss: ["这回选稳了。", "绕了一圈，找着了。"],
                               wrong: ["它装得真像。", "我差点也信了。", "少一个，更好挑了。"], waitRight: 1.3, waitWrong: 1.8)
        case .image: QZPetCue(right: ["你眼睛真尖。", "我也是看的这张！", "圈得真圆。"], rightAfterMiss: ["嗯，就是它。", "我就说再看看嘛。"],
                              wrong: ["我也看花眼了。", "凑近点，再瞧瞧。", "我刚也盯着它看。"], waitRight: 0.64, waitWrong: 1.7)
        case .spell: QZPetCue(right: ["一笔都没差。", "接上了！", "这几个字我会念。"], rightAfterMiss: ["这下顺眼了。", "早该是它。"],
                              wrong: ["好像差了一笔。", "看着有点别扭。", "我认字也不多。"], waitRight: 0.64, waitWrong: 0.52)
        case .order: QZPetCue(right: ["一条缝都没有！", "顺了顺了！", "我早就看出来了。"], rightAfterMiss: ["这回接上了。", "排着排着就顺了。"],
                              wrong: ["有谁站错队了。", "好像漏风了。", "别急，再捋捋。"], waitRight: 1.8, waitWrong: 1.75)
        case .match: QZPetCue(right: ["一次就全认对了！", "我连缝都找不着了。", "我在边上使劲来着。"], rightAfterMiss: ["这回咬紧了。", "我就说它们认识。"],
                              wrong: ["它俩好像不熟。", "没咬住，再来。", "我还以为要成了。"], waitRight: 1.5, waitWrong: 1.7)
        case .sorting: QZPetCue(right: ["我就说能分开。", "一拉就开，痛快！", "哇，好利索。"], rightAfterMiss: ["这回松手了。", "你看，拉开了吧。"],
                                wrong: ["我也拽不动……", "嘿哟！还粘着呢。", "咦，拉不开。"], waitRight: 1.5, waitWrong: 1.75)
        case .story: QZPetCue(right: [], rightAfterMiss: [], wrong: [], waitRight: 1.05, waitWrong: 0)
        }
    }

    /// 答错时站哪的底数。要看题的排版才知道的（选图、选字、连线、分类），由那种题的 petSpot 覆盖。
    public static func wrongSpot(_ kind: QZKind, _ style: ChoiceStyle) -> QZPetSpot {
        switch kind {
        case .choice: QZPetSpot(right: style == .dot ? -22 : 4, bottom: -6)
        case .image: QZPetSpot(right: 8, bottom: 0, scale: 0.72, sink: 50)
        case .spell: QZPetSpot(right: 8, bottom: 0, scale: 0.44, sink: 0)
        case .order: QZPetSpot(right: 272)
        default: QZPetSpot()
        }
    }

    /// 答错。`hearts` 是扣完还剩几颗：0 不来（恢复球那一场里见），nil 是没有生命这回事。
    /// `misses` 是这一次打开以后第几次错，`turn` 是这种台词轮到第几句。
    public static func wrong(_ cue: QZPetCue, spot: QZPetSpot, pet: Pet, hearts: Int?, misses: Int, canHint: Bool, turn: Int) -> QZPetVisit? {
        if let hearts, hearts < 1 { return nil }
        let hint = misses > 1 && canHint
        guard hint || !cue.wrong.isEmpty else { return nil }
        let hold: Double = hint ? 7 : 2.7
        let line: String = hint ? hintLine : hearts == 1 ? lastHeartLine : cue.wrong[turn % cue.wrong.count]
        return QZPetVisit(entrance: .fromBelow, spot: spot, act: .sad, cue: .wrong(hpLeft: hearts ?? 5, times: misses), line: pet.fill(line),
                          sayAt: 0, saySeconds: hint ? hold - 0.3 : hold - 0.5, leaveAt: hold, offersHint: hint, asideButton: false)
    }

    /// 答对：走进来站在「继续」上面；回复太长就缩小，站到按钮右边。`replyBottom` 是回应最后一行的底边，没有就是 nil。
    public static func right(_ kind: QZKind, _ cue: QZPetCue, pet: Pet, first: Bool, replyBottom: Double?, layout: QZShellLayout, turn: Int) -> QZPetVisit {
        let drop = layout.buttonTop - 748
        let y = replyBottom.map { min(732, $0 - drop) } ?? 560
        let size = max(0.5, min(0.92, (740 - y) / 150)), room = size > 0.7
        let scale = room ? size : 0.5
        let base = layout.buttonBottom - 44
        let spot = QZPetSpot(right: 4, bottom: base + (room ? 96 - scale * 9 : 40), scale: scale, sink: 0)
        let lines = first ? cue.right : cue.rightAfterMiss
        let line = lines.isEmpty ? "" : lines[turn % lines.count]
        // 排序：试过才对的，不用等星星落下，早一点说。
        let wait = kind == .order && !first ? 0.8 : cue.waitRight
        return QZPetVisit(entrance: .fromRight, spot: spot, act: kind == .story ? .sniff : first ? .cheer : .talk,
                          cue: kind == .story ? nil : .right(first: first), line: pet.fill(line),
                          sayAt: wait, saySeconds: first ? 2.6 : 2.2, leaveAt: nil, offersHint: false, asideButton: !room)
    }

    /// 答对以后几秒进来。剧情选择等字都显出来再慢慢走进来，其他题马上来。
    public static func rightDelay(_ kind: QZKind, replyLines: Int, reduced: Bool) -> Double {
        kind == .story && !reduced ? 1.05 + 0.28 * Double(max(0, replyLines - 1)) : 0
    }
}
