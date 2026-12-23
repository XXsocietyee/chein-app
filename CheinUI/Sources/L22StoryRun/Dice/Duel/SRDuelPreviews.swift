#if canImport(UIKit) && DEBUG
import SwiftUI

/// 宠物的替身：一个会走、会跳、会说话的影子。真的那只到了就换掉。
@MainActor private final class SRDuelPetStandIn: ObservableObject, DGPetHandle {
    let pet: DGPet
    @Published private(set) var spot: DGGround
    @Published private(set) var clip = DGPetClip.idle
    @Published private(set) var words: String?
    @Published private(set) var lift = 0.0
    var camera: DGCamera
    private var goal: DGGround, speed = 5.0, mover: Task<Void, Never>?, hush: Task<Void, Never>?, back: Task<Void, Never>?

    init(pet: DGPet, camera: DGCamera) { self.pet = pet; self.camera = camera; spot = SRDuelLayout.home(camera); goal = spot }

    var headOnScreen: (x: Double, y: Double) { let p = camera.project(spot, height: 11); return (p.x, p.y) }
    func play(_ clip: DGPetClip, duration: Double?) {
        self.clip = clip
        back?.cancel()
        guard let duration else { return }
        back = Task { [weak self] in try? await Task.sleep(for: .seconds(duration)); if !Task.isCancelled { self?.clip = .idle } }
    }
    func hold(_ clip: DGPetClip, frame: Int) { back?.cancel(); self.clip = clip }
    func walk(to spot: DGGround, speed: Double) {
        goal = spot; self.speed = speed
        guard mover == nil else { return }
        mover = Task { [weak self] in
            while let self, !Task.isCancelled, hypot(self.goal.distance - self.spot.distance, self.goal.x - self.spot.x) > 0.05 {
                let k = min(1, 0.016 * self.speed)
                self.spot.distance += (self.goal.distance - self.spot.distance) * k
                self.spot.x += (self.goal.x - self.spot.x) * k
                try? await Task.sleep(for: .milliseconds(16))
            }
            self?.mover = nil
        }
    }
    func hop(_ height: Double) {
        lift = 1.5
        Task { [weak self] in try? await Task.sleep(for: .milliseconds(180)); self?.lift = 0 }
    }
    func squash(_ amount: Double) {}
    func lean(_ amount: Double) {}
    func say(_ text: String?, duration: Double?) {
        words = text
        hush?.cancel()
        guard text != nil, let duration else { return }
        hush = Task { [weak self] in try? await Task.sleep(for: .seconds(duration)); if !Task.isCancelled { self?.words = nil } }
    }
}

private struct SRDuelPetShadow: View {
    @ObservedObject var pet: SRDuelPetStandIn
    let camera: DGCamera
    var body: some View {
        let p = camera.project(pet.spot), w = 7 * p.scale, h = 10 * p.scale
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: w * 0.45).fill(.orange.opacity(0.85))
                .overlay { Text("\(pet.pet.name)\n\(pet.clip.rawValue)").font(.system(size: 11, weight: .bold)).multilineTextAlignment(.center).foregroundStyle(.black) }
                .frame(width: w, height: h)
                .offset(x: p.x - w / 2, y: p.y - h - pet.lift * p.scale)
                .animation(.spring(duration: 0.25), value: pet.lift)
            if let words = pet.words {
                Text(words).font(.callout.weight(.medium)).foregroundStyle(.black).padding(.horizontal, 18).padding(.vertical, 13)
                    .background(.white, in: RoundedRectangle(cornerRadius: 22))
                    .frame(maxWidth: 270)
                    .position(x: min(camera.width - 150, max(150, p.x + 18)), y: max(112, p.y - h - 40))
            }
        }
        .onChange(of: camera, initial: true) { _, now in pet.camera = now }
    }
}

/// 输赢的替身：按 SRWinPlan 的时间把格子点亮。
@MainActor private final class SRDuelVerdictStandIn: ObservableObject, SRDuelVerdict {
    @Published private(set) var cells: [SRWinCell] = []
    @Published private(set) var lit = 0.0
    @Published private(set) var isGold = false
    weak var stage: SRDieStage?
    private var quick = false

    func play(_ input: SRDuelVerdictInput) async {
        guard let stage, let rival = stage.rival else { return }
        let r = input.receipt, tier = SRWinTier.of(receipt: r, need: input.need)
        let plan = SRWinPlan.make(tier: tier, kind: input.kind, total: r.total, need: input.need, elapsed: input.elapsed, canReroll: r.canReroll, reduced: input.reduced, leaped: input.leaped)
        cells = SRWinPath.make(from: stage.player.onScreen, to: rival.onScreen, need: input.need, camera: stage.camera, petX: 100)
        isGold = r.lucky || r.critical
        quick = false
        var t = 0.0, shown = false
        while t < plan.duration, !Task.isCancelled {
            lit = plan.lit(at: t)
            if !shown, t >= plan.release {
                shown = true
                stage.player.light(r.lucky ? .lucky : r.critical ? .critical : r.passed ? .passed : .failed)
                if r.passed { rival.dim() }
            }
            try? await Task.sleep(for: .milliseconds(16))
            t += quick ? 0.12 : 0.016
        }
        lit = plan.lit(at: plan.duration)
    }
    func hurry() { quick = true }
    func leave() { cells = []; lit = 0 }
}

private struct SRDuelVerdictCells: View {
    @ObservedObject var verdict: SRDuelVerdictStandIn
    var body: some View {
        Canvas { c, _ in
            for (i, cell) in verdict.cells.enumerated() {
                let on = min(1, max(0, verdict.lit - Double(i)))
                c.fill(Path(ellipseIn: CGRect(x: cell.x - 4, y: cell.y - 2.5, width: 8, height: 5)), with: .color((verdict.isGold ? Color.yellow : .green).opacity(0.18 + 0.8 * on)))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 预览的一场。scene 决定停在哪一步；live 是从头自己玩，右上角可以点断网。
private struct SRDuelBench: View {
    enum Scene { case live, waiting, rolling, sum, asking, clue, tuck, share, deal, resumeAsk }
    let look: DGLook, palette: DGPalette, kind: DGRollKind, scene: Scene
    var pet = DGPet.peng, luck = 3, faces: [Int] = [], reduced = false, trouble = SRDuelFakeServer.Trouble.none
    @State private var kit: Kit?
    @State private var isHolding = false
    @State private var shake = 0
    @State private var isRolling = false

    @MainActor final class Kit {
        let stage: SRDieStage, pet: SRDuelPetStandIn, verdict = SRDuelVerdictStandIn(), server: SRDuelFakeServer, director: SRDuelDirector
        init(_ b: SRDuelBench, _ size: CGSize) {
            let camera = DGCamera(width: size.width, height: size.height), need = b.kind == .first ? 11 : b.kind == .mid ? 16 : 22
            let stats = DGStats(hp: 4, stamina: 6, luck: b.luck)
            var gifts = b.kind == .first ? [] : (0..<4).map { DGBonus(id: $0, kind: .hp, value: 1, spoken: "一颗心，加 1") }
            if b.kind != .first { gifts.append(DGBonus(id: 9, kind: .deed, value: 1, spoken: "一起做成的事，加 1")) }
            if b.kind == .mid { gifts.append(DGBonus(id: 10, kind: .clue, value: 2, spoken: "开局赢来的线索，加 2")) }
            if b.kind == .end { gifts.append(DGBonus(id: 11, kind: .side, value: 2, spoken: "支线，加 2")) }
            let plus = gifts.reduce(0) { $0 + $1.value }
            let input = SRDuelInput(pet: b.pet, kind: b.kind, need: need, bonuses: gifts, stats: stats, clue: b.kind == .end ? "" : "最里头那一件，没有挂签。",
                                    lines: .make(kind: b.kind, pet: b.pet, need: need), reduced: b.reduced)
            let known = b.scene == .resumeAsk ? DGReceipt(natural: 6, total: 6 + plus, passed: false, lucky: false, critical: false, rerolled: false, after: stats, canReroll: true, settled: false) : nil
            stage = SRDieStage(look: b.look, palette: b.palette, camera: camera, luck: b.kind == .first ? 0 : b.luck, rival: need)
            pet = SRDuelPetStandIn(pet: b.pet, camera: camera)
            server = SRDuelFakeServer(kind: b.kind, need: need, bonus: plus, stats: stats, faces: b.faces, saved: known)
            server.trouble = b.trouble
            verdict.stage = stage
            director = SRDuelDirector(input: input, look: b.look, palette: b.palette, camera: camera, server: server, die: stage.player, rival: stage.rival, pet: pet, verdict: verdict, feel: nil,
                                      origin: b.kind == .first ? nil : (x: size.width * 0.6, y: size.height * 0.45, width: 34), known: known)
            director.drive(stage)
        }
    }

    var body: some View {
        GeometryReader { g in
            let edge = g.safeAreaInsets, size = CGSize(width: g.size.width, height: g.size.height + edge.top + edge.bottom), tone = SRGroundTone.make(look: look, palette: palette)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center).ignoresSafeArea()
                if let kit {
                    Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n", count: 9)).font(.title3).padding(24)
                        .foregroundStyle(SRGroundRGB(hex: tone.ink).color)
                        .duelPage(isRolling: isRolling, look: look, camera: kit.director.camera)
                        .offset(y: -edge.top)
                    if isRolling { duel(kit) }
                    if scene == .live { tools(kit) }
                }
            }
            .task {
                guard kit == nil, size.width > 0 else { return }
                let made = Kit(self, size)
                kit = made
                made.director.onFinish = { _ in isRolling = false }
                try? await Task.sleep(for: .milliseconds(400))
                isRolling = true
                await drive(made.director)
            }
        }
    }

    private func duel(_ kit: Kit) -> some View {
        SRDuelStage(director: kit.director, isHolding: $isHolding, shake: shake, picture: { _ in nil }) { scene in
            SRGroundView(look: look, palette: palette, camera: scene.camera, scroll: SRGroundScroll(), light: scene.light)
        } win: { _ in
            SRDuelVerdictCells(verdict: kit.verdict)
        } pet: { scene in
            SRDuelPetShadow(pet: kit.pet, camera: scene.camera)
        } die: { _ in
            SRDieLayer(stage: kit.stage, enabled: kit.director.canTouchDie, onHold: { kit.director.held($0) }, onToss: { kit.director.tossed() })
        }
    }

    private func tools(_ kit: Kit) -> some View {
        HStack {
            Spacer()
            Menu("下一次") {
                ForEach(SRDuelFakeServer.Trouble.allCases, id: \.self) { t in Button(t.rawValue) { kit.server.trouble = t } }
                Button("摇一摇") { shake += 1 }
            }
            .padding(12)
        }
    }

    /// 替预览按到想看的那一步。
    private func drive(_ d: SRDuelDirector) async {
        guard scene != .live, scene != .waiting, scene != .resumeAsk else { return }
        for _ in 0..<200 {
            try? await Task.sleep(for: .milliseconds(100))
            if Task.isCancelled { return }
            if d.phase == .waiting { d.throwByButton() }
            switch scene {
            case .deal: if d.paper?.isMine == true { d.keepClue() } else if d.deal?.isReady == true { return }
            default: if [.asking, .dealing, .done].contains(d.phase) { return }
            }
        }
    }
}

#Preview("星尘-默认-开局自己玩") { SRDuelBench(look: .stardust, palette: .standard, kind: .first, scene: .live) }
#Preview("星尘-红-路上自己玩") { SRDuelBench(look: .stardust, palette: .red, kind: .mid, scene: .live) }
#Preview("纸本-白-结尾自己玩") { SRDuelBench(look: .paper, palette: .white, kind: .end, scene: .live, luck: 5) }
#Preview("星尘-默认-等你扔") { SRDuelBench(look: .stardust, palette: .standard, kind: .first, scene: .waiting) }
#Preview("纸本-红-等你扔") { SRDuelBench(look: .paper, palette: .red, kind: .mid, scene: .waiting, pet: .douya) }
#Preview("末世-蓝-等你扔") { SRDuelBench(look: .survival, palette: .blue, kind: .end, scene: .waiting, pet: .gudu) }
#Preview("城市-默认-等你扔") { SRDuelBench(look: .cyber, palette: .standard, kind: .mid, scene: .waiting, pet: .mashu) }
#Preview("末世-默认-等服务器") { SRDuelBench(look: .survival, palette: .standard, kind: .mid, scene: .rolling, faces: [12], trouble: .slow) }
#Preview("城市-红-断网") { SRDuelBench(look: .cyber, palette: .red, kind: .mid, scene: .rolling, faces: [12], trouble: .offline) }
#Preview("星尘-蓝-掷了没回来") { SRDuelBench(look: .stardust, palette: .blue, kind: .mid, scene: .rolling, faces: [12], trouble: .lostReply) }
#Preview("星尘-黄-加成飞进去") { SRDuelBench(look: .stardust, palette: .yellow, kind: .mid, scene: .sum, faces: [11]) }
#Preview("纸本-默认-加成飞进去") { SRDuelBench(look: .paper, palette: .standard, kind: .mid, scene: .sum, faces: [11]) }
#Preview("末世-黄-加成飞进去") { SRDuelBench(look: .survival, palette: .yellow, kind: .mid, scene: .sum, faces: [11]) }
#Preview("城市-蓝-加成飞进去") { SRDuelBench(look: .cyber, palette: .blue, kind: .mid, scene: .sum, faces: [11]) }
#Preview("纸本-黄-掷出二十") { SRDuelBench(look: .paper, palette: .yellow, kind: .end, scene: .sum, faces: [20]) }
#Preview("星尘-白-落在幸运面") { SRDuelBench(look: .stardust, palette: .white, kind: .end, scene: .sum, luck: 5, faces: [2]) }
#Preview("星尘-默认-问要不要重掷") { SRDuelBench(look: .stardust, palette: .standard, kind: .mid, scene: .asking, luck: 1, faces: [4]) }
#Preview("纸本-蓝-问要不要重掷") { SRDuelBench(look: .paper, palette: .blue, kind: .mid, scene: .asking, luck: 2, faces: [4]) }
#Preview("末世-白-问要不要重掷") { SRDuelBench(look: .survival, palette: .white, kind: .end, scene: .asking, pet: .mian, luck: 4, faces: [6]) }
#Preview("城市-白-问要不要重掷") { SRDuelBench(look: .cyber, palette: .white, kind: .end, scene: .asking, luck: 5, faces: [7]) }
#Preview("城市-黄-接着上次问") { SRDuelBench(look: .cyber, palette: .yellow, kind: .mid, scene: .resumeAsk, luck: 3) }
#Preview("星尘-默认-推来纸条") { SRDuelBench(look: .stardust, palette: .standard, kind: .first, scene: .clue, faces: [15]) }
#Preview("末世-红-推来纸条") { SRDuelBench(look: .survival, palette: .red, kind: .first, scene: .clue, pet: .mashu, faces: [12]) }
#Preview("纸本-白-收着纸条") { SRDuelBench(look: .paper, palette: .white, kind: .first, scene: .tuck, faces: [8]) }
#Preview("城市-默认-分你几点") { SRDuelBench(look: .cyber, palette: .standard, kind: .first, scene: .share, faces: [2]) }
#Preview("星尘-默认-分点") { SRDuelBench(look: .stardust, palette: .standard, kind: .first, scene: .deal, faces: [15]) }
#Preview("纸本-黄-分点二十") { SRDuelBench(look: .paper, palette: .yellow, kind: .first, scene: .deal, faces: [20]) }
#Preview("末世-蓝-分点六") { SRDuelBench(look: .survival, palette: .blue, kind: .first, scene: .deal, faces: [6]) }
#Preview("城市-红-分点") { SRDuelBench(look: .cyber, palette: .red, kind: .first, scene: .deal, faces: [14]) }
#Preview("星尘-默认-减弱动态") { SRDuelBench(look: .stardust, palette: .standard, kind: .mid, scene: .asking, faces: [4], reduced: true) }
#Preview("纸本-红-减弱动态分点") { SRDuelBench(look: .paper, palette: .red, kind: .first, scene: .deal, faces: [15], reduced: true) }
#endif
