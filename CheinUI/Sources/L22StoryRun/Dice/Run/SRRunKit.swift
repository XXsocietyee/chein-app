#if canImport(UIKit)
import SwiftUI

/// 一场要用的全部零件，进场时建一次，离开就扔。骰子、宠物、输赢之间全是弱引用，由它一起拿着。
@MainActor final class SRRunKit {
    let dice: SRDieStage, pet: SRPetController, win: SRWinStage, verdict: SRRunVerdict, director: SRDuelDirector, feel: SRFeelHaptics
    /// 结果已经交出去了。
    private(set) var isFinished = false
    private var landing: (() -> Void)?

    /// corner 是这一屏的左上角在窗口哪里。screen 是整屏多大；origin 已经换成从整屏左上角量起。
    init(_ scene: SRRunScene, screen: CGSize, corner: CGPoint, origin: (x: Double, y: Double, width: Double)?, reduced: Bool) {
        let camera = SRRunScene.camera(screen), look = scene.look, palette = scene.palette
        var input = SRRunSetup.input(pet: scene.pet, kind: scene.kind, need: scene.need, bonuses: scene.bonuses, stats: scene.stats, clue: scene.clue, lines: scene.lines, reduced: false)
        input.split = scene.split
        let feel = SRFeelHaptics(isEnabled: scene.hapticsEnabled)
        let dice = SRDieStage(look: look, palette: palette, camera: camera, luck: SRRunSetup.luck(kind: scene.kind, stats: scene.stats), rival: scene.need)
        // 宠物自己不报震动：等你扔的时候它隔两三秒蹦一下，网页那一下是不震的；该震的由导演和输赢报。
        let pet = SRPetController(pet: scene.pet, camera: camera, spot: SRDuelLayout.home(camera))
        pet.player.cuts = true
        pet.wet = SRGroundTone.make(look: look, palette: palette).wet; pet.scene = SRScenePictures.scene(look, palette); pet.shade = SRPetPlace.shade(look)
        pet.tall = SRRunSetup.petTall(kind: scene.kind, camera: camera)
        pet.player.warm([.talk, .poke, .sniff, .walkf, .walk, .walkr, .cheer, .sad, .walkb, .walkq])
        let win = SRWinStage(look: look, palette: palette, camera: camera)
        let verdict = SRRunVerdict(win: win, dice: dice, pet: pet, feel: feel)
        dice.player.feel = feel
        director = SRDuelDirector(input: input, look: look, palette: palette, camera: camera, server: scene.server, die: dice.player, rival: dice.rival, pet: pet,
                                  verdict: verdict, feel: feel, origin: origin, known: scene.known)
        self.feel = feel; self.dice = dice; self.pet = pet; self.win = win; self.verdict = verdict

        verdict.bottom = { [weak director] in director?.bottomInset ?? 0 }
        director.drive(dice, pet: pet)
        // 光冲过去、刚好够到的那一下，地上跟着荡一圈。
        win.onRipple = { [weak director] in director?.ripple($0, $1) }
        let both = director.onCamera
        director.onCamera = { [weak win] in both($0); win?.camera = $0 }

        // 只留这三个回调，不留整个 View，免得谁也放不掉谁。
        let onLanded = scene.onLanded, onFinish = scene.onFinish, onGone = scene.onGone
        let isMid = scene.kind == .mid, isFlying = isMid && origin != nil, onPet = scene.onPet, onBack = scene.onBack
        let handOver = { [weak pet] in
            guard let pet, !pet.reduced else { return }
            let b = pet.place.cell
            if onPet(CGRect(x: corner.x + b.x, y: corner.y + b.y, width: b.width, height: b.height)) { pet.isHandedOver = true }
        }
        director.onFinish = { [weak self] receipt in
            guard let self, !isFinished else { return }
            isFinished = true
            if isMid { handOver() }   // 结尾掷完去结局，那一页没有它
            landing = { onLanded(receipt) }
            onFinish(receipt)
            // 路上那颗还要飞 0.42 秒才到字后面，到了故事里那颗才换样子。
            if isFlying, !director.clock.reduced { director.clock.after(SRRunLedger.flyBack, exact: true) { [weak self] in self?.land() } } else { land() }
        }
        director.onBack = { handOver(); onBack() }
        director.onSplit = scene.onSplit
        director.onGone = { [weak self] in
            self?.land()
            onGone()
        }
        feel.prepare()
        if scene.kind == .end, scene.known == nil, !reduced { sitDown() }
    }

    /// 结尾它从高处落下来坐好；着地那一下的震动、扬灰、压扁由导演在同一刻做。
    private func sitDown() {
        pet.lift()
        pet.hold(.idle, frame: 0)
        director.clock.tween(SRRunDrop.seconds, { [weak pet] u in
            guard let pet else { return }
            pet.carry(to: pet.spot, height: SRRunDrop.at(u), dt: 1 / 60.0)
        }, done: { [weak pet] in pet?.land() })
    }

    private func land() {
        let run = landing
        landing = nil
        run?()
    }

    /// 离开：钟、任务、震动全停。骰子和输赢的画布跟着 View 一起拆，它们自己会放人。
    func close() {
        director.leave()
        land()   // 结果交了、还没飞到就被拿掉：故事里那颗不能一直空着
        feel.stop()
    }
}
#endif
