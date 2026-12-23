#if DEBUG && canImport(UIKit)
import SRCore
import SwiftUI

extension StoryRunGallery {
    static func dice(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        switch shot.view {
        case "SRDieLayer": AnyView(StoryRunDie(id: shot.id, context: p))
        case "SRHealView": AnyView(StoryRunHeal(context: p))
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
    var backdrop: SkinBackdrop { SkinBackdrop(skin: skin, reducedMotion: reducedMotion) }
}

private struct StoryRunDie: View {
    let id: String, context: PartContext
    @State private var stage: SRDieStage?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.clear
                if let stage { SRDieLayer(stage: stage) }
            }
            .task { await play(g.size) }
        }
        .background { context.backdrop }
    }

    private func play(_ size: CGSize) async {
        guard stage == nil, size.width > 0 else { return }
        let s = SRDieStage(look: context.dgLook, palette: context.dgPalette, camera: DGCamera(width: size.width, height: size.height), rival: context.run.need.start)
        stage = s
        try? await Task.sleep(for: .milliseconds(500))     // 等画布起来
        s.player.appear(falling: true)
        try? await Task.sleep(for: .milliseconds(1300))
        switch id {
        case "dice-held":
            s.player.grab()
            s.player.carry(to: size.width * 0.6, size.height * 0.5)
        case "dice-rolling":
            s.player.toss(velocityX: 0.6, velocityY: -1.6)
        case "dice-offline":
            s.player.toss(velocityX: 0.6, velocityY: -1.6)
            try? await Task.sleep(for: .seconds(2))
            await s.player.returnToHand()
        default: break
        }
    }
}

private struct StoryRunHeal: View {
    let context: PartContext
    @State private var game: SRHealGame?
    @State private var pet: SRPetController?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color.clear
                if let game, let pet {
                    SRHealView(game: game, look: context.dgLook, ink: Color(context.skin.ink)) { SRPetView(controller: pet) }
                }
            }
            .onAppear { make(g.size) }
        }
        .background { context.backdrop }
    }

    private func make(_ size: CGSize) {
        guard game == nil, let now = context.run.stat else { return }
        let run = context.run, stats = run.zero.map { $0 == .hp ? DGStat.hp : .stamina }
        let body = SRPetController(pet: context.dgPet, camera: DGCamera(width: size.width, height: size.height))
        let next = SRHealGame(stats: stats, before: DGStats(hp: now.hp, stamina: now.sta, luck: now.luck), limit: (hp: run.caps.hp, stamina: run.caps.sta),
                              config: .standard(stats, width: size.width, height: size.height, hp: run.healTo.hp, stamina: run.healTo.sta, hits: run.healTo.hits),
                              healsHp: run.heals.hp, healsStamina: run.heals.sta)
        next.pet = body
        pet = body
        game = next
    }
}

private struct StoryRunFeel: View {
    let id: String, context: PartContext
    @StateObject private var stage: SRFeelStage

    init(id: String, context: PartContext) {
        self.id = id
        self.context = context
        _stage = StateObject(wrappedValue: SRFeelStage(look: context.dgLook))
    }

    var body: some View {
        SRFeelOverlay(stage: stage, ink: Color(context.skin.ink))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { context.backdrop }
            .task {
                try? await Task.sleep(for: .milliseconds(600))
                switch id {
                case "feel-last": stage.lose(from: 2, to: 1)
                case "feel-luck": stage.gain(.luck, from: 2, to: 3)
                default: stage.lose(from: 5, to: 4)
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
