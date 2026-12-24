#if canImport(UIKit)
import SRCore
import SwiftUI

/// 一局里陪着的那只：平时站在故事页右下角，点它就去宠物那一面。画面全是 app-dice 的，这里只把服务器的一局状态接过去。
@MainActor final class StoryHostPet: ObservableObject {
    let stage: SRPetModeStage
    private let server: StoryHostPetServer
    /// 这一段路一开始有多远，走了几成照它算。
    private var total: Int?

    init(_ run: RunState, store: RunStore, pet: Pet, look: Look, palette: Palette, feel: DGFeelSink?, meters: Int?) {
        server = StoryHostPetServer(store)
        total = meters
        stage = SRPetModeStage(stop: Self.stop(run, meters, meters), pet: DGPet(server: (run.pet ?? pet).rawValue), tone: .make(look: DGLook(look), palette: DGPalette(rawValue: palette.rawValue)!), deeds: run.deeds)
        stage.server = server; stage.feel = feel
    }

    func follow(_ run: RunState, meters: Int?) {
        if run.road.now != stage.stop.number {
            total = meters
            stage.move(to: Self.stop(run, meters, meters), deeds: run.deeds)
        } else if let meters, meters != stage.stop.leg.metersLeft { stage.update(metersLeft: meters) }
    }

    /// 没配过、这一站没有、写错了名字：都只是陪着走，没有游戏。
    private static func stop(_ run: RunState, _ left: Int?, _ total: Int?) -> SRPetModeStop {
        let leg = run.leg.leg.flatMap { $0.stop == run.road.now ? $0 : nil }
        return SRPetModeStop(number: run.road.now, leg: SRPetModeLeg(hasGame: leg?.play != nil, object: leg?.thing, part: leg?.part, game: leg?.play, metersLeft: left, metersTotal: total),
                             carry: leg?.paper.flatMap(SRPetModePaper.init(rawValue:)) ?? .letter, count: leg?.count, item: leg?.item, cover: leg?.cover.flatMap(SRPetModeThing.init(rawValue:)), need: leg?.dc,
                             isQuiet: run.road.over || run.place.quiet.contains(run.road.now))
    }
}

@MainActor private final class StoryHostPetServer: SRPetModeServer {
    let store: RunStore
    init(_ store: RunStore) { self.store = store }
    func deed(stop: Int) async throws -> SRPetModeRecord { await store.send(.deed(stop: stop)); return try record() }
    func state() async throws -> SRPetModeRecord { await store.reload(); return try record() }
    private func record() throws -> SRPetModeRecord {
        if let failure = store.failure { throw failure }
        guard let run = store.run else { throw RunFailure.unreadable }
        return SRPetModeRecord(deeds: run.deeds, gifts: run.gifts.map { SRPetModeGift(stop: $0.stop, k: SRPetModeGift.Kind(rawValue: $0.k.rawValue)!, n: $0.n) })
    }
}

/// 站在右下角的那只，放进故事页。
struct StoryHostPetCorner: View {
    @ObservedObject var stage: SRPetModeStage
    var body: some View { SRPetModeCornerView(stage: stage, walksIn: true) }
}

/// 掷骰收场，台上那只走回右下角的那一段。
struct StoryHostPetHand: View {
    let stage: SRPetModeStage
    var body: some View { SRPetModeHandView(stage: stage).ignoresSafeArea() }
}

/// 宠物那一面，盖满整个屏幕。
struct StoryHostPetFace: View {
    @ObservedObject var stage: SRPetModeStage
    @Binding var isOpen: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        ZStack { if let scene = stage.scene { SRPetModeScreen(stage: stage, scene: scene).id(ObjectIdentifier(scene)).transition(.opacity) } }
            .animation(reduced ? nil : .easeInOut(duration: 0.4), value: stage.scene == nil)
            .onChange(of: stage.scene == nil, initial: true) { _, none in isOpen = !none }
    }
}
#endif
