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
        /// 逐项判题用的答案：站号 → 题型和答案（格式见 contract 的考题）。没填的站不能逐项判。
        public var answers: [Int: (kind: QuestionKind, answer: JSONValue)] = [:]
        /// 支线的提示，按先后给。
        public var sideHints: [String] = []
        /// 宠物模式每站的配置；nil 是主题没配过。gives：第几句带着什么。
        public var pets: [Int: (leg: RunState.Leg, gives: [Int: RunItem])]?
        public var petPaper: String?, quietStops: [Int] = []
        public init() {}
    }

    /// 有对错的题：只有它们答错扣生命、一次答对给幸运。
    static let graded: Set = ["choice", "image", "spell", "order", "match", "sorting", "estimate"]

    public private(set) var run: RunState
    public let config: Config
    private var done: [Int] = []
    private var points: RunStats?
    /// 这一站错过、看过提示：不算一次答对。
    private var missed: Set<Int> = [], hinted: Set<Int> = []
    /// 用掉、丢掉的道具，按送的那一站记。
    private var gone: Set<Int> = [], askGone: Set<Int> = [], asked: Set<Int> = []
    /// 分类判完了几轮，按站记。
    private var rounds: [Int: Int] = [:]
    private var sideMiss = false

    public init(_ config: Config = .init()) {
        self.config = config
        run = Samples.run("还没掷开局")
        run.need.start = config.startNeed; run.need.mid = config.midNeed; run.need.end = config.endNeed
        run.healTo.hp = config.healHp; run.healTo.sta = config.healSta
        run.place.afterStop = config.afterStop; run.place.quiet = config.quietStops
        run.answers = []; move(nil, false)
    }

    /// 重复的请求不叫 dice，也不改任何东西。
    public mutating func step(_ act: RunAct, dice: () -> Int) throws {
        switch act {
        case .start(let pet): try walk("start") { $0.start(pet, dice) }
        case .points(let s): try walk("points") { try $0.deal(s) }
        case .roll(let at): try walk("roll") { try $0.roll(at, dice) }
        case .reroll(let at): try walk("reroll") { try $0.reroll(at, dice) }
        case .accept(let at): try walk("accept") {
            try $0.check(at)
            guard let d = $0.run.die(at) else { throw refuse("DR_ORDER") }
            if !d.final { $0.settle(at) }
        }
        case .heal(let what, let seq): try walk("heal") { try $0.heal(what, seq) }
        case .deed(let stop): try deed(stop: stop, hint: false)
        case .side(let seq, _): try side(seq: seq, right: true, kind: "story")
        case .check(let stop, let seq, let payload):
            guard let a = config.answers[stop] else { throw refuse("DR_BAD_REQUEST") }
            try check(stop: stop, seq: seq, kind: a.kind.rawValue, answer: a.answer, payload: payload)
        case .hint(let stop, let seq): try hint(stop: stop, seq: seq, left: true)
        case .item(let stop, let what, let asked): try walk("item", stop, asked ? "ask" : "") { try $0.item(stop, what, asked) }
        case .ask(let stop, let i): try walk("ask", stop) { try $0.ask(stop, i) }
        }
    }

    /// 答错一次。
    public mutating func wrong(stop: Int, kind: String) throws {
        try walk("wrong", stop, kind) {
            guard $0.points != nil else { throw refuse("DR_ORDER") }
            guard Self.graded.contains(kind) else { return }
            if !$0.config.safeStops.contains(stop) { $0.loseHeart() }
            $0.miss(stop); $0.missed.insert(stop)
        }
    }

    /// 走完一站。clean = 一次答对。next、over：分支路线上接着去哪一站、是不是走到终点了；都不给就当直线。
    public mutating func arrive(stop: Int, kind: String, clean: Bool, skip: Bool = false, next: Int? = nil, over: Bool = false) throws {
        try walk("stop", stop, kind) {
            guard $0.points != nil else { throw refuse("DR_ORDER") }
            guard !$0.done.contains(stop) else { return }
            $0.done.append(stop); $0.move(next, over)
            guard !skip else { return }
            let won = clean && !$0.missed.contains(stop) && Self.graded.contains(kind), c = $0.config
            if !$0.run.road.over, c.staStops?.contains(stop) ?? true { $0.run.stat!.sta = max(0, $0.run.stat!.sta - 1) }
            if won, c.luckStops?.contains(stop) ?? true { $0.addLuck() }
            $0.run.tally.act += 1
            guard won else { return }
            if !$0.hinted.contains(stop) { $0.run.tally.first += 1 }
            if c.itemStops?.contains(stop) ?? true { $0.run.items.append($0.gift(stop)) }
        }
    }

    /// 小游戏赢了。hint：这一站的题还有没看过的提示（真服务器自己查）。
    public mutating func deed(stop: Int, hint: Bool) throws { try walk("deed", stop) { try $0.deed(stop, hint) } }

    /// 交支线那道题。
    public mutating func side(seq: Int, right: Bool, kind: String) throws { try walk("side", 0) { try $0.side(seq, right: right, graded: Self.graded.contains(kind)) } }

    /// 幸运换提示。left：这一站还有没看过的提示。
    public mutating func hint(stop: Int, seq: Int, left: Bool) throws {
        try walk("hint", stop) {
            guard $0.points != nil else { throw refuse("DR_ORDER") }
            if stop == 0 { try $0.sideHint(seq); return }
            guard seq >= $0.run.swaps else { return }
            guard seq == $0.run.swaps else { throw refuse("DR_BAD_REQUEST") }
            guard stop == $0.run.road.now, left, $0.run.passes["\(stop)"] == nil else { throw refuse("DR_ORDER") }
            guard $0.run.stat!.luck > 0 else { throw refuse("DR_NO_LUCK") }
            $0.run.stat!.luck -= 1; $0.run.swaps += 1; $0.run.passes["\(stop)"] = 1
        }
    }

    /// 看了一条提示：有免单就用掉一张。
    public mutating func look(stop: Int) throws {
        try walk("look", stop) {
            $0.hinted.insert(stop)
            if let n = $0.run.passes["\(stop)"] { $0.run.passes["\(stop)"] = n > 1 ? n - 1 : nil }
        }
    }

    /// 逐项判题。
    public mutating func check(stop: Int, seq: Int, kind: String, answer: JSONValue, payload: JSONValue) throws {
        try walk("check", stop) {
            guard $0.points != nil else { throw refuse("DR_ORDER") }
            guard let kind = QuestionKind(rawValue: kind), let empty = LocalJudge.empty[kind] else { throw refuse("DR_BAD_REQUEST") }
            if stop == 0 {
                guard let side = $0.run.side else { throw refuse("DR_ORDER") }
                if side.done { return }
            } else {
                if $0.done.contains(stop) { return }
                guard stop == $0.run.road.now else { throw refuse("DR_ORDER") }
            }
            var j = $0.run.judges["\(stop)"] ?? RunJudge(stop: stop, kind: kind, seq: 0, result: .step, bad: [], done: empty)
            guard seq >= j.seq, j.result != .solved else { return }
            guard seq == j.seq else { throw refuse("DR_BAD_REQUEST") }
            guard let v = LocalJudge.judge(kind, answer: answer, done: j.done, payload: payload, round: $0.rounds[stop, default: 0]) else { throw refuse("DR_BAD_REQUEST") }
            j.seq += 1; j.bad = v.bad; j.done = v.done
            j.result = !v.bad.isEmpty ? .wrong : v.solved ? .solved : .step
            $0.run.judge = j; $0.run.judges["\(stop)"] = j
            if v.bad.isEmpty { $0.rounds[stop, default: 0] += 1; return }
            $0.miss(stop); $0.missed.insert(stop)
            if !$0.config.safeStops.contains(stop) { $0.loseHeart() }
        }
    }

    /// 每一步都走这里：出错什么都不改；没出错就记下变化、算出跟着变的几样。
    private mutating func walk(_ op: String, _ stop: Int? = nil, _ kind: String = "", _ core: (inout LocalRun) throws -> Void) throws {
        var next = self
        try core(&next)
        if op == "side", let a = run.side, let b = next.run.side, a.tries != b.tries, next.sideMiss { next.miss(0) }
        if let was = run.stat, let now = next.run.stat {
            for k in StatKind.allCases where now[k] != was[k] {
                let why = ["wrong": "wrong", "check": "wrong", "deed": "pet", "reroll": "reroll", "heal": "heal", "item": "use", "hint": "swap"][op] ?? (k == .sta ? "stop" : k == .hp ? "wrong" : "clean")
                let item: (id: String, name: String, asked: Bool)? = op != "item" ? nil : kind == "ask" ? run.items.first { $0.stop == stop && $0.isAsked }.map { ($0.id, $0.name, true) } : (Self.goods(stop!).id, Self.goods(stop!).name, false), n = now[k] - was[k]
                let words = ["wrong": "答错", "clean": "一次答对", "reroll": "重掷", "heal": "撞回来的", "swap": "换提示", "stop": "走到第\(stop ?? 0)站", "pet": "和\((run.pet ?? .peng).name)一起", "use": "使用\(item?.name ?? "")"]
                next.run.log.insert(RunLog(k: k, n: n, why: why, stop: item == nil ? stop : nil, id: item?.id, name: item?.asked == true ? item?.name : nil, text: "\(words[why]!) \(n > 0 ? "+" : "")\(n)"), at: 0)
            }
            next.run.log = Array(next.run.log.prefix(12))
        }
        next.refresh(from: run)
        self = next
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

    private mutating func deed(_ stop: Int, _ hint: Bool) throws {
        guard points != nil else { throw refuse("DR_ORDER") }
        guard 1...config.stops ~= stop else { throw refuse("DR_BAD_REQUEST") }
        if let pets = config.pets, [nil, "dice", "d20"].contains(pets[stop]?.leg.play) { throw refuse("DR_BAD_REQUEST") }
        guard stop == run.road.now || done.contains(stop) else { throw refuse("DR_ORDER") }
        guard !run.deeds.contains(stop) else { return }
        run.deeds = (run.deeds + [stop]).sorted()
        if hint, !done.contains(stop) { run.gifts.append(RunGift(stop: stop, k: .hint, n: 1)); run.passes["\(stop)", default: 0] += 1 }
        else { run.gifts.append(RunGift(stop: stop, k: .luck, n: addLuck())) }
    }

    private mutating func side(_ seq: Int, right: Bool, graded: Bool) throws {
        guard let side = run.side else { throw refuse("DR_ORDER") }
        guard !side.done, seq >= side.tries else { return }
        guard seq == side.tries else { throw refuse("DR_BAD_REQUEST") }
        run.side!.tries += 1; sideMiss = graded && !right
        if right {
            let sample = Samples.run("支线做完").side!
            run.side!.done = true; run.side!.reply = sample.reply; run.side!.gift = sample.gift
            if side.tries == 0, graded, !missed.contains(0) { addLuck() }
        } else if graded { loseHeart() }
    }

    private mutating func miss(_ stop: Int) { run.tally.wrong += 1; run.misses["\(stop)", default: 0] += 1 }

    /// 支线的提示：点了就给下一条，不扣东西，不算换过。
    private mutating func sideHint(_ seq: Int) throws {
        guard let side = run.side else { throw refuse("DR_ORDER") }
        guard seq >= side.hints.count else { return }
        guard seq == side.hints.count else { throw refuse("DR_BAD_REQUEST") }
        guard !side.done, side.hintLeft > 0 else { throw refuse("DR_ORDER") }
        run.side!.hints.append(config.sideHints[side.hints.count]); run.side!.hintLeft -= 1
    }

    /// 宠物模式里问了第 i 句。这一句带着东西就给，一站只给一次；没带就什么都不变。
    private mutating func ask(_ stop: Int, _ i: Int) throws {
        guard points != nil else { throw refuse("DR_ORDER") }
        guard let pet = config.pets?[stop], pet.leg.play == "ask", pet.leg.ask?.items.indices.contains(i) == true else { throw refuse("DR_BAD_REQUEST") }
        guard stop == run.road.now || done.contains(stop) else { throw refuse("DR_ORDER") }
        guard var gift = pet.gives[i], !asked.contains(stop) else { return }
        asked.insert(stop); gift.stop = stop; gift.from = "ask"; gift.in = bagCount < RunRules.bag ? .bag : .wait
        run.items.append(gift)
    }

    private mutating func item(_ stop: Int, _ what: RunAct.ItemDo, _ isAsked: Bool) throws {
        guard points != nil else { throw refuse("DR_ORDER") }
        guard !(isAsked ? askGone : gone).contains(stop) else { return }
        guard let i = run.items.firstIndex(where: { $0.stop == stop && $0.isAsked == isAsked }) else { throw refuse("DR_ORDER") }
        let it = run.items[i]
        if what == .take {
            guard it.in == .wait else { return }
            guard bagCount < RunRules.bag else { throw refuse("DR_BAG_FULL") }
            run.items[i].in = .bag
            return
        }
        if what == .use {
            guard it.in == .bag, let stat = it.stat else { throw refuse("DR_ORDER") }
            guard run.stat![stat] < RunRules.caps[stat] else { throw refuse("DR_FULL") }
            run.stat![stat] = min(RunRules.caps[stat], run.stat![stat] + it.d)
        }
        run.items.remove(at: i)
        if isAsked { askGone.insert(stop) } else { gone.insert(stop) }
    }

    // MARK: 公用

    private static func goods(_ stop: Int) -> (id: String, name: String, stat: StatKind?, d: Int) {
        [("cake", "桂花糕", .sta, 2), ("charm", "护身符", .luck, 1), ("ticket", "旧车票", nil, 0), ("plaster", "创可贴", .hp, 1), ("tea", "凉茶", .sta, 3)][(stop - 1) % 5]
    }
    private var bagCount: Int { run.items.filter { $0.in == .bag }.count }
    private func gift(_ stop: Int) -> RunItem {
        let g = Self.goods(stop)
        return RunItem(stop: stop, id: g.id, in: bagCount < RunRules.bag ? .bag : .wait, name: g.name, stat: g.stat, d: g.d)
    }
    private mutating func loseHeart() { run.stat!.hp = max(0, run.stat!.hp - 1) }

    @discardableResult private mutating func addLuck() -> Int {
        let old = run.stat!.luck
        run.stat!.luck = min(RunRules.caps.luck, old + 1)
        return run.stat!.luck - old
    }

    /// same：重掷沿用第一次那份加成。
    private func cast(_ at: RollSpot, _ n: Int, _ same: [RunBonus]? = nil) -> DieResult {
        let bonus = same ?? RunRules.bonus(at, in: run), luck = run.stat!.luck, need = at == .mid ? config.midNeed : config.endNeed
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
            side.tries = 0; side.done = !config.hasSideQuestion; side.reply = nil; side.hints = []; side.hintLeft = config.sideHints.count
            if config.hasSideQuestion { side.gift = nil } else { side.question = nil }
            run.side = side
        }
        if at == .end { run.ending = Samples.run(d.ok ? "圆满" : "遗憾").ending; run.card = Samples.run("圆满").card }
    }

    private func check(_ at: RollSpot) throws { if at == .start { throw refuse("DR_BAD_REQUEST") } }

    private mutating func move(_ next: Int?, _ over: Bool) {
        let line = next == nil && !over, left = (1...config.stops).first { !done.contains($0) }
        run.road = .init(now: line ? left ?? 0 : over ? 0 : next!, over: line ? left == nil : over, nodeId: nil, chapterId: nil)
    }

    /// 骰子那一站被分支绕过去，这一局就没有路上那一掷。
    private var hasMid: Bool { done.contains(config.afterStop) && (config.hasSide || config.hasClue && run.start.map { !$0.ok } ?? false) }

    /// 步子走完，把跟着变的几样算出来。
    private mutating func refresh(from before: RunState) {
        run.zero = run.stat.map { s in [StatKind.hp, .sta].filter { s[$0] == 0 } } ?? []
        let asking = [run.mid, run.end].contains { $0.map { !$0.final } ?? false }
        run.phase = run.start == nil ? .start : points == nil ? .points : asking ? .ask : run.end != nil ? .done : .play
        run.canRoll = ""
        if run.phase == .play, run.zero.isEmpty {
            if run.mid == nil, hasMid { run.canRoll = "mid" }
            else if run.road.over { run.canRoll = "end" }
        }
        run.suggest = run.phase == .points ? RunRules.suggest(run.start!.base!) : nil
        run.clue = config.hasClue && (run.start?.ok == true || run.mid.map { $0.ok && $0.final } == true) ? Samples.run("走故事").clue : nil
        run.miss = run.mid.map { !$0.ok && $0.final } == true ? Samples.run("没有幸运，没过就定了").miss : nil
        run.leg = run.start == nil || run.road.over || config.quietStops.contains(run.road.now) ? nil : config.pets?[run.road.now].map { var leg = $0.leg; leg.stop = run.road.now; leg.paper = config.petPaper; return leg }
        if run != before { run.stateVersion += 1 }
    }

}

private func refuse(_ code: String) -> RunFailure { .refused(code: code, message: "") }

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
