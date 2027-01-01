import Foundation

/// 玩家做了一件要问服务器的事。组件只发 Act，自己不联网。
public enum RunAct: Equatable, Sendable {
    case start(pet: Pet)
    case points(RunStats)
    case roll(RollSpot)
    case reroll(RollSpot, seq: Int? = nil)
    case nudge(RollSpot, seq: Int, rerolls: Int?)
    case accept(RollSpot, rerolls: Int? = nil)
    /// what: "hp" | "sta" | "all"；seq 见合同第 1 节。
    case heal(what: String, seq: Int, ball: Int? = nil)
    case deed(stop: Int)
    case takePart(stop: Int, part: String)
    case side(seq: Int, payload: JSONValue)
    /// 逐项判题：连线一对、分类一轮、排序和选字整份。payload 见合同第 9 节；支线的题 stop=0。
    case check(stop: Int, seq: Int, payload: JSONValue)
    /// 用 1 点幸运换这一站下一条提示，seq 传 `swaps`。支线 stop=0：点了就给，不扣东西，seq 传 `side.hints.count`。
    case hint(stop: Int, seq: Int)
    /// asked：问话送的那件；不写就是答对送的那件。
    case item(stop: Int, ItemDo, asked: Bool = false, from: String? = nil)
    /// 宠物模式里问了第几句，从 0 数。带着东西就给，一站只给一次。
    case ask(stop: Int, i: Int)

    public enum ItemDo: String, Sendable { case use, drop, take }
}

/// 谁来回答 Act：真的服务器、或者预览和测试用的假服务器（SRSamples）。
/// 点数、输赢、结局只认它的回应。同一个 Act 重发，结果一样。
public protocol RunService: Sendable {
    func state() async throws -> RunSnapshot
    func send(_ act: RunAct) async throws -> RunSnapshot
}

public enum RunFailure: Error, Equatable, Sendable {
    /// 断网、超时。玩家可以再来一次，不会算两遍。
    case offline
    /// 服务器拒绝：合同第 5 节的 errorCode，和给玩家看的那句话。
    case refused(code: String, message: String)
    /// 回应看不懂：不是合同里的样子。
    case unreadable

    public var code: String? { if case .refused(let code, _) = self { code } else { nil } }
}

/// 每一块界面的一生：演完了叫 done；要问服务器叫 act；要震动叫 feel。
public enum PartEvent: Equatable, Sendable {
    case done
    case act(RunAct)
    case feel(FeelCue)
    case pet(PetCue)
}

/// 震动的名字。一张表（Feel/）管每个名字怎么震；其他组只发名字。
public enum FeelCue: String, CaseIterable, Sendable {
    case tap, pick, drop, snap, grab, tick
    case right, wrong, loseHeart, lastHeart, gainHeart, gainLuck
    case dieKnock, dieLand, dieLucky, dieCrit, dieEdge, dieMiss, luckBurn
    case ballBump, ballHit, ballDone, side, card
}

/// 宠物的动作。名字和素材里的序列图一一对应，五个宠物一样。
public enum PetAct: String, CaseIterable, Sendable {
    case idle, walk, walkb, walkf, walkq, walkr, walks, cheer, sad, poke, sniff, sleep, talk
}

/// 别的组想让宠物做什么。
public enum PetCue: Equatable, Sendable {
    case act(PetAct, seconds: Double)
    /// 句子必须是写好的，`{pet}` 由宠物那边换成名字。
    case say(String, seconds: Double)
    case hop(Double)
    case enter, leave
    /// 做题时：对（第一次就对？）、错（还剩几颗心、第几次错）。
    case right(first: Bool)
    case wrong(hpLeft: Int, times: Int)
    /// 掷骰时它是对手：玩家赢它难过，玩家输它高兴。
    case duel(playerWon: Bool, crit: Bool)
}

/// 一道题的样子。玩家随时知道现在该做什么：示范 → 做 → 可以交 → 等结果 → 对／错。
public enum QuestionPhase: Equatable, Sendable {
    /// 东西自己先动一下，示范怎么玩。五秒没动再来一次。
    case demo
    case playing
    case ready
    case sending
    case right(first: Bool)
    case wrong(times: Int)
    /// 断网：答案还在，可以再交，不重复算。
    case offline
}
