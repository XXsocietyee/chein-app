import Foundation

/// 小游戏的场地：把网页里「屏幕第几成高」「离镜头多远」这些算法写在一处。镜头就是大家共用的 DGCamera。
public struct SRPetModeBoard: Equatable, Sendable {
    public let camera: DGCamera
    public init(camera: DGCamera) { self.camera = camera }
    func far(_ ratio: Double) -> Double { camera.distance(atScreenY: camera.line(ratio)) }
    /// 那么远的地方，屏幕半边有几个单位宽。
    func half(_ d: Double) -> Double { camera.width * d / camera.focal / 2 }
    func across(_ screenX: Double, _ d: Double) -> Double { (screenX - camera.width / 2) * d / camera.focal }
    func at(_ d: Double, _ x: Double, _ y: Double) -> (x: Double, y: Double, scale: Double) { camera.project(DGGround(distance: d, x: x), height: y) }
    /// 靠左边站，整只都在屏幕里。
    func side(_ d: Double, tall: Double) -> DGGround { DGGround(distance: d, x: -(half(d) - tall * 0.5)) }
}

/// 台上的一件东西。spot 是脚下，height 离地多高；scale 1 是网页里原来的大小。
public struct SRPetModeItem: Equatable, Sendable {
    public enum Art: Equatable, Sendable {
        case thing(SRPetModeThing), part(SRPetModePart), paper(SRPetModePaper, mark: Int), tag(String), drop
        /// 会亮的圆垫子；一短一长的点划；立着的一个大字；骰子；它的影子；拍下来的一张；转圈的表盘。
        case pad(Double), dash(Bool), word(String), die(face: Int, sides: Int), ghost(tall: Double), photo(clip: DGPetClip, frame: Int, good: Bool), clock(angle: Double, tolerance: Double, radius: Double)
        case ball, cookie, puff
    }
    public var art: Art, spot: DGGround, height: Double, scale: Double, angle: Double, alpha: Double
    /// 能转的那块转了多少；亮不亮 0…1；挡不挡在宠物前面。
    public var spin: Double, glow: Double, isFront: Bool
    public init(_ art: Art, _ spot: DGGround, height: Double = 0, scale: Double = 1, angle: Double = 0, alpha: Double = 1, spin: Double = 0, glow: Double = 0, isFront: Bool = false) {
        self.art = art; self.spot = spot; self.height = height; self.scale = scale; self.angle = angle; self.alpha = alpha
        self.spin = spin; self.glow = glow; self.isFront = isFront
    }
}

/// 玩到哪了：几颗点（rival 是它那边的）、一条越来越满的线。
public enum SRPetModeMeter: Equatable, Sendable { case none, pips(Int, of: Int, rival: Int?), bar(Double) }
public enum SRPetModeButton: Equatable, Sendable { case tap(String), hold(String) }
/// 手该怎么动，画在东西旁边；碰一下就没了。
public struct SRPetModeCue: Equatable, Sendable {
    public enum Kind: String, Sendable { case turn, tap, up, side }
    public var kind: Kind, spot: DGGround, height: Double
}

/// 小游戏让外面做的事。
public enum SRPetModeSignal: Equatable, Sendable {
    case clip(DGPetClip, Double?), hold(DGPetClip, Int), hop(Double), squash(Double), lean(Double)
    case walk(DGGround, Double), put(DGGround), say(SRPetModeTopic), feel(DGFeel), flash
    /// 只给旁白听的。
    case speak(String)
    case end(Bool)
}

/// 每个小游戏都要的几样：随机数、几秒以后做什么、要外面做的事。
public struct SRPetModeBase: Equatable, Sendable {
    public let board: SRPetModeBoard, level: Int
    public private(set) var time = 0.0, isOver = false
    var signals: [SRPetModeSignal] = [], pet: DGGround
    private var random: SRPetModeRandom, plans: [Plan] = []
    private struct Plan: Equatable, Sendable { var at: Double, what: Int }

    init(board: SRPetModeBoard, level: Int, seed: UInt64) {
        self.board = board; self.level = min(2, max(0, level)); random = SRPetModeRandom(seed); pet = DGGround(distance: 15, x: 0)
    }
    /// 0…1，不到 1。
    mutating func roll() -> Double { random.roll() }
    mutating func pick(_ n: Int) -> Int { min(n - 1, Int(roll() * Double(n))) }
    mutating func later(_ seconds: Double, _ what: Int) { plans.append(Plan(at: time + seconds, what: what)) }
    mutating func send(_ s: SRPetModeSignal...) { if !isOver { signals += s } }
    mutating func end(_ win: Bool) { guard !isOver else { return }; signals.append(.end(win)); isOver = true; plans = [] }
    /// 到点的事，按先后。
    mutating func advance(_ dt: Double) -> [Int] {
        guard !isOver else { return [] }
        time += dt
        let now = time, due = plans.filter { $0.at <= now }.sorted { $0.at < $1.at }
        plans.removeAll { $0.at <= now }
        return due.map(\.what)
    }
    public mutating func drain() -> [SRPetModeSignal] { defer { signals = [] }; return signals }
}

/// 可以比较的随机数。DGRandom 自己不能比，记下抽过几次就行。
struct SRPetModeRandom: Equatable, Sendable {
    private var source: DGRandom
    private let seed: UInt64
    private var drawn = 0
    init(_ seed: UInt64) { self.seed = seed; source = DGRandom(seed: seed) }
    mutating func roll() -> Double { drawn += 1; return Double(source.next() >> 11) / 9_007_199_254_740_992 }
    static func == (a: Self, b: Self) -> Bool { a.seed == b.seed && a.drawn == b.drawn }
}

/// 一局小游戏。时间、手指、宠物现在站在哪都从外面进来；赢没赢从 signals 里的 end 出去。
public protocol SRPetModeRound: Sendable {
    var base: SRPetModeBase { get set }
    /// 宠物多高、一开始站哪。
    var tall: Double { get }
    var start: DGGround { get }
    /// 这一站的东西摆在哪；nil 是这一局用不着它。
    var prop: SRPetModeItem? { get }
    var items: [SRPetModeItem] { get }
    var meter: SRPetModeMeter { get }
    var button: SRPetModeButton? { get }
    var cue: SRPetModeCue? { get }
    /// 宠物由这一局直接摆，不自己走：站哪、离地多高。
    var ride: (spot: DGGround, height: Double)? { get }
    /// 宠物藏在东西后面、镜头一直往前走了多远、要不要取景框。
    var hidesPet: Bool { get }
    var advanced: Double { get }
    var hasFinder: Bool { get }

    mutating func begin()
    mutating func step(_ dt: Double)
    mutating func down(_ x: Double, _ y: Double)
    mutating func move(_ x: Double, _ y: Double)
    mutating func up(_ x: Double, _ y: Double)
    mutating func press()
    mutating func hold(_ on: Bool)
    /// 旁白用：不看屏幕、不拖、不卡时间，点一下往前走一步。
    mutating func assist()
}
public extension SRPetModeRound {
    var prop: SRPetModeItem? { nil }
    var items: [SRPetModeItem] { [] }
    var button: SRPetModeButton? { nil }
    var cue: SRPetModeCue? { nil }
    var ride: (spot: DGGround, height: Double)? { nil }
    var hidesPet: Bool { false }
    var advanced: Double { 0 }
    var hasFinder: Bool { false }
    mutating func down(_ x: Double, _ y: Double) {}
    mutating func move(_ x: Double, _ y: Double) {}
    mutating func up(_ x: Double, _ y: Double) {}
    mutating func press() {}
    mutating func hold(_ on: Bool) {}
}

public enum SRPetModeRounds {
    /// 照这一站的配置开一局。没配、不认识、动手模块，都是 nil。
    public static func make(_ stop: SRPetModeStop, camera: DGCamera, level: Int, seed: UInt64) -> (any SRPetModeRound)? {
        guard let game = stop.leg.playable, !game.isKit else { return nil }
        let base = SRPetModeBase(board: SRPetModeBoard(camera: camera), level: level, seed: seed)
        let prop = SRPetModeProp(stop)
        switch game {
        case .turn: return SRPetModeTurn(base: base, prop: prop)
        case .code: return SRPetModeCode(base: base, prop: prop)
        case .strike: return SRPetModeStrike(base: base, prop: prop)
        case .catch: return SRPetModeCatch(base: base, prop: prop, count: stop.count, item: stop.item, carry: stop.carry)
        case .hide: return SRPetModeHide(base: base, cover: stop.cover ?? .column)
        case .pose: return SRPetModePose(base: base, prop: prop)
        case .fit: return SRPetModeFit(base: base, prop: prop)
        case .toss: return SRPetModeToss(base: base, prop: prop, count: stop.count, item: stop.item, carry: stop.carry)
        case .hop: return SRPetModeHop(base: base, prop: prop)
        case .light: return SRPetModeLight(base: base)
        case .dice: return SRPetModeDice(base: base)
        case .watch: return SRPetModeWatch(base: base)
        case .d20: return SRPetModeD20(base: base, prop: prop, need: stop.need)
        case .unpack, .trim, .overlay, .dial, .join: return nil
        }
    }
}

/// 这一站立着的东西：画什么、多大、转的那块在哪。作者自己起名的画成一块吊牌。
struct SRPetModeProp: Equatable, Sendable {
    var art: SRPetModeItem.Art, size: SRPetModeThing.Size
    init(_ stop: SRPetModeStop) {
        if let thing = stop.thing { art = .thing(thing); size = thing.size } else { art = .tag(stop.leg.object ?? stop.partName ?? "?"); size = SRPetModeThing.Size(6.4, 9.6) }
    }
    func item(_ d: Double, _ x: Double = 0, _ s: Double = 1, spin: Double = 0, glow: Double = 0) -> SRPetModeItem {
        SRPetModeItem(art, DGGround(distance: d, x: x), scale: size.scale * s, spin: spin, glow: glow)
    }
}
