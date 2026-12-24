#if canImport(UIKit)
import SwiftUI
import UIKit

/// 每一帧都变的几样单放一处，按钮和文字不跟着重算。
@MainActor final class SRPetPlayWorld: ObservableObject {
    @Published var frame = 0
    @Published var scroll = SRGroundScroll()
    @Published var light: SRGroundLight
    /// 在垫子上跳的时候整层往上挪多少点。
    @Published var petLift = 0.0
    init(light: SRGroundLight) { self.light = light }
}

/// 一局小游戏：把规则一步步往前推，把发生的事告诉宠物、震动和台面。规则本身在 SRPetModeRounds。
@MainActor final class SRPetPlayStage: ObservableObject {
    struct Outcome: Equatable { var win: Bool, isFirst: Bool }

    let stop: SRPetModeStop, tone: SRGroundTone, colors: SRPetModeColors, skin: SRDieSkin, level: Int
    let pet: SRPetController, world: SRPetPlayWorld, art: SRPetArtStore
    weak var feel: DGFeelSink? { didSet { pet.feel = feel } }

    /// 第一次赢，只叫一次：外面去发 deed。给什么由服务器定，回来放进 gift。
    var onWin: () -> Void = {}
    /// 不玩了；回到故事；没记上，再试一次。
    var onLeave: () -> Void = {}, onStory: () -> Void = {}, onRetry: () -> Void = {}
    /// 「问」里点了第几句。
    var onAsk: (Int) -> Void = { _ in }
    @Published var gift: SRPetModeGift?
    @Published var needsRetry = false

    @Published private(set) var meter = SRPetModeMeter.none
    @Published private(set) var button: SRPetModeButton?
    @Published private(set) var hasFinder = false
    @Published private(set) var flashes = 0
    @Published private(set) var outcome: Outcome?
    /// 章盖下去以后才出奖励和按钮。
    @Published private(set) var showsResult = false
    @Published private(set) var ask: SRPetPlayAsk?

    private(set) var camera: DGCamera, round: (any SRPetModeRound)?, time = 0.0
    private(set) var rig: SRPetPlayRig?, words = SRPetPlayWords(), dashes = SRPetPlayDashes(), puffs: [SRPetPlayPuff] = [], photos: [SRPetPlayPhoto] = [], ghost: Image?
    private(set) var kept: [SRPetModeItem] = [], wonAt: Double?, ring: (spot: DGGround, at: Double, big: Double)?, cueAlpha = 0.0
    var reduced = false { didSet { pet.reduced = reduced } }

    private let person: SRPetPlayPerson?
    private var isDone: Bool, isReady = false, isTouching = false, advancedBefore = 0.0, propAt: (d: Double, x: Double, s: Double)?, dieFrom = 1
    private var nudge = DGNudge(), lastCue: SRPetModeCue?, cueUntil = 0.0, later: [(at: Double, what: () -> Void)] = []
    private var link: CADisplayLink?, last = 0.0, random: DGRandom, seed: UInt64

    /// person 写了、或者这一站配的是「问」：跟立着的那件东西聊；不然就照这一站配的玩法。isDone：这一站以前赢过。
    init(stop: SRPetModeStop, pet: DGPet, tone: SRGroundTone, palette: DGPalette, level: Int = 0, isDone: Bool = false, person: SRPetPlayPerson? = nil, camera: DGCamera = DGCamera(width: 393, height: 852), seed: UInt64 = .random(in: 1...UInt64.max), art: SRPetArtStore? = nil) {
        self.art = art ?? SRPetArtStore(look: tone.look); self.stop = stop; self.tone = .road(tone.look); colors = SRPetModeColors(self.tone); skin = .make(look: tone.look, palette: palette); self.level = level; self.isDone = isDone; self.person = person ?? (stop.leg.playable == .ask ? stop.talk : nil); self.camera = camera
        self.seed = seed; random = DGRandom(seed: seed)
        let body = SRPetController(pet: pet, camera: camera)
        self.pet = body; world = SRPetPlayWorld(light: SRGroundLight(die: nil, pet: body.spot, air: true))
        body.wet = self.tone.wet; body.scene = SRScenePictures.scene(tone.look, palette); body.shade = SRPetPlace.shade(tone.look); body.dust = SRGroundRoad.of(tone.look).near
        body.onMove = { [weak world] spot in world?.light.pet = spot }
        body.player.warm([.cheer, .sad, .poke, .sniff])
    }

    var isTalk: Bool { person != nil }

    // MARK: 开和关

    func resize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, !isReady || size.width != camera.width || size.height != camera.height else { return }
        camera = DGCamera(width: size.width, height: size.height); pet.camera = camera
        if !isReady { isReady = true; start() } else if outcome == nil { start() } else { settle() }   // 转了屏，台子得重摆
    }
    func open() {
        guard link == nil else { return }
        last = 0
        let l = CADisplayLink(target: SRPetPlayTick(self), selector: #selector(SRPetPlayTick.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
    }
    func pause() { link?.invalidate(); link = nil; touchCancelled() }
    func close() { pause(); later = []; round = nil; photos = []; kept = []; ghost = nil; puffs = []; pet.onMove = { _ in }; pet.say(nil, duration: nil) }

    func start() {
        seed &+= 1
        later = []; outcome = nil; showsResult = false; wonAt = nil; photos = []; kept = []; puffs = []; ring = nil; words = SRPetPlayWords(); dashes = SRPetPlayDashes(); advancedBefore = 0
        lastCue = nil; cueAlpha = 0; cueUntil = 0; nudge.reset(); world.petLift = 0; isTouching = false; dieFrom = 1
        rig = stop.thing.map { SRPetPlayRig($0) }; pet.say(nil, duration: nil)
        if let person { startAsk(person); return }
        ask = nil
        guard var r = SRPetModeRounds.make(stop, camera: camera, level: level, seed: seed) else { round = nil; return }
        if r is SRPetModeD20 { dieFrom = 20 }
        r.base.pet = r.start; pet.tall = r.tall; pet.put(at: r.start); r.begin()
        ghost = r is SRPetModeFit ? picture() : nil
        commit(r)
    }
    func again() { feel?.feel(.tap, strength: 1); start() }
    func leave() { feel?.feel(.tap, strength: 1); close(); onLeave() }

    // MARK: 手

    func touch(_ at: CGPoint, start: CGPoint) {
        if ask != nil { if !isTouching { isTouching = true; tapThing(start) }; return }
        guard round != nil else { return }
        let isFirst = !isTouching
        isTouching = true
        edit { if isFirst { $0.down(start.x, start.y) }; $0.move(at.x, at.y) }
    }
    func released(_ at: CGPoint) { guard isTouching else { return }; isTouching = false; edit { $0.up(at.x, at.y) } }
    /// 被系统打断：手指没了，但不算甩出去。
    func touchCancelled() { guard isTouching else { return }; isTouching = false; edit { $0.up(-1, .infinity) } }
    func press() { edit { $0.press() } }
    func hold(_ on: Bool) { edit { $0.hold(on) } }
    func assist() { edit { $0.assist() } }
    private func edit(_ change: (inout any SRPetModeRound) -> Void) {
        guard var r = round else { return }
        change(&r); commit(r)
    }

    // MARK: 一步

    /// 新的一步和刚才那一步比，画面该冒什么就冒什么；然后把规则要做的事做掉。
    private func commit(_ next: any SRPetModeRound) {
        var r = next
        if let old = round {
            effects(old, r)
            // 新的一掷从上一次停的那面翻起。
            if let was = old.rolling, let now = r.rolling, now.age < was.age { dieFrom = was.face }
        }
        let signals = r.base.drain()
        round = r
        show(r)
        for s in signals {
            handle(s, r)
            if outcome != nil { return }
        }
    }
    private func show(_ r: any SRPetModeRound) {
        if meter != r.meter { meter = r.meter }
        if button != r.button { button = r.button }
        if hasFinder != r.hasFinder { hasFinder = r.hasFinder }
        words.sync(r.items, push: r is SRPetModeLight || r is SRPetModeWatch ? -5 : -1.4)
    }
    private func effects(_ old: any SRPetModeRound, _ new: any SRPetModeRound) {
        for e in SRPetPlayEffect.between(old, new) {
            switch e {
            case .shock:
                rig?.bump(); if let p = new.prop, !reduced { ring = (p.spot, time, 4) }
                if new is SRPetModeStrike { rig?.hit(true); after(0.15) { [weak self] in self?.rig?.release() } }
            case .bump: rig?.bump()
            case .puff:
                if new.rolling != nil { feel?.feel(.dieBounce, strength: 0.4) }
                if !reduced { puffs += SRPetPlayPuff.make(e, using: &random); if puffs.count > 24 { puffs.removeFirst(puffs.count - 24) } }
            }
        }
        if let a = old as? SRPetModeCode, let b = new as? SRPetModeCode {
            let was = (a.prop?.glow ?? 0) > 0, now = (b.prop?.glow ?? 0) > 0
            if was != now { rig?.hit(now) }
            if b.round > a.round { rig?.open(Double(b.round) / 3) }
        }
    }
    private func handle(_ s: SRPetModeSignal, _ r: any SRPetModeRound) {
        switch s {
        case .clip(let c, let d): pet.play(c, duration: d)
        case .hold(let c, let f): pet.hold(c, frame: f)
        case .hop(let h): if h > 0, (r.ride?.height ?? 0) == 0 { pet.hop(h) }
        case .squash(let a): pet.squash(a)
        case .lean(let a): pet.lean(a)
        case .walk(let to, let speed): pet.walk(to: to, speed: speed)
        case .put(let at): pet.put(at: at)
        case .say(let topic): let line = SRPetModeLines.next(topic, count: Int(seed % 7) + Int(time), pet: pet.pet); pet.say(line, duration: SRPetModeTalk.seconds(line))
        case .feel(let f): feel?.feel(f, strength: 1)
        case .flash: photos.append(SRPetPlayPhoto(image: picture())); if photos.count > 4 { photos.removeFirst() }; if !reduced { flashes += 1 }
        case .speak(let text): announce(text)
        case .end(let win): finish(win)
        }
    }
    private func announce(_ text: String) { if UIAccessibility.isVoiceOverRunning { UIAccessibility.post(notification: .announcement, argument: text) } }
    private func after(_ seconds: Double, _ what: @escaping () -> Void) { later.append((time + seconds, what)) }

    private func finish(_ win: Bool) {
        // 拍好的三张留在画面上，不再盖章。
        kept = win && round is SRPetModePose ? round?.items ?? [] : []
        round = nil; ask = nil; meter = .none; button = nil; hasFinder = false; world.petLift = 0; lastCue = nil; cueUntil = 0; ghost = nil; words.sync([], push: -5); isTouching = false
        settle()
        let isFirst = win && !isDone
        outcome = Outcome(win: win, isFirst: isFirst); rig?.release()
        if win {
            isDone = true
            pet.play(.cheer, duration: 3.6); pet.hop(3); feel?.feel(.answerRight, strength: 1)
            if kept.isEmpty, !reduced { wonAt = time; after(SRPetPlayStamp.hit) { [weak self] in self?.stamped() } } else { wonAt = kept.isEmpty ? time - 2 : nil; showsResult = true; praise() }
            if isFirst { onWin() }
        } else { pet.play(.sad, duration: 2.6); feel?.feel(.lose, strength: 1); showsResult = true }
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
    private func stamped() { feel?.feel(.dieSettle, strength: 1); pet.squash(-4); showsResult = true; praise() }
    private func praise() { let line = SRPetModeLines.next(.done, count: Int(time), pet: pet.pet); pet.say(line, duration: SRPetModeTalk.seconds(line)) }
    /// 玩完了：宠物站到跟前，东西退到它身后正中。
    private func settle() { pet.tall = 4.1 * min(1.05, max(0.62, camera.height / 844)); pet.put(at: DGGround(distance: camera.distance(atScreenY: camera.line(0.97)), x: 0)) }

    /// 宠物现在这一格，剪下来当照片和影子。
    private func picture() -> Image? {
        guard let l = pet.player.layers.last else { return nil }
        let w = Double(l.image.width) * l.unit.width, h = Double(l.image.height) * l.unit.height, x = Double(l.image.width) * l.unit.minX, y = Double(l.image.height) * l.unit.minY, inner = l.cell.inner
        return l.image.cropping(to: CGRect(x: x + inner.x * w, y: y + inner.y * h, width: inner.width * w, height: inner.height * h)).map { Image(decorative: $0, scale: 1) }
    }

    // MARK: 问

    private func startAsk(_ person: SRPetPlayPerson) {
        let size = stop.thing?.size ?? SRPetModeProp(stop).size, at = SRPetPlayAsk.stage(camera, thing: size)
        var a = SRPetPlayAsk(person)
        let line = a.begin()
        round = nil; ask = a; meter = .none; button = nil; hasFinder = false
        pet.tall = at.tall; pet.put(at: at.pet); pet.play(.idle, duration: nil)
        after(0.65) { [weak self] in self?.speak(line) }
    }
    private func speak(_ line: String) {
        let s = SRPetPlayAsk.seconds(line)
        rig?.talk(reduced ? 0 : s); pet.play(.sniff, duration: s); feel?.feel(.tap, strength: 1); announce(line)
    }
    func question(_ id: String) {
        let wait = ask?.ask(id)
        if wait != nil, let line = Int(id) { onAsk(line) }
        self.wait(wait)
    }
    func showThing(_ id: String) { wait(ask?.show(id)) }
    func reply(_ i: Int) { wait(ask?.reply(i)) }
    private func wait(_ seconds: Double?) {
        guard let seconds else { return }
        feel?.feel(.tap, strength: 1)
        after(seconds) { [weak self] in
            guard let self, let said = self.ask?.answer() else { return }
            self.speak(said.say)
            if let nag = said.nag { self.announce(nag) }
            guard said.isNew else { return }
            let isRoad = !said.roads.isEmpty
            self.after(isRoad ? 0.9 : SRPetPlayAsk.seconds(said.say)) { [weak self] in
                guard let self, self.ask != nil else { return }
                self.pet.play(isRoad ? .cheer : .poke, duration: 1.6)
                if isRoad { self.pet.hop(2); self.feel?.feel(.gain, strength: 1); self.rig?.bump(); said.roads.forEach { self.announce("多了一条路，\($0)") } }
            }
        }
    }
    func finishAsk() { if ask?.finish() == true { finish(true) } }
    /// 点它一下也会应。
    private func tapThing(_ at: CGPoint) {
        guard let item = prop else { return }
        let size = SRPetModeProp(stop).size, p = camera.project(item.spot), h = size.height * item.scale * p.scale
        guard abs(at.x - p.x) < 80, at.y > p.y - h - 12, at.y < p.y + 12 else { return }
        rig?.bump(); rig?.hit(true); after(0.15) { [weak self] in self?.rig?.release() }; feel?.feel(.tap, strength: 1)
    }

    // MARK: 一帧

    fileprivate func tick(_ now: Double) {
        let dt = last == 0 ? 0 : min(0.09, max(0, now - last))
        last = now
        guard dt > 0, isReady else { return }
        time += dt
        if later.contains(where: { $0.at <= time }) { let due = later.filter { $0.at <= time }; later.removeAll { $0.at <= time }; due.forEach { $0.what() } }
        for i in puffs.indices { puffs[i].step(dt) }
        puffs.removeAll(where: \.isOver)
        if let r = ring, time - r.at > 0.6 { ring = nil }
        if var r = round { r.base.pet = pet.spot; r.step(dt); commit(r) }
        drive(dt)
        words.step(dt, still: reduced)
        world.frame &+= 1
    }
    /// 规则走完这一步以后，东西、镜头、手势提示跟上。
    private func drive(_ dt: Double) {
        rig?.step(dt, still: reduced)
        if let t = round as? SRPetModeTurn { rig?.turn(t.speed, dt); rig?.lift(t.got / t.need) } else if outcome != nil { rig?.turn(0, dt) }
        if let s = round as? SRPetModeStrike, stop.thing == .clock { rig?.point(minute: s.angle, hour: s.angle / 12) } else if stop.thing == .clock { rig?.point(clock: Self.hours) }
        if let want = target {
            let k = 1 - exp(-dt * 7), at = propAt ?? (d: 27.0, x: 1.0, s: want.s)
            propAt = reduced ? want : (d: at.d + (want.d - at.d) * k, x: at.x + (want.x - at.x) * k, s: at.s + (want.s - at.s) * k)
        }
        guard let r = round else { cueAlpha = max(0, cueAlpha - dt * 5); return }
        dashes.step(dt, glow: r.items.compactMap { if case .dash = $0.art { return $0.glow }; return nil })
        if let ride = r.ride { pet.put(at: ride.spot); world.petLift = ride.height * camera.scale(at: ride.spot.distance) } else if world.petLift != 0 { world.petLift = 0 }
        let moved = r.advanced - advancedBefore
        if moved > 0 { advancedBefore = r.advanced; world.scroll.walk(frames: moved / SRGroundScroll.unitsPerFrame, spot: DGGround(distance: 9, x: 0), now: CACurrentMediaTime()) }
        // 跳的那种，过一会儿再指同一块就指错了，所以只示范当下的。
        if let c = r.cue { lastCue = c } else if r is SRPetModeHop { lastCue = nil }
        if nudge.tick(now: time, busy: isTouching) { cueUntil = time + 2.4 }
        let shows = lastCue != nil && !isTouching && (r.cue != nil || time < cueUntil)
        cueAlpha = shows ? min(1, cueAlpha + dt * 3) : max(0, cueAlpha - dt * 5)
    }
    private static var hours: Double { let c = Calendar.current.dateComponents([.hour, .minute, .second], from: .now); return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600 }

    // MARK: 画什么

    private var target: (d: Double, x: Double, s: Double)? {
        if ask != nil { let at = SRPetPlayAsk.stage(camera, thing: SRPetModeProp(stop).size); return (at.prop.distance, at.prop.x, at.scale) }
        if outcome != nil { return (30, 0, SRPetModeProp(stop).size.scale) }
        guard let p = round?.prop else { return nil }
        return (p.spot.distance, p.spot.x, p.scale)
    }
    /// 路尽头那件现在在哪：换位置时滑过去，不跳。
    var prop: SRPetModeItem? {
        guard let want = target else { return nil }
        let at = propAt ?? want
        var item = round?.prop ?? SRPetModeProp(stop).item(want.d, want.x)
        item.spot = DGGround(distance: at.d, x: at.x); item.scale = at.s
        return item
    }
    func items(front: Bool) -> [SRPetModeItem] { round?.items.filter { $0.isFront == front } ?? [] }
    var photoItems: [SRPetModeItem] { (round?.items ?? kept).filter { if case .photo = $0.art { return true }; return false } }
    /// 骰子现在在哪、滚到第几秒；二十面那颗一上来从天上掉下来。
    var die: (shape: SRPetPlayDie, age: Double, spot: DGGround, height: Double)? {
        guard let r = round, let d = r.rolling, let item = r.items.first(where: { if case .die = $0.art { return true }; return false }) else { return nil }
        let isWaiting = (r as? SRPetModeD20)?.hasRolled == false
        return (SRPetPlayDie(sides: d.sides, from: dieFrom, face: d.face), reduced ? SRPetModeDie.length : d.age, item.spot, reduced ? 0 : isWaiting ? SRPetPlayDie.drop(r.base.time) : d.height)
    }
    var cue: SRPetModeCue? { lastCue }
    var ringNow: (spot: DGGround, age: Double, big: Double)? { ring.map { ($0.spot, (time - $0.at) / 0.6, $0.big) } }
    var stampAge: Double? { wonAt.map { time - $0 } }

    #if DEBUG
    /// 预览用：直接到结果。
    func previewEnd(_ win: Bool) { finish(win) }
    #endif
}

extension SRPetModeRound {
    /// 这一局用到的那颗骰子。
    var rolling: SRPetModeDie? { (self as? SRPetModeDice)?.die ?? (self as? SRPetModeD20)?.die }
}

/// 定时器会一直抓着它的目标，隔一层，免得画面关了还放不掉。
private final class SRPetPlayTick: NSObject {
    weak var stage: SRPetPlayStage?
    init(_ stage: SRPetPlayStage) { self.stage = stage }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let stage { stage.tick(link.timestamp) } else { link.invalidate() } }
}
#endif
