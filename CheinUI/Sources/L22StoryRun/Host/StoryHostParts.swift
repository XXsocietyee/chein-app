#if canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSkins
import SRStory
import SwiftUI

/// 读一局的时候：宠物站着等。读不到就给一个重来。
struct StoryHostLoading: View {
    let failed: Bool, pets: PetSheetStore, pet: Pet, skin: Skin, reduced: Bool, retry: () -> Void
    var body: some View {
        VStack(spacing: 24) {
            StoryHostPetFrame(pets: pets, sheet: PetSheet(pet, failed ? .sad : .idle, .stage), reduced: reduced).frame(width: 180)
            if failed {
                Button(action: retry) {
                    Label("再试一次", systemImage: "arrow.clockwise").font(.body.weight(.semibold))
                        .foregroundStyle(Color(skin.primary.ink)).padding(.horizontal, 24).frame(minHeight: 50)
                        .background(Color(skin.primary.fill), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 不在故事页里的那几屏：从左边缘往右滑和点返回钮是同一个出口，系统自己的侧滑让开。
struct StoryHostBackSwipe: ViewModifier {
    let isOn: Bool, act: () -> Void
    func body(content: Content) -> some View {
        content.cheinSystemSwipeBack(false).background(StoryEdgeSwipe(enabled: isOn, onSwipe: act).frame(width: 0, height: 0).accessibilityHidden(true))
    }
}

struct StoryHostBack: View {
    let skin: Skin
    /// 开局那一屏返回钮旁边有主题名，和网页一样。
    var title = ""
    let act: () -> Void
    var body: some View {
        HStack(spacing: 6) { button; if !title.isEmpty { Text(verbatim: title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(skin.ink)).lineLimit(1) } }
    }
    private var button: some View {
        Button(action: act) {
            StoryBackMark(face: StoryBackFace(look: skin.look, palette: skin.palette), ink: Color(skin.ink))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.leading, StoryBackFace.left - 1)
        .padding(.top, StoryBackFace.top - 1)
        .accessibilityLabel("返回")
        .accessibilityIdentifier("nav.back")
    }
}

/// 从换到这个动作那一刻开始走格子。
struct StoryHostPetFrame: View {
    let pets: PetSheetStore, sheet: PetSheet, reduced: Bool
    @State private var since = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduced)) { now in
            PetPicture(store: pets, sheet: sheet, seconds: max(0, now.date.timeIntervalSince(since)), reduced: reduced)
        }
        .onChange(of: sheet) { _, _ in since = Date() }
    }
}

/// 题里来的那一趟。站哪、什么时候进出由题的外壳摆，这里只画它和它说的话。
struct StoryHostPetVisit: View {
    let visit: QZPetVisit, speaks: Bool, pet: Pet, pets: PetSheetStore, reduced: Bool
    var body: some View {
        HStack(alignment: .top, spacing: -14) {
            if speaks, !visit.line.isEmpty {
                SRPetBubble(text: visit.line, tail: 0, underlined: visit.offersHint)
                    .frame(maxWidth: 210, alignment: .trailing).fixedSize(horizontal: false, vertical: true)
                    .transition(.scale(scale: 0.94, anchor: .bottomTrailing).combined(with: .opacity))
            }
            StoryHostPetFrame(pets: pets, sheet: PetSheet(pet, visit.act, .stage), reduced: reduced).frame(width: 150, height: 159)
        }
        .animation(reduced ? nil : .easeOut(duration: 0.25), value: speaks)
    }
}

/// 归零那一场。球和格子由 `SRHealView` 画，这里只把它接到服务器。
struct StoryHostHeal: View {
    let run: RunState, store: RunStore, look: Look, skin: Skin, pet: Pet, feel: DGFeelSink?, misses: Int, onClose: () -> Void
    @State private var game: SRHealGame?
    @State private var body3: SRPetController?
    @State private var server: Server?

    @MainActor private final class Server: SRHealServer {
        let store: RunStore
        init(_ store: RunStore) { self.store = store }
        func heal(what: String, seq: Int) async throws {
            await store.send(.heal(what: what, seq: seq))
            if let failure = store.failure { throw failure }
        }
        func stats() async throws -> DGStats {
            await store.reload()
            if let failure = store.failure { throw failure }
            guard let now = store.run?.stat else { throw RunFailure.unreadable }
            return DGStats(now)
        }
    }

    private var clean: Double { let all = run.tally.first + run.tally.wrong; return all == 0 ? 0 : Double(run.tally.first) / Double(all) }

    var body: some View {
        GeometryReader { box in
            ZStack {
                Color.clear
                if let game, let body3 { SRHealView(game: game, look: DGLook(look), ink: Color(skin.ink), misses: misses, clean: clean) { SRPetView(controller: body3) } }
            }
            .onAppear { make(box.size) }
        }
        .ignoresSafeArea()
    }

    private func make(_ size: CGSize) {
        guard game == nil, let now = run.stat else { return }
        let stats = run.zero.map { $0 == .hp ? DGStat.hp : .stamina }, link = Server(store)
        let body = SRPetController(pet: DGPet(server: pet.rawValue), camera: DGCamera(width: size.width, height: size.height))
        let next = SRHealGame(stats: stats, before: DGStats(now), limit: (hp: run.caps.hp, stamina: run.caps.sta),
                              config: .standard(stats, width: size.width, height: size.height, hp: run.healTo.hp, stamina: run.healTo.sta, hits: run.healTo.hits),
                              healsHp: run.heals.hp, healsStamina: run.heals.sta)
        body.stand(in: next.world)
        next.pet = body; next.server = link; next.feel = feel; next.onClose = onClose
        server = link; body3 = body; game = next
    }
}

/// 掉一颗、得一颗、震动。数从服务器来：两次状态一比，少了心就掉，多了幸运就得。
@MainActor final class StoryHostFeel: ObservableObject {
    let stage: SRFeelStage, haptics: SRFeelHaptics
    init(look: Look, isEnabled: Bool) {
        haptics = SRFeelHaptics(isEnabled: { isEnabled })
        stage = SRFeelStage(look: DGLook(look))
        stage.feel = haptics
        haptics.prepare()
    }
    func changed(from old: RunStats?, to new: RunStats?) {
        guard let old, let new else { return }
        if new.hp < old.hp { stage.lose(from: old.hp, to: new.hp) } else if new.hp > old.hp { stage.gain(.hp, from: old.hp, to: new.hp) }
        if new.luck > old.luck { stage.gain(.luck, from: old.luck, to: new.luck) }
    }
    /// 掉心、得星由上面那一层自己震，这里不重复。
    func play(_ cue: FeelCue) {
        let name: DGFeel? = switch cue {
        case .tap, .pick, .drop, .snap, .grab, .tick, .side, .card: .tap
        case .right: .answerRight
        case .wrong: .answerWrong
        case .dieKnock: .dieBounce
        case .dieLand: .dieSettle
        case .dieLucky: .winLucky
        case .dieCrit: .crit
        case .dieEdge: .bonusLeap
        case .dieMiss: .lose
        case .luckBurn: .luckBurn
        case .ballBump: .healKick
        case .ballHit: .healHit
        case .ballDone: .healDone
        case .loseHeart, .lastHeart, .gainHeart, .gainLuck: nil
        }
        if let name { haptics.feel(name, strength: cue == .tick ? 0.4 : 1) }
    }
    func play(_ name: String) { play(FeelCue(rawValue: name) ?? .tap) }
    func stop() { stage.close(); haptics.stop() }
}

extension DGStats { init(_ s: RunStats) { self.init(hp: s.hp, stamina: s.sta, luck: s.luck) } }
extension DGLook { init(_ look: Look) { self.init(rawValue: look.rawValue)! } }
#endif
