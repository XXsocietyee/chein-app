import Foundation

// 掷骰、阿蓬、恢复球、反馈这四块之间的口子。只有组长改这个文件。
// Core/ 和 Skins/ 定稿以后，DG 开头的类型换成那边的，名字对照只写在这里一处。

/// 四套主题。原始值和网页的 data-look 一样。
public enum DGLook: String, CaseIterable, Codable, Sendable { case stardust, paper, survival, cyber }

/// 五种配色。
public enum DGPalette: String, CaseIterable, Codable, Sendable { case standard = "default", red, yellow, blue, white }

/// 哪一场：开局（门槛 11）、路上（16）、结尾（22）。门槛以服务器给的为准。
public enum DGRollKind: String, CaseIterable, Codable, Sendable { case first, mid, end }

/// 生命、体力、幸运。
public enum DGStat: String, CaseIterable, Codable, Sendable {
    case hp, stamina, luck
    public var cap: Int { self == .stamina ? 10 : 5 }
    /// 分点时至少要给几点。生命、体力不能是 0，不然一开局就进恢复球白拿。
    public var floor: Int { self == .luck ? 0 : 1 }
}

/// 服务器给的三个数，手机只读。
public struct DGStats: Equatable, Codable, Sendable {
    public var hp: Int, stamina: Int, luck: Int
    public init(hp: Int, stamina: Int, luck: Int) { self.hp = hp; self.stamina = stamina; self.luck = luck }
    public subscript(stat: DGStat) -> Int {
        switch stat { case .hp: hp; case .stamina: stamina; case .luck: luck }
    }
}

/// 一颗飞进骰子的加成。hp：一颗心；deed：做成的一件事；clue：开局赢来的线索；side：支线的礼物。
public struct DGBonus: Equatable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable { case hp, deed, clue, side }
    public var id: Int, kind: Kind, value: Int, spoken: String, art: String?
    public init(id: Int, kind: Kind, value: Int, spoken: String, art: String? = nil) {
        self.id = id; self.kind = kind; self.value = value; self.spoken = spoken; self.art = art
    }
}

/// 重掷以前那一次。luck 是当时手里几颗幸运，也就是烧掉了几颗。
public struct DGFirstRoll: Equatable, Codable, Sendable {
    public var natural: Int, total: Int, luck: Int
    public init(natural: Int, total: Int, luck: Int) { self.natural = natural; self.total = total; self.luck = luck }
}

/// 服务器的一张回执（合同里的「一颗骰子」）。点数和输赢都由它说了算，画面只负责演到这个数。
/// base、extra 只有开局有：一共可以分几点、宠物补了几点。canReroll 为真才问要不要重掷；settled 就是合同的 final。
public struct DGReceipt: Equatable, Codable, Sendable {
    public var natural: Int, total: Int, passed: Bool, lucky: Bool, critical: Bool, rerolled: Bool
    public var canReroll: Bool, settled: Bool, base: Int, extra: Int, after: DGStats
    /// nil 是只支持一次重掷的旧回执。0 是新规则的第一掷。
    public var rerolls: Int?
    public var nudges: Int?
    public var canNudge: Bool?
    public var awaitsDecision: Bool {
        !settled && !passed && (rerolls != nil || canReroll && !rerolled)
    }
    public var offersPoint: Bool { awaitsDecision && canNudge == true && after.luck > 0 }
    public var needsBall: Bool { awaitsDecision && rerolls != nil && !canReroll }
    public var previous: DGFirstRoll?
    /// 开局赢来的线索。掷完服务器才给，所以跟着回执来：空字是这个主题没有线索，nil 是没说（照进场时给的那句）。
    public var clue: String?
    public init(natural: Int, total: Int, passed: Bool, lucky: Bool, critical: Bool, rerolled: Bool, after: DGStats,
                canReroll: Bool = false, settled: Bool = true, base: Int = 0, extra: Int = 0, previous: DGFirstRoll? = nil, clue: String? = nil) {
        self.natural = natural; self.total = total; self.passed = passed; self.lucky = lucky
        self.critical = critical; self.rerolled = rerolled; self.after = after
        self.canReroll = canReroll; self.settled = settled; self.base = base; self.extra = extra; self.previous = previous; self.clue = clue
    }
}

/// 五个宠物。一局开始时定下是谁，中途在外面换了，下一局才生效。认不出的一律当阿蓬。
/// 五个的动作表、每格大小、脚底位置一致。图在 assets/story-run/pet/<原始值>/<动作>。
public enum DGPet: String, CaseIterable, Codable, Sendable {
    case peng, douya, gudu, mashu, mian
    public init(server value: String?) { self = value.flatMap(DGPet.init(rawValue:)) ?? .peng }
    public var name: String {
        switch self { case .peng: "阿蓬"; case .douya: "豆芽"; case .gudu: "咕嘟"; case .mashu: "麻薯"; case .mian: "绵绵" }
    }
    /// 台词里写 {pet}，用的时候换成名字。
    public func fill(_ line: String) -> String { line.replacingOccurrences(of: "{pet}", with: name) }
}

/// 现在该做什么，靠东西自己先动一下来说：一进来示范一次，五秒没动再示范一次；手一碰就停。
public struct DGNudge: Equatable, Sendable {
    public static let wait = 5.0
    private var since: Double?
    public init() {}
    /// 每次刷新叫一次；返回 true 就该放一遍示范。now 是外面传进来的秒数。
    public mutating func tick(now: Double, busy: Bool) -> Bool {
        if busy { since = now; return false }
        if let last = since, now - last < Self.wait { return false }
        since = now
        return true
    }
    /// 换了一步：新的一步从头示范。
    public mutating func reset() { since = nil }
}

/// 宠物的动作，名字和网页的序列图一样。walk 系：f 朝人，r 朝右，s 侧，b 背，q 回头。
public enum DGPetClip: String, CaseIterable, Codable, Sendable {
    case idle, walk, sniff, cheer, sad, sleep, talk, poke, walkf, walkr, walks, walkb, walkq
}

/// 震动的名字。谁要震就报名字，震多重由 Feel/ 那一张表定。
public enum DGFeel: String, CaseIterable, Codable, Sendable {
    case tap, dieGrab, dieShake, dieThrow, dieBounce, dieSettle, bonusIn, bonusLeap
    case win, winLucky, crit, lose, luckBurn, heartLost, lastHeart, gain, answerRight, answerWrong
    case petHop, healKick, healHit, healFull, healDone
}

/// 收震动的一头。strength 0…1，只对力度会变的几种有用（例如骰子每磕一下）。
@MainActor public protocol DGFeelSink: AnyObject { func feel(_ name: DGFeel, strength: Double) }

/// 站的地方为原点：x 向右，y 向上，z 朝着玩家（越小越远）。单位和网页一样。
public struct DGVec3: Equatable, Codable, Sendable {
    public var x: Double, y: Double, z: Double
    public init(_ x: Double, _ y: Double, _ z: Double) { self.x = x; self.y = y; self.z = z }
}

/// 地面上的一处：distance 离镜头多远（越大越远），x 向右。
public struct DGGround: Equatable, Codable, Sendable {
    public var distance: Double, x: Double
    public init(distance: Double, x: Double) { self.distance = distance; self.x = x }
}

/// 掷骰这一场的镜头。骰子、阿蓬、地面、输赢的光都用它，不各写一份。屏幕坐标单位是点，y 向下。
/// push：往前压（正）或往后退（负）多少；pan：横着挪多少。
public struct DGCamera: Equatable, Sendable {
    public static let eye = 9.6
    public var width: Double, height: Double, push = 0.0, pan = 0.0
    public init(width: Double, height: Double) { self.width = width; self.height = height }

    public var focal: Double { 603 * max(0.72, height / 844) }
    /// 屏幕上第几成高：0 是场地顶，1 是场地底。
    public func line(_ ratio: Double) -> Double { 200 + (height - 350) * ratio }
    public var horizon: Double { line(0.1) }
    /// 屏幕上这一行落在地上，离镜头多远（没有推拉的时候）。
    public func distance(atScreenY y: Double) -> Double { Self.eye * focal / max(8, y - horizon) }
    /// 这么远的地方，一个单位有几个点。
    public func scale(at distance: Double) -> Double { focal / max(0.5, distance - push) }
    public func project(_ spot: DGGround, height y: Double = 0) -> (x: Double, y: Double, scale: Double) {
        let k = scale(at: spot.distance)
        return (width / 2 + (spot.x - pan) * k, horizon + (Self.eye - y) * k, k)
    }
}

/// 骰子那一颗的口子。Die/ 实现，Duel/ 和 Win/ 只通过它用骰子。
@MainActor public protocol DGDieHandle: AnyObject {
    /// 骰子中心现在在屏幕上哪里、多大。
    var onScreen: (x: Double, y: Double, radius: Double) { get }
    func grab()
    /// 手指在屏幕上的位置。
    func carry(to x: Double, _ y: Double)
    /// 甩出去，点数还不知道：先滚着。速度单位：点/毫秒。
    func toss(velocityX: Double, velocityY: Double)
    /// 服务器的点数到了：朝它减速落定。tense 0…1，越大最后翻得越慢。
    func settle(on face: Int, tense: Double) async
    /// 太久没回来：停回手里，可以再扔。
    func returnToHand() async
    /// 点一下快进到落定。
    func skip()
    /// 把一面转过来朝着玩家：1…4 是那一面，5 是五瓣围成的那朵，0 是 20。
    func turn(toLuck count: Int, duration: Double) async
    /// 有几颗幸运，最小的几面就变暖；burn 是一次烧光。
    func setLuck(_ count: Int, duration: Double, burn: Bool)
    /// 朝玩家那一面写的字；nil 是还原成点数。
    func setFace(_ text: String?)
    /// 肚子里的光 0…1。
    func setHeat(_ value: Double)
    func light(_ outcome: DGDieLight)
    func reset()
}

public enum DGDieLight: String, CaseIterable, Sendable { case none, passed, failed, critical, lucky }

/// 宠物的口子。Pet/Body/ 实现，Duel/、Win/、Heal/、Pet/Mode/ 用它。
@MainActor public protocol DGPetHandle: AnyObject {
    var pet: DGPet { get }
    var spot: DGGround { get }
    /// 头顶在屏幕上哪里，气泡跟着它。
    var headOnScreen: (x: Double, y: Double) { get }
    /// 换动作；duration 到了自己回到 idle，nil 是一直做。
    func play(_ clip: DGPetClip, duration: Double?)
    /// 停在某一帧。
    func hold(_ clip: DGPetClip, frame: Int)
    func walk(to spot: DGGround, speed: Double)
    func hop(_ height: Double)
    /// 正数拉高，负数压扁。
    func squash(_ amount: Double)
    func lean(_ amount: Double)
    /// 说一句写好的话；text 是 nil 就收起来。duration 是 nil 就一直留着，直到换一句。
    func say(_ text: String?, duration: Double?)
}

/// 可以重复的随机数：同一个种子，每台机器滚出来一样，测试才有意义。
public struct DGRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
