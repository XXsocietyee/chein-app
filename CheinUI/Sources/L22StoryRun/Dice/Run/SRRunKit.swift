#if canImport(UIKit)
import SwiftUI

/// 一场要用的全部零件，进场时建一次，离开就扔。骰子、宠物、输赢之间全是弱引用，由它一起拿着。
@MainActor final class SRRunKit {
    let dice: SRDieStage, pet: SRPetController, win: SRWinStage, verdict: SRRunVerdict, director: SRDuelDirector, feel: SRFeelHaptics
    /// 结果已经交出去了。
    private(set) var isFinished = false
    private var landing: (() -> Void)?

    /// screen 是整屏多大；origin 已经换成从整屏左上角量起。
    init(_ scene: SRRunScene, screen: CGSize, origin: (x: Double, y: Double, width: Double)?) {
        let camera = SRRunScene.camera(screen), look = scene.look, palette = scene.palette
        let input = SRRunSetup.input(pet: scene.pet, kind: scene.kind, need: scene.need, bonuses: scene.bonuses, stats: scene.stats, clue: scene.clue, lines: scene.lines, reduced: false)
        let feel = SRFeelHaptics(isEnabled: scene.hapticsEnabled)
        let dice = SRDieStage(look: look, palette: palette, camera: camera, luck: SRRunSetup.luck(kind: scene.kind, stats: scene.stats), rival: scene.need)
        // 宠物自己不报震动：等你扔的时候它隔两三秒蹦一下，网页那一下是不震的；该震的由导演和输赢报。
        let pet = SRPetController(pet: scene.pet, camera: camera, spot: SRDuelLayout.home(camera))
        pet.wet = SRGroundTone.make(look: look, palette: palette).wet
        pet.tall = SRRunSetup.petTall(kind: scene.kind, camera: camera)
        pet.player.warm([.talk, .poke, .sniff, .walkf, .walk, .walkr, .cheer, .sad, .walkb, .walkq])
        let win = SRWinStage(look: look, palette: palette, camera: camera)
        let verdict = SRRunVerdict(win: win, dice: dice, pet: pet, feel: feel)
        dice.player.feel = feel
        director = SRDuelDirector(input: input, look: look, palette: palette, camera: camera, server: scene.server, die: dice.player, rival: dice.rival, pet: pet,
                                  verdict: verdict, feel: feel, origin: origin, known: scene.known)
        self.feel = feel; self.dice = dice; self.pet = pet; self.win = win; self.verdict = verdict

        director.drive(dice, pet: pet)
        let both = director.onCamera
        director.onCamera = { [weak win] in both($0); win?.camera = $0 }

        let isFlying = scene.kind == .mid && origin != nil
        director.onFinish = { [weak self] receipt in
            guard let self, !isFinished else { return }
            isFinished = true
            landing = { scene.onLanded(receipt) }
            scene.onFinish(receipt)
            // 路上那颗还要飞 0.42 秒才到字后面，到了故事里那颗才换样子。
            if isFlying, !director.clock.reduced { director.clock.after(SRRunLedger.flyBack, exact: true) { [weak self] in self?.land() } } else { land() }
        }
        director.onGone = { [weak self] in
            self?.land()
            scene.onGone()
        }
        feel.prepare()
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
