#if canImport(UIKit)
import SRCore
import SwiftUI

/// 一场掷骰，接到服务器。画面全在 app-dice 的 `SRRunScene` 里。
/// 杀掉重进从断的地方接着：掷过没分点就接着分，没定就接着问，都由 `run` 说了算。
struct StoryHostDuel: View {
    let spot: RollSpot, store: RunStore, look: Look, palette: Palette, pet: Pet, haptics: () -> Bool
    /// 故事里那颗小骰子现在在屏幕哪里。没有就从上面落下来。
    var origin: CGRect?
    /// 返回后面那几个字；按返回那一刻故事里那颗在哪儿。
    var title = "", home: () -> CGRect? = { nil }
    /// 摇一摇，每摇一次加一。
    var shake = 0
    @Binding var isHolding: Bool
    /// 结果定了，故事那一页可以立起来；onGone 是这一场收干净了。
    let onFinish: () -> Void, onGone: () -> Void
    /// 没掷完就按了返回：故事立起来，那颗小骰子留着；收干净照样叫 onGone。
    var onBack: () -> Void = {}
    /// 开局分到一半的分法：上次留下的，和每拨一格。
    var split: RunStats?, onSplit: (RunStats) -> Void = { _ in }
    /// 收场时台上那只在屏幕哪里；右下角那只接过去就答 true。
    var onPet: (CGRect) -> Bool = { _ in false }
    var memory: (RunState) -> String = { run in
        SRDuelMemory.line(written: run.say.end, won: run.mid.flatMap { $0.final ? $0.ok : nil }, answers: [])
    }
    @State private var start: Start?

    /// 开场那一刻的样子。掷的过程里 `run` 会变，场地不能跟着变。
    private struct Start { let run: RunState, server: StoryHostDuelServer, known: DGReceipt? }

    var body: some View {
        ZStack {
            if let start { scene(start) }
        }
        .onAppear {
            guard start == nil, let run = store.run else { return }
            let server = StoryHostDuelServer(store, spot, pet)
            start = Start(run: run, server: server, known: server.receipt)
        }
        .onDisappear { isHolding = false }
    }

    private func scene(_ at: Start) -> some View {
        let run = at.run, who = DGPet(server: (run.pet ?? pet).rawValue), kind = DGRollKind(spot), known = run.die(spot), need = known?.need ?? run.need[spot]
        let say = switch spot { case .start: run.say.start; case .mid: run.say.mid; case .end: memory(run) }
        // 有没有线索掷完才知道；没过时照有线索演（它把纸条收起来）
        return SRRunScene(pet: who, look: DGLook(look), palette: DGPalette(rawValue: palette.rawValue)!, kind: kind, need: need,
                          bonuses: (known?.bonus ?? RunRules.bonus(spot, in: run)).pieces(run.made ?? []), stats: run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0), clue: run.clue ?? "?",
                          lines: .make(kind: kind, pet: who, need: need, lead: run.say.lead.isEmpty ? nil : run.say.lead, say: say), server: at.server, origin: origin, known: at.known,
                          isHolding: $isHolding, shake: shake, hapticsEnabled: haptics, picture: StoryHostKeepsake.image, title: title, home: home, onFinish: { _ in onFinish() }, onBack: onBack, onPet: onPet,
                          split: split.map { DGStats($0) }, onSplit: { onSplit(RunStats(hp: $0.hp, sta: $0.stamina, luck: $0.luck)) }, onGone: onGone)
    }
}

/// 场地问的五件事，都走 `RunStore`：手机不算点数。
@MainActor private final class StoryHostDuelServer: SRDuelServer, SRDuelDecisionServer {
    let store: RunStore, spot: RollSpot, pet: Pet
    init(_ store: RunStore, _ spot: RollSpot, _ pet: Pet) { self.store = store; self.spot = spot; self.pet = pet }

    var ballJob: SRBallJob? { store.run.flatMap { SRBallJob($0, preferStamina: true) } }

    func recoverStamina(_ job: SRBallJob) async throws -> DGReceipt {
        guard await job.submit(to: store), let receipt else { throw RunFailure.offline }
        return receipt
    }

    func decide(_ action: SRDuelChoice, on previous: DGReceipt) async throws -> DGReceipt {
        guard let current = receipt else { throw RunFailure.unreadable }
        // 切后台、另一部手机已改过这颗。旧选择不能套到新骰子上。
        guard current == previous else { return current }
        let act: RunAct
        switch action {
        case .reroll: act = .reroll(spot, seq: previous.rerolls)
        case .nudge: act = .nudge(spot, seq: previous.nudges ?? 0, rerolls: previous.rerolls)
        case .accept: act = .accept(spot, rerolls: previous.rerolls)
        }
        return try await ask(act)
    }

    func roll() async throws -> DGReceipt {
        if let receipt { return receipt }
        return try await ask(spot == .start ? .start(pet: pet) : .roll(spot))
    }
    /// 两边同时改过时，拿回来的还是上一次那张。当成没掷成，骰子才会回到手里，不会一直滚。
    func reroll() async throws -> DGReceipt {
        let now = try await ask(.reroll(spot))
        guard now.rerolled || now.settled else { throw RunFailure.offline }
        return now
    }
    func accept() async throws -> DGReceipt { try await ask(.accept(spot)) }
    func submit(_ s: DGStats) async throws -> DGStats {
        if let now = store.run?.stat { return DGStats(now) }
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
        // 掷完退出又进来，沿用同一个请求。等待期间换局不能拿新局的回执。
        let session = store.run?.sessionId
        if store.busy == act {
            while store.busy == act {
                try await Task.sleep(for: .milliseconds(50))
            }
            if let session, store.run?.sessionId != session { throw RunFailure.offline }
        } else {
            guard await store.send(act) else { throw RunFailure.offline }
        }
        if let failure = store.failure { throw failure }
    }

    var receipt: DGReceipt? {
        guard let run = store.run, let d = run.die(spot), d.kind == spot, (1...20).contains(d.n),
              spot != .start || (6...20).contains(d.base ?? 0) else { return nil }
        let after = run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0)
        var result = DGReceipt(natural: d.n, total: d.total, passed: d.ok, lucky: d.lucky, critical: d.crit, rerolled: d.rerolled ?? false, after: after, canReroll: d.canReroll, settled: d.final,
                         base: d.base ?? 0, extra: d.extra ?? 0, previous: d.first.map { DGFirstRoll(natural: $0.n, total: $0.total, luck: $0.luck) }, clue: d.ok ? run.clue ?? "" : nil)
        result.rerolls = d.rerolls
        result.nudges = d.nudges
        result.canNudge = d.canNudge
        return result
    }
}

extension DGRollKind { init(_ spot: RollSpot) { self = switch spot { case .start: .first; case .mid: .mid; case .end: .end } } }
extension RunState.Need { subscript(spot: RollSpot) -> Int { switch spot { case .start: start; case .mid: mid; case .end: end } } }

private extension [RunBonus] {
    /// 一颗心飞一次，其余一样飞一次。
    func pieces(_ made: [RunMade]) -> [DGBonus] {
        flatMap { b -> [(DGBonus.Kind, Int, String, String?)] in
            switch b.k {
            case .hp: Array<(DGBonus.Kind, Int, String, String?)>(repeating: (.hp, 1, "一颗心，加 1", nil), count: Swift.max(0, Swift.min(b.n, RunRules.caps.hp)))
            case .deed:
                made.first { $0.stop == b.stop }.map { m in [(.deed, b.n, "\(StoryHostKeepsake.name(m) ?? "一起做成的事")，加 \(b.n)", StoryHostKeepsake.key(m))] } ?? [(.deed, b.n, "一起做成的事，加 \(b.n)", nil)]
            case .clue: [(.clue, b.n, "开局赢来的线索，加 \(b.n)", nil)]
            case .luck: []
            case .touch, .thought, .mod: [(.deed, b.n, "加成 \(b.n)", nil)]
            case .side: [(.side, b.n, "支线，加 \(b.n)", nil)]
            }
        }
        .enumerated().map { DGBonus(id: $0.offset, kind: $0.element.0, value: $0.element.1, spoken: $0.element.2, art: $0.element.3) }
    }
}

/// 做成的事留下的那件东西，缩成一小张放在骰子底下那一排。画法和宠物模式里是同一份。
@MainActor enum StoryHostKeepsake {
    nonisolated static func name(_ m: RunMade) -> String? { m.thing.flatMap(SRPetModeThing.init(rawValue:))?.name ?? m.word ?? m.part.map { SRPetModePart(rawValue: $0)?.name ?? $0 } }
    nonisolated static func key(_ m: RunMade) -> String? {
        if let t = m.thing, SRPetModeThing(rawValue: t) != nil { return "o:" + t }
        if let w = m.word { return "w:" + w }
        return m.part.map { (SRPetModePart(rawValue: $0) == nil ? "w:" : "p:") + $0 }
    }
    static func image(_ key: String) -> Image? {
        let what = String(key.dropFirst(2)), edge = 44.0
        return Image(size: CGSize(width: edge, height: edge)) { c in
            var d = c
            if key.hasPrefix("o:"), let thing = SRPetModeThing(rawValue: what) {
                let k = edge / max(thing.size.height, thing.size.width)
                d.translateBy(x: edge / 2, y: edge); d.scaleBy(x: k, y: -k)
                SRPetModeSketch.of(thing).draw(d, spin: 0, glow: 0, time: 0, turnsFlat: false)
            } else {
                d.translateBy(x: edge / 2, y: edge / 2)
                if key.hasPrefix("p:"), let part = SRPetModePart(rawValue: what) { d.scaleBy(x: 15, y: -15); SRPetModeSketch.of(part).draw(d, spin: 0, glow: 0, time: 0, turnsFlat: false) }
                else { SRPetModePaint.tag(what, d, edge / 9.6) }
            }
        }
    }
}
#endif
