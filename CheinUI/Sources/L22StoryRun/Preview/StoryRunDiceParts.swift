#if DEBUG && canImport(UIKit)
import Combine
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

/// 恢复球。照 `StoryRunStop` 走，用球自己的钟；到了那一步把球和宠物一起停住。
private struct StoryRunHeal: View {
    let id: String, context: PartContext
    @Environment(\.storyRunHalt) private var given
    @State private var game: SRHealGame?
    @State private var pet: SRPetController?
    @State private var halt = StoryRunHalt()
    @State private var watch: AnyCancellable?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.clear
                if let game, let pet {
                    SRHealView(game: game, look: context.dgLook, ink: Color(context.skin.ink), misses: context.run.tally.wrong, palette: context.dgPalette) { SRPetView(controller: pet) }
                }
            }
            .onAppear { make(g.size) }
        }
        .ignoresSafeArea()
        .background { StoryRunProbe(halt: given ?? halt) }
        .background { context.backdrop }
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
        follow(next, body)
    }

    private func follow(_ game: SRHealGame, _ pet: SRPetController) {
        let halt = given ?? self.halt, still = context.reducedMotion
        let walk = StoryRunWalk(id, met: { mark in
            switch mark {
            case .full: game.marks.contains { $0.fullAt != nil }
            case .finished: game.world.finished
            case .healed: game.marks.allSatisfy(\.landed)
            default: false
            }
        }, act: { hand in
            // 球是从外面推不准的，让宠物踢：踢中一次算两下，两次撞满。
            if case .kick = hand { game.help() }
        })
        var last = 0.0
        // 它每走完一帧就动一下 frame，这时候 time 已经是新的了。
        watch = game.$frame.dropFirst().sink { _ in
            if still, !game.reduced { game.reduced = true; pet.reduced = true }
            let now = game.time, dt = now - last
            last = now
            guard !halt.isStopped, walk.tick(now: now, dt: dt) else { return }
            game.stop()
            halt.stop(settle: { pet.look(at: nil) })
        }
    }
}

/// 扣一点、得幸运：停在演到一半的那一刻，用它自己的 `freeze`。只剩 1 的真演一遍，让它留着跳。
private struct StoryRunFeel: View {
    let id: String, context: PartContext
    @StateObject private var stage: SRFeelStage
    @Environment(\.storyRunHalt) private var given
    @State private var halt = StoryRunHalt()

    init(id: String, context: PartContext) {
        self.id = id
        self.context = context
        _stage = StateObject(wrappedValue: SRFeelStage(look: context.dgLook))
    }

    private var frozen: (event: SRFeelEvent, time: Double)? {
        let event: SRFeelEvent
        switch id {
        case "feel-lose": event = SRFeelEvent(stat: .hp, from: 5, to: 4)
        case "feel-luck": event = SRFeelEvent(stat: .luck, from: 2, to: 3)
        default: return nil
        }
        // 减弱动态的停在演完的样子；别的停在裂开、胀开的那一刻。
        return (event, context.reducedMotion ? 10 : event.isLoss ? 0.36 : 0.22)
    }

    var body: some View {
        ZStack {
            Color.clear
            SRFeelOverlay(stage: stage, ink: Color(context.skin.ink), freeze: frozen)
        }
        .ignoresSafeArea()
        .background { StoryRunProbe(halt: given ?? halt) }
        .background { context.backdrop }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            // 这一层没有自己的钟，只认墙上的钟。
            let halt = given ?? self.halt, seconds = StoryRunStop.last(id)
            if id == "feel-last" { stage.lose(from: 2, to: 1) }
            try? await Task.sleep(for: .seconds(seconds))
            halt.stop()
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
