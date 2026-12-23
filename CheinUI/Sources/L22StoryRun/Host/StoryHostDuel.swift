#if canImport(UIKit)
import CheinDesign
import SRCore
import SRSkins
import SwiftUI

/// 把 app-dice 的五层（地、输赢的光、宠物、骰子、字和按钮）拼成一场，接到服务器。
/// 杀掉重进从断的地方接着：掷过没分点就接着分，没定就接着问，都由 `run` 说了算。
struct StoryHostDuel: View {
    let spot: RollSpot, store: RunStore, look: Look, palette: Palette, pet: Pet, feel: DGFeelSink?
    /// 故事里那颗小骰子现在在屏幕哪里。没有就从上面落下来。
    var origin: CGRect?
    @Binding var isHolding: Bool
    /// 场地的镜头，故事那一页照它倒下去。
    var onCamera: (DGCamera) -> Void = { _ in }
    /// 结果定了，故事那一页可以立起来；onGone 是这一场收干净了。
    let onFinish: () -> Void, onGone: () -> Void
    @State private var kit: Kit?
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        GeometryReader { box in
            let edge = box.safeAreaInsets
            ZStack { Color.clear; if let kit { StoryHostDuelLayers(kit: kit, isHolding: $isHolding) } }
                .onAppear { make(CGSize(width: box.size.width, height: box.size.height + edge.top + edge.bottom)) }
        }
        .onDisappear { isHolding = false }
    }

    private func make(_ size: CGSize) {
        guard kit == nil, let run = store.run else { return }
        let made = Kit(spot, run, store, look, palette, pet, size, feel, origin, reduced)
        made.director.onFinish = { _ in onFinish() }
        made.director.onGone = onGone
        onCamera(made.director.camera)
        kit = made
    }

    @MainActor final class Kit {
        let look: DGLook, palette: DGPalette
        let dice: SRDieStage, body: SRPetController, win: SRWinStage, director: SRDuelDirector
        private let server: StoryHostDuelServer, verdict: StoryHostDuelVerdict

        init(_ spot: RollSpot, _ run: RunState, _ store: RunStore, _ look: Look, _ palette: Palette, _ pet: Pet, _ size: CGSize, _ feel: DGFeelSink?, _ origin: CGRect?, _ reduced: Bool) {
            let look = DGLook(look), palette = DGPalette(rawValue: palette.rawValue)!, who = DGPet(server: (run.pet ?? pet).rawValue)
            let camera = DGCamera(width: size.width, height: size.height), kind = DGRollKind(spot), known = run.die(spot)
            let need = known?.need ?? run.need[spot], stats = run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0)
            let say = switch spot { case .start: run.say.start; case .mid: run.say.mid; case .end: run.say.end }
            self.look = look; self.palette = palette
            server = StoryHostDuelServer(store, spot, pet)
            dice = SRDieStage(look: look, palette: palette, camera: camera, luck: known?.luck ?? stats.luck, rival: need)
            body = SRPetController(pet: who, camera: camera, spot: SRDuelLayout.home(camera))
            body.wet = SRGroundTone.make(look: look, palette: palette).wet
            win = SRWinStage(look: look, palette: palette, camera: camera)
            win.die = dice.player; win.rival = dice.rival; win.pet = body; win.feel = feel
            verdict = StoryHostDuelVerdict(win)
            // 有没有线索掷完才知道；没过时照有线索演（它把纸条收起来）
            let input = SRDuelInput(pet: who, kind: kind, need: need, bonuses: (known?.bonus ?? RunRules.bonus(spot, in: run)).pieces, stats: stats, clue: run.clue ?? "?",
                                    lines: .make(kind: kind, pet: who, need: need, lead: run.say.lead.isEmpty ? nil : run.say.lead, say: say), reduced: reduced)
            director = SRDuelDirector(input: input, look: look, palette: palette, camera: camera, server: server, die: dice.player, rival: dice.rival, pet: body, verdict: verdict, feel: feel,
                                      origin: origin.map { (x: $0.midX, y: $0.midY, width: $0.width) }, known: server.receipt)
            director.onCamera = { [weak dice, weak body, weak win] in dice?.camera = $0; body?.camera = $0; win?.camera = $0 }
        }
    }
}

private struct StoryHostDuelLayers: View {
    let kit: StoryHostDuel.Kit
    @Binding var isHolding: Bool

    var body: some View {
        SRDuelStage(director: kit.director, isHolding: $isHolding) { scene in
            SRGroundView(look: kit.look, palette: kit.palette, camera: scene.camera, scroll: SRGroundScroll(), light: scene.light) {
                SRPetView(controller: kit.body)
            }
            .winLens(kit.win)
        } win: { _ in
            SRWinLayer(stage: kit.win).winLens(kit.win)
        } pet: { _ in
            SRPetView(controller: kit.body).winPetLight(kit.win).winLens(kit.win)
        } die: { _ in
            ZStack {
                SRDieLayer(stage: kit.dice, enabled: kit.director.canTouchDie, onHold: { kit.director.held($0) }, onToss: { kit.director.tossed() })
                SRWinFront(stage: kit.win)
            }
            .winLens(kit.win)
        }
    }
}

@MainActor private final class StoryHostDuelVerdict: SRDuelVerdict {
    let win: SRWinStage
    init(_ win: SRWinStage) { self.win = win }
    func play(_ i: SRDuelVerdictInput) async {
        win.reduced = i.reduced
        await win.play(receipt: i.receipt, need: i.need, kind: i.kind, elapsed: i.elapsed, canReroll: i.receipt.canReroll)
    }
    func hurry() { win.tap() }
    func leave() { Task { [win] in await win.leave() } }
}

/// 场地问的五件事，都走 `RunStore`：手机不算点数。
@MainActor private final class StoryHostDuelServer: SRDuelServer {
    let store: RunStore, spot: RollSpot, pet: Pet
    init(_ store: RunStore, _ spot: RollSpot, _ pet: Pet) { self.store = store; self.spot = spot; self.pet = pet }

    func roll() async throws -> DGReceipt { try await ask(spot == .start ? .start(pet: pet) : .roll(spot)) }
    func reroll() async throws -> DGReceipt { try await ask(.reroll(spot)) }
    func accept() async throws -> DGReceipt { try await ask(.accept(spot)) }
    func submit(_ s: DGStats) async throws -> DGStats {
        try await send(.points(RunStats(hp: s.hp, sta: s.stamina, luck: s.luck)))
        guard let now = store.run?.stat else { throw RunFailure.unreadable }
        return DGStats(now)
    }
    func current() async throws -> DGReceipt? {
        await store.reload()
        if let failure = store.failure { throw failure }
        return receipt
    }

    private func ask(_ act: RunAct) async throws -> DGReceipt {
        try await send(act)
        guard let receipt else { throw RunFailure.unreadable }
        return receipt
    }
    private func send(_ act: RunAct) async throws {
        await store.send(act)
        if let failure = store.failure { throw failure }
    }

    var receipt: DGReceipt? {
        guard let run = store.run, let d = run.die(spot) else { return nil }
        let after = run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0)
        return DGReceipt(natural: d.n, total: d.total, passed: d.ok, lucky: d.lucky, critical: d.crit, rerolled: d.rerolled ?? false, after: after, canReroll: d.canReroll, settled: d.final,
                         base: d.base ?? 0, extra: d.extra ?? 0, previous: d.first.map { DGFirstRoll(natural: $0.n, total: $0.total, luck: $0.luck) }, clue: d.ok ? run.clue ?? "" : nil)
    }
}

extension DGRollKind { init(_ spot: RollSpot) { self = switch spot { case .start: .first; case .mid: .mid; case .end: .end } } }
extension RunState.Need { subscript(spot: RollSpot) -> Int { switch spot { case .start: start; case .mid: mid; case .end: end } } }

private extension [RunBonus] {
    /// 一颗心飞一次，其余一样飞一次。
    var pieces: [DGBonus] {
        flatMap { b -> [(DGBonus.Kind, Int, String)] in
            switch b.k {
            case .hp: Array<(DGBonus.Kind, Int, String)>(repeating: (.hp, 1, "一颗心，加 1"), count: b.n)
            case .deed: [(.deed, b.n, "一起做成的事，加 \(b.n)")]
            case .clue: [(.clue, b.n, "开局赢来的线索，加 \(b.n)")]
            case .side: [(.side, b.n, "支线，加 \(b.n)")]
            }
        }
        .enumerated().map { DGBonus(id: $0.offset, kind: $0.element.0, value: $0.element.1, spoken: $0.element.2) }
    }
}
#endif
