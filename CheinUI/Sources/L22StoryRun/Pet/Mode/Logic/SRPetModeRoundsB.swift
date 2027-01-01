import Foundation

// 后六种玩法。出处同上。

/// 投：往上一甩，落进口里才算。
struct SRPetModeToss: SRPetModeRound {
    struct Flight: Equatable, Sendable { var time = 0.0; var power: Double, side: Double }
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 3.4, all: Int, art: SRPetModeItem.Art
    static let hand = 7.2
    private(set) var left: Int, landed = 0, isReady = true, flight: Flight?, far = 20.0, aside = 0.0
    private struct Point: Equatable, Sendable { var x: Double, y: Double, at: Double }
    private var points: [Point] = [], isHeld = false, lean = 0.0, touched = false, squash = 0.0
    private enum Do { static let win = 1, lose = 2, load = 3 }
    init(base: SRPetModeBase, prop: SRPetModeProp, count: Int?, item: String?, carry: SRPetModePaper) {
        self.base = base; source = prop; all = min(12, max(2, count ?? 7)); left = all; art = Self.art(item, carry)
    }
    /// 作者写了投什么、接什么就用那样，认不出的用它头上顶着的那张纸。
    static func art(_ item: String?, _ carry: SRPetModePaper) -> SRPetModeItem.Art {
        if let item { if let p = SRPetModePaper(rawValue: item) { return .paper(p, mark: 0) }; if let p = SRPetModePart(rawValue: item) { return .part(p) } }
        return .paper(carry, mark: 0)
    }
    var need: Int { Int((Double(all) * 0.57).rounded(.up)) }
    private var low: Double { let c = base.board.camera; return DGCamera.eye - (c.height - 205 - c.horizon) * Self.hand / c.focal }
    private var mouth: Double { (source.size.mouth ?? source.size.height * 0.7) * source.size.scale * 0.95 }
    private var wide: Double { source.size.width * source.size.scale }
    var start: DGGround { base.board.side(16, tall: tall) }
    var prop: SRPetModeItem? { source.item(far, aside, 0.95, glow: squash) }
    var meter: SRPetModeMeter { .pips(landed, of: all, rival: nil) }
    var cue: SRPetModeCue? { touched ? nil : SRPetModeCue(kind: .up, spot: DGGround(distance: 7.1, x: 0), height: low + 1) }
    var items: [SRPetModeItem] {
        if let f = flight {
            let u = f.time, p = f.power, d = Self.hand + (far - Self.hand) * u * p
            return [SRPetModeItem(art, DGGround(distance: d, x: f.side * u), height: low + (mouth - low) * u + sin(min(1.2, u) * .pi) * 5 * p, scale: 0.62 + u * 0.3, angle: u * 9, isFront: true)]
        }
        return isReady ? [SRPetModeItem(art, DGGround(distance: Self.hand, x: lean), height: low + sin(base.time * 2.4) * 0.08, scale: 0.62, isFront: true)] : []
    }
    mutating func begin() { base.send(.clip(.idle, nil)) }
    mutating func down(_ x: Double, _ y: Double) { guard isReady, flight == nil else { return }; isHeld = true; points = [Point(x: x, y: y, at: base.time)] }
    mutating func move(_ x: Double, _ y: Double) { guard isHeld else { return }; points.append(Point(x: x, y: y, at: base.time)); if points.count > 7 { points.removeFirst() } }
    mutating func up(_ x: Double, _ y: Double) {
        guard isHeld, isReady, let a = points.first else { return }
        isHeld = false
        let ms = max(30, (base.time - a.at) * 1000), up = (a.y - y) / ms, across = (x - a.x) / ms
        guard up >= 0.12 else { return }
        let slope = min(1, max(-1, across / max(0.2, up))) * far * 0.62, off = slope - aside
        fling(power: up < 0.4 ? 0.6 : up > 4.2 ? 1.45 : 1, side: abs(off) < wide * 0.34 ? aside + off * 0.4 : slope)
    }
    mutating func assist() { if isReady, flight == nil { fling(power: 1, side: aside) } }
    private mutating func fling(power: Double, side: Double) { touched = true; isReady = false; left -= 1; flight = Flight(power: power, side: side); base.send(.feel(.dieThrow)) }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) { if what == Do.load { isReady = true } else { base.end(what == Do.win) } }
        squash *= exp(-dt * 7)
        lean = isHeld ? lean + (base.board.across(points.last?.x ?? 0, Self.hand) - lean) * 0.4 : lean * 0.8
        guard var f = flight else { return }
        f.time += dt / 0.72; flight = f
        guard f.time >= 1 else { return }
        flight = nil
        let ok = f.power == 1 && abs(f.side - aside) < wide * 0.5
        if ok { landed += 1; squash = 1; base.send(.clip(.cheer, 0.8), .hop(2), .feel(.gain)) } else { base.send(.clip(.sad, 0.8), .feel(.lose)) }
        guard landed < need, left > 0, landed + left >= need else { base.later(0.7, landed >= need ? Do.win : Do.lose); return }
        far = [20, 24, 28][min(2, landed / 2)]
        aside = base.level > 0 && landed > 1 ? (landed % 2 == 1 ? 2.5 : -2.5) : 0
        base.later(0.26, Do.load)
    }
}

/// 跳：它在四块垫子上跳一串，你照着点。一轮多一下。
struct SRPetModeHop: SRPetModeRound {
    enum State: String, Sendable { case show, you, wait, end }
    private struct Leap: Equatable, Sendable { var from: DGGround, to: Int, start: Double, length: Double, isRight: Bool, isMine: Bool }
    var base: SRPetModeBase
    let source: SRPetModeProp
    private(set) var state = State.show, sequence: [Int] = [], at = 0
    private var glow = [0.0, 0.0, 0.0, 0.0], leap: Leap?, spot: DGGround, showing = 0, taught = false
    private enum Do { static let next = 1, listen = 2, show = 3, win = 4, lose = 5 }
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop; spot = DGGround(distance: base.board.far(0.88) + 1, x: 0) }
    var need: Int { [4, 5, 7][base.level] }
    var tall: Double { 3.5 * base.board.camera.height / 844 + 0.3 }
    private var near: Double { base.board.far(0.88) }
    private var back: Double { base.board.far(0.56) }
    private var wide: Double { base.board.half(near) * 2 }
    private var radius: Double { wide * 0.19 }
    func pad(_ i: Int) -> DGGround { DGGround(distance: i < 2 ? back : near, x: (i % 2 == 0 ? -1 : 1) * wide * 0.26) }
    var start: DGGround { DGGround(distance: near + 1, x: 0) }
    var prop: SRPetModeItem? { source.item(back + 14, 0, 0.9) }
    var meter: SRPetModeMeter { .pips(max(0, sequence.count - 1), of: need, rival: nil) }
    var cue: SRPetModeCue? { state == .you && !taught ? SRPetModeCue(kind: .tap, spot: pad(sequence[at]), height: 0.4) : nil }
    var items: [SRPetModeItem] { (0..<4).map { SRPetModeItem(.pad(radius), pad($0), height: 0.25 - min(0.2, glow[$0] * 0.3), glow: min(1, glow[$0] * 1.4)) } }
    var ride: (spot: DGGround, height: Double)? {
        guard let l = leap else { return (spot, 0.4) }
        let u = min(1, max(0, (base.time - l.start) / l.length)), to = pad(l.to)
        return (DGGround(distance: l.from.distance + (to.distance - l.from.distance) * u, x: l.from.x + (to.x - l.from.x) * u), 0.4 + sin(u * .pi) * 3.4)
    }
    mutating func begin() { show() }
    private mutating func show() {
        state = .show; at = 0; showing = 0; sequence.append(base.pick(4)); base.later(0.65, Do.next)
        base.send(.speak(sequence.map { ["左上", "右上", "左下", "右下"][$0] }.joined(separator: "，")))
    }
    private mutating func jump(_ i: Int, _ seconds: Double, right: Bool, mine: Bool) { leap = Leap(from: spot, to: i, start: base.time, length: seconds, isRight: right, isMine: mine); base.send(.hold(.poke, 3)) }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) {
            switch what {
            case Do.next: if showing < sequence.count { showing += 1; jump(sequence[showing - 1], [0.42, 0.34, 0.27][base.level] * 0.8, right: true, mine: false) } else { base.later(0.18, Do.listen) }
            case Do.listen: state = .you; base.send(.clip(.idle, nil))
            case Do.show: show()
            case Do.win: base.end(true)
            case Do.lose: base.end(false)
            default: break
            }
        }
        for i in 0..<4 { glow[i] *= exp(-dt * 4.2) }
        guard let l = leap, base.time - l.start >= l.length else { return }
        leap = nil; spot = pad(l.to); base.send(.squash(-3))
        guard l.isRight else { base.send(.feel(.answerWrong), .clip(.sad, nil)); base.later(0.9, Do.lose); return }
        glow[l.to] = 1; base.send(.feel(.tap))
        if !l.isMine { base.later([0.42, 0.34, 0.27][base.level] * 0.5, Do.next); return }
        guard state == .wait else { return }
        if sequence.count >= need { base.send(.clip(.cheer, nil)); base.later(0.5, Do.win) } else { base.later(0.42, Do.show) }
    }
    mutating func down(_ x: Double, _ y: Double) {
        var best = -1, near = Double.infinity
        for i in 0..<4 {
            let p = pad(i), a = base.board.at(p.distance, p.x, 0.4), r = radius * a.scale, d = hypot((x - a.x) / r, (y - a.y) / r * 1.7)
            if d < near { near = d; best = i }
        }
        if near <= 1.35 { choose(best) }
    }
    mutating func assist() { if state == .you, leap == nil { choose(sequence[at]) } }
    mutating func choose(_ i: Int) {
        guard state == .you, leap == nil, (0..<4).contains(i) else { return }
        taught = true
        let ok = i == sequence[at]
        if ok { at += 1; if at >= sequence.count { state = .wait } } else { state = .end }
        jump(i, 0.17, right: ok, mine: true)
    }
}

/// 木头人：它背着身数一二三，你按住往前走；它一回头就得松手。被看见三次不成。
struct SRPetModeLight: SRPetModeRound {
    enum State: String, Sendable { case count, turn, watch, caught }
    var base: SRPetModeBase
    static let far = 46.0
    let tall = 4.6
    private(set) var state = State.count, walked = 0.0, advanced = 0.0, misses = 0
    private var isHeld = false, since = 0.0, words = 0, born = [0.0, 0.0, 0.0]
    private enum Do { static let word = 1, away = 100, here = 200, watching = 3, counting = 4, relax = 5, forgive = 6 }
    private static let poses: [DGPetClip] = [.walkb, .walkq, .walks, .walkr, .walkf]
    init(base: SRPetModeBase) { self.base = base }
    var start: DGGround { DGGround(distance: Self.far, x: 0) }
    var meter: SRPetModeMeter { .pips(3 - misses, of: 3, rival: nil) }
    var button: SRPetModeButton? { .hold("按住往前走") }
    var ride: (spot: DGGround, height: Double)? { (DGGround(distance: Self.far - walked, x: 0), 0) }
    var items: [SRPetModeItem] {
        (0..<words).map { i in SRPetModeItem(.word("\(i + 1)"), DGGround(distance: Self.far + 6 - walked, x: Double(i - 1) * 9.5), scale: 12 * min(1, (base.time - born[i]) * 6)) }
    }
    mutating func begin() { count() }
    private mutating func count() { state = .count; words = 0; base.send(.hold(.walkb, 0)); base.later(0.26, Do.word) }
    /// 转身：五张侧影一张接一张。
    private mutating func turn(back: Bool, then: Int) {
        state = .turn
        for i in 0..<5 { base.later(Double(i) * 0.062, (back ? Do.here : Do.away) + i) }
        base.later(0.33, then)
    }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) {
            switch what {
            case Do.word:
                if words < 3 {
                    born[words] = base.time; words += 1; base.send(.feel(.tap), .speak("\(words)"))
                    base.later([0.62, 0.46, 0.3][base.level] + base.roll() * [0.16, 0.38, 0.62][base.level], Do.word)
                } else { words = 0; base.send(.speak("回头了，松手"), .feel(.dieSettle)); turn(back: false, then: Do.watching) }
            case Do.away..<(Do.away + 5): base.send(.hold(Self.poses[what - Do.away], 0))
            case Do.here..<(Do.here + 5): base.send(.hold(Self.poses[4 - (what - Do.here)], 0))
            case Do.watching: state = .watch; since = base.time; base.send(.clip(.idle, nil)); base.later([1.2, 1.5, 1.7][base.level] + base.roll() * 0.7, Do.relax)
            case Do.relax: if state == .watch { turn(back: true, then: Do.counting) }
            case Do.counting: count()
            case Do.forgive: turn(back: true, then: Do.counting)
            default: break
            }
        }
        guard !base.isOver else { return }
        if state == .watch, isHeld, base.time - since > 0.18 { caught() }
        if state == .caught {
            // 和网页一样：一直退，1.1 秒差不多退回起点。
            walked += (max(0, walked - 12) - walked) * min(1, dt * 2.2)
        } else if isHeld, state == .count || state == .turn {
            let s = [6.4, 6, 5.6][base.level] * dt
            walked += s; advanced += s
            if walked > Self.far - 13.5 { base.send(.clip(.cheer, nil), .hop(3)); base.end(true) }
        }
    }
    private mutating func caught() {
        misses += 1
        base.send(.clip(.poke, nil), .hop(2), .say(.seen), .feel(.answerWrong))
        if misses >= 3 { base.end(false); return }
        state = .caught; base.later(1.1, Do.forgive)
    }
    mutating func hold(_ on: Bool) { isHeld = on }
    /// 趁它背着身走一大步。
    mutating func assist() {
        guard state == .count || state == .turn else { base.send(.speak("它正看着你")); return }
        walked += 6.6; advanced += 6.6
        if walked > Self.far - 13.5 { base.send(.clip(.cheer, nil), .hop(3)); base.end(true) }
    }
}

/// 扔出去的一颗：先弹两下，再慢慢摆正。
struct SRPetModeDie: Equatable, Sendable {
    var sides: Int, face: Int, age = 10.0
    static let length = 1.7
    var isRolling: Bool { age < Self.length }
    mutating func roll(_ to: Int) { face = to; age = 0 }
    var height: Double {
        var t = age, v = 17.0
        for _ in 0..<3 { let hang = v / 17; if t < hang { return v * t - 17 * t * t }; t -= hang; v *= 0.42 }
        return 0
    }
    var angle: Double { age >= Self.length ? 0 : age < 1.2 ? age * 9 : 10.8 * pow(1 - (age - 1.2) / 0.5, 3) }
    /// 滚着的时候面上的数乱跳，快停了才是真的那一面。
    var shown: Int { age >= 1.2 ? face : (face + Int(age * 14) * 7) % sides + 1 }
    func item(_ spot: DGGround) -> SRPetModeItem { SRPetModeItem(.die(face: shown, sides: sides), spot, height: height, scale: sides == 20 ? 2.35 : 1.5, angle: angle, isFront: true) }
}

/// 比大小：各掷一颗，先赢两回。这里的点数只管这个小游戏，不进一局的数。
struct SRPetModeDice: SRPetModeRound {
    var base: SRPetModeBase
    let tall = 4.2
    private(set) var mine = 0, theirs = 0, me: Int?, them: Int?, die = SRPetModeDie(sides: 6, face: 1), canRoll = true
    private var won = false
    private enum Do { static let mine = 1, pet = 2, theirs = 3, next = 4 }
    init(base: SRPetModeBase) { self.base = base }
    private var far: Double { base.board.far(0.72) }
    var start: DGGround { DGGround(distance: far + 2, x: -(base.board.half(far + 2) - 2.4)) }
    var meter: SRPetModeMeter { .pips(mine, of: 2, rival: theirs) }
    var button: SRPetModeButton? { canRoll ? .tap("掷") : nil }
    var items: [SRPetModeItem] {
        var out = [die.item(DGGround(distance: far, x: 0))]
        if let me { out.append(SRPetModeItem(.word("\(me)"), DGGround(distance: far + 14, x: -8), scale: 8, glow: them != nil && won ? 1 : 0)) }
        if let them { out.append(SRPetModeItem(.word("\(them)"), DGGround(distance: far + 14, x: 8), scale: 8, glow: won ? 0 : 1)) }
        return out
    }
    mutating func begin() { base.send(.clip(.idle, nil)) }
    mutating func press() {
        guard canRoll, !base.isOver else { return }
        canRoll = false; me = nil; them = nil; die.roll(1 + base.pick(6)); base.send(.feel(.dieThrow)); base.later(SRPetModeDie.length, Do.mine)
    }
    mutating func assist() { press() }
    mutating func step(_ dt: Double) {
        die.age = min(10, die.age + dt)
        for what in base.advance(dt) {
            switch what {
            case Do.mine: me = die.face; base.send(.feel(.dieSettle), .speak("你掷了 \(die.face)"), .walk(DGGround(distance: far + 2.2, x: -1.6), 22)); base.later(1.1, Do.pet)
            case Do.pet:
                var n = 1 + base.pick(6)
                if n == me { n = n % 6 + 1 }   // 不出平手
                die.roll(n); base.send(.hop(1), .feel(.dieThrow), .walk(start, 16)); base.later(SRPetModeDie.length, Do.theirs)
            case Do.theirs:
                them = die.face; won = (me ?? 0) > die.face
                if won { mine += 1 } else { theirs += 1 }
                base.send(.clip(won ? .sad : .cheer, 1.3), .say(won ? .lose : .win), .feel(won ? .answerRight : .lose), .speak("它掷了 \(die.face)")); base.later(1.5, Do.next)
            case Do.next: if mine > 1 || theirs > 1 { base.end(mine > 1) } else { canRoll = true }
            default: break
            }
        }
    }
}

/// 数秒：心里数到那个数再按停，和它比谁更准。
struct SRPetModeWatch: SRPetModeRound {
    var base: SRPetModeBase
    let tall = 4.6
    private(set) var began: Double?, mine: Double?, theirs = 0.0, isStopped = false
    init(base: SRPetModeBase) {
        self.base = base
        let sign = self.base.roll() < 0.5 ? -1.0 : 1.0
        theirs = goal + sign * (0.25 + self.base.roll() * [1.4, 1, 0.7][self.base.level])
    }
    var goal: Double { [5, 8, 10][base.level] }
    private var far: Double { base.board.far(0.95) }
    var start: DGGround { DGGround(distance: far, x: 0) }
    var meter: SRPetModeMeter { .none }
    var button: SRPetModeButton? { mine != nil ? nil : .tap(began == nil ? "开始" : "停") }
    var isWin: Bool { abs((mine ?? 99) - goal) <= abs(theirs - goal) }
    var items: [SRPetModeItem] {
        if let mine {
            return [SRPetModeItem(.word(String(format: "%.2f", mine)), DGGround(distance: far + 16, x: -5.6), scale: 5, glow: isWin ? 1 : 0), SRPetModeItem(.word(String(format: "%.2f", theirs)), DGGround(distance: far + 16, x: 5.6), scale: 5, glow: isWin ? 0 : 1)]
        }
        return began == nil ? [SRPetModeItem(.word("\(Int(goal))"), DGGround(distance: far + 16, x: 0), scale: 9)] : []
    }
    mutating func begin() { base.send(.clip(.idle, nil), .speak("数到 \(Int(goal)) 秒")) }
    mutating func press() { began == nil ? go() : stop(base.time - (began ?? 0)) }
    mutating func assist() { began == nil ? go() : stop(goal) }
    private mutating func go() { began = base.time; base.send(.clip(.sleep, nil), .feel(.tap)) }
    private mutating func stop(_ s: Double) {
        guard mine == nil else { return }
        mine = s; base.send(.clip(isWin ? .sad : .cheer, 1.6), .feel(.dieSettle), .speak(String(format: "你 %.2f 秒，它 %.2f 秒", s, theirs))); base.later(1.5, 0)
    }
    mutating func step(_ dt: Double) {
        for _ in base.advance(dt) { base.end(isWin) }
        if let began, mine == nil, !isStopped, base.time - began > theirs { isStopped = true; base.send(.clip(.poke, 0.6), .hop(2), .say(.stop), .feel(.tap)) }
    }
}

/// 二十面骰：几以上算成由作者定，没定看难度。只掷一次。
struct SRPetModeD20: SRPetModeRound {
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 3.5, need: Int
    private(set) var die = SRPetModeDie(sides: 20, face: 20), hasRolled = false, ring = 0.0
    init(base: SRPetModeBase, prop: SRPetModeProp, need: Int?) { self.base = base; source = prop; self.need = min(20, max(2, need ?? [8, 11, 14][base.level])) }
    private var far: Double { base.board.far(0.8) }
    var start: DGGround { base.board.side(far + 1.5, tall: tall) }
    private var spot: DGGround { DGGround(distance: far, x: start.x * -0.28) }
    var prop: SRPetModeItem? { source.item(27, 1.6, 0.92, glow: ring) }
    var meter: SRPetModeMeter { .none }
    var button: SRPetModeButton? { hasRolled ? nil : .tap("掷 · \(need) 以上") }
    var cue: SRPetModeCue? { hasRolled ? nil : SRPetModeCue(kind: .tap, spot: spot, height: 2) }
    var items: [SRPetModeItem] { [die.item(spot)] }
    mutating func begin() { base.send(.clip(.idle, nil), .hop(1)) }
    mutating func press() {
        guard !hasRolled, !base.isOver else { return }
        hasRolled = true; die.roll(1 + base.pick(20)); base.send(.clip(.sniff, 1.5), .feel(.dieThrow)); base.later(SRPetModeDie.length, 1)
    }
    mutating func down(_ x: Double, _ y: Double) { let p = base.board.at(spot.distance, spot.x, 2); if hypot(x - p.x, y - p.y) < 80 { press() } }
    mutating func assist() { press() }
    mutating func step(_ dt: Double) {
        die.age = min(10, die.age + dt); ring *= exp(-dt * 7)
        for what in base.advance(dt) {
            let ok = die.face >= need
            guard what == 1 else { base.end(ok); continue }
            ring = 1
            base.send(.clip(ok ? .cheer : .sad, 1.5), .hop(ok ? 2 : 0), .feel(die.face == 20 ? .crit : ok ? .win : .lose), .speak("掷了 \(die.face)")); base.later(1.5, 2)
        }
    }
}
