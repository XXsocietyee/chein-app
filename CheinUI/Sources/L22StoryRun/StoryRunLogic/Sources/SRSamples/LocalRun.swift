import Foundation
import SRCore

/// 假服务器：合同 rules.js 的 Swift 版。预览和测试靠它从开局走到结尾，正式流程不用它。
public struct LocalRun: Sendable {
    public struct Config: Sendable {
        public var startNeed = 11, midNeed = 16, endNeed = 22, afterStop = 3, stops = 8
        public var healHp = 2, healSta = 3
        public var hasClue = true, hasSide = true, hasSideQuestion = true
        /// nil = 每一站
        public var staStops: [Int]?, luckStops: [Int]?
        public var safeStops: [Int] = []
        public init() {}
    }

    /// 有对错的题：只有它们答错扣生命、一次答对给幸运。
    static let graded: Set = ["choice", "image", "spell", "order", "match", "sorting", "estimate"]

    public private(set) var run: RunState
    public let config: Config
    private var done: [Int] = []
    private var points: RunStats?

    public init(_ config: Config = .init()) {
        self.config = config
        run = Samples.run("还没掷开局")
        run.need.start = config.startNeed; run.need.mid = config.midNeed; run.need.end = config.endNeed
        run.healTo.hp = config.healHp; run.healTo.sta = config.healSta
        run.place.afterStop = config.afterStop
    }

    /// 重复的请求不叫 dice，也不改任何东西。
    public mutating func step(_ act: RunAct, dice: () -> Int) throws {
        let before = run
        switch act {
        case .start(let pet): start(pet, dice)
        case .points(let s): try deal(s)
        case .roll(let at): try roll(at, dice)
        case .reroll(let at): try reroll(at, dice)
        case .accept(let at): try check(at); guard let d = run.die(at) else { throw refuse("DR_ORDER") }; if !d.final { settle(at) }
        case .heal(let what, let seq): try heal(what, seq)
        case .deed(let stop): try deed(stop, hint: false)
        case .side(let seq, _): try side(seq, right: true, graded: false)
        }
        refresh(from: before)
    }

    /// 答错一次。
    public mutating func wrong(stop: Int, kind: String) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        if Self.graded.contains(kind), !config.safeStops.contains(stop) { run.stat!.hp = max(0, run.stat!.hp - 1) }
        refresh(from: before)
    }

    /// 走完一站。clean = 一次答对。
    public mutating func arrive(stop: Int, kind: String, clean: Bool, skip: Bool = false) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard !done.contains(stop) else { return }
        done.append(stop)
        if !skip {
            if config.staStops?.contains(stop) ?? true { run.stat!.sta = max(0, run.stat!.sta - 1) }
            if clean, Self.graded.contains(kind), config.luckStops?.contains(stop) ?? true { addLuck() }
        }
        refresh(from: before)
    }

    /// 小游戏赢了。hint：这一站的题还有没看过的提示（真服务器自己查）。
    public mutating func deed(stop: Int, hint: Bool) throws {
        let before = run
        try deed(stop, hint: hint)
        refresh(from: before)
    }

    /// 交支线那道题。
    public mutating func side(seq: Int, right: Bool, kind: String) throws {
        let before = run
        try side(seq, right: right, graded: Self.graded.contains(kind))
        refresh(from: before)
    }

    // MARK: 每一步

    private mutating func start(_ pet: Pet, _ dice: () -> Int) {
        guard run.start == nil else { return }
        let n = dice(), base = RunRules.base(n)
        run.start = DieResult(kind: .start, n: n, need: config.startNeed, total: n, ok: n == 20 || n >= config.startNeed, crit: n == 20, extra: base - n, base: base)
        run.pet = pet
        run.sessionId = "9000001"
    }

    private mutating func deal(_ s: RunStats) throws {
        guard let start = run.start else { throw refuse("DR_ORDER") }
        guard points == nil else { return }
        guard RunRules.pointsOk(s, total: start.base!) else { throw refuse("DR_POINTS") }
        points = s; run.stat = s
    }

    private mutating func roll(_ at: RollSpot, _ dice: () -> Int) throws {
        try check(at)
        guard run.die(at) == nil else { return }
        if points != nil, !run.zero.isEmpty { throw refuse("DR_ZERO") }
        guard run.rollable == at else { throw refuse("DR_ORDER") }
        var d = cast(at, dice())
        d.rerolled = false
        d.canReroll = !d.ok && run.stat!.luck > 0
        d.final = false
        put(d, at)
        if !d.canReroll { settle(at) }
    }

    private mutating func reroll(_ at: RollSpot, _ dice: () -> Int) throws {
        try check(at)
        guard let old = run.die(at) else { throw refuse("DR_ORDER") }
        guard old.rerolled != true else { return }
        guard !old.final else { throw refuse(old.ok || old.luck! > 0 ? "DR_SETTLED" : "DR_NO_LUCK") }
        run.stat!.luck = 0
        var d = cast(at, dice())
        d.rerolled = true
        d.first = .init(n: old.n, total: old.total, luck: old.luck!)
        put(d, at)
        settle(at)
    }

    private mutating func heal(_ what: String, _ seq: Int) throws {
        guard ["hp", "sta", "all"].contains(what) else { throw refuse("DR_BAD_REQUEST") }
        guard points != nil else { throw refuse("DR_ORDER") }
        let now = what == "hp" ? run.heals.hp : what == "sta" ? run.heals.sta : run.heals.hp + run.heals.sta
        guard seq >= now else { return }
        guard seq == now else { throw refuse("DR_BAD_REQUEST") }
        let need = run.zero.filter { what == "all" || what == $0.rawValue }
        guard !need.isEmpty else { throw refuse("DR_ORDER") }
        for kind in need {
            run.stat![kind] = min(5, max(1, kind == .hp ? config.healHp : config.healSta))
            if kind == .hp { run.heals.hp += 1 } else { run.heals.sta += 1 }
        }
    }

    private mutating func deed(_ stop: Int, hint: Bool) throws {
        guard points != nil else { throw refuse("DR_ORDER") }
        guard 1...config.stops ~= stop else { throw refuse("DR_BAD_REQUEST") }
        guard stop <= done.count + 1 else { throw refuse("DR_ORDER") }
        guard !run.deeds.contains(stop) else { return }
        run.deeds = (run.deeds + [stop]).sorted()
        if hint, !done.contains(stop) { run.gifts.append(RunGift(stop: stop, k: .hint, n: 1)) }
        else { run.gifts.append(RunGift(stop: stop, k: .luck, n: addLuck())) }
    }

    private mutating func side(_ seq: Int, right: Bool, graded: Bool) throws {
        guard let side = run.side else { throw refuse("DR_ORDER") }
        guard !side.done, seq >= side.tries else { return }
        guard seq == side.tries else { throw refuse("DR_BAD_REQUEST") }
        run.side!.tries += 1
        if right {
            let sample = Samples.run("支线做完").side!
            run.side!.done = true; run.side!.reply = sample.reply; run.side!.gift = sample.gift
            if side.tries == 0, graded { addLuck() }
        } else if graded { run.stat!.hp = max(0, run.stat!.hp - 1) }
    }

    // MARK: 公用

    @discardableResult private mutating func addLuck() -> Int {
        let old = run.stat!.luck
        run.stat!.luck = min(RunRules.caps.luck, old + 1)
        return run.stat!.luck - old
    }

    private func cast(_ at: RollSpot, _ n: Int) -> DieResult {
        let bonus = RunRules.bonus(at, in: run), luck = run.stat!.luck, need = at == .mid ? config.midNeed : config.endNeed
        let v = RunRules.judge(n: n, need: need, plus: bonus.reduce(0) { $0 + $1.n }, luck: luck)
        return DieResult(kind: at, n: n, need: need, total: v.total, ok: v.ok, crit: v.crit, lucky: v.lucky, luck: luck, bonus: bonus)
    }

    private mutating func put(_ d: DieResult, _ at: RollSpot) { if at == .mid { run.mid = d } else { run.end = d } }

    private mutating func settle(_ at: RollSpot) {
        guard var d = run.die(at) else { return }
        d.final = true; d.canReroll = false
        put(d, at)
        if at == .mid, d.ok, config.hasSide {
            var side = Samples.run("支线做完").side!
            side.tries = 0; side.done = !config.hasSideQuestion; side.reply = nil
            if config.hasSideQuestion { side.gift = nil } else { side.question = nil }
            run.side = side
        }
        if at == .end { run.ending = Samples.run(d.ok ? "圆满" : "遗憾").ending; run.card = Samples.run("圆满").card }
    }

    private func check(_ at: RollSpot) throws { if at == .start { throw refuse("DR_BAD_REQUEST") } }

    private var hasMid: Bool { config.hasSide || config.hasClue && run.start.map { !$0.ok } ?? false }

    /// 步子走完，把跟着变的几样算出来。
    private mutating func refresh(from before: RunState) {
        run.zero = run.stat.map { s in [StatKind.hp, .sta].filter { s[$0] == 0 } } ?? []
        let asking = [run.mid, run.end].contains { $0.map { !$0.final } ?? false }
        run.phase = run.start == nil ? .start : points == nil ? .points : asking ? .ask : run.end != nil ? .done : .play
        run.canRoll = ""
        if run.phase == .play, run.zero.isEmpty {
            if run.mid == nil, hasMid, done.contains(config.afterStop) { run.canRoll = "mid" }
            else if done.count == config.stops, run.mid != nil || !hasMid { run.canRoll = "end" }
        }
        run.suggest = run.phase == .points ? RunRules.suggest(run.start!.base!) : nil
        run.clue = config.hasClue && (run.start?.ok == true || run.mid.map { $0.ok && $0.final } == true) ? Samples.run("走故事").clue : nil
        run.miss = run.mid.map { !$0.ok && $0.final } == true ? Samples.run("没有幸运，没过就定了").miss : nil
        if run != before { run.stateVersion += 1 }
    }

    private func refuse(_ code: String) -> RunFailure { .refused(code: code, message: "") }
}

/// 把 LocalRun 包成 `RunService`：可以指定点数，可以让下一次断网、超时、撞上同时改。
public actor LocalRunServer: RunService {
    public enum Trouble: Sendable {
        /// 没送到
        case dropped
        /// 送到了、算了，回应丢在路上
        case lost
        case conflict
    }
    private var local: LocalRun
    private var dice: [Int]
    private var trouble: [Trouble] = []
    public private(set) var requests = 0

    /// dice 用完以后随机掷。
    public init(_ config: LocalRun.Config = .init(), dice: [Int] = []) { local = LocalRun(config); self.dice = dice }

    public func fail(_ next: Trouble...) { trouble += next }
    public func change(_ body: @Sendable (inout LocalRun) throws -> Void) rethrows { try body(&local) }

    public func state() throws -> RunSnapshot {
        requests += 1
        if !trouble.isEmpty { trouble.removeFirst(); throw RunFailure.offline }
        return .on(local.run)
    }

    public func send(_ act: RunAct) throws -> RunSnapshot {
        requests += 1
        let bad = trouble.isEmpty ? nil : trouble.removeFirst()
        if bad == .dropped { throw RunFailure.offline }
        if bad == .conflict { throw RunFailure.refused(code: "DR_CONFLICT", message: "同时改了") }
        var next = local, left = dice
        try next.step(act) { left.isEmpty ? .random(in: 1...20) : left.removeFirst() }
        local = next; dice = left
        if bad == .lost { throw RunFailure.offline }
        return .on(local.run)
    }
}
