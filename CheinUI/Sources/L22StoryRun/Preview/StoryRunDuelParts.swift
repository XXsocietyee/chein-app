#if DEBUG && canImport(UIKit)
import SRCore
import SRSamples
import SRSkins
import SwiftUI

/// 掷骰的一格：从哪儿开始、依次掷出几、站到哪一步。点数、加成和 `checks/shots.json` 里网页那条一样。
struct StoryRunDuelCell {
    enum Start {
        /// 还没掷开局。
        case first
        /// 路上：四颗心、一件做成的事、开局的线索，共 +7，两颗幸运；plain 是五颗心加线索，也是 +7，没有幸运。
        case mid, midPlain
        /// 结尾：四颗心、一件事、支线，共 +7。spent 是幸运在路上烧光了；direct 是绕过骰子那一站，只有四颗心。
        case end, endSpent, endDirect
    }
    enum Pose {
        /// 自己就停得住，不用管：直接是正式的 `SRRunScene`。
        case rest
        /// 比出高下以后不放行，光、宠物、数字都留着。
        case verdict
        /// 演到半路，停导演的钟。
        case freeze
        /// 要替玩家按一下、拎一下，然后就停得住。
        case hand
    }
    let id: String, start: Start, faces: [Int], pose: Pose
    /// 从打开到能截图，留了富余。
    let seconds: Double

    var spot: RollSpot { switch start { case .first: .start; case .mid, .midPlain: .mid; case .end, .endSpent, .endDirect: .end } }
    /// 看得见故事那一页的两格。
    var showsPage: Bool { id == "dice-mid-fly" || id == "dice-back" }

    static let all: [StoryRunDuelCell] = [
        .init(id: "dice-lead", start: .first, faces: [], pose: .rest, seconds: 3),
        .init(id: "dice-ready", start: .first, faces: [], pose: .rest, seconds: 3),
        .init(id: "dice-held", start: .first, faces: [], pose: .hand, seconds: 4),
        .init(id: "dice-rolling", start: .first, faces: [12], pose: .rest, seconds: 4),
        .init(id: "dice-start-big", start: .first, faces: [18], pose: .verdict, seconds: 10),
        .init(id: "dice-start-edge", start: .first, faces: [11], pose: .verdict, seconds: 10),
        .init(id: "dice-start-crit", start: .first, faces: [20], pose: .verdict, seconds: 10),
        .init(id: "dice-start-lost", start: .first, faces: [9], pose: .verdict, seconds: 10),
        .init(id: "dice-clue", start: .first, faces: [18], pose: .rest, seconds: 15),
        .init(id: "dice-tuck", start: .first, faces: [9], pose: .freeze, seconds: 11),
        .init(id: "dice-share", start: .first, faces: [3], pose: .freeze, seconds: 11),
        .init(id: "dice-points", start: .first, faces: [9], pose: .rest, seconds: 14),
        .init(id: "dice-points-gold", start: .first, faces: [14], pose: .hand, seconds: 18),
        .init(id: "dice-mid-fly", start: .mid, faces: [], pose: .freeze, seconds: 3),
        .init(id: "dice-mid-ready", start: .mid, faces: [], pose: .rest, seconds: 4),
        .init(id: "dice-mid-bonus", start: .mid, faces: [9], pose: .freeze, seconds: 8),
        .init(id: "dice-mid-leap", start: .mid, faces: [9], pose: .freeze, seconds: 9),
        .init(id: "dice-mid-edge", start: .mid, faces: [9], pose: .verdict, seconds: 11),
        .init(id: "dice-mid-crit", start: .mid, faces: [20], pose: .verdict, seconds: 11),
        .init(id: "dice-mid-lucky", start: .mid, faces: [2], pose: .verdict, seconds: 11),
        .init(id: "dice-mid-ask", start: .mid, faces: [7], pose: .rest, seconds: 12),
        .init(id: "dice-burn", start: .mid, faces: [7], pose: .freeze, seconds: 12),
        .init(id: "dice-reroll-won", start: .mid, faces: [7, 12], pose: .verdict, seconds: 21),
        .init(id: "dice-reroll-lost", start: .mid, faces: [7, 3], pose: .verdict, seconds: 21),
        .init(id: "dice-no-luck", start: .midPlain, faces: [3], pose: .verdict, seconds: 11),
        .init(id: "dice-back", start: .mid, faces: [9], pose: .hand, seconds: 13),
        .init(id: "dice-end-ready", start: .end, faces: [], pose: .rest, seconds: 4),
        .init(id: "dice-end-whole", start: .end, faces: [16], pose: .verdict, seconds: 12),
        .init(id: "dice-end-regret", start: .endSpent, faces: [7], pose: .verdict, seconds: 12),
        .init(id: "dice-end-direct", start: .endDirect, faces: [], pose: .rest, seconds: 4),
        .init(id: "dice-still", start: .mid, faces: [7], pose: .rest, seconds: 5),
        .init(id: "dice-offline", start: .first, faces: [], pose: .rest, seconds: 8),
    ]

    /// 用假服务器从开局真的走到这一格，状态不自己编。
    func server(pet: Pet) async throws -> LocalRunServer {
        // 开局都是 15 点；走到结尾的，路上那一掷先走完。
        let before: [Int] = switch start { case .first: []; case .mid, .midPlain, .endDirect: [15]; case .end: [15, 9]; case .endSpent: [15, 7, 12] }
        let server = LocalRunServer(dice: before + faces)
        guard start != .first else { return server }
        _ = try await server.send(.start(pet: pet))
        _ = try await server.send(.points(start == .midPlain ? RunStats(hp: 5, sta: 10, luck: 0) : RunStats(hp: 4, sta: 10, luck: 1)))
        if start == .endDirect {
            try await server.stop(1)
            try await server.stop(2, next: 4)
            try await server.stop(4, next: 8)
            try await server.stop(8, over: true)
            return server
        }
        for _ in 1...3 { try await server.stop() }
        if start != .midPlain { try await server.change { try $0.deed(stop: 1, hint: false) } }
        guard spot == .end else { return server }
        _ = try await server.send(.roll(.mid))
        if start == .endSpent { _ = try await server.send(.reroll(.mid)) }
        try await server.change { try $0.side(seq: 0, right: true, kind: "story") }
        for _ in 4...8 { try await server.stop() }
        return server
    }
}

/// 场地问的几件事，走法和主机里那个一样，都经过 `RunStore`。多一样：可以一直不回话。
@MainActor final class StoryRunDuelServer: SRDuelServer {
    let store: RunStore, spot: RollSpot, pet: Pet
    /// 问了就不回话，骰子一直滚。
    var isSilent = false
    /// 回话前等几秒。
    var delay = 0.0
    private(set) var asked = 0
    init(_ store: RunStore, _ spot: RollSpot, _ pet: Pet) { self.store = store; self.spot = spot; self.pet = pet }

    func roll() async throws -> DGReceipt { try await ask(spot == .start ? .start(pet: pet) : .roll(spot)) }
    func reroll() async throws -> DGReceipt { try await ask(.reroll(spot)) }
    func accept() async throws -> DGReceipt { try await ask(.accept(spot)) }
    func submit(_ s: DGStats) async throws -> DGStats {
        await store.send(.points(RunStats(hp: s.hp, sta: s.stamina, luck: s.luck)))
        if let failure = store.failure { throw failure }
        return store.run?.stat.map { DGStats($0) } ?? s
    }
    func current() async throws -> DGReceipt? {
        if isSilent { try await Task.sleep(for: .seconds(3600)) }
        await store.reload()
        if let failure = store.failure { throw failure }
        return receipt
    }
    private func ask(_ act: RunAct) async throws -> DGReceipt {
        asked += 1
        try await Task.sleep(for: .seconds(isSilent ? 3600 : delay))
        await store.send(act)
        if let failure = store.failure { throw failure }
        guard let receipt else { throw RunFailure.unreadable }
        return receipt
    }
    private var receipt: DGReceipt? {
        guard let run = store.run, let d = run.die(spot) else { return nil }
        return DGReceipt(natural: d.n, total: d.total, passed: d.ok, lucky: d.lucky, critical: d.crit, rerolled: d.rerolled ?? false,
                         after: run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0), canReroll: d.canReroll, settled: d.final,
                         base: d.base ?? 0, extra: d.extra ?? 0, previous: d.first.map { DGFirstRoll(natural: $0.n, total: $0.total, luck: $0.luck) }, clue: d.ok ? run.clue ?? "" : nil)
    }
}

/// 输赢照正式的演完，然后不说「演完了」：画面就停在这一刻。还能重掷的那一次照常放行。
@MainActor private final class StoryRunHeldVerdict: SRDuelVerdict {
    private let real: SRRunVerdict
    private var waiting: CheckedContinuation<Void, Never>?
    init(_ real: SRRunVerdict) { self.real = real }

    func play(_ input: SRDuelVerdictInput) async {
        await real.play(input)
        guard !input.receipt.canReroll, !Task.isCancelled else { return }
        await withCheckedContinuation { waiting = $0 }
    }
    func hurry() { real.hurry() }
    func leave() {
        waiting?.resume()
        waiting = nil
        real.leave()
    }
}

/// 一格正在演的那一场。零件是正式的 `SRRunKit`，这里只替玩家动手，到了那一步停住。
@MainActor final class StoryRunDuelRun: ObservableObject {
    let cell: StoryRunDuelCell, context: PartContext, server: StoryRunDuelServer
    @Published private(set) var kit: SRRunKit?
    @Published private(set) var director: SRDuelDirector?
    @Published fileprivate(set) var mark = SRRunMarkState.away
    /// 故事那一页倒下去多少。
    @Published private(set) var fold = 1.0
    @Published fileprivate(set) var isGone = false
    private let local: LocalRunServer, run: RunState

    /// 减弱动态时一律走能自己传「减弱」的那条路，正式的那个只看系统开关。
    var isReal: Bool { cell.pose == .rest && !context.reducedMotion }

    init(_ cell: StoryRunDuelCell, _ context: PartContext) async throws {
        self.cell = cell; self.context = context
        local = try await cell.server(pet: context.pet)
        let store = RunStore(service: local)
        await store.reload()
        guard let run = store.run else { throw store.failure ?? .unreadable }
        self.run = run
        server = StoryRunDuelServer(store, cell.spot, context.pet)
        server.isSilent = cell.id == "dice-rolling"
        if cell.id == "dice-offline" {
            server.delay = 1
            await local.fail(.dropped, .dropped)
        }
        if cell.id == "dice-mid-fly", !context.reducedMotion { fold = 0.33 / SRGroundFold.fallDuration }
    }

    /// 交给正式那一场的东西，和主机里交的一样。origin 是整屏坐标。
    func scene(origin: CGRect?, isHolding: Binding<Bool>, shake: Int = 0) -> SRRunScene {
        let spot = cell.spot, kind = DGRollKind(spot), pet = DGPet(server: context.pet.rawValue), need = run.need[spot]
        let say = switch spot { case .start: run.say.start; case .mid: run.say.mid; case .end: run.say.end }
        return SRRunScene(pet: pet, look: DGLook(context.look), palette: DGPalette(rawValue: context.palette.rawValue)!, kind: kind, need: need,
                          bonuses: Self.pieces(RunRules.bonus(spot, in: run)), stats: run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0), clue: run.clue ?? "?",
                          lines: .make(kind: kind, pet: pet, need: need, lead: run.say.lead, say: say), server: server, origin: origin, isHolding: isHolding, shake: shake,
                          hapticsEnabled: { false },
                          onLanded: { [weak self] in self?.mark = .result(SRRunMarkState.mark($0)) }, title: "最后一件失物",
                          onFinish: { [weak self] in self?.finished($0) }, onGone: { [weak self] in self?.isGone = true })
    }

    private static func pieces(_ list: [RunBonus]) -> [DGBonus] {
        list.enumerated().map { i, b in
            let name = switch b.k { case .hp: "一颗心"; case .deed: "一起做成的事"; case .clue: "开局赢来的线索"; case .side: "支线" }
            return DGBonus(id: i, kind: DGBonus.Kind(rawValue: b.k.rawValue)!, value: b.n, spoken: "\(name)，加 \(b.n)")
        }
    }

    private func finished(_ receipt: DGReceipt) {
        mark = .returning(SRRunMarkState.mark(receipt))
        withAnimation(.linear(duration: context.reducedMotion ? 0 : SRGroundFold.riseDuration)) { fold = 0 }
    }

    // MARK: 自己拿着零件演

    func open(screen: CGSize, origin: CGRect?, isHolding: Binding<Bool>) async {
        guard kit == nil else { return }
        let still = context.reducedMotion, scene = self.scene(origin: origin, isHolding: isHolding)
        // 正式的导演只看系统的减弱开关，也不能换输赢那一头；这两种情况用同样的零件另起一个导演。
        let holds = cell.pose == .verdict || still && cell.pose == .freeze && cell.spot != .start
        let from = origin.map { (x: Double($0.midX), y: Double($0.midY), width: Double($0.width)) }
        let kit = SRRunKit(scene, screen: screen, origin: from, reduced: still || holds)
        var director = kit.director
        if still || holds {
            let input = SRRunSetup.input(pet: scene.pet, kind: scene.kind, need: scene.need, bonuses: scene.bonuses, stats: scene.stats, clue: scene.clue, lines: scene.lines, reduced: still)
            let verdict: SRDuelVerdict = holds ? StoryRunHeldVerdict(kit.verdict) : kit.verdict
            director = SRDuelDirector(input: input, look: scene.look, palette: scene.palette, camera: SRRunScene.camera(screen), server: server, die: kit.dice.player, rival: kit.dice.rival,
                                      pet: kit.pet, verdict: verdict, feel: nil, origin: from)
            director.drive(kit.dice, pet: kit.pet)
            let both = director.onCamera
            director.onCamera = { [weak win = kit.win] in both($0); win?.camera = $0 }
            director.onFinish = { [weak self] in self?.finished($0); self?.mark = .result(SRRunMarkState.mark($0)) }
            director.onGone = { [weak self] in self?.isGone = true }
        }
        self.kit = kit; self.director = director
        if still {   // 各层一上来会照系统开关设一次，等它们设完
            try? await Task.sleep(for: .milliseconds(80))
            kit.dice.reduced = true; kit.pet.reduced = true; kit.win.reduced = true
        }
        await play(director, kit)
    }

    func close() {
        director?.leave()
        kit?.close()
    }

    private func play(_ d: SRDuelDirector, _ kit: SRRunKit) async {
        let flights = d.flights, die = kit.dice.player
        if cell.id == "dice-mid-fly" { return await freeze(d, after: 0.33) { flights.chip != nil } }
        guard await until({ d.phase == .waiting && die.motion.canGrab }) else { return }
        await pause(0.3)
        if cell.id == "dice-held" {
            let p = die.onScreen
            die.grab(); d.held(true)
            for i in 1..<9 { die.carry(to: p.x + Double(i) * 5, p.y - Double(i) * 16); await pause(0.04) }
            return
        }
        // 只看「等你扔」的几格。结尾、路上掷出几都写在 faces 里。
        guard !cell.faces.isEmpty || cell.id == "dice-offline" else { return }
        d.throwByButton()
        switch cell.id {
        case "dice-tuck": await freeze(d, after: 0.2) { flights.card != nil }
        case "dice-share": await freeze(d, after: 0.16) { !flights.loose.isEmpty }
        case "dice-mid-bonus": await freeze(d, after: 0) { flights.pieces.contains(where: \.isUsed) }
        case "dice-mid-leap": await freeze(d, after: 0.12) { flights.pieces.contains(where: \.isLeaping) }
        case "dice-burn":
            guard await until({ d.askLuck != nil }) else { return }
            await pause(0.5)
            d.rerollTapped()
            await freeze(d, after: 0.26) { !flights.loose.isEmpty }
        case "dice-reroll-won", "dice-reroll-lost":
            guard await until({ d.askLuck != nil }) else { return }
            await pause(0.4)
            d.rerollTapped()
            guard await until({ d.phase == .waiting }) else { return }
            await pause(0.9)   // 等它把 20 那一面转回来
            d.throwByButton()
        case "dice-points-gold":
            guard await until({ d.paper?.isMine == true }) else { return }
            d.keepClue()
            guard await until({ d.deal?.isReady == true }), let deal = d.deal else { return }
            d.moveHandle(1, to: deal.bar.points - DGStat.luck.cap)
        default: break
        }
    }

    /// 等到了，再过几秒，停钟。减弱动态时这些一闪就到头，等不到，留在它停的地方。
    private func freeze(_ d: SRDuelDirector, after seconds: Double, _ ready: @escaping () -> Bool) async {
        guard !context.reducedMotion, await until(ready) else { return }
        await pause(seconds)
        d.clock.stop()
    }
    private func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
    private func until(_ ready: () -> Bool) async -> Bool {
        for _ in 0..<2500 {
            if ready() { return true }
            if Task.isCancelled { return false }
            await pause(0.008)
        }
        return false
    }
}

/// 掷骰的一格，铺满全屏。layers 是一到四层怎么画：画廊里全是正式的；没有显卡的画图程序换掉画像素的那几层。
struct StoryRunDuelView: View {
    typealias Layers = @MainActor (StoryRunDuelRun, SRRunKit, SRDuelDirector, Binding<Bool>) -> AnyView
    let cell: StoryRunDuelCell, context: PartContext
    var layers: Layers?
    @State private var run: StoryRunDuelRun?
    @State private var trouble: String?

    var body: some View {
        GeometryReader { g in
            let edge = g.safeAreaInsets, screen = CGSize(width: g.size.width + edge.leading + edge.trailing, height: g.size.height + edge.top + edge.bottom)
            ZStack(alignment: .topLeading) {
                Color.clear
                if let run { StoryRunDuelBench(run: run, screen: screen, top: edge.top, layers: layers) }
                if let trouble { Text(trouble) }
            }
        }
        .background { SkinBackdrop(skin: context.skin, reducedMotion: context.reducedMotion, place: BackdropPlace(credited: false)) }
        .task {
            guard run == nil else { return }
            do { run = try await StoryRunDuelRun(cell, context) } catch { trouble = "没走到这一步：\(error)" }
        }
    }

    /// 和 `SRRunScene` 里的摆法一样。那边是私有的，改了要跟着改。
    static let real: Layers = { run, kit, director, isHolding in
        let look = DGLook(run.context.look), palette = DGPalette(rawValue: run.context.palette.rawValue)!
        return AnyView(SRDuelStage(director: director, isHolding: isHolding) { scene in
            SRGroundView(look: look, palette: palette, camera: scene.camera, scroll: SRGroundScroll(), light: scene.light).winLens(kit.win)
        } win: { scene in
            SRWinLayer(stage: kit.win).id(scene.camera.height).winLens(kit.win)
        } pet: { _ in
            StoryRunDuelPet(kit: kit)
        } die: { scene in
            ZStack {
                SRDieLayer(stage: kit.dice, enabled: director.canTouchDie, onHold: { director.held($0) }, onToss: { director.tossed() })
                SRWinFront(stage: kit.win).id(scene.camera.height)
            }
            .winLens(kit.win)
        })
    }
}

/// 宠物那一层，比出高下以后朝着自己那颗，摆法和 `SRRunScene` 一样。
struct StoryRunDuelPet: View {
    let kit: SRRunKit
    @ObservedObject private var win: SRWinStage
    @ObservedObject private var pet: SRPetController
    init(kit: SRRunKit) { self.kit = kit; win = kit.win; pet = kit.pet }

    var body: some View {
        let turned = win.outside.petFlip && pet.bubble == nil && !pet.walk.isWalking
        SRPetView(controller: pet, top: 112)
            .scaleEffect(x: turned ? -1 : 1, y: 1, anchor: UnitPoint(x: pet.camera.project(pet.spot).x / max(1, pet.camera.width), y: 0.5))
            .winPetLight(win).winLens(win)
    }
}

private struct StoryRunDuelBench: View {
    @ObservedObject var run: StoryRunDuelRun
    let screen: CGSize, top: CGFloat, layers: StoryRunDuelView.Layers?
    @State private var isHolding = false
    @State private var shake = 0
    @State private var word: CGRect?

    var body: some View {
        ZStack(alignment: .topLeading) {
            if run.cell.showsPage { page.groundFold(run.fold, look: DGLook(run.context.look), camera: SRRunScene.camera(screen)).offset(y: -top) }
            if !run.isGone {
                if run.isReal, layers == nil {
                    run.scene(origin: origin, isHolding: $isHolding, shake: shake)
                } else if let kit = run.kit, let director = run.director {
                    (layers ?? StoryRunDuelView.real)(run, kit, director, $isHolding)
                }
            }
        }
        .task {
            for _ in 0..<50 where run.cell.showsPage && word == nil { try? await Task.sleep(for: .milliseconds(20)) }
            guard run.isReal, layers == nil else { return await run.open(screen: screen, origin: origin, isHolding: $isHolding) }
            guard !run.cell.faces.isEmpty || run.cell.id == "dice-offline" else { return }
            // 正式的那一场只从外面摇一摇来扔。骰子掉下来要弹两下，等它停稳。
            try? await Task.sleep(for: .seconds(2))
            while run.server.asked == 0, !Task.isCancelled { shake += 1; try? await Task.sleep(for: .milliseconds(250)) }
        }
        .onDisappear { run.close() }
    }

    /// 路上从那个字飞来，结尾从章末按钮的地方飞来，开局从上面掉下来。
    private var origin: CGRect? {
        let w = Double(screen.width), h = Double(screen.height)
        switch run.cell.spot {
        case .start: return nil
        case .mid: return word ?? CGRect(x: w * 0.6, y: h * 0.52, width: 34, height: 34)
        case .end:
            let p = SRRunSetup.endOrigin(x: 24, y: h - 140, width: w - 48, height: 54, screenHeight: h)
            return CGRect(x: p.x - p.width / 2, y: p.y - p.width / 2, width: p.width, height: p.width)
        }
    }

    /// 故事那一页的样子：几行字，句尾一颗小骰子。
    private var page: some View {
        let skin = run.context.skin
        return VStack(alignment: .leading, spacing: 18) {
            Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n", count: 5))
            HStack(spacing: 5) {
                Text("老板没有抬头")
                SRRunMark(skin: .make(look: DGLook(run.context.look), palette: DGPalette(rawValue: run.context.palette.rawValue)!), state: run.mark, ask: run.context.run.say.mid) { _ in }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("page")) } action: { if word == nil { word = $0 } }
            }
        }
        .font(.title3).foregroundStyle(Color(skin.ink))
        .padding(.horizontal, 24).padding(.top, top + 60)
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .coordinateSpace(.named("page"))   // 量它立着时的位置，不受倒下去影响
    }
}
#endif
