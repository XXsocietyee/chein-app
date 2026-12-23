import Foundation

// 前七种玩法。数字都从 play3d.js 同名的那一段抄；三个数一组的是三档难度。

/// 摇：绕着它画圈，转得匀它才肯动。
struct SRPetModeTurn: SRPetModeRound {
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 3.7
    private(set) var speed = 0.0, got = 0.0, spin = 0.0
    private var from: Double?, turned = 0.0, touched = false, phase = 0.0, beats = 0, side = 1.0
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop }
    var need: Double { [5, 7, 9][base.level] }
    var start: DGGround { base.board.side(15.4, tall: tall) }
    var prop: SRPetModeItem? { source.item(22.5, 1, spin: spin) }
    var meter: SRPetModeMeter { .bar(got / need) }
    private var pivot: (d: Double, x: Double, y: Double) { let p = source.size.spin ?? SRPetModePoint(0, source.size.height * 0.55); return (22.5, 1 + p.x * source.size.scale, p.y * source.size.scale) }
    var cue: SRPetModeCue? { touched ? nil : SRPetModeCue(kind: .turn, spot: DGGround(distance: pivot.d, x: pivot.x), height: pivot.y) }

    mutating func begin() { base.send(.clip(.idle, nil)) }
    private func angle(_ x: Double, _ y: Double) -> Double { let p = base.board.at(pivot.d, pivot.x, pivot.y); return atan2(y - p.y, x - p.x) }
    mutating func down(_ x: Double, _ y: Double) { from = angle(x, y) }
    mutating func move(_ x: Double, _ y: Double) {
        guard let last = from else { return }
        let a = angle(x, y), d = atan2(sin(a - last), cos(a - last))
        from = a; turned += d
        if abs(turned) > 0.02 { touched = true }
    }
    mutating func up(_ x: Double, _ y: Double) { from = nil }
    mutating func assist() { touched = true; got += need / 5; speed = 6 }
    mutating func step(_ dt: Double) {
        _ = base.advance(dt)
        guard !base.isOver, dt > 0 else { return }
        speed += (turned / dt - speed) * min(1, dt * 5); turned = 0
        let fast = abs(speed), even = fast > 2.6 && fast < 11
        spin += speed * dt
        if even { got += dt } else if fast < 1 { got = max(0, got - dt * 0.25) }
        phase += fast * dt
        if phase > 1.7 {
            phase = 0; beats += 1
            base.send(.feel(.tap), .squash(-2.2))
            if even { side = -side; base.send(beats % 2 == 0 ? .hold(.cheer, 5) : .hold(.poke, 3), .lean(side)) } else { base.send(.clip(fast >= 11 ? .sad : .idle, nil)) }
        }
        if got >= need { base.end(true) }
    }
}

/// 敲：它敲一串长短，你照着敲回去。三轮，一轮比一轮多一下。
struct SRPetModeCode: SRPetModeRound {
    enum State: String, Sendable { case show, you, bad, ok }
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 3.4
    private(set) var state = State.show, round = 0, lives = 3, beats: [Bool] = [], at = 0
    private var pressed: Double?, showing = 0, lit: [Double] = [], isDown = false, taught = false
    private enum Do { static let show = 1, next = 2, listen = 3, again = 4, round = 5, lose = 6, release = 7 }
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop }
    var start: DGGround { base.board.side(14, tall: tall) }
    var prop: SRPetModeItem? { source.item(20, 0.9, 0.92, spin: isDown ? 1 : 0, glow: isDown ? 1 : 0) }
    var meter: SRPetModeMeter { .pips(round, of: 3, rival: nil) }
    var cue: SRPetModeCue? { state == .you && !taught ? SRPetModeCue(kind: .tap, spot: DGGround(distance: 20, x: 0.9), height: source.size.height * source.size.scale * 0.57) : nil }
    var items: [SRPetModeItem] {
        let high = min(source.size.height * source.size.scale * 0.92 + 2.2, 11.5), width = beats.reduce(0) { $0 + ($1 ? 3 : 1.5) }
        var x = 0.9 - width / 2
        return beats.indices.map { i in
            let w = beats[i] ? 3.0 : 1.5
            defer { x += w }
            return SRPetModeItem(.dash(beats[i]), DGGround(distance: 20, x: x + w / 2), height: high, alpha: lit[i] > 0 ? 1 : 0.3, glow: lit[i], isFront: true)
        }
    }
    mutating func begin() { base.send(.clip(.idle, nil)); compose() }
    private mutating func compose() {
        beats = (0..<(3 + round + base.level)).map { _ in base.roll() < 0.42 }
        if !beats.contains(true) { beats[1] = true }
        if !beats.contains(false) { beats[0] = false }
        show()
    }
    private mutating func show() {
        state = .show; at = 0; showing = 0; lit = beats.map { _ in 0 }; base.later(0.42, Do.show)
        base.send(.speak(beats.map { $0 ? "长" : "短" }.joined(separator: "，")))
    }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) {
            switch what {
            case Do.show:
                guard showing < beats.count else { base.later(0.35, Do.listen); break }
                let long = beats[showing]
                lit[showing] = 0.5; showing += 1; isDown = true
                base.send(.clip(.poke, nil), .hop(0), .squash(-3), .feel(long ? .dieSettle : .tap))
                base.later(long ? 0.42 : 0.13, Do.release); base.later((long ? 0.42 : 0.13) + 0.17, Do.show)
            case Do.release: isDown = false
            case Do.listen: state = .you; lit = beats.map { _ in 0 }; base.send(.clip(.sniff, nil))
            case Do.again: show()
            case Do.round: if round >= 3 { base.end(true) } else { compose() }
            case Do.lose: base.end(false)
            default: break
            }
        }
    }
    mutating func down(_ x: Double, _ y: Double) { guard state == .you else { return }; taught = true; pressed = base.time; isDown = true; base.send(.feel(.tap)) }
    mutating func up(_ x: Double, _ y: Double) {
        guard state == .you, let t = pressed else { return }
        pressed = nil; isDown = false; answer(base.time - t > 0.24)
    }
    mutating func assist() { if state == .you { taught = true; answer(beats[at]) } }
    mutating func answer(_ long: Bool) {
        guard state == .you else { return }
        guard long == beats[at] else {
            state = .bad; lives -= 1
            base.send(.clip(.sad, 1), .feel(.answerWrong)); base.later(lives == 0 ? 0.7 : 1, lives == 0 ? Do.lose : Do.again)
            return
        }
        lit[at] = 1; at += 1; base.send(.squash(-1.6))
        guard at >= beats.count else { return }
        state = .ok; round += 1
        base.send(.clip(.cheer, 0.9), .hop(2), .feel(.answerRight)); base.later(0.95, Do.round)
    }
}

/// 正点：指针走到顶上那一下，敲。敲准三次就成，敲空四次不成。
struct SRPetModeStrike: SRPetModeRound {
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 3.7
    private(set) var angle = 2.2, hits = 0, misses = 0
    private var wait = 0.0, touched = false, ring = 0.0
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop }
    var speed: Double { [2.5, 3.3, 4.2][base.level] }
    var tolerance: Double { [0.34, 0.28, 0.22][base.level] }
    var start: DGGround { base.board.side(15, tall: tall) }
    var prop: SRPetModeItem? { source.item(25, 0.8, spin: source.size.hand != nil ? angle : 0, glow: ring) }
    var meter: SRPetModeMeter { .pips(hits, of: 3, rival: nil) }
    var items: [SRPetModeItem] {
        // 自己没有指针的东西，外面套一圈会走的。
        guard source.size.hand == nil else { return [] }
        return [SRPetModeItem(.clock(angle: angle, tolerance: tolerance, radius: min(4.4, base.board.half(25) * 0.6)), DGGround(distance: 21.5, x: 0.7), height: source.size.height * source.size.scale * 0.55, isFront: true)]
    }
    var cue: SRPetModeCue? { touched ? nil : SRPetModeCue(kind: .tap, spot: DGGround(distance: 25, x: 0.8), height: source.size.height * source.size.scale * (source.size.hand != nil ? 0.2 : 0.5)) }
    mutating func begin() { base.send(.clip(.idle, nil)) }
    mutating func down(_ x: Double, _ y: Double) { hit() }
    mutating func assist() { if wait <= 0 { angle = 0; hit() } }
    private mutating func hit() {
        guard wait <= 0, !base.isOver, hits < 3, misses < 4 else { return }
        touched = true; wait = 1.1
        if abs(atan2(sin(angle), cos(angle))) < tolerance + 0.06 {
            hits += 1; angle = 0; ring = 1
            base.send(.feel(.dieSettle), .clip(.cheer, 1), .hop(3))
            if hits >= 3 { base.later(1.5, 1) }
        } else {
            misses += 1; base.send(.clip(.sad, 0.9), .feel(.answerWrong))
            if misses >= 4 { base.later(0.8, 0) }
        }
    }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) { base.end(what == 1) }
        wait -= dt; ring *= exp(-dt * 1.4)
        if wait <= 0 { angle = (angle + speed * dt).truncatingRemainder(dividingBy: 2 * .pi) }
    }
}

/// 接：风把纸吹散了，带着它去接，别让水滴沾上。
struct SRPetModeCatch: SRPetModeRound {
    struct Falling: Equatable, Sendable { var isDrop: Bool, x0: Double, x: Double, y: Double, speed: Double, sway: Double }
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 4.2, all: Int, art: SRPetModeItem.Art
    private(set) var falling: [Falling] = [], caught = 0, goal = 0.0
    private var next = 0.7, stun = 0.0, sent = 0, told = 0.0, touched = false
    init(base: SRPetModeBase, prop: SRPetModeProp, count: Int?, item: String?, carry: SRPetModePaper) {
        self.base = base; source = prop; all = min(20, max(3, count ?? 10)); art = SRPetModeToss.art(item, carry)
    }
    var need: Int { Int((Double(all) * 0.7).rounded(.up)) }
    var far: Double { base.board.far(0.94) }
    var limit: Double { base.board.half(far) - 1.4 }
    var start: DGGround { DGGround(distance: far, x: 0) }
    var prop: SRPetModeItem? { source.item(31) }
    var meter: SRPetModeMeter { .pips(caught, of: all, rival: nil) }
    var cue: SRPetModeCue? { touched ? nil : SRPetModeCue(kind: .side, spot: DGGround(distance: far - 1, x: 0), height: 1.2) }
    var items: [SRPetModeItem] {
        falling.map { q in SRPetModeItem(q.isDrop ? .drop : art, DGGround(distance: far - 0.4, x: q.x), height: max(0.3, q.y), scale: q.isDrop ? 1 : 1.15, angle: q.isDrop ? 0 : cos(q.sway * 1.9) * 0.5, isFront: true) }
    }
    mutating func begin() { base.send(.clip(.idle, nil)) }
    mutating func down(_ x: Double, _ y: Double) { goal = min(limit, max(-limit, base.board.across(x, far))); touched = true }
    mutating func move(_ x: Double, _ y: Double) { down(x, y) }
    /// 直接跑到最低的那张下面。
    mutating func assist() { touched = true; if let q = falling.filter({ !$0.isDrop && $0.y > 1 }).min(by: { $0.y < $1.y }) { goal = q.x } }
    mutating func step(_ dt: Double) {
        _ = base.advance(dt)
        guard !base.isOver else { return }
        next -= dt; stun -= dt
        let me = base.pet.x
        if next < 0, sent < all {
            let bad = base.roll() < [0.2, 0.3, 0.38][base.level]
            next = [0.95, 0.75, 0.6][base.level] * (0.75 + base.roll() * 0.5) * (bad ? 0.6 : 1)
            if !bad { sent += 1 }
            let x0 = bad ? (base.roll() * 2 - 1) * limit * 0.9 : (me > 0 ? -1 : 1) * limit * (0.72 + base.roll() * 0.26)
            falling.append(Falling(isDrop: bad, x0: x0, x: x0, y: 19, speed: bad ? 7 : 3.6 + Double(base.level), sway: base.roll() * 6))
        }
        if stun <= 0, abs(goal - me) > 0.3, abs(goal - told) > 0.05 { told = goal; base.send(.walk(DGGround(distance: far, x: goal), 32)) }
        for i in falling.indices.reversed() {
            var q = falling[i]
            if q.isDrop { q.speed += 12 * dt }
            q.y -= q.speed * dt; q.sway += dt
            if !q.isDrop { q.x = min(limit, max(-limit, q.x0 + sin(q.sway * 1.9) * limit * 0.16)) }
            falling[i] = q
            let hit = q.y < 4.4 && q.y > 0.4 && abs(q.x - me) < min(2.1, limit * 0.48)
            guard hit || q.y <= 0.3 else { continue }
            falling.remove(at: i)
            guard hit else { continue }
            if q.isDrop {
                stun = 0.7; caught = max(0, caught - 1); told = .infinity
                base.send(.put(base.pet), .clip(.sad, 0.7), .squash(-6), .feel(.answerWrong))
            } else { caught += 1; base.send(.squash(-2.6), .feel(.gain)) }
        }
        if sent >= all, !falling.contains(where: { !$0.isDrop }) { base.end(caught >= need) }
    }
}

/// 藏：它在三样东西后面跑来跑去，停下来你猜在哪。三回里猜中两回。
struct SRPetModeHide: SRPetModeRound {
    enum State: String, Sendable { case run, pick, show }
    var base: SRPetModeBase
    let cover: SRPetModeThing
    private(set) var state = State.run, at = 1, round = 0, found = 0
    private var goal = 1, left = 0, picked = 0, shake = [0.0, 0.0, 0.0], ran = 0.0
    private enum Do { static let run = 1, tell = 2, next = 3 }
    init(base: SRPetModeBase, cover: SRPetModeThing) { self.base = base; self.cover = cover }
    private var far: Double { base.board.far(0.6) }
    private var gap: Double { base.board.half(far) * 0.63 }
    var tall: Double { min(3.4, gap * 0.62) }
    var hidesPet: Bool { true }
    private func spot(_ i: Int) -> DGGround { DGGround(distance: far + 2.6, x: Double(i - 1) * gap) }
    var start: DGGround { spot(1) }
    var meter: SRPetModeMeter { .pips(found, of: 3, rival: nil) }
    var cue: SRPetModeCue? { state == .pick && round == 0 ? SRPetModeCue(kind: .tap, spot: DGGround(distance: far, x: 0), height: 3) : nil }
    var items: [SRPetModeItem] {
        let s = cover.size, k = min(gap * 0.62 / (s.width > 5 ? s.width * 0.55 : s.width), 13 / s.height)
        return (0..<3).map { SRPetModeItem(.thing(cover), DGGround(distance: far, x: Double($0 - 1) * gap), scale: k, angle: sin(base.time * 29.4) * shake[$0], isFront: true) }
    }
    mutating func begin() { go() }
    private mutating func go() { state = .run; left = [3, 5, 7][base.level] + round; base.send(.clip(.poke, 0.5)); base.later(0.3, Do.run) }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) {
            switch what {
            case Do.run:
                let others = [0, 1, 2].filter { $0 != at }
                goal = others[base.pick(2)]; left -= 1; ran = 0
                base.send(.walk(spot(goal), [21, 28, 36][base.level] + Double(round) * 3))
            case Do.tell:
                let ok = picked == at
                if ok { found += 1 }
                base.send(.clip(ok ? .cheer : .poke, 1.2), .hop(ok ? 3 : 1), .say(ok ? .found : .miss), .feel(ok ? .answerRight : .answerWrong)); base.later(1.44, Do.next)
            case Do.next: if round >= 3 || found >= 2 { base.end(found >= 2) } else { base.send(.put(spot(at))); goal = at; go() }
            default: break
            }
        }
        for i in 0..<3 { shake[i] *= exp(-dt * 6) }
        guard state == .run, goal != at else { return }
        ran += dt
        // 站到跟前就算到；走不到也不卡住。
        if hypot(base.pet.x - spot(goal).x, base.pet.distance - spot(goal).distance) < 0.7 || ran > 3 {
            at = goal
            if left > 0 { base.later(0.09 + base.roll() * 0.16, Do.run) } else { state = .pick; base.send(.clip(.idle, nil), .feel(.tap), .speak("左、中、右，猜一个")) }
        }
    }
    mutating func down(_ x: Double, _ y: Double) { choose(min(2, max(0, Int(x / (base.board.camera.width / 3))))) }
    mutating func assist() { choose(at) }
    mutating func choose(_ i: Int) {
        guard state == .pick else { return }
        state = .show; round += 1; picked = i; shake[i] = 0.035
        // 从藏的地方探出半边身子。
        base.send(.feel(.tap), .walk(DGGround(distance: far + 2.4, x: spot(at).x + (at == 2 ? -1 : 1) * gap * 0.5), 14)); base.later(0.26, Do.tell)
    }
}

/// 拍：它没个正形，等它看镜头那一下按。七张里拍好三张。
struct SRPetModePose: SRPetModeRound {
    struct Shot: Equatable, Sendable { var clip: DGPetClip, frame: Int, good: Bool, at: Double, tilt: Double }
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 5.0
    private(set) var good = 0, taken = 0, isLooking = false, shots: [Shot] = []
    private var busy = false, now = DGPetClip.idle, frame = 1
    private enum Do { static let loop = 1, look = 2, away = 3, next = 4 }
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop }
    var start: DGGround { DGGround(distance: 15.5, x: 0) }
    var prop: SRPetModeItem? { source.item(30, 3.4) }
    var meter: SRPetModeMeter { .pips(good, of: 3, rival: nil) }
    var button: SRPetModeButton? { .tap("拍") }
    var hasFinder: Bool { true }
    var items: [SRPetModeItem] {
        shots.enumerated().map { i, p in
            let u = min(1, (base.time - p.at) / 0.52), e = 1 - pow(1 - u, 3)
            return SRPetModeItem(.photo(clip: p.clip, frame: p.frame, good: p.good), DGGround(distance: 11.5, x: (-2.35 + Double(i) * 2.35) * e), height: 6 + 2.3 * e, scale: 0.72, angle: p.tilt * e, isFront: true)
        }
    }
    mutating func begin() { fidget() }
    private mutating func fidget() {
        guard !busy else { return }
        isLooking = false
        let poses: [DGPetClip] = [.sniff, .sad, .walkb, .walks, .sleep, .talk, .walkq], k = poses[base.pick(7)]
        let still: Set<DGPetClip> = [.walkb, .walks, .walkq]
        now = k; frame = 1
        base.send(still.contains(k) ? .hold(k, 1) : .clip(k, nil), .lean((base.roll() - 0.5) * 1.4))
        base.later([0.62, 0.48, 0.36][base.level] + base.roll() * 0.52, Do.look)
    }
    mutating func step(_ dt: Double) {
        for what in base.advance(dt) {
            switch what {
            case Do.look:
                guard !busy else { break }
                if base.roll() < 0.5 { fidget(); break }
                isLooking = true; now = .cheer; frame = 5
                base.send(.hold(.cheer, 5), .hop(0), .feel(.tap), .speak("看镜头了")); base.later([0.95, 0.7, 0.52][base.level], Do.away)
            case Do.away: if isLooking, !busy { fidget() }
            case Do.next:
                busy = false
                if good >= 3 { base.end(true) } else if taken >= 7 { base.end(false) } else { if shots.count > 3 { shots.removeFirst() }; fidget() }
            default: break
            }
        }
    }
    mutating func press() { snap(isLooking) }
    mutating func assist() { if !busy { now = .cheer; frame = 5; snap(true) } }
    private mutating func snap(_ ok: Bool) {
        guard !busy, !base.isOver else { return }
        busy = true; taken += 1; if ok { good += 1 }
        shots.append(Shot(clip: now, frame: frame, good: ok, at: base.time, tilt: (base.roll() - 0.5) * 0.3))
        base.send(.flash, .feel(ok ? .answerRight : .tap), .say(ok ? .shot : .oops)); base.later(1.1, Do.next)
    }
}

/// 对：把它拖远拖近，刚好填进那个影子。三处。
struct SRPetModeFit: SRPetModeRound {
    var base: SRPetModeBase
    let source: SRPetModeProp, tall = 4.6
    private(set) var done = 0, target = DGGround(distance: 27, x: 0)
    private var inside = 0.0, going: DGGround?, isSet = false, touched = false
    init(base: SRPetModeBase, prop: SRPetModeProp) { self.base = base; source = prop }
    var start: DGGround { DGGround(distance: 17, x: 0) }
    var prop: SRPetModeItem? { source.item(44, 2.5) }
    var meter: SRPetModeMeter { .pips(done, of: 3, rival: nil) }
    var cue: SRPetModeCue? { touched ? nil : SRPetModeCue(kind: .side, spot: base.pet, height: 1.6) }
    var items: [SRPetModeItem] { [SRPetModeItem(.ghost(tall: tall), target, alpha: inside > 0 ? 0.85 : 0.42 + sin(base.time * 3.85) * 0.1)] }
    mutating func begin() { base.send(.clip(.idle, nil)); place() }
    private mutating func place() {
        let places: [(Double, Double)] = [(27, 0.55), (14.5, -0.5), (36, -0.35), (19, 0.6)], (d, k) = places[(done + base.level) % 4]
        target = DGGround(distance: d, x: k * max(0, base.board.half(d) - 2.6)); inside = 0; isSet = true
    }
    mutating func down(_ x: Double, _ y: Double) {
        guard isSet else { return }
        touched = true
        let c = base.board.camera, d = min(46, max(12, c.distance(atScreenY: max(c.horizon + 60, min(c.height - 80, y + 46)))))
        aim(DGGround(distance: d, x: min(12, max(-12, base.board.across(x, d)))))
    }
    mutating func move(_ x: Double, _ y: Double) { down(x, y) }
    mutating func assist() { if isSet { touched = true; aim(target) } }
    private mutating func aim(_ to: DGGround) {
        if let going, hypot(going.x - to.x, going.distance - to.distance) < 0.05 { return }
        going = to; base.send(.walk(to, 40))
    }
    mutating func step(_ dt: Double) {
        for _ in base.advance(dt) { if done >= 3 { base.end(true) } else { place() } }
        guard isSet, !base.isOver else { return }
        // 越远一个单位在屏幕上越小，差多少要按远近放宽。
        let off = hypot((base.pet.distance - target.distance) / (target.distance / 15), (base.pet.x - target.x) * 1.1)
        guard off < [1.5, 1.1, 0.8][base.level] else { inside = 0; return }
        inside += dt
        guard inside > 0.35 else { return }
        isSet = false; done += 1; going = nil
        base.send(.put(base.pet), .clip(.cheer, 0.9), .hop(2), .feel(.answerRight)); base.later(0.9, 0)
    }
}
