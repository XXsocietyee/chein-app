#if canImport(UIKit)
import SwiftUI
import UIKit

/// 服务器那一头。deed 和 state 回的都是整份一局状态，这里只要两样。
@MainActor protocol SRPetModeServer: AnyObject {
    func deed(stop: Int) async throws -> SRPetModeRecord
    func state() async throws -> SRPetModeRecord
    /// 「问」里点了第几句。
    func asked(stop: Int, line: Int)
}
struct SRPetModeRecord: Equatable, Sendable { var deeds: [Int], gifts: [SRPetModeGift] }

/// 一局里一直在的那一份：走到哪一步、几块饼干、跟服务器说到哪了。画面是 SRPetModeScene，进去才建，出来就扔。
@MainActor final class SRPetModeStage: ObservableObject {
    let pet: DGPet, look: DGLook, tone: SRGroundTone, palette: DGPalette, colors: SRPetModeColors, level: Int
    @Published private(set) var stop: SRPetModeStop
    @Published private(set) var machine: SRPetModeMachine
    @Published private(set) var scene: SRPetModeScene?
    /// 这一站赢来的东西；还没问清楚时是 nil。
    @Published private(set) var gift: SRPetModeGift? { didSet { scene?.game?.gift = gift } }
    @Published private(set) var needsRetry = false { didSet { scene?.game?.needsRetry = needsRetry } }
    let corner: SRPetModeCornerStage

    weak var server: SRPetModeServer?
    var claimPart: ((Int, String) async -> Bool)?
    private var claiming = false

    func restorePart() {
        if !machine.isInside, !machine.hasPart { machine.restorePart() }
    }
    weak var feel: DGFeelSink? { didSet { corner.feel = feel; scene?.feel = feel } }
    /// 回到故事：把读到的位置原样还给故事页。
    var onReturn: (String?) -> Void = { _ in }
    /// 到站以后点「回到故事」：网页接着滚到这一站，打开它的题。第几站，从 1 数。
    var onOpenStop: (Int) -> Void = { _ in }
    /// 右上角的设置。外面没接就不放这个按钮。
    var onSettings: (() -> Void)?
    /// 服务器给了东西：外面去刷新那三个数和提示。
    var onGift: (SRPetModeGift) -> Void = { _ in }

    private var session: SRPetModeDeed, talk = SRPetModeTalk(), work: Task<Void, Never>?

    /// tone 是故事页那块地，只拿来认主题和配色；这一面走的是主题自己的路。deeds：服务器记着的、已经和它一起做成的站。
    init(stop: SRPetModeStop, pet: DGPet, tone: SRGroundTone, palette: DGPalette? = nil, level: Int = 0, deeds: [Int] = [], isStowed: Bool = false) {
        self.stop = stop; self.pet = pet; look = tone.look; self.tone = .road(tone.look); colors = SRPetModeColors(self.tone); self.level = level
        // 二十面骰的颜色要知道是哪一格配色；没说就照脚下那块地认。
        self.palette = palette ?? DGPalette.allCases.first { SRGroundTone.make(look: tone.look, palette: $0).ground == tone.ground } ?? .standard
        let done = deeds.contains(stop.number)
        machine = SRPetModeMachine(leg: stop.leg, hasPart: done, isDone: done, isStowed: isStowed)
        session = SRPetModeDeed(stop: stop.number, isRecorded: done)
        corner = SRPetModeCornerStage(pet: pet)
        corner.isTucked = isStowed
    }

    /// 故事页读到哪了，进去以前告诉它。
    func remember(reading anchor: String?) { machine.readingAnchor = anchor }
    /// 定位来了新的数。
    func update(metersLeft: Int) {
        send(.distance(metersLeft))
        stop.leg.metersLeft = metersLeft
        stop.leg.metersTotal = machine.leg.metersTotal
    }
    /// 这一站走完，换下一站。
    func move(to next: SRPetModeStop, deeds: [Int]) {
        guard next.number != stop.number else { return }
        let done = deeds.contains(next.number)
        work?.cancel(); stop = next; gift = nil; needsRetry = false
        session = SRPetModeDeed(stop: next.number, isRecorded: done)
        let effects = machine.move(to: next.leg, hasPart: done, isDone: done)
        scene?.changeLeg(next, machine: machine)
        for effect in effects { run(effect) }
    }

    /// 「回到故事」那个大按钮。左上角的「故事」只是回去接着读，不开题。
    func backToStory() {
        let isHere = machine.isArrived, number = stop.number
        send(.close)
        if isHere { onOpenStop(number) }
    }

    func line(_ topic: SRPetModeTopic) -> String { talk.line(topic, pet: pet) }

    func send(_ event: SRPetModeEvent) {
        if let claimPart, let part = stop.leg.part, !machine.hasPart, event == .pick || event == .tapPet {
            var proposed = machine
            if proposed.send(event).contains(.takePart) {
                guard !claiming else { return }
                let number = stop.number
                claiming = true
                Task { @MainActor [weak self] in
                    let received = await claimPart(number, part)
                    guard let self else { return }
                    self.claiming = false
                    guard received, self.stop.number == number, self.stop.leg.part == part else { return }
                    if self.machine.isInside { self.apply(event) } else { self.restorePart() }
                }
                return
            }
        }
        apply(event)
    }

    private func apply(_ event: SRPetModeEvent) {
        let effects = machine.send(event)
        scene?.sync(machine)   // 先让画面知道走到哪一步了，下面这些动作站哪儿要看它
        for effect in effects { run(effect) }
        scene?.sync(machine)
    }

    private func run(_ effect: SRPetModeEffect) {
        switch effect {
        case .enter: feel?.feel(.tap, strength: 1); scene = SRPetModeScene(stage: self); scene?.feel = feel
        case .exit: scene?.close(); scene = nil; corner.rest()
        case .restoreReading(let anchor): onReturn(anchor)
        case .tuck: UserDefaults.standard.set(true, forKey: "dice.pet.tuck"); corner.isTucked = true; feel?.feel(.tap, strength: 1)
        case .untuck: UserDefaults.standard.set(false, forKey: "dice.pet.tuck"); corner.isTucked = false; corner.hello()
        case .say(let topic): if let scene { scene.say(topic) } else { corner.say(line(topic)) }
        case .sayNear(let object): if let line = SRPetModeLines.near(object: object, pet: pet) { scene?.say(line: line) }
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
    init(light: SRGroundLight) { self.light = light }
}

/// 宠物这一面正在演的一场：走着的这段路。手在它身上归 SRPetTouchStage，小游戏归 SRPetPlayStage，这里管路、刨、球、饼干、说话。
@MainActor final class SRPetModeScene: ObservableObject {
    enum Speech: Equatable { case none, dots, line(String) }
    /// 动手模块做成了：盖过章才出奖励和按钮。
    struct KitResult: Equatable { var isFirst: Bool, isShown: Bool }
    /// 台子由 stage 拿着，这里不再反过来抓住它。
    private weak var stage: SRPetModeStage?
    private let look: DGLook, level: Int
    let skin: SRDieSkin
    let pet: SRPetController, hands: SRPetTouchStage, world: SRPetModeWorld
    /// 立着的东西、零件、纸、球的图，和网页同一批。
    let art: SRPetArtStore
    weak var feel: DGFeelSink? { didSet { pet.feel = feel; game?.feel = feel } }
    /// 正在玩的那一局。有它的时候整个画面归它。
    @Published private(set) var game: SRPetPlayStage?
    @Published private(set) var kit: SRPetModeKitContent?
    @Published private(set) var kitWon: KitResult?
    @Published private(set) var speech = Speech.none
    @Published private(set) var isBallOut = false
    @Published private(set) var holdsPart = false
    @Published private(set) var isReady = false
    private(set) var camera = DGCamera(width: 393, height: 852), rig: SRPetPlayRig?
    private(set) var time = 0.0
    var reduced = false { didSet { pet.reduced = reduced } }

    private enum Job: Equatable { case none, dig(DGGround, since: Double?), fetch, back, visit(DGGround), home }
    private var job = Job.none { didSet { let on = job != .back && !isPlaying; if hands.isEnabled != on { hands.isEnabled = on } } }   // 叼着球跑回来的时候不给抓
    private var waitUntil = 0.0, isLuring = false, wasDown = false, ball: SRPetModeBall?
    private var shown = 0.0, isWalking = false, owesPart = false, foundAt = 0.0, partFly: (from: CGPoint, at: Double)?, eating: Double?, saidAt = -9.0, speechUntil = 0.0, stampFrom: Double?
    private var puffs: [(spot: DGGround, height: Double, at: Double)] = [], ring: (spot: DGGround, at: Double, big: Double)?, ringAt = 0.0
    private var later: [(at: Double, what: () -> Void)] = [], link: CADisplayLink?, last = 0.0
    private var machine: SRPetModeMachine, stop: SRPetModeStop, walkTold: DGGround?, isReplaying = false

    static let road = 130.0, end = 27.0

    init(stage: SRPetModeStage) {
        self.stage = stage; look = stage.look; level = stage.level; machine = stage.machine; stop = stage.stop
        skin = .make(look: stage.look, palette: stage.palette); rig = stage.stop.thing.map { SRPetPlayRig($0) }
        let body = SRPetController(pet: stage.pet, camera: DGCamera(width: 393, height: 852))
        body.wet = stage.tone.wet; body.dust = SRGroundRoad.of(stage.look).near
        art = SRPetArtStore(look: stage.look)
        pet = body; hands = SRPetTouchStage(controller: body, home: body.spot, look: stage.look)
        world = SRPetModeWorld(light: SRGroundLight(die: nil, pet: body.spot, air: true))
        pet.onMove = { [weak world] spot in world?.light.pet = spot }
        hands.onSay = { [weak self] topic in self?.say(SRPetModeTopic(topic)) }
        // 头上顶着东西的时候，点它、拎它都是收下那块。
        hands.onTap = { [weak self] _, _ in self?.takeFromHead() ?? false }
        hands.onLift = { [weak self] in self?.takeFromHead() ?? false }
        warmArt()
    }
    /// 这一站马上要用的几张先下好。
    private func warmArt() {
        art.warm([stop.part.map { SRPetArtSource.item($0.rawValue) }, SRPetArtSource.item(stop.carry.rawValue), SRPetArtSource.ball(look), SRPetArtSource.cookie].compactMap { $0 })
    }

    // MARK: 尺寸和站位

    private var shrink: Double { min(1.05, max(0.62, camera.height / 844)) }
    private var isHere: Bool { machine.isArrived }
    /// 平时站中间，到了往左让一让，把东西露出来。
    private var home: DGGround {
        let d = camera.distance(atScreenY: camera.line(0.99))
        return DGGround(distance: d, x: isHere && !isPlaying ? (0.29 - 0.5) * camera.width * d / camera.focal : 0)
    }
    private var tall: Double { (isHere ? 186 : 232) * shrink * camera.distance(atScreenY: camera.line(0.99)) / camera.focal }
    var isPlaying: Bool { game != nil || kit != nil || kitWon != nil }
    /// 手按着它、它在天上飞：别的事都等一等。这两种时候本体都按满速走帧。
    private var isInHand: Bool { hands.isHeld || pet.pace >= 60 }

    func resize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size.width != camera.width || size.height != camera.height || !isReady else { return }
        camera = DGCamera(width: size.width, height: size.height); pet.camera = camera; hands.cancel()
        pet.tall = tall; hands.home = home
        if !isReady {
            isReady = true; shown = Self.road * machine.walked
            pet.put(at: DGGround(distance: home.distance + 3, x: home.x)); pet.walk(to: home, speed: 20)
        } else if kitWon != nil { stepForward() } else { pet.put(at: home) }
    }

    func sync(_ next: SRPetModeMachine) { machine = next }
    func changeLeg(_ next: SRPetModeStop, machine: SRPetModeMachine) {
        stopGame(); stop = next; self.machine = machine; rig = next.thing.map { SRPetPlayRig($0) }; shown = Self.road * machine.walked; holdsPart = false; owesPart = false; partFly = nil; job = .none
        warmArt()
    }

    // MARK: 开和关

    func open() {
        guard link == nil else { return }
        last = 0
        let l = CADisplayLink(target: SRPetModeTick(self), selector: #selector(SRPetModeTick.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
    }
    func pause() { link?.invalidate(); link = nil; hands.cancel() }
    func close() { pause(); later = []; game?.close(); game = nil; kit = nil; kitWon = nil; speech = .none; hands.close(); art.close(); pet.onMove = { _ in } }

    // MARK: 说话和动作

    func say(_ topic: SRPetModeTopic) {
        guard game == nil else { return }   // 小游戏里由它自己说
        if topic == .done, !reduced { after(SRPetPlayStamp.hit) { [weak self] in self?.speak(.done) }; return }
        guard topic == .lift || time - saidAt > 0.7 || saidAt < 0 else { return }
        speak(topic)
        if let seconds = topic.mouth { act(.talk, seconds) }
    }
    private func speak(_ topic: SRPetModeTopic) { if let line = stage?.line(topic) { say(line: line) } }
    func say(line: String) {
        saidAt = time; speechUntil = time + SRPetModeTalk.seconds(line); speech = .line(line)
        UIAccessibility.post(notification: .announcement, argument: "\(pet.pet.name)：\(line)")
    }
    /// 点了一句快捷话：先想一下，再开口。
    func ask(_ question: SRPetModeAsk) {
        guard speech != .dots, !isPlaying, let answer = question.answer(machine.leg, isHere: machine.isArrived, object: stop.objectName, pet: pet.pet) else { return }
        feel?.feel(.tap, strength: 1); speech = .dots
        after(SRPetModeAsk.think) { [weak self] in
            guard let self, !self.isPlaying else { return }
            self.say(line: answer.line); self.act(answer.clip, answer.seconds)
            if answer.hop > 0 { self.pet.hop(answer.hop) }
        }
    }

    /// 要它做点什么：闲着的那一套先停，睡着的叫醒，做完再说。
    private func occupy(_ seconds: Double) { hands.busy(for: seconds); waitUntil = time + seconds }
    /// 追球、送球、顶着东西、被手抓着的时候不打断。
    func act(_ clip: DGPetClip, _ seconds: Double) {
        guard job != .fetch, job != .back, !holdsPart, !isInHand else { return }
        job = .none; occupy(seconds); pet.play(clip, duration: seconds)
    }

    func arrive() {
        if case .dig = job {} else if job != .fetch, job != .back { job = .home }
        feel?.feel(.win, strength: 1)
        guard !holdsPart, !isInHand else { return }
        occupy(2.8); pet.play(.cheer, duration: 2.8)
    }
    /// 它自己跑过去刨。
    func dig() { owesPart = true; hands.busy(for: 0); job = .dig(DGGround(distance: home.distance + 2.4, x: isHere ? -1.4 : 2.8), since: nil) }
    func takePart() {
        let p = camera.project(pet.spot, height: pet.tall * 1.3)
        if holdsPart, !reduced { partFly = (CGPoint(x: p.x, y: p.y), time) }
        holdsPart = false; owesPart = false; if case .dig = job { job = .none }
        occupy(0.7); pet.play(.poke, duration: 0.7); feel?.feel(.gain, strength: 1)
    }
    private func takeFromHead() -> Bool {
        guard holdsPart else { return false }
        stage?.send(.tapPet)
        after(0) { [weak self] in self?.hands.busy(for: 0.7) }   // 这根手指已经不算数了，下一帧让本体把手收干净
        return true
    }
    /// 手指甩得多快，松手那一刻先记下来，点每毫秒。
    var aim: (side: Double, up: Double)?
    func throwBall() {
        let (side, up) = aim ?? (side: 0, up: 1.1)
        aim = nil
        guard ball == nil, !isPlaying, !isInHand else { return }
        feel?.feel(.dieThrow, strength: 0.6); hands.busy(for: 0)
        if reduced { job = .none; act(.cheer, 1.5); say(.fetch); return }
        ball = SRPetModeBall(side: side, up: up, floats: look == .stardust); isBallOut = true; job = .fetch; walkTold = nil
    }
    func lure(_ on: Bool) { isLuring = on; hands.busy(for: 0); if on, job != .fetch, job != .back { job = .none } else if !on, pet.player.clip == .sniff { pet.play(.idle, duration: nil) } }
    func eat() {
        job = .none; eating = time; occupy(1.1); pet.hop(2); pet.play(.poke, duration: 1.1)
        for t in [0.52, 0.7, 0.88] { after(t) { [weak self] in guard let self else { return }; self.pet.squash(-2.4); self.feel?.feel(.tap, strength: 1); self.puff(self.pet.spot, self.pet.tall * 0.4) } }
        after(0.9) { [weak self] in self?.speak(.eat) }
        after(1) { [weak self] in self?.eating = nil }
    }
    private func after(_ seconds: Double, _ what: @escaping () -> Void) { later.append((time + seconds, what)) }
    private func puff(_ spot: DGGround, _ height: Double = 0.3) { guard !reduced else { return }; puffs.append((spot, height, time)); if puffs.count > 16 { puffs.removeFirst() } }
    /// 递过去的饼干够不够近：它左右各大半个身位，上下再宽一点。
    func isNearMouth(_ at: CGPoint) -> Bool {
        let p = pet.place, top = speechPoint.y, h = p.ground.y - top
        return abs(at.x - p.ground.x) < h * 0.675 && at.y > top - 30 && at.y < p.ground.y + 40
    }

    // MARK: 小游戏

    func start(_ kind: SRPetModeGame) {
        guard !isReplaying, let stage else { return }
        ball = nil; isBallOut = false; holdsPart = false; owesPart = false; partFly = nil; eating = nil; later = []; speech = .none; kitWon = nil; stampFrom = nil
        if kind.isKit { kit = stop.kit } else {
            let play = SRPetPlayStage(stop: stop, pet: stage.pet, tone: stage.tone, palette: stage.palette, level: level, isDone: stage.machine.isDone, camera: camera, art: art)
            play.feel = feel; play.gift = stage.gift; play.needsRetry = stage.needsRetry
            play.onLeave = { [weak stage] in stage?.send(.leave) }
            play.onStory = { [weak stage] in stage?.backToStory() }
            play.onAsk = { [weak stage] in if let stage { stage.server?.asked(stop: stage.stop.number, line: $0) } }
            play.onRetry = { [weak stage] in stage?.retry() }
            game = play
        }
        job = .none
    }
    /// 小游戏的输赢变了。赢一次记一次；赢过以后点「再来」，它自己从头开始，这里只把走到哪一步拨回去。
    func played(_ outcome: SRPetPlayStage.Outcome?) {
        guard let stage, game != nil else { return }
        if outcome?.win == true { stage.send(.gameSolved) } else if outcome == nil, stage.machine.phase == .solved { isReplaying = true; stage.send(.pick); isReplaying = false }
    }
    func stopGame() {
        guard !isReplaying, isPlaying else { return }
        // 门开了几成、桶升到哪，回到路上还是那样。
        if var left = game?.rig { left.release(); left.turn(0, 0); rig = left }
        game?.close(); game = nil; kit = nil; kitWon = nil; stampFrom = nil; later = []; speech = .none
        pet.tall = tall; hands.home = home; pet.put(at: home); occupy(0); pet.play(.idle, duration: nil); job = .home
    }
    /// 动手模块做成了。
    func kitSolved() {
        guard kit != nil else { return }
        kit = nil; kitWon = KitResult(isFirst: !machine.isDone, isShown: reduced); stepForward()
        pet.play(.cheer, duration: 3.6); pet.hop(3); feel?.feel(.answerRight, strength: 1); saidAt = -9
        stampFrom = reduced ? time - 2 : time
        if !reduced { after(SRPetPlayStamp.hit) { [weak self] in guard let self else { return }; self.kitWon?.isShown = true; self.feel?.feel(.dieSettle, strength: 1); self.pet.squash(-4) } }
        stage?.send(.gameSolved)
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
    private func stepForward() { pet.tall = 4.1 * shrink; pet.put(at: DGGround(distance: camera.distance(atScreenY: camera.line(0.97)), x: 0)) }

    // MARK: 点地、点前面那件

    func tap(_ at: CGPoint) {
        guard !isPlaying else { return }
        if let prop = standing {
            let size = SRPetModeProp(stop).size, p = camera.project(prop.spot), h = size.height * prop.scale * p.scale, w = max(30, size.width * prop.scale * p.scale / 2)
            if abs(at.x - p.x) < w, at.y > p.y - h - 12, at.y < p.y + 14 {
                if isHere { feel?.feel(.tap, strength: 1); stage?.send(.pick) } else { say(.far) }
                return
            }
        }
        // 到了以后它就守在跟前，不再跟着手指跑。
        guard !isHere, !holdsPart, !owesPart, job != .fetch, job != .back, at.y > camera.horizon + 30 else { return }
        let d = min(60, max(9, camera.distance(atScreenY: at.y))), spot = DGGround(distance: d, x: (at.x - camera.width / 2) * d / camera.focal)
        hands.busy(for: 0); waitUntil = time; walkTold = nil; job = .visit(spot); ring = (spot, time, 1)
    }

    // MARK: 一帧

    fileprivate func tick(_ now: Double) {
        let dt = last == 0 ? 0 : min(0.09, max(0, now - last))
        last = now
        guard dt > 0, isReady else { return }
        time += dt
        if later.contains(where: { $0.at <= time }) { let due = later.filter { $0.at <= time }; later.removeAll { $0.at <= time }; due.forEach { $0.what() } }
        puffs.removeAll { time - $0.at > 0.6 }
        if let r = ring, time - r.at > 0.6 { ring = nil }
        if let f = partFly, time - f.at > 0.55 { partFly = nil }
        if case .line = speech, time > speechUntil { speech = .none }
        rig?.step(dt, still: reduced)
        if stop.thing == .clock { rig?.point(clock: Self.hours) }
        if !isPlaying {
            walkRoad(dt); stepBall(dt)
            if hands.isHeld, job != .fetch, job != .back { job = .none }   // 拎起来了，手里的事放下；还没刨到的回头再刨
            if isInHand { wasDown = true } else {
                if wasDown { wasDown = false; waitUntil = max(waitUntil, time + 1.3) }
                think(dt)
            }
            let isFree = job == .none && !holdsPart && !owesPart && !isLuring && !isWalking && !isHere && eating == nil && time > waitUntil
            if hands.roams != isFree { hands.roams = isFree }
        }
        world.frame &+= 1
    }
    private static var hours: Double { let c = Calendar.current.dateComponents([.hour, .minute, .second], from: .now); return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600 }

    /// 玩家走近了，地往后退，它走在前面。脚和地一个步子。
    private func walkRoad(_ dt: Double) {
        let target = Self.road * machine.walked, spot = home
        if hands.home != spot { hands.home = spot }
        if reduced || target < shown - 1 { shown = target }
        // 定位一下跳出去很远：中间那段不补，只走最后一截。
        if target - shown > 12 { shown = target - 12 }
        // 到了以后它缩小一点，给东西让地方；慢慢变，不跳。
        if abs(pet.tall - tall) > 0.01 { pet.tall += (tall - pet.tall) * (reduced ? 1 : 1 - exp(-dt * 4.5)) }
        let gap = target - shown, moving = gap > 0.02 && !isInHand
        if moving {
            let step = min(gap, dt * SRGroundScroll.clipRate * SRGroundScroll.unitsPerFrame)
            shown += step; world.scroll.walk(frames: step / SRGroundScroll.unitsPerFrame, spot: pet.spot, now: CACurrentMediaTime())
        }
        guard moving != isWalking else { return }
        isWalking = moving
        if moving { hands.busy(for: 0) }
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

    /// 它手上的事：刨、追球、送球、去你点的地方。闲着时溜达、打盹归 SRPetTouchStage。
    private func think(_ dt: Double) {
        switch job {
        case .dig(let spot, let since):
            guard let since else {
                if go(spot, 22) { job = .dig(spot, since: time); pet.play(.sniff, duration: nil) }
                return
            }
            if pet.player.clip != .sniff, time > waitUntil { pet.play(.sniff, duration: nil) }
            if Int((time - since) / 0.19) != Int((time - since - dt) / 0.19) { puff(DGGround(distance: spot.distance - 0.4, x: spot.x + 0.6), 0.2); pet.squash(-1.4); feel?.feel(.tap, strength: 0.6) }
            if time - since > (reduced ? 0.1 : 1.3) { found() }
        case .fetch:
            guard let b = ball else { job = .none; return }
            if go(DGGround(distance: b.spot.distance, x: b.spot.x), 30), b.height < 4.5 { job = .back; walkTold = nil; pet.hop(1); feel?.feel(.tap, strength: 1) }
        case .back:
            if go(home, 26) { ball = nil; isBallOut = false; job = .none; act(.cheer, 1.5); say(.fetch) }
        case .visit(let spot):
            if go(spot, 24) { job = .none; occupy(1.5); pet.play(.sniff, duration: 1.3) }
        case .home:
            guard time > waitUntil || holdsPart else { return }
            if go(home, holdsPart ? 22 : 24) { job = .none; if holdsPart { pet.hold(.cheer, frame: 5) } else { pet.play(isWalking ? .walkb : .idle, duration: nil) } }
        case .none:
            guard time > waitUntil else { return }
            if holdsPart { if pet.player.clip != .cheer { pet.hold(.cheer, frame: 5) }; return }
            if ball != nil { job = .fetch; walkTold = nil; return }   // 追到一半去吃饼干、去刨东西了，回头接着追
            if owesPart { dig(); return }
            if !isWalking, pet.player.clip == .walkb, !pet.walk.isWalking { pet.play(.idle, duration: nil) }
            if hands.roams { return }
            if !pet.walk.isWalking, hypot(pet.spot.x - home.x, pet.spot.distance - home.distance) > 1.6 { job = .home; return }
            if isLuring { if pet.player.clip != .sniff, !pet.walk.isWalking { pet.play(.sniff, duration: nil) } }
            else if isWalking { if pet.player.clip != .walkb, !pet.walk.isWalking { pet.play(.walkb, duration: nil) } }
            // 到了还没动手：东西自己荡开一圈，招呼一声。
            if machine.canStart, !machine.isDone, time > ringAt, let p = standing { ringAt = time + 1.5; if !reduced { ring = (p.spot, time, 3.2) } }
        }
    }
    private func found() {
        holdsPart = true; owesPart = false; foundAt = time; job = .home; pet.hold(.cheer, frame: 5); pet.hop(2); speak(.dig); feel?.feel(.bonusLeap, strength: 1)
        if let name = stop.partName { UIAccessibility.post(notification: .announcement, argument: "\(pet.pet.name)刨到了\(name)") }
    }

    // MARK: 画什么

    /// 尽头立着的那件。没写是什么就空着。
    var standing: SRPetModeItem? {
        guard stop.leg.object != nil else { return nil }
        let prop = SRPetModeProp(stop), d = Self.end + max(0, Self.road - shown), x = min(2.4, max(0, 9.2 - prop.size.width * prop.size.scale * 0.56))
        return kitWon == nil ? prop.item(d, x) : prop.item(30, 0)
    }
    /// 它离地多高：跳着、被拎着、在星尘里浮着都算。
    private var lift: Double { let p = pet.place; return max(0, (p.ground.y - (p.cell.y + p.cell.height * (1 - SRPetPlace.foot))) / camera.scale(at: pet.spot.distance)) }
    private var crown: Double { pet.tall * pet.shape.tall / 0.98 }
    private var showsCard: Bool { !isPlaying && !holdsPart && job != .back }
    /// 气泡指着哪儿：头顶那张纸、那块东西的上面。
    var speechPoint: (x: Double, y: Double) {
        let head = pet.place.speech
        return (head.x, head.y - pet.tall * (holdsPart ? 0.62 : showsCard ? 0.24 : 0) * camera.scale(at: pet.spot.distance))
    }
    /// 头上那张纸插在头后面，下沿被毛挡住，和网页一样；所以画在宠物底下那一层。
    var card: SRPetArtItem? {
        guard showsCard else { return nil }
        return SRPetArtCap.place(tall: pet.shape.tall, fur: pet.body.fur.v, swing: pet.body.swing, time: time, still: reduced)
            .item(SRPetArtSource.item(stop.carry.rawValue), at: pet.spot, size: pet.tall, lift: lift, mark: machine.isDone ? stop.number : 0)
    }
    /// 自己在滚的球；叼在嘴里的不算。
    var rolling: SRPetModeItem? {
        guard !isPlaying, job != .back, let ball else { return nil }
        return SRPetModeItem(.ball, ball.spot, height: ball.height - SRPetModeBall.radius, angle: ball.turn)
    }
    /// 宠物前面的一层。
    var items: [SRPetModeItem] {
        var out: [SRPetModeItem] = puffs.map { p in let u = time - p.at; return SRPetModeItem(.puff, p.spot, height: p.height + u * 2, scale: 0.5 + u * 1.6, alpha: max(0, 0.7 - u * 1.2)) }
        guard !isPlaying else { return out }
        let p = pet.place, up = lift, lean = (p.head.x - p.ground.x) / camera.scale(at: pet.spot.distance)
        let near = DGGround(distance: pet.spot.distance - 0.3, x: pet.spot.x), top = DGGround(distance: near.distance, x: near.x + lean)
        // 刚刨到的那块在头顶蹦出来，慢慢转着给你看。
        let age = min(1, (time - foundAt) / 0.35), pop = reduced ? 1 : age * (2.4 - 1.4 * age), high = crown * 1.12 + up + 0.5 + (reduced ? 0 : sin(time * 2.6) * 0.12)
        if holdsPart, let part = stop.part { out.append(SRPetModeItem(.part(part), top, height: high, scale: 1.15 * pop, spin: reduced ? 0 : time / 0.9)) }
        else if holdsPart, let name = stop.leg.part { out.append(SRPetModeItem(.tag(name), top, height: high - 0.5, scale: 0.3 * pop)) }
        if let b = rolling { out.append(b) } else if ball != nil { out.append(SRPetModeItem(.ball, near, height: crown * 0.4 + up)) }
        if let e = eating { let a = min(1, (time - e) / 0.5); out.append(SRPetModeItem(.cookie, near, height: crown * 0.45 + up + sin(a * .pi) * 2.4, scale: a < 1 ? 1 : max(0.05, 1 - (time - e - 0.5) / 0.5))) }
        return out
    }
    /// 收下的那块飞进底下的托盘。
    func flying(to tray: CGPoint) -> (part: SRPetModePart, at: CGPoint, scale: Double)? {
        guard let f = partFly, let part = stop.part else { return nil }
        let u = min(1, (time - f.at) / 0.55), e = u * u * (3 - 2 * u)
        return (part, CGPoint(x: f.from.x + (tray.x - f.from.x) * e, y: f.from.y + (tray.y - f.from.y) * e - sin(u * .pi) * 50), 34 * (1 - e * 0.3))
    }
    var ringNow: (spot: DGGround, age: Double, big: Double)? { ring.map { ($0.spot, (time - $0.at) / 0.6, $0.big) } }
    var stampAge: Double? { stampFrom.map { time - $0 } }
}

/// 定时器会一直抓着它的目标，隔一层，免得画面关了还放不掉。
private final class SRPetModeTick: NSObject {
    weak var scene: SRPetModeScene?
    init(_ scene: SRPetModeScene) { self.scene = scene }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let scene { scene.tick(link.timestamp) } else { link.invalidate() } }
}
#endif
