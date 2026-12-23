import Foundation

/// 故事里那颗小骰子现在什么样。点了变 away，onFinish 变 returning，onLanded 变 result；半路离开就变回 waiting。
enum SRRunMarkState: Equatable, Sendable {
    /// 等人点；大骰子正替它在台上；带着总数正飞回来，位置先空着；掷完。
    case waiting, away, returning(SRDieMark.State), result(SRDieMark.State)

    /// 掷完留在字后面的样子，颜色和飞回来的那颗一样。
    static func mark(_ receipt: DGReceipt) -> SRDieMark.State {
        receipt.lucky ? .lucky(receipt.total) : receipt.passed ? .passed(receipt.total) : .failed(receipt.total)
    }
}

/// 这一场开始以前要算好的几样。点数、输赢都不在这里算。
enum SRRunSetup {
    /// 骰子上哪几面是暖的。开局还没有幸运。
    static func luck(kind: DGRollKind, stats: DGStats) -> Int { kind == .first ? 0 : min(DGStat.luck.cap, max(0, stats.luck)) }

    /// 加成、线索按场次收：线索只有开局给看；开局没有加成。
    static func input(pet: DGPet, kind: DGRollKind, need: Int, bonuses: [DGBonus], stats: DGStats, clue: String, lines: SRDuelLines?, reduced: Bool) -> SRDuelInput {
        SRDuelInput(pet: pet, kind: kind, need: need, bonuses: kind == .first ? [] : bonuses, stats: stats,
                    clue: kind == .first ? clue.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                    lines: lines ?? .make(kind: kind, pet: pet, need: need), reduced: reduced)
    }

    /// 结尾那颗从章末按钮的正中飞起来，46 点宽；按钮滚到画面外面时，也从看得见的地方起飞。
    static func endOrigin(x: Double, y: Double, width: Double, height: Double, screenHeight: Double) -> (x: Double, y: Double, width: Double) {
        (x + width / 2, min(max(200, y + height / 2), max(200, screenHeight - 64)), 46)
    }
}

extension SRRunSetup {
    /// 宠物站在自己的地方时在屏幕上有多高（点）。结尾那一场它大一点，更压人。
    static func petPoints(_ kind: DGRollKind) -> Double { kind == .end ? 204 : 186 }
    /// 换成场景里的单位，镜头前后推的时候它跟着变大变小。
    static func petTall(kind: DGRollKind, camera: DGCamera) -> Double {
        var level = camera
        level.push = 0
        return petPoints(kind) / level.scale(at: SRDuelLayout.home(level).distance)
    }
}

/// 结尾进场：宠物从高处落下来，一屁股坐在自己那颗旁边。
enum SRRunDrop {
    static let height = 7.0, seconds = 0.33
    /// u 0…1。越落越快，正好在导演报「坐下」那一下着地。
    static func at(_ u: Double) -> Double { let u = min(1, max(0, u)); return height * (1 - u * u) }
}

/// 整场的时间账（秒）。快慢由各个零件自己管，这里只把固定的几段记下来，对账和交接用。
enum SRRunLedger {
    /// 从故事里飞过来、飞回字后面、整屏退下、开局按下「出发」以后跳那一下。
    static let flyIn = 0.6, flyBack = 0.42, fade = 0.46, farewell = 0.26

    /// 从点开到能扔。
    static func untilReady(_ kind: DGRollKind, fromStory: Bool) -> Double {
        let sit: Double = kind == .end ? 0.42 : 0
        let settle: Double = switch kind { case .first: 0.78; case .mid: 0.09; case .end: 0.14 }
        return fromStory ? sit + flyIn + settle : settle
    }
    /// 从骰子落定到能往下走：算加成，再比出高下。
    static func untilVerdict(receipt: DGReceipt, bonuses: [DGBonus], need: Int, kind: DGRollKind, reduced: Bool) -> Double {
        let line = SRDuelTimeline.make(receipt: receipt, bonuses: bonuses, need: need, kind: kind, reduced: reduced)
        let tier = SRWinTier.of(receipt: receipt, need: need)
        // 最后那颗加成刚刚越过门槛，输赢那一层会走快一点，算法和它一样。
        let leaped = receipt.passed && tier != .lucky && tier != .crit && receipt.natural < need && receipt.total > receipt.natural
        let plan = SRWinPlan.make(tier: tier, kind: kind, total: receipt.total, need: need, elapsed: line.handoffAt, canReroll: receipt.canReroll && !receipt.rerolled, reduced: reduced, leaped: leaped)
        return line.handoffAt + plan.duration
    }
    /// 从结果交出去到这一场全收干净。故事那页同时立起来，要 SRGroundFold.riseDuration。
    static func untilGone(_ kind: DGRollKind) -> Double { kind == .first ? farewell + fade : fade }
}

/// 给输赢那一层的话：还能不能重掷，只有没掷过第二次才算。
extension SRDuelVerdictInput {
    var asksAgain: Bool { receipt.canReroll && !receipt.rerolled }
}
