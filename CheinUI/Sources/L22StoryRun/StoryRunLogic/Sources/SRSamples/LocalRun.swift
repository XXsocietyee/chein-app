import Foundation
import SRCore

/// 假服务器：合同 rules.js 的 Swift 版。预览和测试靠它从开局走到结尾，正式流程不用它。
public struct LocalRun: Sendable {
    public struct Config: Sendable {
        public var startNeed = 11, midNeed = 16, endNeed = 22, afterStop = 3, stops = 8
        public var healHp = 2, healSta = 3
        public var hasClue = true, hasSide = true, hasSideQuestion = true
        /// nil = 每一站
        public var staStops: [Int]?, luckStops: [Int]?, itemStops: [Int]?
        public var safeStops: [Int] = []
        public init() {}
    }

    /// 逐项判题的答案。真服务器从冻住的题里拿，手机永远没有。
    public enum Key: Sendable {
        case match([[String]])
        case sorting(cats: [String], placement: [String: String])
        case order([String])
        case spell(String)
    }

    /// 有对错的题：只有它们答错扣生命、一次答对给幸运。
    static let graded: Set = ["choice", "image", "spell", "order", "match", "sorting", "estimate"]
    static let bag = 6, logSize = 12
    /// 第几站送哪一件，按这个顺序轮。
    static let goods: [(id: String, name: String, stat: StatKind?, d: Int)] = [
        ("cake", "桂花糕", .sta, 2), ("charm", "护身符", .luck, 1), ("ticket", "旧车票", nil, 0), ("plaster", "创可贴", .hp, 1), ("tea", "凉茶", .sta, 3),
    ]
    static let messages = [
        "DR_BAD_REQUEST": "参数不对", "DR_POINTS": "点数加起来不对", "DR_ORDER": "还没到这一步", "DR_ZERO": "先恢复一下", "DR_NO_LUCK": "没有幸运可以烧了",
        "DR_SETTLED": "已经定了", "DR_FULL": "已经是满的", "DR_BAG_FULL": "背包满了，先用掉或丢掉一件", "DR_CONFLICT": "刚刚有别的操作，再看一眼",
    ]

    public private(set) var run: RunState
    public let config: Config
    /// 哪几站还有没看过的提示：决定小游戏给提示还是给幸运，也决定能不能用幸运换。
    public var hints: Set<Int> = []
    private var done: [Int] = []
    private var points: RunStats?
    private var missed: Set<Int> = [], hinted: Set<Int> = [], gone: Set<Int> = []
    /// 分类题分完了几类。
    private var round = 0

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
        case .deed(let stop): return try deed(stop: stop, hint: hints.contains(stop))
        case .side(let seq, _): return try side(seq: seq, right: true, kind: "story")
        }
        let why: RunState.Log.Why? = switch act { case .reroll: .reroll; case .heal: .heal; default: nil }
        refresh(from: before, why)
    }

    /// 答错一次。
    public mutating func wrong(stop: Int, kind: String) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard Self.graded.contains(kind) else { return }
        miss(stop)
        refresh(from: before, .wrong, stop: stop)
    }

    /// 走完一站，去下一个没走的；全走过就是走完。clean = 一次答对。
    public mutating func arrive(stop: Int, kind: String, clean: Bool, skip: Bool = false) throws {
        try arrive(stop, kind, clean, skip, nil)
    }
    /// 有分支的主题：接下来去哪、走完没有，由走站引擎说了算。
    public mutating func arrive(stop: Int, kind: String, clean: Bool, skip: Bool = false, road: RunState.Road) throws {
        try arrive(stop, kind, clean, skip, road)
    }
    private mutating func arrive(_ stop: Int, _ kind: String, _ clean: Bool, _ skip: Bool, _ road: RunState.Road?) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard !done.contains(stop) else { return }
        done.append(stop)
        let next = (1...config.stops).first { !done.contains($0) }
        run.road = road ?? .init(now: next ?? 0, over: next == nil)
        if run.road.over, var echo = sample("圆满").echo.last { echo.stop = stop; run.echo.append(echo) }
        if !skip {
            run.tally.act += 1
            if config.staStops?.contains(stop) ?? true { run.stat!.sta = max(0, run.stat!.sta - 1) }
            if kind == "order" { run.words.append(.init(stop: stop, text: "灯")) }
            if clean, !missed.contains(stop), Self.graded.contains(kind) {
                if config.luckStops?.contains(stop) ?? true { addLuck() }
                if !hinted.contains(stop) { run.tally.first += 1 }
                if config.itemStops?.contains(stop) ?? true {
                    let g = Self.goods[(stop - 1) % Self.goods.count]
                    run.items.append(.init(stop: stop, id: g.id, in: packed < Self.bag ? .bag : .wait, name: g.name, stat: g.stat, d: g.d))
                }
            }
        }
        refresh(from: before, stop: stop)
    }

    /// 小游戏赢了。hint：这一站的题还有没看过的提示（真服务器自己查）。
    public mutating func deed(stop: Int, hint: Bool) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard 1...config.stops ~= stop else { throw refuse("DR_BAD_REQUEST") }
        guard stop == run.road.now || done.contains(stop) else { throw refuse("DR_ORDER") }
        guard !run.deeds.contains(stop) else { return }
        run.deeds = (run.deeds + [stop]).sorted()
        if hint, !done.contains(stop) {
            run.gifts.append(RunGift(stop: stop, k: .hint, n: 1))
            run.passes[stop, default: 0] += 1
        } else { run.gifts.append(RunGift(stop: stop, k: .luck, n: addLuck())) }
        refresh(from: before, .pet, stop: stop)
    }

    /// 交支线那道题。
    public mutating func side(seq: Int, right: Bool, kind: String) throws {
        let before = run, graded = Self.graded.contains(kind)
        guard let side = run.side else { throw refuse("DR_ORDER") }
        guard !side.done, seq >= side.tries else { return }
        guard seq == side.tries else { throw refuse("DR_BAD_REQUEST") }
        run.side!.tries += 1
        if right {
            let sample = sample("支线做完")
            run.side!.done = true; run.side!.reply = sample.side!.reply; run.side!.gift = sample.side!.gift
            run.echo = sample.echo + run.echo
            if side.tries == 0, graded { addLuck() }
        } else if graded {
            run.tally.wrong += 1
            run.stat!.hp = max(0, run.stat!.hp - 1)
        }
        refresh(from: before, stop: 0)
    }

    /// 用 1 点幸运换这一站下一条提示。
    public mutating func hint(stop: Int, seq: Int) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard seq >= run.swaps else { return }
        guard seq == run.swaps else { throw refuse("DR_BAD_REQUEST") }
        guard stop == run.road.now, hints.contains(stop), run.passes[stop] == nil else { throw refuse("DR_ORDER") }
        guard run.stat!.luck > 0 else { throw refuse("DR_NO_LUCK") }
        run.stat!.luck -= 1; run.swaps += 1; run.passes[stop] = 1
        refresh(from: before, .swap, stop: stop)
    }

    /// 看了一条提示，有免费的就用掉一张。
    public mutating func look(stop: Int) {
        let before = run
        hinted.insert(stop)
        if let n = run.passes[stop] { run.passes[stop] = n > 1 ? n - 1 : nil }
        refresh(from: before)
    }

    /// what: "use" | "drop" | "take"
    public mutating func item(_ what: String, stop: Int) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard ["use", "drop", "take"].contains(what) else { throw refuse("DR_BAD_REQUEST") }
        guard !gone.contains(stop) else { return }
        guard let i = run.items.firstIndex(where: { $0.stop == stop }) else { throw refuse("DR_ORDER") }
        let item = run.items[i]
        if what == "take" {
            guard item.in == .wait else { return }
            guard packed < Self.bag else { throw refuse("DR_BAG_FULL") }
            run.items[i].in = .bag
        } else {
            if what == "use" {
                guard item.in == .bag, let kind = item.stat else { throw refuse("DR_ORDER") }
                guard run.stat![kind] < RunRules.caps[kind] else { throw refuse("DR_FULL") }
                run.stat![kind] = min(RunRules.caps[kind], run.stat![kind] + item.d)
            }
            run.items.remove(at: i); gone.insert(stop)
        }
        refresh(from: before, .use, id: item.id)
    }

    // MARK: 逐项判题

    private struct Payload: Decodable { var pair: [String]?, cat: String?, rows: [String]?, `in`: [String]?, order: [String]?, text: String? }

    /// 用假服务器自带的答案：连线 a-1 b-2 c-3 d-4；分类 x y z；排序 a b c d；选字「等她来」。题面随便，id 用这些。
    public mutating func check(stop: Int, seq: Int, payload: JSONValue) throws {
        let p = read(payload)
        let key: Key
        if p?.pair != nil { key = .match([["a", "1"], ["b", "2"], ["c", "3"], ["d", "4"]]) }
        else if p?.rows != nil { key = .sorting(cats: ["x", "y", "z"], placement: ["a": "x", "b": "y", "c": "z", "d": "x", "e": "y"]) }
        else if p?.text != nil { key = .spell("等她来") }
        else { key = .order(["a", "b", "c", "d"]) }
        try check(stop: stop, seq: seq, payload: payload, key: key)
    }

    /// key 是 nil：这种题不能逐项判。
    public mutating func check(stop: Int, seq: Int, payload: JSONValue, key: Key?) throws {
        let before = run
        guard points != nil else { throw refuse("DR_ORDER") }
        guard let key else { throw refuse("DR_BAD_REQUEST") }
        if stop == 0 {
            guard let side = run.side else { throw refuse("DR_ORDER") }
            if side.done { return }
        } else {
            if done.contains(stop) { return }
            guard stop == run.road.now else { throw refuse("DR_ORDER") }
        }
        var judge: RunState.Judge, turn = 0
        if let old = run.judge, old.stop == stop { judge = old; turn = round } else { judge = Self.blank(key, stop) }
        guard seq >= judge.seq, judge.result != .solved else { return }
        guard seq == judge.seq, let p = read(payload), let v = Self.grade(key, p, &judge.done, &turn) else { throw refuse("DR_BAD_REQUEST") }
        judge.seq += 1; judge.bad = v.bad; judge.result = !v.bad.isEmpty ? .wrong : v.solved ? .solved : .step
        run.judge = judge; round = turn
        if judge.result == .wrong { miss(stop) }
        refresh(from: before, .wrong, stop: stop)
    }

    private func read(_ payload: JSONValue) -> Payload? {
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    private static func blank(_ key: Key, _ stop: Int) -> RunState.Judge {
        switch key {
        case .match: .init(stop: stop, kind: .match, seq: 0, result: .step, bad: [], done: .init(pairs: []))
        case .sorting: .init(stop: stop, kind: .sorting, seq: 0, result: .step, bad: [], done: .init(placement: [:]))
        case .order: .init(stop: stop, kind: .order, seq: 0, result: .step, bad: [], done: .init(order: []))
        case .spell: .init(stop: stop, kind: .spell, seq: 0, result: .step, bad: [], done: .init(text: ""))
        }
    }

    /// 回 nil：交的东西不对，不算一次。
    private static func grade(_ key: Key, _ p: Payload, _ done: inout RunState.Judge.Done, _ turn: inout Int) -> (bad: [JSONValue], solved: Bool)? {
        switch key {
        case .match(let answer):
            let pairs = done.pairs ?? []
            guard let pair = p.pair, pair.count == 2, answer.contains(where: { $0[0] == pair[0] }), answer.contains(where: { $0[1] == pair[1] }),
                  !pairs.contains(where: { $0[0] == pair[0] || $0[1] == pair[1] }) else { return nil }
            guard answer.contains(pair) else { return (pair.map { JSONValue.string($0) }, false) }
            done.pairs = pairs + [pair]
            return ([], pairs.count + 1 == answer.count)
        case .sorting(let cats, let answer):
            var placed = done.placement ?? [:]
            let left = Set(answer.keys).subtracting(placed.keys)
            guard turn < cats.count, p.cat == cats[turn], let rows = p.rows, let mine = p.in, rows.count == left.count, Set(rows) == left, left.isSuperset(of: mine) else { return nil }
            // 只说第一条分错的：它上面的都对
            if let x = rows.first(where: { (answer[$0] == cats[turn]) != mine.contains($0) }) { return ([.string(x)], false) }
            for id in mine { placed[id] = cats[turn] }
            let last = turn == cats.count - 2
            if last { for id in rows where placed[id] == nil { placed[id] = cats[turn + 1] } }
            done.placement = placed; turn += 1
            return ([], last)
        case .order(let answer):
            guard let order = p.order, order.count == answer.count, Set(order) == Set(answer) else { return nil }
            let at = order.map { answer.firstIndex(of: $0)! }
            let bad = order.indices.dropFirst().filter { at[$0] != at[$0 - 1] + 1 }.map { JSONValue.string(order[$0]) }
            if bad.isEmpty { done.order = order }
            return (bad, bad.isEmpty)
        case .spell(let answer):
            let want = Array(answer.unicodeScalars), got = Array((p.text ?? "").unicodeScalars)
            guard got.count == want.count else { return nil }
            let bad = want.indices.filter { got[$0] != want[$0] }.map { JSONValue.number(Double($0)) }
            if bad.isEmpty { done.text = p.text }
            return (bad, bad.isEmpty)
        }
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
        var d = cast(at, dice(), RunRules.bonus(at, in: run))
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
        // 加成用第一次那份，中间多做的事、掉的心都不算
        var d = cast(at, dice(), old.bonus)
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

    // MARK: 公用

    private var packed: Int { run.items.filter { $0.in == .bag }.count }
    private func sample(_ name: String) -> RunState { Samples.run(name, pet: run.pet ?? .peng) }

    private mutating func miss(_ stop: Int) {
        run.tally.wrong += 1
        missed.insert(stop)
        if !config.safeStops.contains(stop) { run.stat!.hp = max(0, run.stat!.hp - 1) }
    }

    @discardableResult private mutating func addLuck() -> Int {
        let old = run.stat!.luck
        run.stat!.luck = min(RunRules.caps.luck, old + 1)
        return run.stat!.luck - old
    }

    private func cast(_ at: RollSpot, _ n: Int, _ bonus: [RunBonus]) -> DieResult {
        let luck = run.stat!.luck, need = at == .mid ? config.midNeed : config.endNeed
        let v = RunRules.judge(n: n, need: need, plus: RunRules.sum(bonus), luck: luck)
        return DieResult(kind: at, n: n, need: need, total: v.total, ok: v.ok, crit: v.crit, lucky: v.lucky, luck: luck, bonus: bonus)
    }

    private mutating func put(_ d: DieResult, _ at: RollSpot) { if at == .mid { run.mid = d } else { run.end = d } }

    private mutating func settle(_ at: RollSpot) {
        guard var d = run.die(at) else { return }
        d.final = true; d.canReroll = false
        put(d, at)
        if at == .mid, d.ok, config.hasSide {
            var side = sample("支线做完").side!
            side.tries = 0; side.done = !config.hasSideQuestion; side.reply = nil
            if config.hasSideQuestion { side.gift = nil } else { side.question = nil }
            run.side = side
        }
        if at == .end { run.ending = sample(d.ok ? "圆满" : "遗憾").ending; run.card = sample("圆满").card }
    }

    private func check(_ at: RollSpot) throws { if at == .start { throw refuse("DR_BAD_REQUEST") } }

    /// 骰子那一站被分支绕过去了，就没有路上那一掷。
    private var hasMid: Bool { done.contains(config.afterStop) && (config.hasSide || config.hasClue && run.start.map { !$0.ok } ?? false) }

    /// 步子走完，记下变化，把跟着变的几样算出来。
    private mutating func refresh(from before: RunState, _ why: RunState.Log.Why? = nil, stop: Int? = nil, id: String? = nil) {
        if let old = before.stat, let new = run.stat {
            for kind in StatKind.allCases where new[kind] != old[kind] {
                let reason = why ?? (kind == .sta ? .stop : kind == .hp ? .wrong : .clean), n = new[kind] - old[kind]
                run.log.insert(.init(k: kind, n: n, why: reason, stop: stop, id: id, text: "\(label(reason, stop, id)) \(n > 0 ? "+" : "")\(n)"), at: 0)
            }
            run.log = Array(run.log.prefix(Self.logSize))
        }
        run.zero = run.stat.map { s in [StatKind.hp, .sta].filter { s[$0] == 0 } } ?? []
        let asking = [run.mid, run.end].contains { $0.map { !$0.final } ?? false }
        run.phase = run.start == nil ? .start : points == nil ? .points : asking ? .ask : run.end != nil ? .done : .play
        run.canRoll = ""
        if run.phase == .play, run.zero.isEmpty {
            if run.mid == nil, hasMid { run.canRoll = "mid" } else if run.road.over { run.canRoll = "end" }
        }
        run.suggest = run.phase == .points ? RunRules.suggest(run.start!.base!) : nil
        run.clue = config.hasClue && (run.start?.ok == true || run.mid.map { $0.ok && $0.final } == true) ? sample("走故事").clue : nil
        run.miss = run.mid.map { !$0.ok && $0.final } == true ? sample("没有幸运，没过就定了").miss : nil
        if run != before { run.stateVersion += 1 }
    }

    private func label(_ why: RunState.Log.Why, _ stop: Int?, _ id: String?) -> String {
        switch why {
        case .stop: "走到第 \(stop ?? 0) 站"
        case .pet: "和\((run.pet ?? .peng).name)一起"
        case .use: "使用" + (Self.goods.first { $0.id == id }?.name ?? "")
        case .wrong: "答错"
        case .clean: "一次答对"
        case .reroll: "重掷"
        case .heal: "撞回来的"
        case .swap: "换提示"
        }
    }

    func refuse(_ code: String) -> RunFailure { .refused(code: code, message: Self.messages[code] ?? "") }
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

    /// 走完一站，不填就是现在该去的那一站。真服务器上走现有的到站接口，走完再 `reload()`。
    public func stop(_ stop: Int? = nil, kind: String = "choice", clean: Bool = false, skip: Bool = false) throws {
        try local.arrive(stop: here(stop), kind: kind, clean: clean, skip: skip)
    }
    /// 答错一次，不填就是现在该去的那一站。
    public func wrong(_ stop: Int? = nil, kind: String = "choice") throws {
        try local.wrong(stop: here(stop), kind: kind)
    }
    private func here(_ stop: Int?) throws -> Int {
        let stop = stop ?? local.run.road.now
        guard 1...local.config.stops ~= stop else { throw local.refuse("DR_BAD_REQUEST") }
        return stop
    }

    public func state() throws -> RunSnapshot {
        requests += 1
        if !trouble.isEmpty { trouble.removeFirst(); throw RunFailure.offline }
        return .on(local.run)
    }

    public func send(_ act: RunAct) throws -> RunSnapshot {
        requests += 1
        let bad = trouble.isEmpty ? nil : trouble.removeFirst()
        if bad == .dropped { throw RunFailure.offline }
        if bad == .conflict { throw local.refuse("DR_CONFLICT") }
        var next = local, left = dice
        try next.step(act) { left.isEmpty ? .random(in: 1...20) : left.removeFirst() }
        local = next; dice = left
        if bad == .lost { throw RunFailure.offline }
        return .on(local.run)
    }
}
