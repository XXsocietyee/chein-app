// 只给画图用，不进产品。命令行里没有屏幕的节拍，手势没法按真的钟走，这里自己一帧一帧往前推。
// 推的是同一批 Logic 类型：SRPetTouch、SRPetBody、SRPetFlight、SRPetWalk、SRPetRoam、SRPetPuffs、SRPetClock。
// 替掉的是 SRPetTouchStage 和 SRPetController 里「谁先谁后」那几行；它们改了，这里要跟着改。画廊里走的是真的那两个。
import Foundation
@testable import L22StoryRun

struct SRPetDrawRig {
    let pet: DGPet, shape: SRPetShape, camera: DGCamera, home: DGGround, tall: Double, tone: SRGroundTone
    private var walk: SRPetWalk, body = SRPetBody(), puffs = SRPetPuffs(), hand: SRPetTouch, flight: SRPetFlight?, roam = SRPetRoam(now: 0), talk = SRPetTouchTalk()
    private var random = DGRandom(seed: 7), now = 0.0, roams: Bool, finger = (x: 0.0, y: 0.0)
    // SRPetController 的那几样
    private var clip = DGPetClip.idle, fixed: Int?, clipLeft: Double?, line: String?, lineLeft: Double?
    // SRPetPlayer 的那几样
    private var shown = (clip: DGPetClip.idle, elapsed: 0.0, fixed: Int?.none), old: (clip: DGPetClip, elapsed: Double, fixed: Int?)?, fading = SRPetClock.fade

    /// 走完一格的步子，返回停住那一刻。
    static func pose(_ id: String, pet: DGPet, tone: SRGroundTone, camera: DGCamera) -> SRPetDrawPose {
        let moves = StoryRunPetHand.moves(id) ?? []
        var rig = SRPetDrawRig(pet: pet, tone: tone, camera: camera, roams: moves.contains(.doze) || moves.contains(.up))
        for move in moves { rig.send(move); rig.frame(StoryRunPetHand.frame) }
        return rig.pose
    }

    private init(pet: DGPet, tone: SRGroundTone, camera: DGCamera, roams: Bool) {
        let at = StoryRunPetHand.stand(camera)
        self.pet = pet; shape = .of(pet); self.camera = camera; home = at.home; tall = at.tall; self.tone = tone; self.roams = roams
        walk = SRPetWalk(at: at.home); hand = SRPetTouch(shape: shape); body.isLight = tone.look == .stardust
    }

    private var hover: Double { body.isLight ? 0.7 + sin(now / 0.7) * 0.22 : 0 }
    private var scale: Double { camera.scale(at: walk.spot.distance) }
    private func locate(_ x: Double, _ y: Double) -> (u: Double, v: Double) {
        let at = camera.project(walk.spot), h = max(1, tall * at.scale)
        return ((x - at.x) / h, (at.y - (body.height + hover) * at.scale - y) / h)
    }

    // MARK: 手

    private mutating func send(_ move: StoryRunPetHand.Move) {
        let height = tall * scale, k = height / StoryRunPetHand.tall
        switch move {
        case .down(let u, let v):
            let at = camera.project(walk.spot), low = locate(at.x, at.y).v * height
            finger = StoryRunPetHand.point(u: u, v: v, foot: (at.x, at.y + low), height: height, shape: shape)
            hand.down(finger.x, finger.y, now: now)
            if flight == nil, walk.isWalking { let here = walk.spot; walk.jump(to: here); apply() }
            if roam.touched(now: now) { play(.idle, nil) }
            let p = locate(finger.x, finger.y)
            body.press(u: p.u, v: p.v); look()
        case .by(let dx, let dy):
            let from = finger
            finger.x += dx * k; finger.y += dy * k
            let p = locate(finger.x, finger.y), inside = SRPetTouch.isInside(u: p.u, v: p.v, shape: shape), acts = hand.move(finger.x, finger.y, inside: inside, now: now)
            if !hand.isLifted {
                look()
                if inside, !hand.isStill { body.stroke(u: p.u, v: p.v, du: (finger.x - from.x) / height, dv: -(finger.y - from.y) / height) }
            }
            run(acts)
        case .up:
            let p = locate(finger.x, finger.y)
            body.release()
            run(hand.up(u: p.u, v: p.v, scale: scale, now: now)); _ = roam.touched(now: now)
        case .say: speak(StoryRunPetHand.line(pet), moving: true)
        case .stroll: walk.go(to: DGGround(distance: home.distance + 6, x: home.x + 1.5), speed: 24); apply()
        case .doze: now += SRPetRoam.sleepAfter
        case .rest: break
        }
    }
    private mutating func look() { body.look(toward: (finger.x - camera.project(walk.spot).x) / max(1, tall * scale)) }

    private mutating func run(_ acts: [SRPetTouch.Act]) {
        for act in acts {
            switch act {
            case .tap(_, let times, _):
                let p = locate(finger.x, finger.y), part = shape.part(at: p.v)
                body.poke(part, u: p.u, v: p.v, right: p.u > 0, times: times)
                if part == .belly { play(.poke, 1) }
                roam.busy(until: now + 1.3); say(SRPetTouch.topic(part, times: times), moving: part != .belly)
            case .rubBegan: play(.sleep, nil)
            case .rubbed:
                let p = locate(finger.x, finger.y)
                puffs.add(1, at: DGGround(distance: walk.spot.distance - 0.3, x: walk.spot.x + p.u * tall), height: body.height + p.v * tall, small: true, color: shape.fur, using: &random)
            case .rubPurr: say(.rub)
            case .rubEnded: play(.cheer, 1.1); body.hop(1); roam.busy(until: now + 1.2)
            case .lifted: flight = nil; body.lift(); clip = .cheer; fixed = 5; clipLeft = nil; apply(); say(.lift)
            case .dropped(let side, let away, let up): flight = SRPetFlight(from: walk.spot, height: body.height, side: side, away: away, up: up, floats: body.isLight)
            case .swiped: break
            }
        }
    }
    private mutating func landed(_ topic: SRPetTopic) {
        flight = nil; body.land()
        puffs.add(6, at: walk.spot, height: 0, small: false, color: SRGroundRGB(hex: tone.ground).mixed(.white, 0.4).hex, using: &random)
        let show = SRPetFlight.show(topic)
        play(show.clip, show.seconds); say(topic)
        _ = roam.touched(now: now); roam.busy(until: now + max(1, show.seconds))
    }

    // MARK: 一帧，先后照 SRPetController.step

    private mutating func frame(_ dt: Double) {
        now += dt
        if hand.isDown { run(hand.hold(now: now)) }
        if hand.isLifted {
            let k = 1 - exp(-dt * 16), to = (x: (finger.x - camera.width / 2) / scale + camera.pan, height: max(0, DGCamera.eye - (finger.y - camera.horizon) / scale - tall * 0.82 * shape.tall / 0.98))
            let here = walk.spot, step = (to.x - here.x) * k
            walk.jump(to: DGGround(distance: here.distance, x: here.x + step)); body.carry(height: body.height + (to.height - body.height) * k, sideSpeed: step / dt, dt: dt)
        } else if var f = flight {
            let hit = f.step(dt)
            flight = f; walk.jump(to: f.spot); body.fly(height: f.height)
            if hit { landed(SRPetFlight.landing(peak: f.peak, fromHome: hypot(f.spot.x - home.x, f.spot.distance - home.distance))) }
        } else if !hand.isDown, roams {
            switch roam.tick(now: now, dt: dt, spot: walk.spot, home: home, isWalking: walk.isWalking, reduced: false, using: &random) {
            case .walk(let to, let speed)?: walk.go(to: to, speed: speed); apply()
            case .sniff(let seconds)?: play(.sniff, seconds)
            case .sleep?: play(.sleep, nil)
            case nil: break
            }
        }
        let wasWalking = walk.isWalking, rate = wasWalking ? walk.rate : 1
        if wasWalking {
            walk.step(dt); set(walk.isWalking ? walk.clip : clip, walk.isWalking ? nil : fixed)
        } else if let left = clipLeft {
            clipLeft = left - dt
            if left <= dt { clipLeft = nil; clip = .idle; fixed = nil; set(.idle, nil) }
        }
        if let left = lineLeft { lineLeft = left - dt; if left <= dt { line = nil; lineLeft = nil } }
        body.step(dt); puffs.step(dt)
        shown.elapsed += dt * rate; old?.elapsed += dt; fading += dt
        if fading >= SRPetClock.fade { old = nil }
    }
    private mutating func play(_ next: DGPetClip, _ seconds: Double?) { clip = next; fixed = nil; clipLeft = seconds; apply() }
    private mutating func apply() { if walk.isWalking { set(walk.clip == .idle ? .walkf : walk.clip, nil) } else { set(clip, fixed) } }
    private mutating func set(_ next: DGPetClip, _ frame: Int?) {
        defer { shown.fixed = frame }
        guard next != shown.clip else { return }
        old = shown; shown = (next, 0, nil); fading = 0
    }

    // MARK: 说话

    private mutating func say(_ topic: SRPetTopic, moving: Bool = false) { if let words = talk.line(topic, pet: pet, now: now) { speak(words, moving: moving || topic == .wake) } }
    private mutating func speak(_ words: String, moving: Bool) {
        let seconds = SRPetTouchTalk.seconds(words)
        line = pet.fill(words); lineLeft = seconds
        if moving, !hand.isLifted, flight == nil { let mouth = min(1.6, seconds); play(.talk, mouth); roam.busy(until: now + mouth) }
    }

    private var pose: SRPetDrawPose {
        let clock = SRPetClock(), mix = clock.blend(elapsed: fading)
        func layer(_ l: (clip: DGPetClip, elapsed: Double, fixed: Int?), _ alpha: Double) -> SRPetDrawPose.Layer { .init(clip: l.clip, frame: l.fixed ?? clock.frame(l.clip, elapsed: l.elapsed, reduced: false), alpha: alpha) }
        return SRPetDrawPose(pet: pet, camera: camera, place: .make(camera: camera, spot: walk.spot, tall: tall, body: body, shape: shape, hover: hover), body: body, isFlipped: walk.isWalking && walk.isFlipped,
                             layers: old.map { [layer($0, mix.old), layer(shown, mix.new)] } ?? [layer(shown, 1)], puffs: puffs, wet: tone.wet, time: now, line: line)
    }
}
