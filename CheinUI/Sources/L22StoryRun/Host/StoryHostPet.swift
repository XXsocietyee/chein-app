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
        stage = SRPetModeStage(stop: StoryHostPetLeg.stop(run, left: meters, total: meters), pet: DGPet(server: (run.pet ?? pet).rawValue), tone: .make(look: DGLook(look), palette: DGPalette(rawValue: palette.rawValue)!), deeds: run.deeds, isStowed: UserDefaults.standard.bool(forKey: "dice.pet.tuck"))
        stage.server = server; stage.feel = feel
        stage.claimPart = { [weak store, session = run.sessionId] number, part in
            await store?.takePart(stop: number, part: part, session: session) ?? false
        }
        restorePart(run)
    }

    private func restorePart(_ run: RunState) {
        if run.items.contains(where: { $0.stop == run.road.now && $0.from == "part" }) { stage.restorePart() }
    }

    func follow(_ run: RunState, meters: Int?) {
        if run.road.now != stage.stop.number {
            total = meters
            stage.move(to: StoryHostPetLeg.stop(run, left: meters, total: meters), deeds: run.deeds)
        } else if let meters, meters != stage.stop.leg.metersLeft { stage.update(metersLeft: meters) }
        restorePart(run)
    }
}

@MainActor private final class StoryHostPetServer: SRPetModeServer {
    let store: RunStore
    init(_ store: RunStore) { self.store = store }
    func deed(stop: Int) async throws -> SRPetModeRecord { await store.send(.deed(stop: stop)); return try record() }
    func state() async throws -> SRPetModeRecord { await store.reload(); return try record() }
    /// 问话送的东西跟着整份状态回来；没发成就算了，不挡着聊。
    func asked(stop: Int, line: Int) { Task { await store.send(.ask(stop: stop, i: line)) } }
    private func record() throws -> SRPetModeRecord {
        if let failure = store.failure { throw failure }
        guard let run = store.run else { throw RunFailure.unreadable }
        return SRPetModeRecord(deeds: run.deeds, gifts: run.gifts.map { SRPetModeGift(stop: $0.stop, k: SRPetModeGift.Kind(rawValue: $0.k.rawValue)!, n: $0.n) })
    }
}

/// 站在右下角的那只，放进故事页。
struct StoryHostPetCorner: View {
    @ObservedObject var stage: SRPetModeStage
    let isCarrying: Bool
    var body: some View {
        if stage.scene == nil { SRPetModeCornerView(stage: stage, walksIn: false, isCarrying: isCarrying) }
    }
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
