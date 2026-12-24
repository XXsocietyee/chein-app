import Foundation

/// 演到哪一步了。外面照着它震、溅灰、让宠物有反应。throw、top、hit、spin、reach、flick 的名字和网页 die.js 的口子一样，定了不改。
/// 每一帧离地几颗高在 SRDieBody.lift。
enum SRDieBeat: Equatable, Sendable {
    /// 出手：力气 0…1，往上的速度。
    case `throw`(power: Double, up: Double)
    /// 到最高点。
    case top
    /// 磕地：第几下（从 0 起）、力 0…1（第一下 1，后面只会更小）、是不是撞边、在哪、撞上去多快。
    case hit(i: Int, k: Double, wall: Bool, x: Double, z: Double, v: Double)
    /// 结果没到，立在一个角上转起来了。
    case spin
    /// 宠物该伸手了，ms 毫秒以后碰到。
    case reach(ms: Double)
    /// 宠物碰到它、又抛起来的那一刻。之后的 hit 从 i = 0、k = 1 重新数。
    case flick
    /// 最后一次翻棱之前；near 是还在争的几个数。放的快慢不变，只给镜头和宠物用。
    case slow(near: [Int])
    case settled(face: Int)
    /// 进场落地、原地示范落回来。
    case landed(strength: Double)
    case home
    case turned
    /// 拎着又晃过了一小段。
    case shaken(strength: Double)
}

/// 现在要跑多快：不动就停表，只有里面的光在流就慢一点，真在动才跑满。
enum SRDieTempo: Int, Sendable { case still, shimmer, lively }

/// 玩家那颗的全部动作：进场、等着、拎、扔、等点数、落定、回手里、转身。值类型，时间从外面传进来。
struct SRDieMotion: Sendable {
    enum Mode: Equatable, Sendable { case hidden, dropping, idle, held, looping, rolling, returning, resting }

    private(set) var mode = Mode.hidden
    private(set) var position: DGVec3
    private(set) var rotation: SRQuat
    var body: SRDieBody
    var camera: DGCamera { didSet { if camera.width != oldValue.width || camera.height != oldValue.height { moveHome() } } }
    /// 减弱动态：每一步都直接到结果。
    var reduced = false
    /// 正等着玩家动手：里面的光一直呼吸，不歇。
    var inviting = true
    /// 屏幕上别的骰子（点），停的时候不压着。
    var avoid: [(x: Double, y: Double, radius: Double)] = []
    /// 外面给的光，nil 是自己呼吸。
    var heat: Double?
    /// 上一步到现在发生的事，读完要清。
    private(set) var beats: [SRDieBeat] = []

    /// 正在放的这一把，和到了的点数。
    private(set) var track: SRDieTrack?
    private(set) var plan: SRDiePlan?
    private var seek: SRDieSeek?
    /// 甩出去的那一下正在后台找；点数比出手还早到就先记着。
    private var hunt: SRDieHunt?, push: SRDiePush?, early: SRDieTrack?
    private(set) var pending: Int?
    /// 先算好等着用的：结果没到时立起来转的那一把；宠物拨起来以后的下一把。
    private var standing: SRDieTrack?, next: SRDieTrack?
    /// 立着转了没有；宠物拨过几回。
    private(set) var stood = false
    private(set) var flicks = 0
    private var landed = false, topped = false, spun = false, reached = false, seed: UInt64 = 0
    /// 这一把放到第几秒。
    private(set) var flight = 0.0
    /// 从出手起一共滚了几秒，等点数的那一段也算。
    private(set) var aloft = 0.0
    private var hit = 0, slowed = false, hurry = false
    /// 点按钮的那一把：骰子在手边站着的时候就先算好。
    private var ready: (seek: SRDieSeek, track: SRDieTrack)?
    /// 还差哪一把没算，见 wish。
    private var asked = 0
    private var lift = 0.0, fall = 0.0
    private var carry: SRDieCarry?, target = DGVec3(0, 0, 0)
    /// 摇得多用力，0…1.1；拎起来从零算，不晃就慢慢落。
    private(set) var charge = 0.0
    private var travel = 0.0, nextShake = SRDieMotion.firstShake
    private var from = (position: DGVec3(0, 0, 0), rotation: SRQuat.identity), pace = 0.0, paceTime = 0.42
    private var turning: (from: SRQuat, to: SRQuat, t: Double, time: Double)?
    private var stand: SRQuat
    private var clock = 0.0, quiet = 0.0
    /// 手里那颗的镜头。away：停稳以后没再碰过它，收干净了也还算停在场上。
    private var lens = SRDieLens(), stays = false
    private var away: Bool { flying || mode == .resting || mode == .idle && stays }

    /// 旁白的「掷」按钮给的力，和 SRDuelDirector.throwByButton 一样。
    static let button = (x: 0.15, y: -1.3)
    /// 挑停在哪的时候用的镜头：不算这一刻推了多少、横着挪了多少，停稳时它早回正了。
    private var level: DGCamera { var c = camera; c.push = 0; c.pan = 0; return c }
    static let radius = SRDieGeometry.radius
    static let floor = SRDieGeometry.inner * SRDieGeometry.radius
    /// 拎着走过这么多点算晃了一下：头一下早一点，后面隔得匀。
    static let firstShake = 40.0, shakeGap = 46.0

    init(skin: SRDieSkin, camera: DGCamera, luck: Int = 0) {
        self.camera = camera
        body = SRDieBody(skin: skin, isOwn: true)
        body.setLuck(luck, duration: 0, burn: false)
        stand = luck > 0 ? SRDieGeometry.restCap(azimuth: 0) : SRDieGeometry.rest(face: 20, azimuth: 0)
        rotation = stand
        position = DGVec3(0, Self.floor, -camera.distance(atScreenY: camera.line(0.93)))
        body.sway(0.001, position: position, rotation: rotation)
    }

    var home: DGVec3 { DGVec3(0, Self.floor, -camera.distance(atScreenY: camera.line(0.93))) }
    var visible: Bool { mode != .hidden }

    // 只管画的几样；滚、碰、停在哪都还用 position 和 radius。
    /// 用几成手里那套镜头。
    var near: Double { lens.near }
    /// 画多大，1 是它在场上本来的大小。
    var size: Double { lens.size(camera, z: position.z) }
    /// 画在哪：画小了还贴着地，拎起来就回到手指那儿。
    var middle: DGVec3 { DGVec3(position.x, position.y - SRDieLens.sink(size: size, y: position.y), position.z) }
    /// 正下方落到地上时在哪：跳着的时候它就是「原处」。
    var foot: DGVec3 { DGVec3(position.x, Self.floor, position.z) }
    var flying: Bool { mode == .looping || mode == .rolling }
    /// 落地还在弹的时候也抓得到、转得动，不让人等它停稳。
    var canGrab: Bool { mode == .idle || mode == .resting || mode == .dropping }
    var isTurning: Bool { turning != nil }
    /// 停稳以后朝人的是几。
    var face: Int { body.face }

    var tempo: SRDieTempo {
        guard visible else { return .still }
        if flying || mode == .held || mode == .dropping || mode == .returning || turning != nil || body.moving || lens.isMoving(away: away) { return .lively }
        // 停下来没人碰，二十秒以后里面的光也歇了，省电；等玩家动手的时候不歇。
        if reduced { return .still }
        return mode == .idle && inviting || quiet < 20 ? .shimmer : .still
    }

    mutating func drainBeats() -> [SRDieBeat] { let b = beats; beats.removeAll(keepingCapacity: true); return b }

    private mutating func moveHome() {
        if mode == .idle || mode == .hidden { position = home }
        // 转屏、分屏时正滚着的那一把是按旧场地算的，直接收到结果。
        if mode == .rolling { finish() }
    }

    // MARK: 进场

    /// falling：从上面掉下来落地；不然就是从故事里飞进来，轻轻一放。
    mutating func appear(falling: Bool) {
        guard mode == .hidden else { return }
        position = home
        rotation = stand
        stays = false
        lens.snap(away: false)
        if reduced { mode = .idle; beats.append(.landed(strength: 0)); return }
        mode = .dropping
        lift = falling ? 9 : 1.3
        fall = 0
        position.y = Self.floor + lift
        if !falling { body.kick(0.8) }
    }

    mutating func hide() { mode = .hidden }

    // MARK: 拎

    mutating func grab() {
        guard canGrab else { return }
        if mode == .resting { body.darken() }
        if turning != nil { turning = nil; beats.append(.turned) }
        mode = .held
        stays = false
        ready = nil
        carry = SRDieCarry(position: position, rotation: rotation)
        target = position
        charge = 0; travel = 0; nextShake = Self.firstShake
        quiet = 0
    }

    mutating func hold(x: Double, y: Double, dx: Double, dy: Double) {
        guard mode == .held else { return }
        let moved = (dx * dx + dy * dy).squareRoot()
        guard moved.isFinite, x.isFinite, y.isFinite else { return }
        target = SRDieHand.hold(x: x, y: y, camera: camera, distance: -home.z)
        if !reduced { carry?.push(dx: dx, dy: dy) }
        travel += moved
        charge = min(1.1, charge + moved / 620)
        if travel > nextShake { nextShake = travel + Self.shakeGap; beats.append(.shaken(strength: min(1, moved / 30))) }
    }

    // MARK: 扔

    mutating func toss(velocityX: Double, velocityY: Double, seed: UInt64) {
        guard mode == .held || canGrab else { return }
        if turning != nil { turning = nil; beats.append(.turned) }
        let held = carry
        carry = nil
        body.darken()
        body.thrown()
        body.want(.heat, 0.78, 22)
        body.kick(1)
        aloft = 0; quiet = 0; flicks = 0; hurry = false; plan = nil
        self.seed = seed
        // 从手里这一刻的位置、速度、转速接着推，推完离手。
        let (find, shove) = plot(velocityX, velocityY, velocity: held?.velocity ?? DGVec3(0, 0, 0), spin: held?.spin ?? DGVec3(0, 0, 0))
        // 点按钮的，手边站着的时候早算好了；甩的后台马上开始找，离手以前定下来。
        early = find.matches(ready?.seek) ? ready!.track : nil
        ready = nil; track = nil; pending = nil; seek = find
        hunt = early == nil ? find.hunt(seed: seed) : nil
        push = shove; flight = 0
        mode = .looping
        body.kick(0.3 + 0.4 * shove.power)
        beats.append(.throw(power: shove.power, up: shove.velocity.y))
    }

    /// 这一下怎么推、离手以后从哪儿开始挑。
    private func plot(_ vx: Double, _ vy: Double, velocity: DGVec3, spin: DGVec3) -> (SRDieSeek, SRDiePush) {
        let thrown = SRDieThrow(velocityX: vx, velocityY: vy, start: position, rotation: rotation), base = SRDieSeek(thrown: thrown, camera: level, avoid: avoid)
        let shove = SRDiePush(from: SRDieLaunch(position: position, rotation: rotation, velocity: velocity, spin: spin, power: 0), thrown: thrown, yard: base.yard)
        return (SRDieSeek(thrown: SRDieSeek.leaving(shove, thrown), camera: level, avoid: avoid), shove)
    }

    /// 离手：定下来是哪一把，从推完的那个位置、那个朝向放第一格。
    private mutating func leave(_ t: SRDieTrack, _ from: SRDieSeek) {
        hunt = nil; push = nil; early = nil
        begin(t, from)
        // 点数比出手还早到的（上次掷过、服务器先回了）。
        if let face = pending { pending = nil; answer(face) }
    }

    private static func better(_ a: SRDieTrack?, _ b: SRDieTrack) -> SRDieTrack { a.map { $0.score <= b.score ? $0 : b } ?? b }

    /// 从头放这一把。
    private mutating func begin(_ t: SRDieTrack, _ from: SRDieSeek) {
        track = t; seek = from
        standing = nil; next = nil
        flight = 0; hit = 0; slowed = false; landed = false; topped = false; stood = false; spun = false; reached = false
        asked += 1
    }

    /// 要提前算的一把：外面拿到后台去算，算完用 grant 交回来。没来得及交的，用到那一刻自己当场算一把，不会卡住。
    struct Wish: Sendable {
        enum Kind: Equatable, Sendable { case ready, standing, next }
        let kind: Kind
        fileprivate let id: Int, seek: SRDieSeek, track: SRDieTrack?, seed: UInt64
        func work() -> SRDieTrack {
            switch kind {
            case .ready, .next: return seek.toss(seed: seed, tries: 4000)
            case .standing: return seek.standing(after: track!, seed: seed, tries: 200)
            }
        }
    }

    /// 现在最该先算的那一把；都有了就是 nil。
    var wish: Wish? {
        if reduced { return nil }
        if mode == .idle, inviting, turning == nil, position == home {
            // 站着等人掷：照点按钮的先算一把。
            let find = plot(Self.button.x, Self.button.y, velocity: DGVec3(0, 0, 0), spin: DGVec3(0, 0, 0)).0
            return find.matches(ready?.seek) ? nil : Wish(kind: .ready, id: asked, seek: find, track: nil, seed: seed &+ 77)
        }
        guard mode == .looping, let track, let seek else { return nil }
        if !landed { return standing == nil ? Wish(kind: .standing, id: asked, seek: seek, track: track, seed: seed &+ 11) : nil }
        guard stood, next == nil else { return nil }
        let at = track.pose(at: flickAt(track))
        let t = SRDieThrow(velocityX: 0, velocityY: 0, start: at.position, rotation: at.rotation)
        return Wish(kind: .next, id: asked, seek: SRDieSeek(thrown: t, camera: level, avoid: avoid), track: nil, seed: seed &+ UInt64(flicks + 1) &* 7_368_787)
    }

    mutating func grant(_ w: Wish, _ t: SRDieTrack) {
        guard w.id == asked else { return }
        switch w.kind {
        case .ready: if mode == .idle { ready = (w.seek, t) }
        case .standing: if !landed { standing = t }
        case .next: if stood, next == nil { next = t }
        }
    }

    /// 宠物在第几秒拨：立着的快倒了就拨；没立起来的，停稳以前一点。
    private func flickAt(_ t: SRDieTrack) -> Double { t.fall > 0 ? t.fall : max(t.firstHit, t.duration - 0.25) }

    /// 服务器的点数到了：接在正放着的这一把上，只换编号。
    mutating func answer(_ face: Int) {
        guard mode == .looping else { return }
        guard let track else { pending = face; return }
        plan = SRDiePlan(track: track, face: face, now: flight)
        mode = .rolling
        if hurry { finish() }
    }

    /// 原地左右晃一点做示范，x 是离原位几个场景单位。不是轮到你动手的时候不动，返回 false。
    @discardableResult mutating func nod(_ x: Double) -> Bool {
        guard mode == .idle, turning == nil, !reduced, x.isFinite else { return false }
        position.x = home.x + x
        return true
    }

    /// 灯被晃了一下：骰子不动，只有肚子里那盏灯荡开。x、y 是灯一下子多出来的速度。
    /// 灯只看骰子挪没挪：先假装挪一小步，再像摆位置那样远远地走一趟回来，摆位置不算甩，骰子哪儿也没去。
    mutating func slosh(x: Double, y: Double) {
        guard visible, !reduced, x.isFinite, y.isFinite else { return }
        let blink = 1e-6, frame = 0.004, dx = SRDieMath.clamp(x, -8, 8) * frame / 0.09, dy = SRDieMath.clamp(y, -8, 8) * frame / 0.075
        for p in [DGVec3(position.x - dx, position.y - dy, position.z), DGVec3(position.x, position.y + 1000, position.z), position] {
            body.sway(blink, position: p, rotation: rotation)
        }
    }

    /// 直接到落定：朝向和数字都对。
    mutating func finish() {
        guard let p = plan else { hurry = true; return }
        let end = p.pose(at: p.duration)
        land(p.face, end)
    }

    /// 不滚，直接摆好：减弱动态，或者画面没在跑。
    mutating func place(face: Int, avoid: [(x: Double, y: Double, radius: Double)]) {
        let yard = SRDieYard(camera: camera), d = yard.middle
        let spot = SRDieJudge(yard: yard, camera: camera, avoid: avoid, radius: Self.radius, heft: .standard, length: nil).place(x: 0, distance: d)
        let n = min(20, max(1, face))
        land(n, (DGVec3(spot.x, Self.floor, -spot.d), SRDieGeometry.rest(face: n, azimuth: atan2(-spot.x, spot.d))))
    }

    private mutating func land(_ face: Int, _ end: (position: DGVec3, rotation: SRQuat)) {
        position = end.position
        rotation = end.rotation
        track = nil; plan = nil; seek = nil; standing = nil; next = nil; hunt = nil; push = nil; early = nil; pending = nil; carry = nil; turning = nil
        mode = .resting
        lens.snap(away: true)
        heat = nil
        quiet = 0
        body.turn(to: face)
        body.settle(quick: reduced)
        if face == 20 { body.want(.twenty, 1, 60) }
        if reduced { body.finish() }
        beats.append(.settled(face: face))
    }

    /// 太久没有点数：飞回手里，可以再扔。
    mutating func comeBack() {
        guard mode != .hidden, mode != .dropping, mode != .returning else { return }
        track = nil; plan = nil; seek = nil; standing = nil; next = nil; hunt = nil; push = nil; early = nil; pending = nil; carry = nil
        body.darken()
        body.turn(to: 20)
        stays = false
        if reduced { lens.snap(away: false) }
        if reduced { position = home; rotation = stand; mode = .idle; beats.append(.home); return }
        from = (position, rotation)
        let far = SRDieMath.length(SRDieMath.sub(position, home))
        paceTime = 0.3 + min(0.3, far * 0.03)
        pace = 0
        mode = .returning
    }

    // MARK: 转身、字、光

    /// 1…4 把那一面朝人，5 是五瓣围成的那朵，0 转回 20。转到一半再叫就从那儿接着转。
    mutating func turn(toLuck count: Int, duration: Double) {
        let n = min(5, max(0, count))
        guard canGrab else { beats.append(.turned); return }
        let az = atan2(-position.x, -position.z), to = n == 5 ? SRDieGeometry.restCap(azimuth: az) : SRDieGeometry.rest(face: n == 0 ? 20 : n, azimuth: az)
        if mode == .resting { body.darken(); mode = .idle }
        stays = false
        if reduced { lens.snap(away: false) }
        body.turn(to: n == 0 ? 20 : n)
        stand = to
        if turning != nil { beats.append(.turned) }
        if reduced || duration <= 0 { turning = nil; rotation = to; beats.append(.turned); return }
        turning = (rotation, to, 0, max(0.08, duration))
    }

    /// 收干净，等下一次扔。
    mutating func reset() {
        body.darken()
        heat = nil
        if reduced { body.finish() }
        if mode == .resting { mode = .idle; stand = rotation; stays = true }
    }

    // MARK: 每一帧

    mutating func step(_ dt: Double) {
        guard visible, dt > 0 else { return }
        clock += dt
        quiet += dt
        switch mode {
        case .looping, .rolling: stepFlight(dt)
        case .held: stepHeld(dt)
        case .dropping: stepDrop(dt)
        case .returning: stepReturn(dt)
        case .idle, .resting: stepStand(dt)
        case .hidden: break
        }
        switch mode { case .looping, .rolling, .resting, .hidden: break; default: body.attend() }
        if reduced { lens.snap(away: away) } else { lens.step(dt, away: away) }
        body.tick(dt)
        body.lift = max(0, position.y - Self.floor) / (2 * Self.radius)
        body.sway(dt, position: position, rotation: rotation, still: reduced)
    }

    private mutating func stepFlight(_ dt: Double) {
        if track == nil, let find = seek {
            flight += dt
            if let push, flight < push.seconds {
                aloft += dt
                let s = push.pose(at: flight)
                position = s.position; rotation = s.rotation
                body.blaze(age: aloft, left: nil, number: nil)
                return
            }
            // 离手：后台这几十毫秒里找着的最好那一把；还没有就当场算。
            let over = flight - (push?.seconds ?? 0), found = early ?? hunt?.take()
            leave(found?.fits == true ? found! : Self.better(found, find.quick(seed: seed)), find)
            guard flying else { return }
            flight = over - dt
        }
        flight += dt
        aloft += dt
        defer { if flying { body.blaze(age: aloft, left: plan?.track.left(at: flight), number: plan?.face) } }
        guard var t = track, let find = seek else { return }
        if !landed && flight >= t.firstHit {
            landed = true
            // 落地了结果还没到：换成立起来转的那一把。空中那一段两把一模一样，差别从磕地这一下才开始。
            if plan == nil {
                t = standing ?? find.standing(after: t, seed: seed &+ 11, tries: 3)
                track = t; stood = true
            }
            standing = nil
        }
        if plan == nil && stood && flight >= flickAt(t) {
            // 快倒了还没到：宠物碰到它的这一刻，从这个位置、这个朝向再抛一次。
            let at = flickAt(t), from = t.pose(at: at), over = flight - at
            let again = SRDieSeek(thrown: SRDieThrow(velocityX: 0, velocityY: 0, start: from.position, rotation: from.rotation), camera: level, avoid: avoid)
            flicks += 1
            t = next ?? again.quick(seed: seed &+ UInt64(flicks) &* 7_368_787)
            begin(t, again)
            flight = over
            body.kick(0.8)
            beats.append(.flick)
        }
        let s = plan?.shown(at: flight) ?? t.pose(at: flight)
        position = s.position; rotation = s.rotation
        if !topped && flight >= t.apex { topped = true; beats.append(.top) }
        ring(t.hits)
        // 弹那一矮下落回来，才算立住了。
        if stood && !spun && flight >= t.firstHit + 0.25 { spun = true; if plan == nil { beats.append(.spin) } }
        if stood && spun && !reached && plan == nil && flight >= flickAt(t) - 0.9 { reached = true; beats.append(.reach(ms: max(0, flickAt(t) - flight) * 1000)) }
        if let p = plan {
            if !slowed && flight >= t.tenseAt {
                slowed = true
                body.want(.heat, 0.5, 3)
                beats.append(.slow(near: p.near))
            }
            // 差一点就停稳：20 那一面先压黑，数字已经亮着。
            if p.face == 20 && flight > p.duration - 0.13 { body.turn(to: 20); body.want(.twenty, 1, 30) }
            body.early(left: p.duration - flight, number: p.face)
            if flight >= p.duration { land(p.face, p.pose(at: p.duration)) }
        }
        // 结果没来就一轮一轮转、拨、再抛，自己不回手里；外面叫 returnToHand 才回。
    }

    private mutating func ring(_ hits: [SRDieTrack.Hit]) {
        while hit < hits.count && hits[hit].time <= flight {
            let h = hits[hit]
            // 头一下最响，里面的光至少亮到一半。
            body.kick(max(hit == 0 ? 0.5 : 0, 0.25 + h.strength * 0.75))
            beats.append(.hit(i: hit, k: h.strength, wall: h.wall, x: h.x, z: h.z, v: h.speed))
            hit += 1
        }
    }

    private mutating func stepHeld(_ dt: Double) {
        guard carry != nil else { return }
        charge *= exp(-dt * 1.1)
        carry!.step(toward: target, dt: dt)
        position = carry!.position
        if !reduced { rotation = carry!.rotation }
        let h = max(heat ?? 0, carry!.heat)
        body.want(.heat, 0.10 + 0.30 * h, 12); body.want(.seam, 0.22 * h, 10)
    }

    private mutating func stepDrop(_ dt: Double) {
        fall -= 62 * dt
        lift += fall * dt
        if lift <= 0 {
            lift = 0
            if fall < -5 {
                let v = SRDieMath.clamp(-fall / 24, 0.2, 1)
                body.kick(v)
                beats.append(.landed(strength: v))
                fall *= -0.34
            } else { fall = 0; mode = .idle }
        }
        position.y = Self.floor + lift + stepTurn(dt)   // 一边弹一边转
    }

    private mutating func stepReturn(_ dt: Double) {
        pace = min(1, pace + dt / paceTime)
        let e = SRDieMath.ease(pace)
        rotation = from.rotation.slerp(to: stand, e)
        var p = SRDieMath.mix(from.position, home, e)
        p.y = max(p.y + sin(pace * .pi) * 1.4, SRDieGeometry.drop(rotation) * Self.radius)
        position = p
        if pace >= 1 { position = home; rotation = stand; mode = .idle; beats.append(.home) }
    }

    /// 转身走一帧。转的时候角会往下戳，返回要抬高多少才不钻地。
    private mutating func stepTurn(_ dt: Double) -> Double {
        guard var t = turning else { return 0 }
        t.t = min(1, t.t + dt / t.time)
        guard t.t < 1 else { turning = nil; rotation = t.to; beats.append(.turned); return 0 }
        turning = t
        rotation = t.from.blend(to: t.to, SRDieMath.ease(t.t))
        return SRDieGeometry.drop(rotation) * Self.radius - Self.floor
    }

    /// 等着的时候光慢慢呼吸，转身时也不停。
    private mutating func breathe() { body.want(.heat, max(heat ?? 0, reduced ? 0.10 : 0.10 + 0.05 * sin(clock * 1.9)), 4) }

    private mutating func stepStand(_ dt: Double) {
        if turning != nil {
            position.y = Self.floor + stepTurn(dt)
            if mode == .idle { breathe() }
            return
        }
        guard mode == .idle else { return }
        breathe()
    }
}

/// 宠物那颗：放在它脚边，亮着、蹦一下、原地滚出一个新数。
struct SRDieRivalMotion: Sendable {
    private let full: Double
    /// 收走的时候缩小，零就不画。
    private(set) var size = 1.0
    var radius: Double { full * size }
    private(set) var position: DGVec3
    private(set) var rotation: SRQuat
    private(set) var number: Int
    var body: SRDieBody
    var camera: DGCamera
    var reduced = false
    var heat = 0.0
    private(set) var spot: DGGround
    private(set) var beats: [SRDieBeat] = []
    private var lift = 0.0, speed = 0.0, plan: SRDiePlan?, flight = 0.0, hit = 0, quiet = 0.0, dark = false
    private var sliding: (from: DGGround, to: DGGround, t: Double, time: Double)?

    /// scale 是和玩家那颗比有多大，网页是 1.34。
    init(skin: SRDieSkin, camera: DGCamera, number: Int, spot: DGGround, scale: Double = 1.34, lit: Bool = true) {
        self.camera = camera
        self.spot = spot
        self.number = number
        full = SRDieGeometry.radius * scale
        let face = number > 20 ? 20 : max(1, number)
        position = DGVec3(spot.x, SRDieGeometry.inner * SRDieGeometry.radius * scale, -spot.distance)
        rotation = SRDieGeometry.rest(face: face, azimuth: atan2(-spot.x, spot.distance))
        body = SRDieBody(skin: skin, clock: 5)
        body.turn(to: face)
        if number > 20 { body.setText(String(number), duration: 0) }
        if lit { body.settle(quick: true); body.finish() } else { dark = true }
    }

    var rolling: Bool { plan != nil }
    var isSliding: Bool { sliding != nil }
    var tempo: SRDieTempo {
        if plan != nil || sliding != nil || lift > 0 || speed > 0 || body.moving { return .lively }
        return reduced || quiet > 20 ? .still : .shimmer
    }

    mutating func drainBeats() -> [SRDieBeat] { let b = beats; beats.removeAll(keepingCapacity: true); return b }

    mutating func hop(_ v: Double) {
        guard !reduced, plan == nil else { return }
        quiet = 0
        speed = v
        lift = max(lift, 0.001)
        body.kick(0.35)
    }

    /// 被推着在地上挪到另一处，朝向不变，挪的时候照样能蹦。推到一半再叫就从那儿接着挪；减弱动态直接到位。
    mutating func slide(to: DGGround, seconds: Double) {
        guard plan == nil, to.x.isFinite, to.distance.isFinite, seconds.isFinite else { return }
        quiet = 0
        if reduced || seconds <= 0 { sliding = nil; stand(at: to) } else { sliding = (spot, to, 0, seconds) }
    }

    private mutating func stand(at: DGGround) { spot = at; position.x = at.x; position.z = -at.distance }

    /// nil 是平常亮着；dimmed 是熄下去。
    mutating func light(_ outcome: DGDieLight) {
        quiet = 0
        body.settle(quick: true)
        if outcome != .none { body.light(outcome, quick: true); body.want(.fill, 0.7); body.kick(0.8) } else { body.light(.none, quick: true); body.settle(quick: true) }
        if reduced { body.finish() }
    }

    mutating func shrink(_ size: Double) { quiet = 0; self.size = min(1, max(0, size)) }

    mutating func dim() {
        quiet = 0
        body.want(.lit, 0.3, 4); body.want(.fill, 0.1, 4); body.want(.seam, 0.1, 4); body.want(.heat, 0.06, 4)
        if reduced { body.finish() }
    }

    /// 它这一把怎么滚，后台算好再交给 roll。
    func rollPlan(to n: Int, seed: UInt64) -> SRDiePlan {
        let d = spot.distance, x = spot.x
        var yard = SRDieYard(camera: camera, near: d - 3.2 * radius, far: d + 1.6 * radius)
        yard.walls[0] = .init(x: 1, z: 0, offset: x - 2.6 * radius)
        yard.walls[1] = .init(x: -1, z: 0, offset: -x - 2.6 * radius)
        let heft = SRDieHeft.standard, k = (heft.g / 50 * radius / SRDieGeometry.radius).squareRoot(), from = position, turned = rotation
        let judge = SRDieJudge(yard: yard, camera: camera, avoid: [], radius: radius, heft: heft, length: nil)
        // 原地蹦一下滚个新数：抛得矮，物理是同一套。
        let track = SRDieSeek.search(judge, seed: seed, tries: 120) { r in
            func u(_ k: Double) -> Double { (Double.random(in: 0..<1, using: &r) - 0.5) * k }
            return SRDieLaunch(position: from, rotation: turned, velocity: DGVec3(u(5), 15 * k, u(4)), spin: DGVec3(u(26), u(10), u(26)), power: 0.4)
        }
        return SRDiePlan(track: track, face: n)
    }

    mutating func roll(to n: Int, plan p: SRDiePlan) {
        number = n
        quiet = 0
        body.darken()
        body.want(.heat, 0.4, 8)
        plan = p; sliding = nil
        flight = 0; hit = 0; lift = 0; speed = 0
        if reduced { finish() }
    }

    mutating func finish() {
        guard let p = plan else { return }
        let end = p.pose(at: p.duration)
        position = end.position; rotation = end.rotation
        spot = DGGround(distance: -end.position.z, x: end.position.x)
        plan = nil
        body.turn(to: p.face)
        if number > 20 { body.setText(String(number), duration: 0) }
        body.settle(quick: reduced)
        if reduced { body.finish() }
        beats.append(.settled(face: p.face))
    }

    mutating func step(_ dt: Double) {
        guard dt > 0 else { return }
        quiet += dt
        if var s = sliding {
            s.t = min(1, s.t + dt / s.time)
            let e = SRDieMath.ease(s.t)
            stand(at: DGGround(distance: s.from.distance + (s.to.distance - s.from.distance) * e, x: s.from.x + (s.to.x - s.from.x) * e))
            sliding = s.t < 1 ? s : nil
        }
        if let p = plan {
            flight += dt
            let s = p.shown(at: flight)
            position = s.position; rotation = s.rotation
            while hit < p.track.hits.count && p.track.hits[hit].time <= flight {
                let h = p.track.hits[hit]
                body.kick(0.25 + h.strength * 0.75)
                beats.append(.hit(i: hit, k: h.strength, wall: h.wall, x: h.x, z: h.z, v: h.speed))
                hit += 1
            }
            if flight >= p.duration { finish() }
        } else if lift > 0 || speed > 0 {
            speed -= 62 * dt
            lift += speed * dt
            if lift <= 0 {
                lift = 0
                body.kick(SRDieMath.clamp(-speed / 20, 0.1, 0.8))
                speed = speed < -5 ? speed * -0.34 : 0
            }
            position.y = SRDieGeometry.inner * radius + lift
        }
        if heat > 0 && !reduced { body.kick(heat * 0.5) }
        body.tick(dt)
        body.sway(dt, position: position, rotation: rotation, still: reduced)
    }
}
