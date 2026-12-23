#if canImport(UIKit)
import SwiftUI
import UIKit

/// 服务器那一头。deed 和 state 回的都是整份一局状态，这里只要两样。
@MainActor protocol SRPetModeServer: AnyObject {
    func deed(stop: Int) async throws -> SRPetModeRecord
    func state() async throws -> SRPetModeRecord
}
struct SRPetModeRecord: Equatable, Sendable { var deeds: [Int], gifts: [SRPetModeGift] }

/// 一局里一直在的那一份：走到哪一步、几块饼干、跟服务器说到哪了。画面是 SRPetModeScene，进去才建，出来就扔。
@MainActor final class SRPetModeStage: ObservableObject {
    let pet: DGPet, look: DGLook, tone: SRGroundTone, colors: SRPetModeColors, level: Int
    @Published private(set) var stop: SRPetModeStop
    @Published private(set) var machine: SRPetModeMachine
    @Published private(set) var scene: SRPetModeScene?
    /// 这一站赢来的东西；还没问清楚时是 nil。
    @Published private(set) var gift: SRPetModeGift?
    @Published private(set) var needsRetry = false
    let corner: SRPetModeCornerStage

    weak var server: SRPetModeServer?
    weak var feel: DGFeelSink? { didSet { corner.feel = feel; scene?.feel = feel } }
    /// 回到故事：把读到的位置原样还给故事页。
    var onReturn: (String?) -> Void = { _ in }
    /// 服务器给了东西：外面去刷新那三个数和提示。
    var onGift: (SRPetModeGift) -> Void = { _ in }

    private var session: SRPetModeDeed, talk = SRPetModeTalk(), work: Task<Void, Never>?

    /// deeds：服务器记着的、已经和它一起做成的站。
    init(stop: SRPetModeStop, pet: DGPet, tone: SRGroundTone, level: Int = 0, deeds: [Int] = [], isStowed: Bool = false) {
        self.stop = stop; self.pet = pet; look = tone.look; self.tone = tone; colors = SRPetModeColors(tone); self.level = level
        let done = deeds.contains(stop.number)
        machine = SRPetModeMachine(leg: stop.leg, hasPart: done, isDone: done, isStowed: isStowed)
        session = SRPetModeDeed(stop: stop.number, isRecorded: done)
        corner = SRPetModeCornerStage(pet: pet)
        corner.isTucked = isStowed
    }

    /// 故事页读到哪了，进去以前告诉它。
    func remember(reading anchor: String?) { machine.readingAnchor = anchor }
    /// 定位来了新的数。
    func update(metersLeft: Int) { send(.distance(metersLeft)); stop.leg.metersLeft = metersLeft }
    /// 这一站走完，换下一站。
    func move(to next: SRPetModeStop, deeds: [Int]) {
        guard next.number != stop.number else { return }
        let done = deeds.contains(next.number)
        work?.cancel(); stop = next; gift = nil; needsRetry = false
        session = SRPetModeDeed(stop: next.number, isRecorded: done); machine.move(to: next.leg, hasPart: done, isDone: done)
        scene?.changeLeg(next, machine: machine)
    }

    func line(_ topic: SRPetModeTopic) -> String { talk.line(topic, pet: pet) }

    func send(_ event: SRPetModeEvent) {
        let effects = machine.send(event)
        for effect in effects { run(effect) }
        scene?.sync(machine)
    }

    private func run(_ effect: SRPetModeEffect) {
        switch effect {
        case .enter: feel?.feel(.tap, strength: 1); scene = SRPetModeScene(stage: self); scene?.feel = feel
        case .exit: scene?.close(); scene = nil; corner.rest()
        case .restoreReading(let anchor): onReturn(anchor)
        case .tuck: corner.isTucked = true; feel?.feel(.tap, strength: 1)
        case .untuck: corner.isTucked = false; corner.hello()
        case .say(let topic): if let scene { scene.say(topic) } else { corner.say(line(topic)) }
        case .sayNear(let object): if let line = SRPetModeLines.near(object: object) { scene?.say(line: line) }
        case .sniff: scene?.act(.sniff, 2.2)
        case .cheer: scene?.arrive()
        case .dig: scene?.dig()
        case .takePart: scene?.takePart()
        case .touched: break
        case .throwBall: scene?.throwBall()
        case .eat: scene?.eat()
        case .startGame(let game): scene?.start(game)
        case .stopGame: scene?.stopGame()
        case .sendDeed: run(session.won())
        }
    }

    // MARK: 赢了告诉服务器

    func retry() { needsRetry = false; run(session.retry()) }

    private func run(_ effects: [SRPetModeDeed.Effect]) {
        needsRetry = session.phase == .waiting
        for effect in effects {
            switch effect {
            case .submit(let stop): ask { try await $0.deed(stop: stop) }
            case .refetchState: ask { try await $0.state() }
            case .show(let g): gift = g; if let g { onGift(g); if g.n > 0 { feel?.feel(.gain, strength: 1) } }
            }
        }
    }
    private func ask(_ call: @escaping @MainActor (SRPetModeServer) async throws -> SRPetModeRecord) {
        guard let server else { run(session.failed()); return }
        let number = stop.number
        work = Task { [weak self] in
            let answer = try? await call(server)
            guard let self, !Task.isCancelled, self.stop.number == number else { return }
            if let answer { self.run(self.session.received(deeds: answer.deeds, gifts: answer.gifts)) } else { self.run(self.session.failed()) }
        }
    }
    /// 整个故事页关掉时叫一次。
    func shutdown() { work?.cancel(); scene?.close(); scene = nil; corner.stop() }
}

/// 每一帧都变的几样单放一处，免得按钮、文字跟着一起重算。
@MainActor final class SRPetModeWorld: ObservableObject {
    @Published var scroll = SRGroundScroll()
    @Published var light: SRGroundLight
    @Published var frame = 0
    /// 宠物离地多高、歪多少：被拎起来、在垫子上跳的时候整层往上挪。
    @Published var petLift = 0.0
    init(light: SRGroundLight) { self.light = light }
}

/// 宠物这一面正在演的一场。
@MainActor final class SRPetModeScene: ObservableObject {
    struct Outcome: Equatable { var win: Bool, first: Bool }
    /// 台子由 stage 拿着，这里不再反过来抓住它。
    private weak var stage: SRPetModeStage?
    private let look: DGLook, level: Int
    let pet: SRPetController, world: SRPetModeWorld
    weak var feel: DGFeelSink? { didSet { pet.feel = feel } }
    @Published private(set) var round: (any SRPetModeRound)?
    @Published private(set) var kit: SRPetModeKitContent?
    @Published private(set) var outcome: Outcome?
    @Published private(set) var meter = SRPetModeMeter.none
    @Published private(set) var button: SRPetModeButton?
    @Published private(set) var hasFinder = false
    @Published private(set) var isBallOut = false
    @Published private(set) var holdsPart = false
    @Published private(set) var flashes = 0
    @Published private(set) var isReady = false
    private(set) var camera = DGCamera(width: 393, height: 852)
    private(set) var time = 0.0, photos: [Image] = [], ghost: Image?
    var reduced = false { didSet { pet.reduced = reduced } }

    private enum Job: Equatable { case none, dig(DGGround, since: Double?), fetch, back, visit(DGGround), home }
    private var job = Job.none, waitUntil = 0.0, idleSince = 0.0, isLuring = false
    private var hand = SRPetModeHand(), isTouching = false, touchStart = CGPoint.zero, flight: SRPetModeFlight?, ball: SRPetModeBall?, lifted = 0.0
    private var shown = 0.0, isWalking = false, owesPart = false, partFly: (from: CGPoint, at: Double)?, eating: Double?, saidAt = -9.0
    private var puffs: [(spot: DGGround, height: Double, at: Double)] = [], ring: (spot: DGGround, at: Double, big: Double)?
    private var nudge = DGNudge(), lastCue: SRPetModeCue?, cueUntil = 0.0, ringAt = 0.0
    private var later: [(at: Double, what: () -> Void)] = [], link: CADisplayLink?, last = 0.0, random: DGRandom, seed: UInt64
    private var machine: SRPetModeMachine, stop: SRPetModeStop, advancedBefore = 0.0, walkTold: DGGround?

    static let road = 130.0, end = 27.0

    init(stage: SRPetModeStage) {
        self.stage = stage; look = stage.look; level = stage.level; machine = stage.machine; stop = stage.stop
        let start = UInt64.random(in: 1...UInt64.max), body = SRPetController(pet: stage.pet, camera: DGCamera(width: 393, height: 852))
        seed = start; random = DGRandom(seed: start); pet = body
        world = SRPetModeWorld(light: SRGroundLight(die: nil, pet: body.spot, air: true))
        pet.onMove = { [weak self] spot in self?.world.light.pet = spot }
        pet.player.warm([.walkb, .walkf, .walks, .walkq, .walk, .walkr, .sniff, .cheer, .poke, .sad, .sleep])
    }

    // MARK: 尺寸和站位

    private var shrink: Double { min(1.05, max(0.62, camera.height / 844)) }
    private var isHere: Bool { machine.phase == .arrived || machine.phase == .playing || machine.phase == .solved }
    /// 平时站中间，到了往左让一让，把东西露出来。
    private var home: DGGround {
        let d = camera.distance(atScreenY: camera.line(0.99))
        return DGGround(distance: d, x: isHere && !isPlaying ? (0.29 - 0.5) * camera.width * d / camera.focal : 0)
    }
    private var tall: Double { (isHere ? 186 : 232) * shrink * camera.distance(atScreenY: camera.line(0.99)) / camera.focal }
    var isPlaying: Bool { round != nil || kit != nil || outcome != nil }
    private var floats: Bool { look == .stardust }

    func resize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size.width != camera.width || size.height != camera.height || !isReady else { return }
        camera = DGCamera(width: size.width, height: size.height); pet.camera = camera
        if !isReady {
            isReady = true; shown = Self.road * machine.walked
            pet.tall = tall; pet.put(at: DGGround(distance: home.distance + 3, x: home.x)); pet.walk(to: home, speed: 20)
        } else if round != nil { startRound() } else { pet.tall = tall; pet.put(at: home) }   // 转了屏，小游戏的台子得重摆
    }

    func sync(_ next: SRPetModeMachine) {
        machine = next
        // 赢是从外面说的（不是这里玩出来的），画面也要跟上。
        if next.phase == .solved, outcome == nil { present(win: true, first: true) }
    }
    func changeLeg(_ next: SRPetModeStop, machine: SRPetModeMachine) {
        stopGame(); stop = next; self.machine = machine; shown = Self.road * machine.walked; holdsPart = false; owesPart = false; partFly = nil; job = .none; nudge.reset()
    }

    // MARK: 开和关

    func open() {
        guard link == nil else { return }
        last = 0
        let l = CADisplayLink(target: SRPetModeTick(self), selector: #selector(SRPetModeTick.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
    }
    func pause() { link?.invalidate(); link = nil; touchCancelled() }
    func close() { pause(); later = []; round = nil; kit = nil; photos = []; ghost = nil; pet.onMove = { _ in }; pet.say(nil, duration: nil) }

    // MARK: 说话和动作

    func say(_ topic: SRPetModeTopic) { if topic == .lift || time - saidAt > 0.7 || saidAt < 0, let line = stage?.line(topic) { say(line: line) } }
    func say(line: String) { saidAt = time; pet.say(line, duration: SRPetModeTalk.seconds(line)) }
    func act(_ clip: DGPetClip, _ seconds: Double) { job = .none; pet.play(clip, duration: seconds); waitUntil = time + seconds; idleSince = time }

    func arrive() {
        if case .dig = job {} else { job = .home }
        pet.play(.cheer, duration: 1.5); waitUntil = time + 1.5; feel?.feel(.win, strength: 1); nudge.reset()
    }
    /// 它自己跑过去刨。
    func dig() { owesPart = true; job = .dig(DGGround(distance: home.distance + 2.4, x: isHere ? -1.4 : 2.8), since: nil) }
    func takePart() {
        let p = camera.project(pet.spot, height: pet.tall * 1.3)
        if holdsPart, !reduced { partFly = (CGPoint(x: p.x, y: p.y), time) }
        holdsPart = false; owesPart = false; if case .dig = job { job = .none }
        pet.play(.poke, duration: 0.7); feel?.feel(.gain, strength: 1); idleSince = time
    }
    /// 手指甩得多快，松手那一刻先记下来，点每毫秒。
    var aim: (side: Double, up: Double)?
    func throwBall() {
        let (side, up) = aim ?? (side: 0, up: 1.1)
        aim = nil
        guard ball == nil, !isPlaying, flight == nil, !hand.isLifted else { return }
        ball = SRPetModeBall(side: side, up: up, floats: floats); isBallOut = true; job = .fetch; walkTold = nil; feel?.feel(.dieThrow, strength: 0.6)
        if reduced { ball = nil; isBallOut = false; job = .none; act(.cheer, 1.5); say(.fetch) }
    }
    func lure(_ on: Bool) { isLuring = on; idleSince = time; if on, job != .fetch, job != .back { job = .none; pet.play(.sniff, duration: nil) } else if !on { pet.play(.idle, duration: nil) } }
    func eat() {
        job = .none; eating = time; pet.hop(2); pet.play(.poke, duration: 1.1); waitUntil = time + 1.1
        for t in [0.52, 0.7, 0.88] { after(t) { [weak self] in guard let self else { return }; self.pet.squash(-2.4); self.feel?.feel(.tap, strength: 1); self.puff(self.pet.spot, self.pet.tall * 0.4) } }
        after(0.9) { [weak self] in self?.eating = nil; self?.say(.eat) }
    }
    private func after(_ seconds: Double, _ what: @escaping () -> Void) { later.append((time + seconds, what)) }
    private func puff(_ spot: DGGround, _ height: Double = 0.3) { guard !reduced else { return }; puffs.append((spot, height, time)); if puffs.count > 16 { puffs.removeFirst() } }

    // MARK: 小游戏

    func start(_ game: SRPetModeGame) {
        ball = nil; isBallOut = false; job = .none; flight = nil; holdsPart = false; outcome = nil; photos = []; eating = nil; later = []
        pet.say(nil, duration: nil)
        if game.isKit { kit = stop.kit } else { startRound() }
    }
    private func startRound() {
        seed &+= 1
        guard var r = SRPetModeRounds.make(stop, camera: camera, level: level, seed: seed) else { return }
        if stop.leg.playable == .fit { ghost = picture() }
        r.base.pet = r.start; pet.tall = r.tall; pet.put(at: r.start); r.begin()
        advancedBefore = 0; lastCue = nil; nudge.reset(); outcome = nil; idleSince = time
        round = r; publish(r); handle(&r)
        if outcome == nil { round = r }
    }
    /// 没赢，再来一局；赢过了再玩也走这里。
    func again() { if machine.phase == .solved { stage?.send(.pick) } else if let game = stop.leg.playable { start(game) } }
    func stopGame() {
        round = nil; kit = nil; outcome = nil; meter = .none; button = nil; hasFinder = false; world.petLift = 0; photos = []; ghost = nil; lastCue = nil
        pet.play(.idle, duration: nil); job = .home; idleSince = time; nudge.reset()
    }
    func press() { edit { $0.press() } }
    func hold(_ on: Bool) { edit { $0.hold(on) } }
    func assist() { edit { $0.assist() } }
    private func edit(_ change: (inout any SRPetModeRound) -> Void) {
        guard var r = round else { return }
        change(&r); round = r; handle(&r); if outcome == nil, round != nil { round = r }
    }
    /// 动手模块做成了。
    func kitSolved() { kit = nil; finish(true) }

    private func publish(_ r: any SRPetModeRound) {
        if meter != r.meter { meter = r.meter }
        if button != r.button { button = r.button }
        if hasFinder != r.hasFinder { hasFinder = r.hasFinder }
    }
    private func handle(_ r: inout any SRPetModeRound) {
        for s in r.base.drain() {
            switch s {
            case .clip(let c, let d): pet.play(c, duration: d)
            case .hold(let c, let f): pet.hold(c, frame: f)
            case .hop(let h): if (r.ride?.height ?? 0) == 0 { pet.hop(h) }
            case .squash(let a): pet.squash(a)
            case .lean(let a): pet.lean(a)
            case .walk(let to, let speed): pet.walk(to: to, speed: speed)
            case .put(let at): pet.put(at: at)
            case .say(let t): say(t)
            case .feel(let f): feel?.feel(f, strength: 1)
            case .flash: if let p = picture() { photos.append(p); if photos.count > 4 { photos.removeFirst() } }; if !reduced { flashes += 1 }
            case .speak(let words): if UIAccessibility.isVoiceOverRunning { UIAccessibility.post(notification: .announcement, argument: words) }
            case .end(let win): publish(r); finish(win)
            }
        }
    }
    private func finish(_ win: Bool) {
        present(win: win, first: win && !machine.isDone)
        if win { stage?.send(.gameSolved) }
    }
    private func present(win: Bool, first: Bool) {
        round = nil; kit = nil; meter = .none; button = nil; hasFinder = false; world.petLift = 0; lastCue = nil
        pet.tall = 4.1 * shrink; pet.put(at: DGGround(distance: camera.distance(atScreenY: camera.line(0.9)), x: 0))
        outcome = Outcome(win: win, first: first)
        if win { pet.play(.cheer, duration: 3.6); pet.hop(3); feel?.feel(.answerRight, strength: 1); saidAt = -9 } else { pet.play(.sad, duration: 2.6); feel?.feel(.lose, strength: 1) }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
    #if DEBUG
    func previewLoss() { finish(false) }
    #endif
    /// 宠物现在这一格，剪下来当照片和影子。
    private func picture() -> Image? {
        guard let l = pet.player.layers.last else { return nil }
        let w = Double(l.image.width), h = Double(l.image.height), r = CGRect(x: l.unit.minX * w, y: l.unit.minY * h, width: l.unit.width * w, height: l.unit.height * h)
        return l.image.cropping(to: r).map { Image(decorative: $0, scale: 1) }
    }

    // MARK: 手指

    func touch(_ at: CGPoint, start: CGPoint) {
        if round != nil {
            let first = !isTouching; isTouching = true
            edit { if first { $0.down(start.x, start.y) }; $0.move(at.x, at.y) }
            return
        }
        guard kit == nil, outcome == nil else { return }
        if !isTouching {
            isTouching = true; touchStart = start; idleSince = time
            let t = pet.place.touch
            if job != .back, CGRect(x: t.x - 6, y: t.y - 6, width: t.width + 12, height: t.height + 14).contains(start) { hand.down(start.x, start.y, now: time) }
        }
        guard hand.isDown else { return }
        let t = pet.place.touch, inside = CGRect(x: t.x - 4, y: t.y - 4, width: t.width + 8, height: t.height + 8).contains(at), before = hand.point
        run(hand.move(at.x, at.y, inside: inside, now: time))
        if inside, !hand.isLifted { let by = Double(at.x) - before.x; pet.lean(min(0.5, max(-0.5, by * 0.02))) }
    }
    func released(_ at: CGPoint) {
        guard isTouching else { return }
        isTouching = false
        if round != nil { edit { $0.up(at.x, at.y) }; return }
        if hand.isDown {
            let t = pet.place.touch, h = max(1, t.height)
            let u = (Double(at.x) - t.x - t.width / 2) / h, v = (t.y + t.height - Double(at.y)) / h
            run(hand.up(u: u, v: v, scale: camera.scale(at: pet.spot.distance), now: time)); return
        }
        if hypot(at.x - touchStart.x, at.y - touchStart.y) <= 10 { tap(at) }
    }
    func touchCancelled() { guard isTouching else { return }; isTouching = false; if round != nil { edit { $0.up(-1, .infinity) } }; run(hand.cancel()) }

    private func run(_ acts: [SRPetModeHand.Act]) {
        for a in acts {
            switch a {
            case .tap(let zone, let times, let right):
                // 正跑过去刨的时候只是戳它，刨到了再点才是收下。
                let had = machine.hasPart
                if !owesPart { stage?.send(.tapPet) }
                if machine.hasPart != had { continue }
                poke(zone, times, right)
            case .rubBegan: job = .none; pet.play(.sleep, duration: nil)
            case .rubbed: feel?.feel(.tap, strength: 1); puff(pet.spot, pet.tall * 0.6)
            case .rubPurr: say(.rub)
            case .rubEnded: pet.play(.cheer, duration: 1.1); pet.hop(1); waitUntil = time + 1.2
            case .lifted:
                if holdsPart { stage?.send(.pick); _ = hand.cancel(); continue }
                job = .none; pet.hold(.cheer, frame: 5); pet.squash(4); feel?.feel(.dieGrab, strength: 1); say(.lift)
            case .dropped(let side, let away, let up):
                if reduced { lifted = 0; world.petLift = 0; pet.play(.idle, duration: nil); job = .home; say(.land) } else { flight = SRPetModeFlight(from: pet.spot, height: lifted, side: side, away: away, up: up, floats: floats) }
            }
        }
    }
    private func poke(_ zone: SRPetModeHand.Zone, _ times: Int, _ right: Bool) {
        let side = right ? -1.0 : 1.0
        switch zone {
        case .head: pet.squash(-3.4)
        case .foot: pet.hop(2)
        case .belly: pet.lean(side); pet.squash(-1.6); pet.play(.poke, duration: 1); pet.hop(times > 2 ? 3 : 0)
        }
        job = .none; waitUntil = time + 1.3; idleSince = time; feel?.feel(.tap, strength: 1); say(SRPetModeHand.topic(zone, times: times))
    }
    /// 旁白里戳一下、摸一摸。
    func pokeForVoice() { let had = machine.hasPart; if !owesPart { stage?.send(.tapPet) }; if machine.hasPart == had { poke(.belly, 1, true) } }
    func rubForVoice() { say(.rub); pet.play(.cheer, duration: 1.1) }

    private func tap(_ point: CGPoint) {
        let at = SRPetModePoint(point.x, point.y)
        if let prop = standing {
            let size = SRPetModeProp(stop).size, p = camera.project(prop.spot), h = size.height * prop.scale * p.scale, w = max(30, size.width * prop.scale * p.scale / 2)
            if abs(at.x - p.x) < w, at.y > p.y - h - 12, at.y < p.y + 14 {
                if isHere { stage?.send(.pick) } else if !machine.hasLocation { stage?.send(.arrive) } else { say(.far) }
                return
            }
        }
        guard at.y > camera.horizon + 30, job != .fetch, job != .back else { return }
        let d = min(60, max(9, camera.distance(atScreenY: at.y))), spot = DGGround(distance: d, x: (at.x - camera.width / 2) * d / camera.focal)
        if case .dig = job { return }
        guard !holdsPart else { return }
        job = .visit(spot); ring = (spot, time, 1); idleSince = time
    }

    // MARK: 一帧

    fileprivate func tick(_ now: Double) {
        let dt = last == 0 ? 0 : min(0.09, max(0, now - last))
        last = now
        guard dt > 0, isReady else { return }
        time += dt
        if !later.isEmpty { let due = later.filter { $0.at <= time }; if !due.isEmpty { later.removeAll { $0.at <= time }; due.forEach { $0.what() } } }
        puffs.removeAll { time - $0.at > 0.6 }
        if let r = ring, time - r.at > 0.6 { ring = nil }
        if let f = partFly, time - f.at > 0.55 { partFly = nil }
        if round != nil { stepRound(dt) } else if kit == nil, outcome == nil { walkRoad(dt); stepHand(dt); stepBall(dt); if flight == nil, !hand.isDown || !hand.isLifted { think(dt) } }
        world.frame &+= 1
    }

    private func stepRound(_ dt: Double) {
        guard var r = round else { return }
        r.base.pet = pet.spot; r.step(dt)
        // 跳的那种，过一会儿再指同一块就指错了，所以只示范当下的。
        if let c = r.cue, !(r is SRPetModeHop) { lastCue = c }
        round = r; handle(&r)
        guard outcome == nil else { return }
        round = r; publish(r)
        if let ride = r.ride { pet.put(at: ride.spot); world.petLift = ride.height * camera.scale(at: ride.spot.distance) } else if world.petLift != 0 { world.petLift = 0 }
        let moved = r.advanced - advancedBefore
        if moved > 0 { advancedBefore = r.advanced; world.scroll.walk(frames: moved / SRGroundScroll.unitsPerFrame, spot: DGGround(distance: 9, x: 0), now: CACurrentMediaTime()) }
        if nudge.tick(now: time, busy: isTouching) { cueUntil = time + 2.4 }
    }

    /// 玩家走近了，地往后退，它走在前面。脚和地一个步子。
    private func walkRoad(_ dt: Double) {
        let target = Self.road * machine.walked
        if reduced || target < shown - 1 { shown = target }
        // 定位一下跳出去很远：中间那段不补，只走最后一截。
        if target - shown > 12 { shown = target - 12 }
        // 到了以后它缩小一点，给东西让地方；慢慢变，不跳。
        if abs(pet.tall - tall) > 0.01 { pet.tall += (tall - pet.tall) * (reduced ? 1 : 1 - exp(-dt * 4.5)) }
        let gap = target - shown, moving = gap > 0.02 && !hand.isLifted && flight == nil
        if moving {
            let step = min(gap, dt * SRGroundScroll.clipRate * SRGroundScroll.unitsPerFrame)
            shown += step; world.scroll.walk(frames: step / SRGroundScroll.unitsPerFrame, spot: pet.spot, now: CACurrentMediaTime())
        }
        guard moving != isWalking else { return }
        isWalking = moving
        guard job == .none, time > waitUntil, !hand.isDown, !holdsPart else { return }
        pet.play(moving ? .walkb : .idle, duration: nil); idleSince = time
    }

    private func stepHand(_ dt: Double) {
        if hand.isDown {
            run(hand.hold(now: time))
            if hand.isLifted {
                let d = pet.spot.distance, k = camera.scale(at: d), at = hand.point, e = 1 - exp(-dt * 16)
                let x = (at.x - camera.width / 2) / k, y = max(0, DGCamera.eye - (at.y - camera.horizon) / k - pet.tall * 0.82), dx = (x - pet.spot.x) * e
                lifted += (y - lifted) * e; pet.put(at: DGGround(distance: d, x: pet.spot.x + dx)); pet.lean(-dx * 0.3); world.petLift = lifted * k
            }
        }
        guard var f = flight else { return }
        let landed = f.step(dt)
        flight = f; pet.put(at: f.spot); lifted = f.height; world.petLift = f.height * camera.scale(at: f.spot.distance)
        guard landed else { return }
        flight = nil; lifted = 0; world.petLift = 0
        let topic = SRPetModeFlight.landing(peak: f.peak, fromHome: hypot(f.spot.x - home.x, f.spot.distance - home.distance))
        pet.squash(-7); puff(f.spot); feel?.feel(.dieBounce, strength: 1); pet.play(topic == .drop ? .sad : .poke, duration: 1); say(topic)
        job = .home; waitUntil = time + 1; idleSince = time + 1
    }

    private func stepBall(_ dt: Double) {
        guard var b = ball, job != .back else { return }
        let hit = b.step(dt)
        if hit > 0 { feel?.feel(.dieBounce, strength: min(1, hit / 24)); puff(b.spot) }
        ball = b
    }

    private func go(_ to: DGGround, _ speed: Double) -> Bool {
        if hypot(pet.spot.x - to.x, pet.spot.distance - to.distance) < 0.7 { walkTold = nil; return true }
        if let told = walkTold, hypot(told.x - to.x, told.distance - to.distance) < 0.3, pet.walk.isWalking { return false }
        walkTold = to; pet.walk(to: to, speed: speed)
        return false
    }

    /// 它自己在想什么：刨、追球、送球、溜达、打盹。
    private func think(_ dt: Double) {
        switch job {
        case .dig(let spot, let since):
            guard let since else {
                if go(spot, 22) { job = .dig(spot, since: time); pet.play(.sniff, duration: nil) }
                return
            }
            if Int((time - since) / 0.19) != Int((time - since - dt) / 0.19) { puff(DGGround(distance: spot.distance - 0.4, x: spot.x + 0.6), 0.2); pet.squash(-1.4); feel?.feel(.tap, strength: 0.6) }
            if time - since > (reduced ? 0.1 : 1.3) { holdsPart = true; owesPart = false; job = .home; pet.hold(.cheer, frame: 5); pet.hop(2); say(.dig); feel?.feel(.bonusLeap, strength: 1); nudge.reset() }
        case .fetch:
            guard let b = ball else { job = .none; return }
            if go(DGGround(distance: b.spot.distance, x: b.spot.x), 30), b.height < 4.5 { job = .back; walkTold = nil; pet.hop(1); feel?.feel(.tap, strength: 1) }
        case .back:
            if go(home, 26) { ball = nil; isBallOut = false; act(.cheer, 1.5); say(.fetch) }
        case .visit(let spot):
            if go(spot, 24) { job = .none; pet.play(.sniff, duration: 1.3); waitUntil = time + 1.5 }
        case .home:
            guard time > waitUntil || holdsPart else { return }
            if go(home, 22) { job = .none; if holdsPart { pet.hold(.cheer, frame: 5) } else { pet.play(isWalking ? .walkb : .idle, duration: nil) }; idleSince = time }
        case .none:
            if time > waitUntil, !hand.isDown, owesPart { dig(); return }
            if isWalking, time > waitUntil, !hand.isDown, !holdsPart, pet.player.clip != .walkb, !pet.walk.isWalking { pet.play(.walkb, duration: nil) }
            guard time > waitUntil, !hand.isDown, !isWalking, !holdsPart, !isLuring else { return }
            let away = hypot(pet.spot.x - home.x, pet.spot.distance - home.distance)
            if away > 1.6 { job = .home; return }
            if pet.player.clip != .idle, pet.player.clip != .sleep, !pet.walk.isWalking { pet.play(.idle, duration: nil) }
            if time - idleSince > 40 { if pet.player.clip != .sleep { pet.play(.sleep, duration: nil) } }
            else if !isHere, !reduced, time - idleSince > 5, random01() < dt * 0.12 { job = .visit(DGGround(distance: home.distance + 3 + random01() * 12, x: (random01() - 0.5) * 9)) }
            // 到了还没动手：东西自己荡开一圈，招呼一声。
            if machine.canStart, !machine.isDone, time > ringAt, let p = standing { ringAt = time + 1.5; if !reduced { ring = (p.spot, time, 3.2) } }
        }
    }
    private func random01() -> Double { Double.random(in: 0..<1, using: &random) }

    // MARK: 画什么

    /// 尽头立着的那件。没写是什么就空着。
    var standing: SRPetModeItem? {
        guard stop.leg.object != nil else { return nil }
        let prop = SRPetModeProp(stop), d = Self.end + max(0, Self.road - shown), x = min(2.4, max(0, 9.2 - prop.size.width * prop.size.scale * 0.56))
        let minutes = prop.size.hand == nil ? 0 : Double(Calendar.current.component(.minute, from: .now))
        return prop.item(outcome == nil ? d : 30, outcome == nil ? x : 0, spin: minutes / 60 * 2 * .pi, glow: machine.isDone ? 1 : 0)
    }
    func items(front: Bool) -> [SRPetModeItem] {
        if kit != nil { return [] }
        if let r = round {
            var out = r.items.filter { $0.isFront == front }
            if !front, let p = r.prop { out.append(p) }
            return out
        }
        guard front else { return standing.map { [$0] } ?? [] }
        var out: [SRPetModeItem] = puffs.map { p in let u = time - p.at; return SRPetModeItem(.puff, p.spot, height: p.height + u * 2, scale: 0.5 + u * 1.6, alpha: max(0, 0.7 - u * 1.2)) }
        guard outcome == nil else { return out }
        let up = lifted + pet.body.height, near = DGGround(distance: pet.spot.distance - 0.3, x: pet.spot.x)
        if holdsPart, let part = stop.part { out.append(SRPetModeItem(.part(part), near, height: pet.tall * 1.24 + up + sin(time * 2.6) * 0.12, scale: 1.15)) }
        else if holdsPart, let name = stop.leg.part { out.append(SRPetModeItem(.tag(name), near, height: pet.tall * 1.1 + up, scale: 0.3)) }
        else if job != .back { out.append(SRPetModeItem(.paper(stop.carry, mark: machine.isDone ? stop.number : 0), near, height: pet.tall * 1.02 + up, scale: 0.2 * pet.tall, angle: sin(time * 1.4) * 0.04)) }
        if let b = ball { out.append(job == .back ? SRPetModeItem(.ball, near, height: pet.tall * 0.4 + up) : SRPetModeItem(.ball, b.spot, height: b.height - SRPetModeBall.radius, angle: b.turn)) }
        if let e = eating { let a = min(1, (time - e) / 0.5); out.append(SRPetModeItem(.cookie, near, height: pet.tall * 0.45 + up + sin(a * .pi) * 2.4, scale: a < 1 ? 1 : max(0.05, 1 - (time - e - 0.5) / 0.4))) }
        return out
    }
    /// 收下的那块飞进底下的托盘。
    func flying(to tray: CGPoint) -> (part: SRPetModePart, at: CGPoint, scale: Double)? {
        guard let f = partFly, let part = stop.part else { return nil }
        let u = min(1, (time - f.at) / 0.55), e = u * u * (3 - 2 * u)
        return (part, CGPoint(x: f.from.x + (tray.x - f.from.x) * e, y: f.from.y + (tray.y - f.from.y) * e - sin(u * .pi) * 50), 34 * (1 - e * 0.3))
    }
    var cue: SRPetModeCue? { round == nil ? nil : round?.cue ?? (time < cueUntil ? lastCue : nil) }
    var ringNow: (spot: DGGround, age: Double, big: Double)? { ring.map { ($0.spot, (time - $0.at) / 0.6, $0.big) } }
}

/// 定时器会一直抓着它的目标，隔一层，免得画面关了还放不掉。
private final class SRPetModeTick: NSObject {
    weak var scene: SRPetModeScene?
    init(_ scene: SRPetModeScene) { self.scene = scene }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let scene { scene.tick(link.timestamp) } else { link.invalidate() } }
}
#endif
