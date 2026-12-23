#if DEBUG && canImport(UIKit)
import SRCore
import SwiftUI

extension StoryRunGallery {
    static func dice(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        switch shot.view {
        case "SRRunScene": StoryRunDuelCell.all.first { $0.id == shot.id }.map { AnyView(StoryRunDuelView(cell: $0, context: p).id(shot.id)) }
        case "SRHealView": AnyView(StoryRunHeal(id: shot.id, context: p))
        case "SRFeelOverlay": AnyView(StoryRunFeel(id: shot.id, context: p))
        case "SRPetView": AnyView(StoryRunStanding(speaks: shot.id == "pet-corner-say", context: p))
        default: nil
        }
    }
}

/// 掷骰组用自己的主题和宠物代号，写法和 SRCore 一样。
private extension PartContext {
    var dgLook: DGLook { DGLook(rawValue: look.rawValue)! }
    var dgPalette: DGPalette { DGPalette(rawValue: palette.rawValue)! }
    var dgPet: DGPet { DGPet(rawValue: pet.rawValue)! }
    var backdrop: SkinBackdrop { SkinBackdrop(skin: skin, reducedMotion: reducedMotion, place: BackdropPlace(credited: false)) }
}

/// 恢复球。球不等人，到了那一步把它停住，话也留着。
private struct StoryRunHeal: View {
    let id: String, context: PartContext
    @State private var game: SRHealGame?
    @State private var pet: SRPetController?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.clear
                if let game, let pet {
                    SRHealView(game: game, look: context.dgLook, ink: Color(context.skin.ink), misses: context.run.tally.wrong) { SRPetView(controller: pet) }
                }
            }
            .onAppear { make(g.size) }
        }
        .ignoresSafeArea()
        .background { context.backdrop }
        .task { await play() }
    }

    private func make(_ size: CGSize) {
        guard game == nil, let now = context.run.stat else { return }
        let run = context.run, stats = run.zero.map { $0 == .hp ? DGStat.hp : .stamina }
        let body = SRPetController(pet: context.dgPet, camera: DGCamera(width: size.width, height: size.height))
        let next = SRHealGame(stats: stats, before: DGStats(hp: now.hp, stamina: now.sta, luck: now.luck), limit: (hp: run.caps.hp, stamina: run.caps.sta),
                              config: .standard(stats, width: size.width, height: size.height, hp: run.healTo.hp, stamina: run.healTo.sta, hits: run.healTo.hits),
                              healsHp: run.heals.hp, healsStamina: run.heals.sta, seed: 3)
        body.stand(in: next.world)
        next.pet = body
        pet = body
        game = next
    }

    private func play() async {
        try? await Task.sleep(for: .milliseconds(50))
        guard let game, let pet else { return }
        if context.reducedMotion { game.reduced = true; pet.reduced = true }
        let stats = game.world.config.stats
        switch id {
        case "heal-fill":
            // 球是从外面推不准的，让宠物踢：踢中一次算两下，两次撞满。
            await kick(game) { game.marks.contains { $0.fullAt != nil } }
            await pause(0.12)
        case "heal-hand":
            guard await until({ game.time > 5.2 }) else { return }
            pet.say("按住屏幕，来回晃！", duration: nil)
        case "heal-done":
            await kick(game) { game.world.finished }
            guard await until({ game.marks.allSatisfy(\.landed) }) else { return }
            await pause(0.2)
            pet.say(SRHealGame.line(stats, done: true), duration: nil)
        default:
            guard await until({ game.time > 1.1 }) else { return }
            pet.say(SRHealGame.line(stats, done: false), duration: nil)
        }
        game.stop()
    }

    private func kick(_ game: SRHealGame, until done: () -> Bool) async {
        await pause(1.2)
        while !done(), !Task.isCancelled { game.help(); _ = await until(done, within: 1) }
    }
    private func until(_ ready: () -> Bool, within seconds: Double = 40) async -> Bool {
        for _ in 0..<Int(seconds / 0.01) {
            if ready() { return true }
            if Task.isCancelled { return false }
            await pause(0.01)
        }
        return false
    }
    private func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
}

/// 掉一颗、得一颗。碎到一半停住，用它自己的 `freeze`；停着时不画顶上那一排，另铺一层让那一排一直在。
private struct StoryRunFeel: View {
    let id: String, context: PartContext
    @StateObject private var stage: SRFeelStage

    init(id: String, context: PartContext) {
        self.id = id
        self.context = context
        _stage = StateObject(wrappedValue: SRFeelStage(look: context.dgLook))
    }

    /// 和网页那一条停在同一刻。
    private var frozen: (scene: SRFeelScene, time: Double)? {
        guard !context.reducedMotion else { return nil }
        return switch id {
        case "feel-lose": (SRFeelScene(kind: .lose(from: 5, to: 4), look: context.dgLook, slot: SRFeelStrip.place(4)), 0.78)
        case "feel-luck": (SRFeelScene(kind: .gain(.luck, from: 2, to: 3), look: context.dgLook, slot: SRFeelStrip.place(2)), 0.42)
        default: nil
        }
    }

    var body: some View {
        let ink = Color(context.skin.ink)
        ZStack {
            Color.clear
            SRFeelOverlay(stage: stage, ink: ink)
            if let frozen { SRFeelOverlay(stage: stage, ink: ink, freeze: frozen) }
        }
        .ignoresSafeArea()
        .background { context.backdrop }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            guard id != "feel-last" else { return stage.lose(from: 2, to: 1) }   // 只剩一颗时那一排自己就留着
            // 「满了还得」只把那一排叫出来，不演别的；每秒叫一次，它就一直在。
            let (stat, count): (DGStat, Int) = id == "feel-luck" ? (.luck, context.reducedMotion ? 3 : 2) : (.hp, 4)
            while !Task.isCancelled {
                stage.gain(stat, from: count, to: count)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

private struct StoryRunStanding: View {
    let speaks: Bool, context: PartContext
    @State private var pet: SRPetController?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.clear
                if let pet { SRPetView(controller: pet) }
            }
                .onAppear {
                    guard pet == nil else { return }
                    let body = SRPetController(pet: context.dgPet, camera: DGCamera(width: g.size.width, height: g.size.height))
                    pet = body
                    if speaks { body.say(context.run.say.mid, duration: nil) }
                }
        }
        .background { context.backdrop }
    }
}
#elseif DEBUG
import SwiftUI

extension StoryRunGallery {
    static func dice(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? { nil }
}
#endif
