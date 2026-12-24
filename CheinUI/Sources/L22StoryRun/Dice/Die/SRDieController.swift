#if canImport(UIKit)
import Combine
import SwiftUI
import UIKit

/// 玩家那颗骰子的把手。只管把外面的话递给 SRDieMotion，把发生的事报出去；画在 SRDieRenderer。
@MainActor final class SRDieController: ObservableObject, DGDieHandle {
    fileprivate(set) var motion: SRDieMotion
    /// 震动只报名字。
    weak var feel: DGFeelSink?
    /// 每一件发生的事：宠物缩一下、慌一下，由较量组接。
    var onBeat: ((SRDieBeat) -> Void)?
    weak var stage: SRDieStage?
    /// 旁白念的：停在几、正在滚。只在变的时候发。
    @Published private(set) var spoken = SRDieController.waiting

    static let waiting = "等你掷", rollingWord = "正在滚"
    private var landings: [CheckedContinuation<Void, Never>] = [], turns: [CheckedContinuation<Void, Never>] = []
    /// 正在后台算哪一把。
    private var work: Task<Void, Never>?
    private var run = 0, last: (x: Double, y: Double)?
    /// 松了手正直着往下落：从多高落、落了几秒。这会儿还接得住、也扔得出去。
    private var falling: (from: Double, seconds: Double)?

    init(skin: SRDieSkin, camera: DGCamera, luck: Int = 0) { motion = SRDieMotion(skin: skin, camera: camera, luck: luck) }

    // MARK: DGDieHandle

    var onScreen: (x: Double, y: Double, radius: Double) { Self.onScreen(motion.middle, SRDieMotion.radius * motion.size, motion.camera) }

    func grab() {
        // 正往下落就又被接住：它本来还算拎着，接着拎就是。
        if motion.mode != .held || falling == nil {
            guard motion.canGrab else { return }
            motion.grab()
        }
        falling = nil
        last = nil
        feel?.feel(.dieGrab, strength: 1)
        changed()
    }

    func carry(to x: Double, _ y: Double) {
        guard motion.mode == .held else { return }
        let dx = x - (last?.x ?? x), dy = y - (last?.y ?? y)
        last = (x, y)
        motion.hold(x: x, y: y, dx: dx, dy: dy)
        changed()
    }

    func toss(velocityX: Double, velocityY: Double) {
        guard motion.mode == .held || motion.canGrab else { return }
        run += 1
        falling = nil
        motion.avoid = rivalRoom
        motion.toss(velocityX: velocityX, velocityY: velocityY, seed: .random(in: .min ... .max))
        changed()
    }

    /// 离宠物那颗远一点停：中间那条光路才数得清。照停稳以后的镜头量，不算这一刻推了多少。
    private var rivalRoom: [(x: Double, y: Double, radius: Double)] {
        guard let rival = stage?.rival else { return [] }
        var level = motion.camera
        level.push = 0; level.pan = 0
        let at = Self.onScreen(rival.motion.position, rival.motion.radius, level)
        return [(at.x, at.y, at.radius + 52)]
    }

    /// 该先算的那一把拿到后台去算：结果没到时立起来转的、宠物拨起来再抛的、点按钮的。主线程只收结果。
    private func prepare() {
        guard work == nil, let wish = motion.wish else { return }
        work = Task { [weak self] in
            let track = await Task.detached(priority: .userInitiated) { wish.work() }.value
            guard let self else { return }
            work = nil
            motion.grant(wish, track)
        }
    }

    func settle(on face: Int, tense: Double) async {
        // 接着上次来的：刚放下就要停在那个数上，不再扔一遍。
        if !motion.flying, motion.mode != .dropping { toss(velocityX: 0, velocityY: 0) }
        run += 1
        let mine = run
        // 画面没在跑、减弱动态、刚进场就有结果：点数是定了的，直接摆好。
        guard let stage, stage.live, !motion.reduced, motion.flying else {
            motion.place(face: face, avoid: rivalRoom)
            changed()
            return
        }
        // 只换编号，正放着的这一把一格都不动。
        motion.answer(face)
        changed()
        guard mine == run, motion.flying else { return }
        await withCheckedContinuation { landings.append($0) }
    }

    func returnToHand() async {
        run += 1
        guard motion.mode != .hidden else { return }
        goHome()
        guard motion.mode == .returning else { return }
        await withCheckedContinuation { landings.append($0) }
    }

    private func goHome() {
        falling = nil
        motion.comeBack()
        if stage?.live != true { motion.reduced = true; motion.comeBack(); motion.reduced = stage?.reduced ?? false }
        changed()
    }

    /// 拎着停稳了松手：直着落下来，再转回原来朝人的那一面。没有结果要等。
    func putDown() {
        guard motion.mode == .held else { return }
        run += 1
        guard stage?.live == true, !motion.reduced else { goHome(); return }
        falling = (max(0, motion.position.y - motion.home.y), 0)
        changed()
    }

    /// 往下落的一帧：手里那根皮筋的另一头照自由落体往下走，落到地了再转身。
    private func fall(_ dt: Double) {
        guard var f = falling else { return }
        guard motion.mode == .held else { falling = nil; return }
        f.seconds += dt
        falling = f
        let home = motion.home, height = max(0, f.from - 31 * f.seconds * f.seconds)
        if height == 0, motion.position.y - home.y < 0.06 || f.seconds > 1 {
            motion.body.kick(min(1, max(0.2, (124 * f.from).squareRoot() / 24)))
            goHome()
            return
        }
        let p = motion.camera.project(DGGround(distance: -home.z, x: home.x), height: home.y + height)
        motion.hold(x: p.x, y: p.y, dx: 0, dy: 0)
    }

    func skip() {
        guard motion.flying else { return }
        motion.finish()
        changed()
    }

    func turn(toLuck count: Int, duration: Double) async {
        guard motion.canGrab else { return }
        motion.turn(toLuck: count, duration: stage?.live == true ? duration : 0)
        changed()
        guard motion.isTurning else { return }
        await withCheckedContinuation { turns.append($0) }
    }

    func setLuck(_ count: Int, duration: Double, burn: Bool) {
        motion.body.setLuck(count, duration: motion.reduced ? 0 : duration, burn: burn)
        changed()
    }

    func setFace(_ text: String?) { setFace(text, duration: 0.24) }

    /// 换字用几秒：平常 0.24；加成一颗接一颗飞进来时要快，不然上一个字还没长好就又换。
    func setFace(_ text: String?, duration: Double) {
        if let text { stage?.prepare(text) }
        motion.body.setText(text, duration: motion.reduced ? 0 : duration)
        if motion.mode == .resting { spoken = text ?? String(motion.face) }
        changed()
    }

    func setHeat(_ value: Double) {
        let v = min(1, max(0, value))
        if motion.heat != v { motion.heat = v; stage?.wake() }
    }

    func light(_ outcome: DGDieLight) {
        motion.body.light(outcome, quick: motion.reduced)
        if motion.reduced { motion.body.finish() }
        changed()
    }

    func reset() {
        motion.reset()
        spoken = Self.waiting
        changed()
    }

    // MARK: 口子以外的

    /// falling：从上面掉下来；不然是从故事里飞进来，轻轻一放。
    func appear(falling: Bool) { motion.appear(falling: falling); changed() }
    func hide() { motion.hide(); changed() }
    /// 拎着摇得多用力，0…1.1。
    var charge: Double { motion.charge }

    /// 现在是不是轮到玩家动手：是就自己晃一下示范，五秒没动再晃。
    var inviting: Bool {
        get { motion.inviting }
        set { motion.inviting = newValue; changed() }
    }

    /// 现在扔得出去吗：正飞回手里、正滚着的不行。
    var canBeThrown: Bool { motion.canGrab || falling != nil }
    /// 示范怎么摇：它自己左右晃 x 个场景单位，0 就是回原位。手一碰、在转身、在滚都不动。
    func nod(_ x: Double) {
        guard stage?.live == true, motion.nod(x) else { return }
        stage?.wake()
    }
    /// 手机晃了一下还不到掷的力气：灯跟着荡。
    func slosh(x: Double, y: Double) {
        guard stage?.live == true else { return }
        motion.slosh(x: x, y: y)
        stage?.wake()
    }

    /// 骰子画小了，能按的地方不跟着小：原来那一圈照旧，再加上现在画着的这一圈。
    /// 还在弹的时候从原处往上甩也认：脚下到现在这一整段都抓得到。
    func canGrab(atX x: Double, y: Double) -> Bool {
        let full = Self.onScreen(motion.position, SRDieMotion.radius, motion.camera), foot = Self.onScreen(motion.foot, SRDieMotion.radius, motion.camera)
        return canBeThrown && (SRDieHand.touches(x: x, y: y, die: onScreen, foot: foot) || SRDieHand.touches(x: x, y: y, die: full, foot: foot))
    }

    static func onScreen(_ p: DGVec3, _ radius: Double, _ camera: DGCamera) -> (x: Double, y: Double, radius: Double) {
        let s = camera.project(DGGround(distance: -p.z, x: p.x), height: p.y), d = max(0.5, -p.z - camera.push), h = p.y - DGCamera.eye, x = p.x - camera.pan
        return (s.x, s.y, radius * camera.focal / (d * d + h * h + x * x).squareRoot())
    }

    fileprivate func step(_ dt: Double) {
        fall(dt)
        if motion.mode == .idle { motion.avoid = rivalRoom }
        motion.step(dt)
        flush()
        prepare()
    }

    private func changed() { flush(); stage?.wake() }

    private func flush() {
        guard !motion.beats.isEmpty else { return }
        for b in motion.drainBeats() {
            switch b {
            case .throw(let power, _): feel?.feel(.dieThrow, strength: power); spoken = Self.rollingWord
            case .hit(_, let k, _, _, _, _): feel?.feel(.dieBounce, strength: k)
            case .landed(let v): if v > 0 { feel?.feel(.dieBounce, strength: v) }
            case .settled(let n): feel?.feel(.dieSettle, strength: 1); spoken = String(n); release(&landings)
            case .home: spoken = Self.waiting; release(&landings)
            case .turned: release(&turns)
            case .shaken(let v): feel?.feel(.dieShake, strength: v)
            case .flick: feel?.feel(.dieThrow, strength: 0.6)
            case .slow, .top, .spin, .reach: break
            }
            onBeat?(b)
        }
    }

    private func release(_ list: inout [CheckedContinuation<Void, Never>]) {
        let all = list
        list = []
        all.forEach { $0.resume() }
    }

    /// 离开这一场：正滚着的直接收到结果，等着的人全放走。
    fileprivate func stop() {
        run += 1
        if motion.mode == .rolling { motion.finish() } else if let face = motion.pending { motion.place(face: face, avoid: rivalRoom) }
        flush()
        release(&landings)
        release(&turns)
    }

    fileprivate func apply(camera: DGCamera, reduced: Bool) {
        motion.camera = camera
        motion.reduced = reduced
        flush()
    }
}

/// 宠物那颗的把手：放着、亮、蹦一下、原地滚一个新数。
@MainActor final class SRDieRivalController {
    fileprivate(set) var motion: SRDieRivalMotion
    weak var stage: SRDieStage?
    var onBeat: ((SRDieBeat) -> Void)?
    private var waiting: [CheckedContinuation<Void, Never>] = [], run = 0

    /// 网页的摆法：宠物前面五步、画面右边四分之一处。
    static func spot(camera: DGCamera) -> DGGround {
        let d = camera.distance(atScreenY: camera.line(0.40)) - 5
        return DGGround(distance: d, x: camera.width * d / camera.focal * 0.25)
    }

    init(skin: SRDieSkin, camera: DGCamera, number: Int, spot: DGGround? = nil, scale: Double = 1.34, lit: Bool = true) {
        motion = SRDieRivalMotion(skin: skin, camera: camera, number: number, spot: spot ?? Self.spot(camera: camera), scale: scale, lit: lit)
    }

    var number: Int { motion.number }
    var spot: DGGround { motion.spot }
    var size: Double { motion.radius }
    var shine: Double { min(1, motion.body.floorLight.shine) }
    var onScreen: (x: Double, y: Double, radius: Double) { SRDieController.onScreen(motion.position, motion.radius, motion.camera) }

    func hop(_ height: Double = 9) { motion.hop(height); stage?.wake() }
    func light(_ outcome: DGDieLight) { motion.light(outcome); stage?.wake() }
    func dim() { motion.dim(); stage?.wake() }
    func shrink(_ size: Double) { motion.shrink(size); stage?.wake() }
    func setHeat(_ value: Double) { motion.heat = min(1, max(0, value)); stage?.wake() }
    /// 被宠物推着在地上挪到 spot，用几秒；画面没在跑就直接到位。
    func slide(to spot: DGGround, seconds: Double) { motion.slide(to: spot, seconds: stage?.live == true ? seconds : 0); stage?.wake() }

    func roll(to number: Int) async {
        run += 1
        let mine = run, now = motion, seed = UInt64.random(in: .min ... .max)
        if number > 20 { stage?.prepare(String(number)) }
        let plan = await Task.detached(priority: .userInitiated) { now.rollPlan(to: number, seed: seed) }.value
        guard mine == run else { return }
        motion.roll(to: number, plan: plan)
        if stage?.live != true { motion.finish() }
        flush()
        stage?.wake()
        guard motion.rolling else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    fileprivate func step(_ dt: Double) { motion.step(dt); flush() }

    private func flush() {
        guard !motion.beats.isEmpty else { return }
        for b in motion.drainBeats() {
            if case .settled = b { release() }
            onBeat?(b)
        }
    }

    private func release() { let all = waiting; waiting = []; all.forEach { $0.resume() } }
    fileprivate func stop() { run += 1; motion.finish(); flush(); release() }
    fileprivate func apply(camera: DGCamera, reduced: Bool) { motion.camera = camera; motion.reduced = reduced }
}

/// 骰子这一层：玩家那颗、宠物那颗、共用的镜头和钟。画面只有一块 MTKView。
@MainActor final class SRDieStage: ObservableObject {
    let player: SRDieController
    private(set) var rival: SRDieRivalController?
    let skin: SRDieSkin
    /// 脚下铺着哪张场景图；湿的那几张，两颗都在水里照出来。
    let scene: SRScenePictures.Scene?
    /// 输赢那一下场上暗了多少，水里的跟着暗。骰子那时候本来就在画，收干净才叫它再画一帧。
    var dusk = 0.0 { didSet { if dusk == 0, oldValue != 0 { wake() } } }
    /// 和宠物、地面用同一个镜头。前后推拉时每一帧改它。
    var camera: DGCamera { didSet { if camera != oldValue { apply() } } }
    /// 进场的镜头还没到：只改看过去的样子，骰子在场上的位置不动。
    var entrance = SREntrancePose() { didSet { if entrance.eye != nil || oldValue.eye != nil { wake() } } }
    var seen: DGCamera { entrance.camera(camera) }
    var reduced = false { didSet { if reduced != oldValue { apply() } } }
    /// 没有 Metal 或者出了错：换静态画法，流程照走。
    @Published private(set) var still = false
    /// 静态画法跟着它重画。
    @Published private(set) var revision = 0

    /// 每画一帧叫一次：宠物身上的光跟着。
    var onDraw: (() -> Void)?

    fileprivate weak var clock: SRDieRenderer?
    /// 画面真的在跑。没在跑的时候什么都直接到结果，不会有人干等。
    var live: Bool { clock?.running == true && !still }

    init(look: DGLook, palette: DGPalette, camera: DGCamera, luck: Int = 0, rival number: Int? = nil) {
        skin = .make(look: look, palette: palette)
        scene = SRScenePictures.scene(look, palette)
        self.camera = camera
        player = SRDieController(skin: skin, camera: camera, luck: luck)
        player.stage = self
        if let number { setRival(number) }
    }

    /// nil 是收掉。
    func setRival(_ number: Int?, spot: DGGround? = nil, scale: Double = 1.34, lit: Bool = true) {
        rival?.stop()
        rival = number.map { SRDieRivalController(skin: skin, camera: camera, number: $0, spot: spot, scale: scale, lit: lit) }
        rival?.stage = self
        rival?.apply(camera: camera, reduced: reduced)
        if let number, number > 20 { prepare(String(number)) }
        wake()
    }

    func wake() {
        clock?.wake()
        if still { revision &+= 1 }
    }

    func prepare(_ text: String) { clock?.prepare(text) }

    fileprivate func attach(_ r: SRDieRenderer) { clock = r }
    fileprivate func detach(_ r: SRDieRenderer) {
        guard clock === r || clock == nil else { return }
        clock = nil
        player.stop()
        rival?.stop()
    }

    fileprivate func fail() {
        guard !still else { return }
        still = true
        apply()
        player.stop()
        rival?.stop()
    }

    fileprivate func step(_ dt: Double) -> SRDieTempo {
        player.step(dt)
        rival?.step(dt)
        onDraw?()
        let a = player.motion.tempo, b = rival?.motion.tempo ?? .still
        return a.rawValue > b.rawValue ? a : b
    }

    private func apply() {
        // 静态画法不会动，当成减弱动态来走。
        player.apply(camera: camera, reduced: reduced || still)
        rival?.apply(camera: camera, reduced: reduced || still)
        wake()
    }
}

/// 给渲染那边用的几个门，只在这个目录里叫。
extension SRDieStage {
    func rendererDidStart(_ r: SRDieRenderer) { attach(r) }
    func rendererDidStop(_ r: SRDieRenderer) { detach(r) }
    func rendererDidFail() { fail() }
    func advance(_ dt: Double) -> SRDieTempo { step(dt) }
}
#endif
