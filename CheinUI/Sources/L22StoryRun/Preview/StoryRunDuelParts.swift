#if DEBUG && canImport(UIKit)
import SRCore
import SRSamples
import SRSkins
import SRStory
import MetalKit
import SwiftUI

// MARK: 停在哪一刻

/// 画面走到了哪儿。左边是网页等的那一样，写在 `Checks/dice/node/Stop.mjs` 里一条对一条。
enum StoryRunMark {
    case waiting, summing, verdict, asking, spent, told, clue, points, used, leaping, handed, back, full, finished, healed
}
/// 替玩家动的手。
enum StoryRunHand { case cast, grab, drag, reroll, keep, less, kick }
/// 一步：等到了、再过几毫秒、动一下手、踢到什么时候为止、同样几步做几遍。
indirect enum StoryRunStep {
    case until(StoryRunMark), ms(Int), hand(StoryRunHand), kick(StoryRunMark), again(Int, [StoryRunStep])
}

/// 40 格各停在哪一刻，照 `checks/shots.json` 里 `web` 那一条抄；从这一场打开的那一刻算起，之前翻故事页的时间不算。
/// 一格一行，`Stop.mjs` 逐行读它和网页核对：改格式要两边一起改。
enum StoryRunStop {
    typealias Row = (id: String, steps: [StoryRunStep])
    static func steps(_ id: String) -> [StoryRunStep] { table.first { $0.id == id }?.steps ?? [] }
    /// 最后停的那几毫秒，换成秒。
    static func last(_ id: String) -> Double { if case .ms(let n)? = steps(id).last { Double(n) / 1000 } else { 0 } }

    static let table: [Row] = [
        ("dice-lead", [.ms(1500)]),
        ("dice-ready", [.until(.waiting), .ms(700)]),
        ("dice-held", [.until(.waiting), .ms(300), .hand(.grab), .again(8, [.hand(.drag), .ms(40)])]),
        ("dice-rolling", [.until(.waiting), .hand(.cast), .ms(800)]),
        ("dice-start-big", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-start-edge", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-start-crit", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-start-lost", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-clue", [.until(.waiting), .hand(.cast), .until(.clue), .ms(500)]),
        ("dice-tuck", [.until(.waiting), .hand(.cast), .until(.told), .ms(120)]),
        ("dice-share", [.until(.waiting), .hand(.cast), .until(.told), .ms(420)]),
        ("dice-points", [.until(.waiting), .hand(.cast), .until(.points), .ms(2200)]),
        ("dice-points-gold", [.until(.waiting), .hand(.cast), .until(.clue), .hand(.keep), .until(.points), .ms(1900), .again(6, [.hand(.less), .ms(60)]), .ms(600)]),
        ("dice-mid-fly", [.ms(330)]),
        ("dice-mid-ready", [.until(.waiting), .ms(700)]),
        ("dice-mid-bonus", [.until(.waiting), .hand(.cast), .until(.summing), .until(.used)]),
        ("dice-mid-leap", [.until(.waiting), .hand(.cast), .until(.summing), .until(.leaping), .ms(120)]),
        ("dice-mid-edge", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-mid-crit", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-mid-lucky", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-mid-ask", [.until(.waiting), .hand(.cast), .until(.asking), .ms(900)]),
        ("dice-burn", [.until(.waiting), .hand(.cast), .until(.asking), .ms(500), .hand(.reroll), .until(.spent), .ms(260)]),
        ("dice-reroll-won", [.until(.waiting), .hand(.cast), .until(.asking), .ms(400), .hand(.reroll), .ms(300), .until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-reroll-lost", [.until(.waiting), .hand(.cast), .until(.asking), .ms(400), .hand(.reroll), .ms(300), .until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-no-luck", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-back", [.until(.waiting), .hand(.cast), .until(.handed), .ms(160)]),
        ("dice-end-ready", [.until(.waiting), .ms(500)]),
        ("dice-end-whole", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-end-regret", [.until(.waiting), .hand(.cast), .until(.verdict), .ms(260)]),
        ("dice-end-direct", [.until(.waiting), .ms(500)]),
        ("dice-still", [.until(.waiting), .hand(.cast), .until(.asking), .ms(500)]),
        ("dice-offline", [.until(.waiting), .hand(.cast), .until(.back), .ms(700)]),
        ("feel-lose", [.ms(780)]),
        ("feel-last", [.ms(2600)]),
        ("feel-luck", [.ms(420)]),
        ("heal-hp", [.ms(900)]),
        ("heal-sta", [.ms(900)]),
        ("heal-fill", [.ms(1200), .kick(.full), .ms(120)]),
        ("heal-hand", [.ms(5200)]),
        ("heal-done", [.ms(900), .kick(.finished), .until(.healed), .ms(200)]),
    ]
}

/// 照表一步步走。时间是演出自己的钟（每帧的 dt 累加），机器慢就走得慢，停下来的那一刻不变。
@MainActor final class StoryRunWalk {
    private var steps: ArraySlice<StoryRunStep>, base = 0.0, kickedAt = -Double.infinity
    private let met: (StoryRunMark) -> Bool, act: (StoryRunHand) -> Void

    init(_ id: String, met: @escaping (StoryRunMark) -> Bool, act: @escaping (StoryRunHand) -> Void) {
        steps = Self.flat(StoryRunStop.steps(id))[...]
        self.met = met; self.act = act
    }
    private static func flat(_ list: [StoryRunStep]) -> [StoryRunStep] {
        list.flatMap { step -> [StoryRunStep] in
            if case .again(let n, let inner) = step { return (0..<n).flatMap { _ in flat(inner) } }
            return [step]
        }
    }

    /// 每一帧叫一次；true 是到了，该停。
    func tick(now: Double, dt: Double) -> Bool {
        while let step = steps.first {
            switch step {
            case .ms(let n):
                // 停在离那一刻最近的一帧，最多差半帧；差的不往后攒。
                let due = base + Double(n) / 1000
                guard now + dt / 2 >= due else { return false }
                base = due
            case .until(let mark):
                guard met(mark) else { return false }
                // 「在飞」要动了一帧才看得出来，把那一帧还回去。
                base = mark == .leaping ? now - dt : now
            case .kick(let mark):
                guard met(mark) else {
                    if now - kickedAt >= 1 { kickedAt = now; act(.kick) }
                    return false
                }
                base = now
            case .hand(let hand): act(hand)
            case .again: break   // 开头已经摊平了
            }
            steps.removeFirst()
        }
        return true
    }
}

// MARK: 定住

/// 把整块画面停在这一刻，停稳了举一下「好了」。画图程序看见 `isReady` 就存图。
/// 只用各层已有的停法；停不住的几处写在 PR 里。
@MainActor final class StoryRunHalt: NSObject {
    private(set) var isReady = false, isStopped = false
    fileprivate weak var probe: UIView?
    private var link: CADisplayLink?, beats = 0, redraw: () -> Void = {}
    #if os(macOS)
    private var since = Date(), isFull = false, full = 0
    #endif

    /// settle：停下来以后让宠物照现在的样子再摆一次。redraw：画出来以前再画一次。
    func stop(settle: () -> Void = {}, redraw: @escaping () -> Void = {}) {
        guard !isStopped else { return }
        isStopped = true
        self.redraw = redraw
        #if os(macOS)
        since = Date()
        #endif
        still()
        settle()
        still()
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// 图晚到、界面重算都会把某一层叫醒：每一帧再按一次。叫醒后的头一帧它们走的是 0 秒，所以画面不动。
    @objc private func tick() {
        #if !os(macOS)   // 电脑上画图没有窗口
        guard probe?.window != nil else { link?.invalidate(); link = nil; return }
        #endif
        still()
        beats += 1
        // 显卡忙的时候那一层会跳过不画，所以补两次；最后画的那一下过一帧才真的在屏幕上。
        if beats <= 2 { redraw() }
        #if os(macOS)
        // 标题走墙上的钟，城市那张底图在后台解码，都要真的等到；等到了再补画一次
        let waited = Date().timeIntervalSince(since)
        if waited > 2.6, !isFull { isFull = true; full = beats; redraw() }
        if isFull, beats >= full + 3 { isReady = true }
        #else
        if beats == 4 { isReady = true }
        #endif
    }

    private func still() { if let root = probe?.window { still(root) } }
    private func still(_ view: UIView) {
        if let pet = view as? SRPetCanvas { pet.stop() }
        if let canvas = view as? MTKView {
            if canvas.delegate is SRDieRenderer {
                canvas.draw()          // 镜头刚动过，骰子跟上这一帧
                canvas.delegate = nil  // 和它自己 stop() 里做的一样；只停表的话，谁一碰它又跑起来
            }
            canvas.isPaused = true
            canvas.enableSetNeedsDisplay = false
        }
        view.subviews.forEach(still)
    }
}
/// 垫在底下，只为了知道这一格在哪个窗口里。
struct StoryRunProbe: UIViewRepresentable {
    let halt: StoryRunHalt
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        halt.probe = view
        return view
    }
    func updateUIView(_ view: UIView, context: Context) { halt.probe = view }
}
private struct StoryRunHaltKey: EnvironmentKey { static let defaultValue: StoryRunHalt? = nil }
extension EnvironmentValues {
    /// 画图程序放进来的那一个；画廊里没有，各格自己建。
    var storyRunHalt: StoryRunHalt? { get { self[StoryRunHaltKey.self] } set { self[StoryRunHaltKey.self] = newValue } }
}

// MARK: 掷骰的 32 格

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
    let id: String, start: Start, faces: [Int]
    /// 最长等多久。停在哪一刻看 `StoryRunStop`。
    let seconds: Double

    var spot: RollSpot { switch start { case .first: .start; case .mid, .midPlain: .mid; case .end, .endSpent, .endDirect: .end } }
    /// 看得见故事那一页的两格。
    var showsPage: Bool { id == "dice-mid-fly" || id == "dice-back" }

    static let all: [StoryRunDuelCell] = [
        .init(id: "dice-lead", start: .first, faces: [], seconds: 3),
        .init(id: "dice-ready", start: .first, faces: [], seconds: 3),
        .init(id: "dice-held", start: .first, faces: [], seconds: 4),
        .init(id: "dice-rolling", start: .first, faces: [12], seconds: 4),
        .init(id: "dice-start-big", start: .first, faces: [18], seconds: 10),
        .init(id: "dice-start-edge", start: .first, faces: [11], seconds: 10),
        .init(id: "dice-start-crit", start: .first, faces: [20], seconds: 10),
        .init(id: "dice-start-lost", start: .first, faces: [9], seconds: 10),
        .init(id: "dice-clue", start: .first, faces: [18], seconds: 15),
        .init(id: "dice-tuck", start: .first, faces: [9], seconds: 11),
        .init(id: "dice-share", start: .first, faces: [3], seconds: 11),
        .init(id: "dice-points", start: .first, faces: [9], seconds: 14),
        .init(id: "dice-points-gold", start: .first, faces: [14], seconds: 18),
        .init(id: "dice-mid-fly", start: .mid, faces: [], seconds: 3),
        .init(id: "dice-mid-ready", start: .mid, faces: [], seconds: 4),
        .init(id: "dice-mid-bonus", start: .mid, faces: [9], seconds: 8),
        .init(id: "dice-mid-leap", start: .mid, faces: [9], seconds: 9),
        .init(id: "dice-mid-edge", start: .mid, faces: [9], seconds: 11),
        .init(id: "dice-mid-crit", start: .mid, faces: [20], seconds: 11),
        .init(id: "dice-mid-lucky", start: .mid, faces: [2], seconds: 11),
        .init(id: "dice-mid-ask", start: .mid, faces: [7], seconds: 12),
        .init(id: "dice-burn", start: .mid, faces: [7], seconds: 12),
        .init(id: "dice-reroll-won", start: .mid, faces: [7, 12], seconds: 21),
        .init(id: "dice-reroll-lost", start: .mid, faces: [7, 3], seconds: 21),
        .init(id: "dice-no-luck", start: .midPlain, faces: [3], seconds: 11),
        .init(id: "dice-back", start: .mid, faces: [9], seconds: 13),
        .init(id: "dice-end-ready", start: .end, faces: [], seconds: 4),
        .init(id: "dice-end-whole", start: .end, faces: [16], seconds: 12),
        .init(id: "dice-end-regret", start: .endSpent, faces: [7], seconds: 12),
        .init(id: "dice-end-direct", start: .endDirect, faces: [], seconds: 4),
        .init(id: "dice-still", start: .mid, faces: [7], seconds: 5),
        .init(id: "dice-offline", start: .first, faces: [], seconds: 8),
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

/// 场地问的几件事，走法和主机里那个一样，都经过 `RunStore`。
@MainActor final class StoryRunDuelServer: SRDuelServer {
    let store: RunStore, spot: RollSpot, pet: Pet
    /// 回话前等几秒。
    var delay = 0.0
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
        await store.reload()
        if let failure = store.failure { throw failure }
        return receipt
    }
    private func ask(_ act: RunAct) async throws -> DGReceipt {
        if delay > 0 { try await Task.sleep(for: .seconds(delay)) }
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

/// 定住以后替宠物站在输赢那一层前面：样子照给，谁叫它动都不动。
@MainActor private final class StoryRunStillPet: SRWinPetSpot {
    private let real: SRPetController
    /// 光从哪儿比起要看它比之前站的地方；摆好以后换回现在站的地方。
    var start: DGGround?
    init(_ real: SRPetController, start: DGGround) { self.real = real; self.start = start }

    var pet: DGPet { real.pet }
    var spot: DGGround { start ?? real.spot }
    var headOnScreen: (x: Double, y: Double) { real.headOnScreen }
    var pose: SRWinPetPose { real.pose }
    var picture: [SRPetPlayer.Layer] { real.picture }
    var canTurn: Bool { real.canTurn }
    func play(_ clip: DGPetClip, duration: Double?) {}
    func hold(_ clip: DGPetClip, frame: Int) {}
    func walk(to spot: DGGround, speed: Double) {}
    func hop(_ height: Double) {}
    func squash(_ amount: Double) {}
    func lean(_ amount: Double) {}
    func say(_ text: String?, duration: Double?) {}
    func put(at spot: DGGround) {}
    func bounce(_ height: Double) {}
}

/// 输赢照正式的演；叫停以后不说「演完了」，光用它自己的 `freeze` 停在那一刻。
@MainActor private final class StoryRunVerdict: SRDuelVerdict {
    private let real: SRRunVerdict, pet: SRPetController
    weak var clock: SRDuelClock?
    private var shown: (input: SRDuelVerdictInput, at: Double, spot: DGGround)?
    private var isStopped = false, waiting: CheckedContinuation<Void, Never>?, still: StoryRunStillPet?
    /// 比出高下的那一段开始了，还没收光。
    var isOn: Bool { shown != nil }

    init(_ real: SRRunVerdict, pet: SRPetController) { self.real = real; self.pet = pet }

    func play(_ input: SRDuelVerdictInput) async {
        var input = input
        input.elapsed = 0   // 网页截图时一直把落定的时刻往后推，交到这里永远是刚落定
        shown = (input, clock?.now ?? 0, pet.spot)
        await real.play(input)
        guard isStopped, !Task.isCancelled else { return }
        await withCheckedContinuation { waiting = $0 }
    }
    func hurry() { real.hurry() }
    func leave() {
        shown = nil
        waiting?.resume()
        waiting = nil
        real.leave()
    }

    func stop(at now: Double) {
        isStopped = true
        guard let shown, real.win.light != nil else { return }
        let r = shown.input.receipt, still = StoryRunStillPet(pet, start: shown.spot)
        self.still = still
        real.win.pet = still
        real.win.freeze(at: now - shown.at, receipt: r, need: shown.input.need, kind: shown.input.kind, elapsed: shown.input.elapsed, canReroll: r.canReroll && !r.rerolled)
        still.start = nil   // 影子和身上的光照现在站的地方画，等 StoryRunHalt 补画那两次
    }
}

/// 一格正在演的那一场。零件是正式的 `SRRunKit`，摆法和 `SRRunScene` 一样；整场那个 View 不把导演交出来，停不住，所以在这里自己拿着。
@MainActor final class StoryRunDuelRun: ObservableObject {
    let cell: StoryRunDuelCell, context: PartContext, server: StoryRunDuelServer, halt: StoryRunHalt
    @Published private(set) var kit: SRRunKit?
    @Published private(set) var director: SRDuelDirector?
    @Published fileprivate(set) var mark = SRRunMarkState.away
    /// 故事那一页倒下去多少。
    @Published private(set) var fold = 1.0
    @Published fileprivate(set) var isGone = false
    private let local: LocalRunServer, run: RunState
    private var verdict: StoryRunVerdict?, walk: StoryRunWalk?
    private var handedAt: Double?, hasThrown = false, drags = 0, held = (x: 0.0, y: 0.0)

    init(_ cell: StoryRunDuelCell, _ context: PartContext, _ halt: StoryRunHalt) async throws {
        self.cell = cell; self.context = context; self.halt = halt
        local = try await cell.server(pet: context.pet)
        let store = RunStore(service: local)
        await store.reload()
        guard let run = store.run else { throw store.failure ?? .unreadable }
        self.run = run
        server = StoryRunDuelServer(store, cell.spot, context.pet)
        if cell.id == "dice-offline" {
            server.delay = 1
            await local.fail(.dropped, .dropped)
        }
        if cell.id == "dice-mid-fly", !context.reducedMotion { fold = min(1, StoryRunStop.last(cell.id) / SRGroundFold.fallDuration) }
    }

    /// 交给正式那一场的东西，和主机里交的一样。origin 是整屏坐标。
    func scene(origin: CGRect?, isHolding: Binding<Bool>) -> SRRunScene {
        let spot = cell.spot, kind = DGRollKind(spot), pet = DGPet(server: context.pet.rawValue), need = run.need[spot]
        let say = switch spot { case .start: run.say.start; case .mid: run.say.mid; case .end: run.say.end }
        return SRRunScene(pet: pet, look: DGLook(context.look), palette: DGPalette(rawValue: context.palette.rawValue)!, kind: kind, need: need,
                          bonuses: Self.pieces(RunRules.bonus(spot, in: run)), stats: run.stat.map { DGStats($0) } ?? DGStats(hp: 0, stamina: 0, luck: 0), clue: run.clue ?? "?",
                          lines: .make(kind: kind, pet: pet, need: need, lead: run.say.lead, say: say), server: server, origin: origin, isHolding: isHolding,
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
        handedAt = director?.clock.now ?? 0
        if context.reducedMotion { fold = 0 }   // 平常跟着导演的钟立起来，见 frame
    }

    // MARK: 自己拿着零件演

    func open(screen: CGSize, origin: CGRect?, isHolding: Binding<Bool>) async {
        guard kit == nil else { return }
        let still = context.reducedMotion, scene = self.scene(origin: origin, isHolding: isHolding)
        // 正式的导演只看系统的减弱开关，也不能换输赢那一头；要减弱、要掷的，用同样的零件另起一个导演。
        let own = still || !cell.faces.isEmpty
        let from = origin.map { (x: Double($0.midX), y: Double($0.midY), width: Double($0.width)) }
        let kit = SRRunKit(scene, screen: screen, corner: .zero, origin: from, reduced: own)
        var director = kit.director
        if own {
            let input = SRRunSetup.input(pet: scene.pet, kind: scene.kind, need: scene.need, bonuses: scene.bonuses, stats: scene.stats, clue: scene.clue, lines: scene.lines, reduced: still)
            let verdict = StoryRunVerdict(kit.verdict, pet: kit.pet)
            director = SRDuelDirector(input: input, look: scene.look, palette: scene.palette, camera: SRRunScene.camera(screen), server: server, die: kit.dice.player, rival: kit.dice.rival,
                                      pet: kit.pet, verdict: verdict, feel: nil, origin: from)
            verdict.clock = director.clock
            self.verdict = verdict
            director.drive(kit.dice, pet: kit.pet)
            let both = director.onCamera
            director.onCamera = { [weak win = kit.win] in both($0); win?.camera = $0 }
            director.onFinish = { [weak self] in self?.finished($0) }
            director.onGone = { [weak self] in
                guard let self else { return }
                if case .returning(let shown) = mark { mark = .result(shown) }
                isGone = true
            }
        }
        self.kit = kit; self.director = director
        walk = StoryRunWalk(cell.id, met: { [weak self] in self?.met($0) ?? false }, act: { [weak self] in self?.act($0) })
        // 界面量好大小、导演开了钟，才接得上它的每一帧。
        while director.clock.onFrame == nil {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(for: .milliseconds(2))
        }
        if still { kit.dice.reduced = true; kit.pet.reduced = true; kit.win.reduced = true }   // 各层一上来照系统开关设过一次，盖掉它
        let drive = director.clock.onFrame
        director.clock.onFrame = { [weak self] dt in
            drive?(dt)
            self?.frame(dt)
        }
    }

    func close() {
        director?.leave()
        kit?.close()
    }

    /// 接在导演每一帧的后面，用它的钟。
    private func frame(_ dt: Double) {
        guard let kit, let director, let walk else { return }
        let now = director.clock.now
        if let handedAt, !context.reducedMotion { fold = max(0, 1 - (now - handedAt) / SRGroundFold.riseDuration) }
        guard walk.tick(now: now, dt: dt) else { return }
        director.clock.stop()
        kit.pet.isHalted = true
        halt.stop(settle: { kit.pet.look(at: nil) }, redraw: { [weak win = kit.win] in win?.redraw() })
        verdict?.stop(at: now)   // 放在最后：它顺手会碰骰子，那时骰子已经不画了
    }

    private func met(_ mark: StoryRunMark) -> Bool {
        guard let kit, let d = director else { return false }
        return switch mark {
        case .waiting: d.phase == .waiting && !d.isBusy
        case .summing: d.phase == .summing
        case .verdict: verdict?.isOn == true
        case .asking: d.askLuck != nil
        case .spent: d.phase == .spent
        case .told: d.phase == .dealing && d.deal == nil && kit.pet.bubble != nil
        case .clue: d.paper?.isMine == true
        case .points: d.deal != nil
        case .used: d.flights.pieces.contains(where: \.isUsed)
        case .leaping: isLeaping(d)
        case .handed: handedAt != nil
        case .back: hasThrown && d.phase == .waiting && kit.dice.player.motion.mode == .idle
        case .full, .finished, .healed: false   // 恢复球的
        }
    }
    /// 靠加成过的那一把：「+N」开始往骰子里钻了。
    private func isLeaping(_ d: SRDuelDirector) -> Bool { d.leaped && d.flights.plus.map { $0.scale < 1 } == true }

    private func act(_ hand: StoryRunHand) {
        guard let kit, let d = director else { return }
        let die = kit.dice.player
        switch hand {
        case .cast: hasThrown = true; d.throwByButton()
        case .grab:
            let at = die.onScreen
            held = (at.x, at.y)
            die.grab(); d.held(true)
        case .drag:
            drags += 1
            die.carry(to: held.x + Double(drags) * 5, held.y - Double(drags) * 16)
        case .reroll: d.rerollTapped()
        case .keep: d.keepClue()
        case .less: d.nudgeHandle(1, by: -1)
        case .kick: break
        }
    }
}

/// 掷骰的一格，铺满全屏。layers 是一到四层怎么画：画廊里全是正式的；没有显卡的画图程序换掉画像素的那几层。
struct StoryRunDuelView: View {
    typealias Layers = @MainActor (StoryRunDuelRun, SRRunKit, SRDuelDirector, Binding<Bool>) -> AnyView
    let cell: StoryRunDuelCell, context: PartContext
    var layers: Layers?
    @Environment(\.storyRunHalt) private var given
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
            do { run = try await StoryRunDuelRun(cell, context, given ?? StoryRunHalt()) } catch { trouble = "没走到这一步：\(error)" }
        }
    }

    /// 和 `SRRunScene` 里的摆法一样。那边是私有的，改了要跟着改。
    static let real: Layers = { run, kit, director, isHolding in
        let look = DGLook(run.context.look), palette = DGPalette(rawValue: run.context.palette.rawValue)!
        return AnyView(SRDuelStage(director: director, isHolding: isHolding) { scene in
            SRWinGround(stage: kit.win, look: look, palette: palette, scene: scene)
        } win: { scene in
            SRWinLayer(stage: kit.win).id(scene.camera.height).winLens(kit.win)
        } pet: { _ in
            StoryRunDuelPet(kit: kit)
        } die: { scene in
            ZStack {
                SRDieLayer(stage: kit.dice, enabled: director.canTouchDie, onHold: { director.held($0) }, onToss: { director.tossed() }, onMiss: { director.tap() })
                SRWinFront(stage: kit.win).id(scene.camera.height)
            }
            .winLens(kit.win)
            SRWinWordView(model: kit.verdict.word, look: look, palette: palette, width: scene.camera.width)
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
        ZStack(alignment: .topLeading) {
            SRPetView(controller: pet, top: 112)
                .scaleEffect(x: turned ? -1 : 1, y: 1, anchor: UnitPoint(x: pet.camera.project(pet.spot).x / max(1, pet.camera.width), y: 0.5))
                .winPetLight(win)
            SRPetDyeLayer(dice: kit.dice, pet: pet, win: win, tone: win.tone)
        }
        .winLens(win)
    }
}

/// 左上角的返回和题目，摆法和 `SRRunScene` 里那条一样（那边是私有的，改了要跟着改）。
private struct StoryRunDuelBar: View {
    let palette: Palette
    @ObservedObject var director: SRDuelDirector

    var body: some View {
        HStack(spacing: StoryBarLayout.titleGap) {
            Button { director.retreat(to: nil) } label: {
                StoryBackMark(face: StoryBackFace(look: Look(rawValue: director.look.rawValue)!, palette: palette), ink: Color(duel: director.ink.ink)).padding(1).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            Text("最后一件失物").font(.custom("PingFangSC-Semibold", fixedSize: 14.5)).lineLimit(1).duelTitleShadow(director.ink).accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(Color(duel: director.ink.ink))
        .duelTopShade(director.ink, side: StoryBackFace.left - 1)
        // 看得见的返回钮是 42，点得到的是 44，两边各多 1
        .padding(.horizontal, StoryBackFace.left - 1)
        .padding(.top, StoryBackFace.top - 1)
        .opacity(director.isOut ? 0 : 1)
        .allowsHitTesting(!director.isOut)
    }
}

private struct StoryRunDuelBench: View {
    @ObservedObject var run: StoryRunDuelRun
    let screen: CGSize, top: CGFloat, layers: StoryRunDuelView.Layers?
    @State private var isHolding = false
    @State private var word: CGRect?

    var body: some View {
        ZStack(alignment: .topLeading) {
            if run.cell.showsPage { page.groundFold(run.fold, look: DGLook(run.context.look), camera: SRRunScene.camera(screen)).offset(y: -top) }
            if !run.isGone, let kit = run.kit, let director = run.director {
                (layers ?? StoryRunDuelView.real)(run, kit, director, $isHolding)
                StoryRunDuelBar(palette: run.context.palette, director: director)
            }
        }
        .background { StoryRunProbe(halt: run.halt) }
        .task {
            for _ in 0..<50 where run.cell.showsPage && word == nil { try? await Task.sleep(for: .milliseconds(20)) }
            await run.open(screen: screen, origin: origin, isHolding: $isHolding)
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
