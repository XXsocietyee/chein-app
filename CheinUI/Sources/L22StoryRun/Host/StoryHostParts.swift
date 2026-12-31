#if canImport(UIKit)
import CheinDesign
import SRCore
import SRQuestions
import SRSkins
import SRStory
import SwiftUI

/// 进游戏的飞行。网页那四套定下来以前先是落点：掷骰的那块地，宠物已经在那儿等。
/// 没备好就一直飞，备好了才落地；读不到给一个重来。
struct StoryHostFlight: View {
    let isReady: Bool, failed: Bool, pets: PetSheetStore, pet: Pet, skin: Skin, reduced: Bool, retry: () -> Void, onLanded: () -> Void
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
        .onChange(of: isReady, initial: true) { _, now in if now { onLanded() } }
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
        StoryHostPetFrame(pets: pets, sheet: PetSheet(pet, visit.act, .stage), reduced: reduced).frame(width: 150, height: 159)
            .qzPetMove(visit, reduced: reduced)
            .qzPetSays(visit, speaks: speaks, reduced: reduced)
    }
}

extension SRBallJob {
    init?(_ run: RunState, preferStamina: Bool) {
        self.init(hp: run.zero.contains(.hp), sta: run.zero.contains(.sta), preferStamina: preferStamina,
                  healsHP: run.heals.hp, healsSta: run.heals.sta, waitSeconds: run.healTo.ball.map { $0.wait ?? 12 }, session: run.sessionId)
    }

    @MainActor func submit(to store: RunStore) async -> Bool {
        func healed() -> Bool {
            guard let run = store.run, let stat = run.stat else { return false }
            guard run.sessionId == session else { return false }
            return self.healed(hp: !run.zero.contains(.hp) && stat.hp > 0, sta: !run.zero.contains(.sta) && stat.sta > 0,
                               healsHP: run.heals.hp, healsSta: run.heals.sta)
        }
        guard store.run?.sessionId == session else { return false }
        if healed() { return true }
        await store.send(.heal(what: what, seq: seq, ball: fresh ? 1 : nil))
        if !healed() { await store.reload() }
        return healed()
    }
}

/// 归零那一场。球和格子由 `SRHealView` 画，这里只把它接到服务器。
struct StoryHostHeal: View {
    let run: RunState, store: RunStore, look: Look, skin: Skin, pet: Pet, feel: DGFeelSink?, misses: Int, onClose: () -> Void
    @State private var ball: SRBallJob?
    @State private var game: SRHealGame?
    @State private var body3: SRPetController?
    @State private var server: Server?

    @MainActor private final class Server: SRHealServer {
        let store: RunStore
        init(_ store: RunStore) { self.store = store }
        func heal(what: String, seq: Int) async throws {
            guard await store.send(.heal(what: what, seq: seq)), let run = store.run,
                  (what == "sta" || !run.zero.contains(.hp)),
                  (what == "hp" || !run.zero.contains(.sta)) else { throw RunFailure.offline }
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
                if let ball {
                    SRBallView(job: ball, ink: Color(skin.ink), pet: DGPet(server: pet.rawValue), feel: feel) { job in
                        guard await job.submit(to: store) else { return false }
                        if let next = store.run.flatMap({ SRBallJob($0, preferStamina: false) }) {
                            self.ball = next
                        } else { onClose() }
                        return true
                    }.id(ball.resumeKey ?? ball.what).safeAreaPadding()
                } else if let game, let body3 { SRHealView(game: game, look: DGLook(look), ink: Color(skin.ink), misses: misses, clean: clean, palette: DGPalette(rawValue: skin.palette.rawValue)!) { SRPetView(controller: body3) } }
            }
            .onAppear { make(box.size) }
        }
        .ignoresSafeArea()
    }

    private func make(_ size: CGSize) {
        guard game == nil, ball == nil, let now = run.stat else { return }
        if let job = SRBallJob(run, preferStamina: false) { ball = job; return }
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
    /// 题还绷着没亮对错：服务器的数早到了也等到那一刻再动。
    var quietUntil = Date.distantPast
    func changed(from old: RunStats?, to new: RunStats?) {
        guard let old, let new else { return }
        let rest = quietUntil.timeIntervalSinceNow
        guard rest <= 0 else {
            Task { try? await Task.sleep(for: .seconds(rest + 0.02)); changed(from: old, to: new) }
            return
        }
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
