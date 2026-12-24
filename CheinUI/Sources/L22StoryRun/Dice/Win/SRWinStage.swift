#if canImport(UIKit)
import MetalKit
import QuartzCore
import SwiftUI
import UIKit

/// 宠物那颗骰子。名字和 SRDieRivalController 一样，它拿来就能用。
@MainActor protocol SRWinRival: AnyObject {
    var onScreen: (x: Double, y: Double, radius: Double) { get }
    func setHeat(_ value: Double)
    /// 压灭。
    func dim()
    func light(_ outcome: DGDieLight)
    func hop(_ height: Double)
}
extension SRDieRivalController: SRWinRival {}

/// 能直接站到一处的宠物：被光推开半步、让出自己那颗骰子。只会走不会站过去的，这两样就省掉。
@MainActor protocol SRWinPetSpot: DGPetHandle {
    func put(at spot: DGGround)
    /// 自己跳一下，手上没有感觉：网页里它跳是不震的。
    func bounce(_ height: Double)
    /// 此刻立成什么样、画的是哪几张图；影子和身上的光跟着它。
    var pose: SRWinPetPose { get }
    var picture: [SRPetPlayer.Layer] { get }
    /// 现在能不能为了朝着自己那颗整个翻过来：走着、说着话的时候不翻。
    var canTurn: Bool { get }
}
extension SRPetController: SRWinPetSpot {
    var pose: SRWinPetPose { .make(place: place, tall: tall, scale: camera.scale(at: spot.distance), flipped: walk.isWalking && walk.isFlipped) }
    var picture: [SRPetPlayer.Layer] { player.layers }
    var canTurn: Bool { bubble == nil && !walk.isWalking }
}

/// 输赢那一下的总指挥：一个钟，两层画面、两颗骰子、宠物、震动都跟着它走。
@MainActor final class SRWinStage: ObservableObject {
    /// 要由外面套上去的几样，合在一起，一帧只通知一次。
    struct Outside: Equatable {
        /// 镜头凑近几倍、凑向哪、往下震几点：骰子、宠物、地面、这两层一起套。字和按钮不套。
        var zoom = 1.0, focus = UnitPoint.center, shake = 0.0
        /// 宠物身上：被照亮多少、暗下去多少、这一刻该不该翻过来朝着自己那颗。
        var petLight = 0.0, petDim = 0.0, petFlip = false
        /// 宠物身上的光由画布照着它的轮廓画；不然只能整个提亮一点。
        var isPetPainted = false
        /// 纸本远处那座城站在地平线上面，这一层够不着它，由地面自己压暗。
        var townDim = 0.0
    }
    @Published private(set) var outside = Outside()
    /// 正在演，还没到能往下走的时候；这时点一下交给 tap()。
    @Published private(set) var isPlaying = false
    /// 二维画法跟着它重画。
    @Published private(set) var revision = 0
    var zoom: Double { outside.zoom }
    var focus: UnitPoint { outside.focus }
    var petLight: Double { outside.petLight }
    var petDim: Double { outside.petDim }

    let look: DGLook, tone: SRGroundTone
    /// 底下铺着哪张场景图；没有就照旧画自己的纹理。
    let scene: SRScenePictures.Scene?
    var camera: DGCamera
    var reduced = false
    weak var die: (any DGDieHandle)? { didSet { listen() } }
    weak var rival: (any SRWinRival)?
    weak var pet: (any DGPetHandle)?
    weak var feel: (any DGFeelSink)? { didSet { listen() } }
    /// 外面有没有照 petFlip 把宠物翻过来；预览里没翻，画布也就不翻。
    var turnsPet = true
    private var picture: SRWinPetPicture?, isFrozen = false
    /// 底下那块地的底细，光照着它亮。
    private(set) var relief: MTLTexture?
    private var isReliefWhole = false, reliefWork: Task<Void, Never>?

    /// 此刻画什么；nil 是没在演。
    private(set) var light: SRWinLight?
    /// 地上那一层要跟着荡一圈波的时候叫：哪里、多大劲。
    var onRipple: ((DGGround, Double) -> Void)?
    /// 每一格：x、多远、第几格，第四个数空着。
    private(set) var stones: [SIMD4<Float>] = []
    private(set) var slots = [SIMD4<Float>](repeating: .zero, count: SRWinShader.slots)
    private(set) var cells: [SRWinCell] = []
    private(set) var mine = Spot(), his = Spot()

    /// 一颗骰子：在屏幕上哪里多大，脚下是地上哪里，中心离地多高，半径几个单位。
    struct Spot: Equatable { var x = 0.0, y = 0.0, radius = 1.0, ground = DGGround(distance: 14, x: 0), height = 1.0, size = 1.0 }

    private struct Run {
        var plan: SRWinPlan, kind: DGRollKind, full: Bool, distance: Double, cues: [SRWinPetCue]
        var home: DGGround, away: (x: Double, distance: Double), dieIsRight: Bool, hasRival: Bool, stone: Double
        var time = 0.0, next = 0, cue: SRWinPetCue?, step = 0, lastTick = -1.0, slide = 0.0, isRivalOut = false
    }
    private var run: Run?, lens = SRWinLens(), fade: (from: SRWinLight, time: Double)?
    private var turn = 0, waiting: [CheckedContinuation<Void, Never>] = [], leaving: [CheckedContinuation<Void, Never>] = []
    private var surfaces: [SRWinSurface] = [], onScreen = 0, link: CADisplayLink?, last = 0.0
    private let ink: Paint, gain: Double, pale: Double

    /// 颜色只在开头拆一次，不在每帧里拆字符串。
    private struct Paint { var bright: SIMD4<Float>, base: SIMD4<Float>, goldBright: SIMD4<Float>, goldBase: SIMD4<Float>, rival: SIMD4<Float>, ring: SIMD4<Float> }

    init(look: DGLook, palette: DGPalette, camera: DGCamera) {
        let tone = SRGroundTone.make(look: look, palette: palette), ink = SRWinInk.make(look), scene = SRScenePictures.scene(for: tone, worn: nil), pale = scene.map { SRWinInk.pale(floor: $0.paint.floor) } ?? SRWinInk.pale(tone)
        func color(_ c: SRGroundRGB) -> SIMD4<Float> { SIMD4(Float(c.r / 255), Float(c.g / 255), Float(c.b / 255), 0) }
        self.look = look; self.tone = tone; self.scene = scene; self.camera = camera; self.pale = pale; gain = 0.62 - 0.57 * pale
        self.ink = Paint(bright: color(ink.bright), base: color(ink.base), goldBright: color(SRWinInk.gold.bright), goldBase: color(SRWinInk.gold.base), rival: color(SRWinInk.rival), ring: color(SRWinInk.ring(look)))
    }

    /// 掷出 20 落定那一下是三下，别的点数一下。骰子报震动时不带点数，这里让震动那头自己来看骰子停在几。
    private func listen() {
        guard let haptics = feel as? SRFeelHaptics else { return }
        haptics.landedFace = { [weak die = die as? SRDieController] in
            guard let die, die.motion.mode == .resting else { return nil }
            return die.motion.face
        }
    }

    // MARK: 外面叫的

    /// 演一次。到时间，或者放开以后点一下就返回；离开、没有画面也会返回。返回以后光还留着，等 leave() 或者下一次。
    /// elapsed 是从骰子落定到现在用掉的秒数。luck 是掷的那一刻有几颗幸运，不给就看回执里剩几颗（赢了不扣，一样）。
    func play(receipt: DGReceipt, need: Int, kind: DGRollKind, elapsed: Double, canReroll: Bool, luck: Int? = nil) async {
        begin(receipt: receipt, need: need, kind: kind, elapsed: elapsed, canReroll: canReroll, luck: luck)
        guard let plan = run?.plan else { return }
        let mine = turn
        isPlaying = true
        // 没有画面、减弱动态：直接是结果。没有画面就不等了，没有人在看。
        if plan.reduced || onScreen == 0 { settle() }
        guard onScreen > 0 else { return finish(mine) }
        if !plan.reduced { startClock() }
        // 画面停了也不会卡住。
        let guardian = Task { [weak self] in
            try? await Task.sleep(for: .seconds(plan.duration + (plan.reduced ? 0 : 0.9)))
            if !Task.isCancelled { self?.finish(mine) }
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { c in
                if turn == mine, isPlaying, !Task.isCancelled { waiting.append(c) } else { c.resume() }
            }
        } onCancel: { Task { @MainActor [weak self] in self?.finish(mine) } }
        guardian.cancel()
        finish(mine)
    }

    /// 点一下：放开以后才算，太早的不收，免得把最要紧的那一下点没了。
    func tap() {
        guard isPlaying, let run, run.plan.reduced || run.time >= run.plan.release + 0.32 else { return }
        finish(turn)
    }

    /// 收场：三百毫秒里把暗的、亮的都收掉，然后撒手。重掷以前、换到下一屏以前叫。宠物那颗要重新亮，由外面叫它自己的 light。
    func leave() async {
        finish(turn)
        guard let now = light else { return }
        guard onScreen > 0, !reduced, run?.plan.reduced == false else { return clear() }
        if fade == nil { fade = (now, 0) }
        startClock()
        let guardian = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.7))
            if !Task.isCancelled { self?.clear() }
        }
        await withCheckedContinuation { leaving.append($0) }
        guardian.cancel()
    }

    /// 停在某一刻，给预览和并排看图用。
    func freeze(at time: Double, receipt: DGReceipt, need: Int, kind: DGRollKind, elapsed: Double, canReroll: Bool, luck: Int? = nil) {
        begin(receipt: receipt, need: need, kind: kind, elapsed: elapsed, canReroll: canReroll, luck: luck)
        guard var run else { return }
        if run.plan.reduced { settle(); return }
        isFrozen = true
        run.time = max(0, time)
        lens.step(from: 0, to: run.time, plan: run.plan, kind: kind, full: run.full)
        let now = SRWinLight.at(run.time, plan: run.plan, kind: kind, full: run.full, distance: run.distance, look: look, pale: pale)
        run.cue = run.cues.last { $0.at <= run.time }
        self.run = run
        light = now
        if let cue = run.cue {
            // 没指定停在哪一帧的，按这一刻该演到哪帧停住。
            let info = SRPetSheet.info(cue.clip), frame = cue.frame ?? Int((run.time - cue.at) * Double(info.fps)) % max(1, info.frames)
            pet?.hold(cue.clip, frame: frame)
        }
        moveBack(now.petSlide)
        die?.setHeat(now.dieHeat)
        if run.plan.tier == .lucky ? now.isGold : run.time >= run.plan.release { die?.light(outcome(run.plan.tier)) }
        lightRival(now, isResult: run.time >= run.plan.release)
        publish(now)
        redraw()
        keepUp()
    }

    // MARK: 开头和结尾

    private func begin(receipt: DGReceipt, need: Int, kind: DGRollKind, elapsed: Double, canReroll: Bool, luck: Int?) {
        finish(turn)
        clear()
        turn += 1; isFrozen = false
        let tier = SRWinTier.of(receipt: receipt, need: need)
        // 最后那颗加成刚刚越过门槛：已经悬过一次了，光不再慢慢走。
        let leaped = receipt.passed && tier != .lucky && tier != .crit && receipt.natural < need && receipt.total > receipt.natural
        let plan = SRWinPlan.make(tier: tier, kind: kind, total: receipt.total, need: need, elapsed: elapsed, canReroll: canReroll, reduced: reduced, leaped: leaped)
        let home = pet?.spot ?? DGGround(distance: camera.distance(atScreenY: camera.line(0.4)), x: -2.5)
        mine = spot(die?.onScreen ?? (x: camera.width / 2, y: camera.line(0.9), radius: 60))
        if let at = rival?.onScreen { his = spot(at) } else {
            let ground = DGGround(distance: max(camera.push + 2, home.distance - 1.5), x: home.x + 3), p = camera.project(ground, height: 0.8)
            his = Spot(x: p.x, y: p.y, radius: p.scale, ground: ground, height: 0.8, size: 1)
        }
        cells = SRWinPath.make(from: (mine.x, mine.y, mine.radius), to: (his.x, his.y, his.radius), need: plan.cells, camera: camera, petX: camera.project(home).x)
        var length = 0.0
        for (a, b) in zip(cells, cells.dropFirst()) { length += hypot(a.x - b.x, a.y - b.y) }
        let gap = cells.count > 1 ? length / Double(cells.count - 1) : 8
        stones = cells.enumerated().map { SIMD4(Float($1.ground.x), Float($1.ground.distance), Float($0), 0) }
        let dx = home.x - mine.ground.x, dz = home.distance - mine.ground.distance, away = max(hypot(dx, dz), 0.001)
        run = Run(plan: plan, kind: kind, full: tier == .lucky && (luck ?? receipt.after.luck) >= 5, distance: away,
                  cues: SRWinPetCue.make(plan: plan, kind: kind, distance: away, full: tier == .lucky && (luck ?? receipt.after.luck) >= 5), home: home, away: (dx / away, dz / away),
                  dieIsRight: his.ground.x > home.x, hasRival: rival != nil, stone: min(11.5, max(5, gap * 0.8)))
        lens.reset(); readRelief()
        light = SRWinLight.at(0, plan: plan, kind: kind, full: run?.full ?? false, distance: away, look: look, pale: pale)
        moveBack(0)
    }

    private func spot(_ at: (x: Double, y: Double, radius: Double)) -> Spot {
        let ground = SRWinPath.ground(camera, x: at.x, y: at.y + at.radius * 0.8), size = at.radius / camera.scale(at: ground.distance)
        return Spot(x: at.x, y: at.y, radius: at.radius, ground: ground, height: size * 0.8, size: size)
    }

    /// 直接是结果：骰子、宠物、震动都到位，光已经铺开（或者停在差的那几格）。
    private func settle() {
        guard let run else { return }
        var plan = run.plan
        plan.reduced = true
        let now = SRWinLight.at(0, plan: plan, kind: run.kind, full: run.full, distance: run.distance, look: look, pale: pale)
        self.run?.plan = plan; self.run?.next = run.cues.count
        light = now
        die?.light(outcome(plan.tier)); die?.setHeat(now.dieHeat)
        lightRival(now, isResult: true)
        pet?.play(SRWinPetCue.last(plan, kind: run.kind), duration: nil)
        feel?.buzz(plan.tier.passed ? .reducedWin : .reducedLose)
        publish(now)
        redraw()
        keepUp()
    }

    /// 停在一刻的时候，宠物那颗该是什么样：压灭、跟着一起亮，还是照旧。
    private func lightRival(_ now: SRWinLight, isResult: Bool) {
        if now.isRivalOut { rival?.dim(); return }
        if now.isRivalLit, isResult { rival?.light(.passed) }
        rival?.setHeat(now.rivalHeat)
    }

    /// 停在一刻不走钟的时候，宠物那张图可能过一会儿才到：到了影子才换成真的轮廓。
    private func keepUp() {
        let mine = turn
        Task { [weak self] in
            for _ in 0..<12 {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, self.turn == mine, self.link == nil, let now = self.light else { return }
                self.publish(now); self.redraw()
            }
        }
    }

    private func finish(_ which: Int) {
        guard which == turn, isPlaying else { return }
        isPlaying = false
        if let run, !run.plan.reduced, run.next < run.cues.count, !run.plan.keepsGlow { pet?.play(run.plan.tier.passed ? .sad : SRWinPetCue.talks(run.plan, kind: run.kind) ? .talk : .idle, duration: nil) }
        if let end = run?.cues.count { run?.next = end }
        let all = waiting
        waiting = []
        all.forEach { $0.resume() }
    }

    private func clear() {
        light = nil; run = nil; fade = nil; stones = []; cells = []
        lens.reset(); stopClock()
        (die as? SRDieController)?.stage?.dusk = 0
        if outside != Outside() { outside = Outside() }
        redraw()
        let all = leaving
        leaving = []
        all.forEach { $0.resume() }
    }

    private func outcome(_ tier: SRWinTier) -> DGDieLight {
        switch tier { case .crit: .critical; case .lucky: .lucky; case .near, .far: .failed; case .edge, .win, .big: .passed }
    }
    private func buzz(_ tier: SRWinTier) -> SRFeelBuzz {
        switch tier { case .crit: .winTwenty; case .lucky: .winLucky; case .near, .far: .lose; case .edge: .winEdge; case .win, .big: .winPlain }
    }

    // MARK: 每一帧

    private func advance(_ dt: Double) {
        guard var run else { return stopClock() }
        if var fade {
            fade.time += dt
            let k = 1 - SRWinPlan.smooth(fade.time / 0.3)
            self.fade = fade
            for _ in 0..<4 { lens.relax(dt / 4, toward: 1) }
            if fade.time >= 0.3 { return clear() }
            let now = fade.from.faded(k)
            light = now; publish(now); redraw()
            return
        }
        let before = run.time == 0 ? -1 : run.time, plan = run.plan
        run.time += dt
        let t = run.time, now = SRWinLight.at(t, plan: plan, kind: run.kind, full: run.full, distance: run.distance, look: look, pale: pale)
        lens.step(from: t - dt, to: t, plan: plan, kind: run.kind, full: run.full)
        light = now
        if isPlaying {
            while run.next < run.cues.count, run.cues[run.next].at <= t {
                let cue = run.cues[run.next]
                run.next += 1
                act(cue, &run)
            }
            beats(&run, now, from: before, to: t)
            die?.setHeat(now.dieHeat)
            if now.isRivalOut { if !run.isRivalOut { run.isRivalOut = true; rival?.dim() } } else { rival?.setHeat(now.rivalHeat) }
            if let cue = run.cue {
                if cue.sag != 0 { pet?.squash(cue.sag * 210 * dt) }                      // 一直往下坠
                if cue.shivers { pet?.lean(sin(t / 0.021) * 26 * dt / 2.4) }             // 憋着抖
            }
            if abs(now.petSlide - run.slide) > 0.002, run.cue?.walksOver != true { run.slide = now.petSlide; moveBack(now.petSlide) }
        }
        self.run = run
        publish(now)
        redraw()
        if isPlaying, t >= plan.duration { finish(turn) }
        // 往下走了光还留着：慢一点画；再久就停住不动。还能重掷的那点光一直一明一暗。
        if !isPlaying {
            if !plan.keepsGlow, t > plan.duration + 6 { stopClock(); publish(now); redraw() } else { link?.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30) }
        }
    }

    /// 换骰子的灯、震动、几下额外的压扁，都卡在时刻上，只做一次。
    private func beats(_ run: inout Run, _ now: SRWinLight, from a: Double, to b: Double) {
        let plan = run.plan, tier = plan.tier, go = plan.release + plan.stop
        func at(_ moment: Double) -> Bool { a < moment && b >= moment }
        let flip = plan.touch + plan.lose
        if tier == .lucky, at(flip) { die?.light(.lucky); feel?.buzz(.flip) }
        if tier == .lucky, at(flip + plan.pull) { pet?.squash(-1.4); feel?.buzz(.pulled) }
        if tier.passed, tier != .lucky, at(plan.touch) { pet?.squash(-0.7); feel?.buzz(.snuff) }
        if at(plan.release) {
            if tier != .lucky { die?.light(outcome(tier)) }
            feel?.buzz(buzz(tier))
            if tier == .edge { rival?.light(.passed); rival?.hop(4) }
            if tier.passed, tier != .edge, tier != .lucky { onRipple?(his.ground, 1) }
        }
        if tier == .edge, at(plan.touch) { onRipple?(his.ground, 1) }
        if tier == .crit, at(go + 0.62) { pet?.squash(-3); feel?.buzz(.secondTwenty) }
        if run.full, at(go + 0.5) { pet?.squash(-2.4); feel?.buzz(.secondLucky) }
        // 每亮一格轻轻一下；最后两格慢，也重一点。太密的不震。幸运先输掉那一段不震，光倒着流回来才一格一格震。
        if tier == .lucky, b < flip { return }
        let lit = b < plan.release ? Int(max(tier == .lucky ? 0 : now.head, now.back).rounded(.down)) : run.step
        if lit > run.step {
            let last = plan.last > 0 && plan.reached - lit < 2
            run.step = lit
            if last || b - run.lastTick > (tier == .lucky ? 0.04 : 0.055) { run.lastTick = b; feel?.buzz(tier == .lucky ? .pull : last ? .stepLast : .step) }
        }
    }

    private func act(_ cue: SRWinPetCue, _ run: inout Run) {
        run.cue = cue
        if cue.walksOver, let pet {   // 朝你走过来几步，不走到自己那颗前面
            let side = run.dieIsRight ? -0.72 : 0.72
            let to = DGGround(distance: run.home.distance - run.away.distance * 2.4, x: run.home.x - run.away.x * 2.4 + side)
            pet.play(cue.clip, duration: nil)
            pet.walk(to: run.hasRival ? SRWinPetCue.clear(pet: to, die: his.ground) : to, speed: 6)
        } else if cue.isBeat {
        } else if let frame = cue.frame { pet?.hold(cue.clip, frame: frame) } else { pet?.play(cue.clip, duration: nil) }
        let toward = run.dieIsRight ? 1.0 : -1.0
        if cue.squash != 0 { pet?.squash(cue.squash) }
        if cue.lean != 0 { pet?.lean(cue.lean * toward) }
        if cue.hop > 0 { if let pet = pet as? any SRWinPetSpot { pet.bounce(cue.hop) } else { pet?.hop(cue.hop) } }
        if cue.dieHop > 0 { rival?.hop(cue.dieHop) }
        if let one = cue.buzz { feel?.buzz(one) }
    }

    /// 被光推开半步；顺便保证不挡住自己那颗。
    private func moveBack(_ far: Double) {
        guard let run, let pet = pet as? any SRWinPetSpot else { return }
        let to = DGGround(distance: run.home.distance + run.away.distance * far, x: run.home.x + run.away.x * far)
        let clear = run.hasRival ? SRWinPetCue.clear(pet: to, die: his.ground) : to
        if clear != pet.spot { pet.put(at: clear) }
    }

    private func publish(_ now: SRWinLight) {
        var next = Outside()
        // 两颗中间，偏向宠物那颗一点；幸运翻过来以后凑向你那颗。
        let x = (mine.x + his.x) / 2, y = mine.y * 0.45 + his.y * 0.55
        next.focus = UnitPoint(x: (x + (mine.x - x) * now.focus) / camera.width, y: (y + (mine.y - y) * now.focus) / camera.height)
        next.zoom = lens.isResting ? 1 : lens.zoom; next.shake = lens.isResting ? 0 : -lens.kick * camera.height / 2
        next.petLight = min(1, now.petLight); next.petDim = now.petDim
        if let run, let cue = run.cue {   // 闻的那张图朝左画，戳的那张朝右画
            if cue.clip == .sniff { next.petFlip = cue.towardDie == run.dieIsRight }
            if cue.clip == .poke { next.petFlip = !run.dieIsRight }
        }
        (die as? SRDieController)?.stage?.dusk = now.dim
        next.isPetPainted = paintsPet(now); next.townDim = min(0.85, max(0, now.dim * 1.05))
        if next != outside { outside = next }
    }

    // MARK: 画面

    /// 身上的光只在钟走着的时候画：停了钟宠物还在动，轮廓就对不上了。
    func paintsPet(_ now: SRWinLight) -> Bool {
        guard !surfaces.isEmpty, link != nil || isFrozen, let pet = pet as? any SRWinPetSpot else { return false }
        return !pet.picture.isEmpty && now.petLight + now.petWarm + now.dim > 0.004
    }
    /// 宠物这一格的图，画之前叫一次。
    func petTexture(_ device: MTLDevice, _ buffer: MTLCommandBuffer) -> MTLTexture? {
        if picture == nil { picture = SRWinPetPicture(device: device, shape: .of(pet?.pet ?? .peng)) }
        picture?.update((pet as? any SRWinPetSpot)?.picture ?? [])
        picture?.prepare(buffer)
        return picture?.texture
    }

    func redraw() {
        for surface in surfaces { surface.show(light != nil) }
        if surfaces.isEmpty { revision &+= 1 }
    }
    func add(_ surface: SRWinSurface) { surfaces.append(surface); readRelief() }
    /// 大图到了就照大图做一份底细，做过就不再做。
    private func readRelief() {
        guard let scene, !isReliefWhole, reliefWork == nil, let device = surfaces.first?.device, let map = SRSceneReliefMap(scene, device: device) else { return }
        guard map.isWhole || relief == nil else { return }
        if relief == nil { relief = SRSceneReliefMap.flat(device, light: SRWinInk.light(scene.paint.floor)) }
        reliefWork = Task { [weak self] in
            let made = await Task.detached(priority: .userInitiated) { SRSceneReliefPrint(texture: map.texture()) }.value
            guard !Task.isCancelled, let self else { return }
            self.reliefWork = nil
            if let texture = made.texture { self.relief = texture; self.isReliefWhole = map.isWhole }
            if self.link == nil { self.redraw() }
        }
    }
    func remove(_ surface: SRWinSurface) { surfaces.removeAll { $0 === surface } }
    func appear() { onScreen += 1; readRelief(); redraw() }
    /// 离开这一场：等着的人放走，钟停掉。
    func disappear() {
        onScreen = max(0, onScreen - 1)
        if onScreen == 0 { finish(turn); clear(); picture = nil; reliefWork?.cancel(); reliefWork = nil; relief = nil; isReliefWhole = false }
    }

    /// 把这一刻的数排成着色器要的样子。顺序见 SRWinShader。
    func fill(pixelsPerPoint: Double) {
        guard let l = light, let run else { return }
        if let at = rival?.onScreen { his = self.spot(at) }   // 结尾它那颗被推过来，地上那圈光跟着走
        func f(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
        func with(_ c: SIMD4<Float>, _ w: Double) -> SIMD4<Float> { SIMD4(c.x, c.y, c.z, Float(w)) }
        let kind = switch look { case .stardust: 0.0; case .paper: 1.0; case .survival: 2.0; case .cyber: 3.0 }
        let spot = pet?.spot ?? run.home, foot = camera.project(spot), tall = pet.map { max(1, (foot.y - $0.headOnScreen.y) / foot.scale) } ?? 11
        slots[0] = f(l.dim, l.mineFloor, l.petFloor, l.since); slots[1] = f(l.reach, l.lit, l.afterglow, gain)
        slots[2] = f(l.gold, l.goldReach, l.goldWave, l.isFull ? 1 : 0); slots[3] = f(kind, CACurrentMediaTime().truncatingRemainder(dividingBy: 900), camera.width, camera.height)
        slots[4] = f(mine.ground.x, -mine.ground.distance, mine.height, mine.radius); slots[5] = f(his.ground.x, -his.ground.distance, his.height, his.size)
        slots[6] = f(spot.x, -spot.distance, tall, pet == nil ? 0 : 1)
        slots[7] = with(l.isGold ? ink.goldBright : ink.bright, l.spread); slots[8] = with(l.isGold ? ink.goldBase : ink.base, l.isTwenty ? 1 : 0); slots[9] = with(ink.rival, l.core)
        slots[10] = f(mine.x, mine.y, l.veil, l.rim); slots[11] = f(0, 0, camera.push, camera.pan)
        slots[12] = f(camera.horizon, pixelsPerPoint, camera.focal, SRWinSurface.bleed); slots[13] = f(l.head, l.back, l.missingFrom, l.ember)
        slots[14] = f(l.steps, l.bright, Double(run.plan.cells), run.stone); slots[15] = f(pale > 0.6 ? 1 : 0, scene.map { SRWinInk.light($0.paint.floor) } ?? 0, DGCamera.eye, SRGroundTexture.melt)
        slots[16] = f(l.ring.reach, l.ring.bright, l.second.reach, l.second.bright); slots[17] = l.isGold || l.isTwenty ? ink.goldBase : ink.ring
        if let scene {   // 图摆在哪：中间那层、最近那层错开得不一样，中间那一截慢慢换过去
            let layers = scene.layers, place = SRScenePictures.place(layers, camera: camera, still: reduced), last = layers.count - 1, near = SRScenePictures.whole(from: place.layers[last], layers[last])
            slots[18] = f(place.whole.x, place.whole.y, place.whole.width, place.whole.height); slots[24] = f(near.x, near.y, near.width, near.height)
            slots[11] = f(layers[last].top / SRScenePictures.height, (layers[last - 1].top + layers[last - 1].height) / SRScenePictures.height, camera.push, camera.pan)
        }
        let handle = pet as? any SRWinPetSpot, pose = handle?.pose ?? Self.plain(pet, tall: tall)
        let isTurned = turnsPet && outside.petFlip && handle?.canTurn == true
        // 从宠物身子中间往你那颗看过去的方向，屏幕上量，y 朝上。
        let middle = foot.y - pose.tall * 0.5 * pose.scaleY * foot.scale, dx = mine.x - foot.x, dy = middle - mine.y, far = max(1, hypot(dx, dy)), other = rival?.onScreen ?? (x: his.x, y: his.y, radius: his.radius)
        slots[19] = f(pose.width, pose.height, pose.tall, pose.lift); slots[20] = f(pose.scaleX, pose.scaleY, pose.tilt, pose.flipped != isTurned ? -1 : 1)
        slots[21] = f(foot.x, foot.y, foot.scale, l.petDim); slots[22] = f(dx / far, dy / far, l.petLight, l.petWarm)
        slots[23] = f(other.x, other.y, other.radius, SRPetCell.wide.foot)
    }

    /// 不是真宠物（替身）：照身材立一个。
    private static func plain(_ pet: (any DGPetHandle)?, tall: Double) -> SRWinPetPose {
        let whole = tall / max(0.1, SRPetShape.of(pet?.pet ?? .peng).tall), height = whole * SRPetPlace.cellHeight
        return SRWinPetPose(width: height * SRPetPlace.cellAspect * SRPetCell.wide.across, height: height * SRPetCell.wide.up, tall: whole)
    }

    private func startClock() {
        if link == nil {
            let l = CADisplayLink(target: SRWinTick(self), selector: #selector(SRWinTick.tick(_:)))
            l.add(to: .main, forMode: .common)
            link = l
            last = 0
        }
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    }
    private func stopClock() { link?.invalidate(); link = nil; last = 0 }
    fileprivate func tick(_ l: CADisplayLink) {
        let dt = last == 0 ? 1 / 60.0 : min(0.05, max(0.001, l.timestamp - last))
        last = l.timestamp
        advance(dt)
    }
}

/// 定时器会一直抓着它的目标，隔一层，免得画面关了还放不掉。
private final class SRWinTick: NSObject {
    weak var stage: SRWinStage?
    init(_ stage: SRWinStage) { self.stage = stage }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let stage { stage.tick(link) } else { link.invalidate() } }
}
#endif
