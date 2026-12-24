#if canImport(UIKit)
import SRStory
import SwiftUI
import UIKit

/// 问服务器的两件事。认得重复，断网先看现在是几。
@MainActor protocol SRHealServer: AnyObject {
    func heal(what: String, seq: Int) async throws
    func stats() async throws -> DGStats
}

/// 这一场：球、一格格、宠物、和服务器的来回。外面只要建一个，放进 SRHealView，完了叫 onClose。
@MainActor final class SRHealGame: ObservableObject {
    struct Slot { var stat: DGStat, full: Bool, landedAt: Double? = nil }
    struct Mark { var filled = 0.0, shaken = 0.0, age = 0.0, fullAt: Double? = nil, fly = 0.0, landed = false, slot = 0 }
    struct Ring { var x: Double, y: Double, age: Double, force: Double }

    @Published private(set) var frame = 0
    @Published private(set) var needsRetry = false
    private(set) var world: SRHealWorld, slots: [Slot] = [], marks: [Mark], rings: [Ring] = [], trail: [(x: Double, y: Double, id: Int)] = []
    /// 手带着整页走多远；撞上时整页轻轻一抖。
    private(set) var shift = CGSize.zero
    private(set) var squash = 0.0, squashAngle = 0.0, time = 0.0
    var reduced = false
    /// HP 叫什么。
    var hpName = StoryHPName.plain
    var onClose: () -> Void = {}
    weak var pet: DGPetHandle?
    weak var feel: DGFeelSink?
    weak var server: SRHealServer?

    private var session: SRHealSession, link: CADisplayLink?, last = 0.0, id = 0, work: Task<Void, Never>?, ending: Task<Void, Never>?
    private var hand: (start: CGPoint, last: CGPoint, moved: Double)?, handDelta = CGSize.zero, handPull = CGSize.zero, poke: CGPoint?, shove: (x: Double, y: Double)?, joltAt = -1.0
    private var told = 0, touched = false, sensed = false, isAccepted = false, isShown = false, hasClosed = false, nudge = DGNudge()
    private let motion = SRHealMotion(), stats: [DGStat]

    /// before 是归零那一刻三项各几；limit 是最多几格。
    init(stats: [DGStat], before: DGStats, limit: (hp: Int, stamina: Int), config: SRHealConfig, healsHp: Int, healsStamina: Int, seed: UInt64 = .random(in: 1 ... .max)) {
        self.stats = stats
        world = SRHealWorld(config: config, seed: seed)
        marks = config.stats.map { _ in Mark() }
        session = SRHealSession(stats: stats, healsHp: healsHp, healsStamina: healsStamina)
        for stat in [DGStat.hp, .stamina] where stats.contains(stat) {
            let (now, most) = stat == .hp ? (before.hp, limit.hp) : (before.stamina, limit.stamina)
            slots += (0..<max(most, now + config.stats.filter { $0 == stat }.count)).map { Slot(stat: stat, full: $0 < now) }
        }
    }

    // MARK: 进来和离开

    func start() {
        guard link == nil else { return }
        motion.start(); last = 0
        let l = CADisplayLink(target: SRHealTick(self), selector: #selector(SRHealTick.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
        if !isShown { isShown = true; pet?.play(.talk, duration: 1.7) }
    }
    /// 切到后台、离开这一页：球停住，回来接着打。
    func pause() { link?.invalidate(); link = nil; motion.stop(); hand = nil }
    func stop() { pause(); work?.cancel(); ending?.cancel() }

    // MARK: 手

    func touch(_ at: CGPoint, start: CGPoint) {
        if hand == nil { hand = (start, start, 0) }
        guard let h = hand else { return }
        handDelta.width += at.x - h.last.x; handDelta.height += at.y - h.last.y
        hand = (h.start, at, max(h.moved, hypot(at.x - h.start.x, at.y - h.start.y)))
        handPull = CGSize(width: min(30, max(-30, (at.x - h.start.x) * 0.34)), height: min(30, max(-30, (at.y - h.start.y) * 0.34)))
        if hand!.moved > 14, !touched { touched = true; pet?.say(nil, duration: nil) }
    }
    func release() {
        if needsRetry { retry() } else if let h = hand, h.moved < 9 { poke = h.start; touched = true; feel?.buzz(.healTap) }
        hand = nil   // 带着页面走的那一截自己慢慢退回去
    }
    /// 旁白用：往哪边推一把。
    func push(x: Double, y: Double) { shove = (x, y); touched = true }
    func help() { handle(world.help()) }
    /// 读屏：要撞满哪几样。
    var goal: String {
        let hp = stats.contains(.hp), sta = stats.contains(.stamina)
        return StoryHPName.line(hp && sta ? "把{hp}和体力撞满" : hp ? "把{hp}撞满" : "把体力撞满", hpName)
    }
    var spoken: String { world.finished ? "撞满了" : "还差 \(world.hitsLeft) 下" }

    // MARK: 一帧

    fileprivate func tick(_ now: Double) {
        let dt = last == 0 ? 1 / 60.0 : min(0.05, max(0.001, now - last))
        last = now; time += dt
        let input: SRHealInput
        if let p = poke { input = .poke(x: p.x, y: p.y); poke = nil }
        else if let s = shove { input = .shove(x: s.x, y: s.y); shove = nil }
        else if hand != nil { input = .finger(dx: handDelta.width, dy: handDelta.height) }
        else { input = motion.input ?? .none }
        handDelta = .zero
        if case .tilt(_, _, let s) = input, hypot(s.x, s.y) > 1.5 { sensed = true; if hypot(s.x, s.y) > 9 { touched = true } }
        handle(world.step(dt, input: input))

        for i in marks.indices {
            marks[i].age += dt
            marks[i].filled += (Double(world.targets[i].hits) / Double(world.config.hits) - marks[i].filled) * (1 - exp(-dt * 10)); marks[i].shaken *= exp(-dt * 5)
            guard let at = marks[i].fullAt, time > at, !marks[i].landed else { continue }
            marks[i].fly = reduced ? 1 : min(1, marks[i].fly + dt / 0.46)
            if marks[i].fly >= 1 { land(i) }
        }
        for i in rings.indices { rings[i].age += dt / 0.36 }
        rings.removeAll { $0.age >= 1 }
        squash *= exp(-dt * 11)
        if hand == nil { let left = CGFloat(exp(-dt * 14)); handPull.width *= left; handPull.height *= left }
        if !reduced {
            let k = 1 - exp(-dt * 26), shake = SRHealBeat.jolt(time - joltAt)
            shift.width += (handPull.width - shift.width) * k; shift.height += (handPull.height - shift.height) * k
            joltShift = CGSize(width: shake * 5, height: shake * 3)
            trail.append((world.ball.x, world.ball.y, id % 997)); id += 1
            if trail.count > 16 { trail.removeFirst() }
        } else { shift = .zero; joltShift = .zero; trail = [] }
        talk()
        if time > 1, nudge.tick(now: time, busy: touched || world.finished) { hop(1) }   // 没人动，它自己蹦一下招呼
        frame &+= 1
    }
    private(set) var joltShift = CGSize.zero
    /// 自己蹦一下，手上没有感觉：网页里它跳是不震的。
    private func hop(_ height: Double) { if let own = pet as? SRPetController { own.bounce(height) } else { pet?.hop(height) } }

    private func talk() {
        if told == 0, time > 0.5 { told = 1; let line = Self.line(stats, done: false, hp: hpName); pet?.say(line, duration: SRHealBeat.talk(line)) }
        // 一直没人动：再说一句最省事的玩法。
        if told == 1, time > SRHealBeat.hintAt, !touched, !sensed, !world.finished { told = 2; let line = "按住屏幕，来回晃！"; pet?.play(.talk, duration: 1.2); pet?.say(line, duration: SRHealBeat.talk(line)) }
    }
    static func line(_ stats: [DGStat], done: Bool, hp: String) -> String {
        let both = stats.contains(.hp) && stats.contains(.stamina)
        if done { return stats.contains(.hp) ? "活过来了！" : "有劲了，走！" }
        return StoryHPName.line(both ? "没{hp}了，也走不动了。摇一摇，撞回来！" : stats.contains(.hp) ? "没{hp}了。摇一摇，撞回来！" : "走不动了。摇一摇，撞回来！", hp)
    }

    private func handle(_ events: [SRHealEvent]) {
        for e in events {
            switch e {
            case .wall(let v): bump(v); if v > SRHealBeat.wallFelt { feel?.buzz(.healWall) }
            case .hit(let i, let v):
                marks[i].shaken = 1; bump(v); joltAt = time
                // 撞满的那一下是另一种震法，不叠着震。
                if !events.contains(.filled(i)) { feel?.buzz(.healHit) }
            case .filled(let i):
                marks[i].fullAt = time + 0.26
                marks[i].slot = nextSlot(world.targets[i].stat)
                feel?.buzz(.healFull)
            case .kick:
                feel?.buzz(.healKick); pet?.play(.poke, duration: 0.7); hop(0.6); bump(700 / SRHealWorld.fastest)
            case .done: run(session.submit())   // 先交上去，等飞完的时候多半已经回来了
            }
        }
    }
    private var claimed: Set<Int> = []
    private func nextSlot(_ stat: DGStat) -> Int {
        let i = slots.indices.first { slots[$0].stat == stat && !slots[$0].full && !claimed.contains($0) } ?? slots.count - 1
        claimed.insert(i); return i
    }
    private func bump(_ v: Double) {
        squash = min(0.42, v * SRHealWorld.fastest / 2600); squashAngle = world.contact.angle
        if v > SRHealBeat.ringSeen, !reduced { rings.append(Ring(x: world.contact.x, y: world.contact.y, age: 0, force: v)) }
    }
    private func land(_ i: Int) {
        marks[i].landed = true
        if slots.indices.contains(marks[i].slot) { slots[marks[i].slot].full = true; slots[marks[i].slot].landedAt = reduced ? nil : time }
        feel?.buzz(.healLand)
        guard marks.allSatisfy(\.landed) else { return }
        pet?.play(.cheer, duration: 1.8); let line = Self.line(stats, done: true, hp: hpName); pet?.say(line, duration: SRHealBeat.talk(line))
        UIAccessibility.post(notification: .announcement, argument: "撞满了")
        ending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(self?.reduced == true ? 0.7 : 1.5))
            guard let self, !Task.isCancelled else { return }
            self.isCelebrated = true; self.closeIfReady()
        }
    }

    // MARK: 服务器

    private var isCelebrated = false
    func retry() { needsRetry = false; pet?.say(nil, duration: nil); run(session.submit()) }
    private func run(_ effects: [SRHealSession.Effect]) {
        for e in effects {
            switch e {
            case .submit(let what, let seq):
                work?.cancel()
                work = Task { [weak self] in
                    guard let server = self?.server else { return }
                    do { try await server.heal(what: what, seq: seq); if !Task.isCancelled { self?.after { $0.accepted() } } } catch { if !Task.isCancelled { self?.after { $0.failed() } } }
                }
            case .refetchState:
                work = Task { [weak self] in
                    guard let self, let server = self.server else { return }
                    guard let now = try? await server.stats() else { if !Task.isCancelled { self.after { $0.failed() } }; return }
                    if !Task.isCancelled { self.after { $0.stateFetched(stillZero: self.stats.contains(.hp) && now.hp <= 0 || self.stats.contains(.stamina) && now.stamina <= 0) } }
                }
            case .close: isAccepted = true; closeIfReady()
            }
        }
    }
    private func after(_ change: (inout SRHealSession) -> [SRHealSession.Effect]) {
        run(change(&session))
        if session.phase == .retry, !needsRetry { needsRetry = true; pet?.play(.sad, duration: nil); pet?.say("没送到。点一下，再试一次。", duration: nil) }
    }
    private func closeIfReady() { if isAccepted, isCelebrated, !hasClosed { hasClosed = true; pause(); onClose() } }
}
private final class SRHealTick: NSObject {
    weak var game: SRHealGame?
    init(_ game: SRHealGame) { self.game = game }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let game { game.tick(link.timestamp) } else { link.invalidate() } }
}

/// 铺满全屏。字先由故事页淡下去；底色还是那一页的。
struct SRHealView<Pet: View>: View {
    @ObservedObject var game: SRHealGame
    var look: DGLook, ink: Color
    /// 这一路答错过几次、一次就对的占几成：咬掉的缺口和外面那一圈。
    var misses = 0, clean = 0.0
    /// 末世有几种配色天顶偏亮，要压暗一点；不给就不压。
    var palette = DGPalette.standard
    @ViewBuilder var pet: Pet
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Canvas { c, size in _ = game.frame; draw(c, size) }.accessibilityHidden(true)
            pet
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { game.touch($0.location, start: $0.startLocation) }.onEnded { _ in game.release() })
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: game.goal))
                .accessibilityValue(game.needsRetry ? "没送到" : game.spoken)
                .accessibilityAction { game.needsRetry ? game.retry() : game.help() }
                .accessibilityAction(named: "帮我") { game.help() }
                .accessibilityAction(named: "往左") { game.push(x: -1, y: 0) }
                .accessibilityAction(named: "往右") { game.push(x: 1, y: 0) }
                .accessibilityAction(named: "往上") { game.push(x: 0, y: -1.3) }
                .accessibilityAction(named: "往下") { game.push(x: 0, y: 1) }
        }
        .offset(x: game.shift.width + game.joltShift.width, y: game.shift.height + game.joltShift.height)
        // 垫在最底下，不跟着手歪。
        .background(alignment: .top) { shade }
        .onAppear { game.start() }
        .onDisappear { game.stop() }
        .onChange(of: phase) { _, now in now == .active ? game.start() : game.pause() }
        .onChange(of: reduced, initial: true) { _, on in game.reduced = on }
    }

    @ViewBuilder private var shade: some View {
        let dark = SRHealShade.high(look: look, palette: palette)
        if dark > 0 {
            let night = Color(.sRGB, red: 8 / 255, green: 14 / 255, blue: 24 / 255)
            LinearGradient(stops: [.init(color: night.opacity(dark), location: 0), .init(color: night.opacity(dark), location: SRHealShade.solid / SRHealShade.height), .init(color: night.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(maxWidth: .infinity).frame(height: CGFloat(SRHealShade.height))
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    /// 顶上那一排第几个在哪、多大。多了就小一点，不出屏。
    static func slot(_ i: Int, of count: Int, width: Double) -> (x: Double, y: Double, size: Double) {
        let size = min(count > 5 ? 20 : 24, (width - 48) / (Double(max(1, count)) * 1.3)), gap = size * (count > 5 ? 0.3 : 0.375), all = Double(count) * size + Double(count - 1) * gap
        return ((width - all) / 2 + size / 2 + Double(i) * (size + gap), 140, size)
    }

    private func draw(_ c: GraphicsContext, _ size: CGSize) {
        let paint = SRHealPaint(look: look, ink: ink), w = game.world, width = Double(size.width)
        for (i, s) in game.slots.enumerated() {
            let at = Self.slot(i, of: game.slots.count, width: width)
            var g = c; g.translateBy(x: at.x, y: at.y)
            paint.icon(g, s.stat, scale: at.size / 24 * (s.landedAt.map { SRHealBeat.pop(game.time - $0) } ?? 1), full: s.full)
        }
        for (i, m) in game.marks.enumerated() where !m.landed {
            let t = w.targets[i], e = 1 - pow(1 - min(1, max(0, (game.time - 0.26 - Double(i) * 0.16) / 0.42)), 3)
            guard e > 0 || game.reduced else { continue }
            var g = c; g.opacity = game.reduced ? 1 : e
            let u = m.fly * m.fly * (3 - 2 * m.fly), to = Self.slot(m.slot, of: game.slots.count, width: width)
            g.translateBy(x: t.x + (to.x - t.x) * u, y: t.y + (to.y - t.y) * u)
            let k = (1 + m.shaken * 0.12) * (game.reduced ? 1 : 0.6 + 0.4 * e), z = w.size + (to.size / 24 - w.size) * u
            g.scaleBy(x: k, y: k)
            if m.fly > 0.25 { paint.icon(g, t.stat, scale: z, full: true) } else { paint.fill(g, t.stat, scale: z, filled: m.filled, shaken: game.reduced ? 0 : m.shaken, t: m.age) }
        }
        paint.trail(c, game.trail)
        for r in game.rings {
            var g = c; g.opacity = (1 - r.age) * 0.7 * min(1, 0.4 + r.force)
            let R = 8 + (22 + 46 * r.force) * (1 - pow(1 - r.age, 3))
            g.stroke(Path(ellipseIn: CGRect(x: r.x - R, y: r.y - R, width: R * 2, height: R * 2)), with: .color(ink), lineWidth: 2.4 * (1 - r.age))
        }
        let b = w.ball, speed = hypot(b.velocityX, b.velocityY), long = min(0.22, speed / 6500)
        var g = c; g.translateBy(x: b.x, y: b.y)
        let (angle, sx, sy) = game.squash > 0.02 ? (game.squashAngle, 1 - game.squash, 1 + game.squash * 0.7) : (atan2(b.velocityY, b.velocityX), 1 + long, 1 - long * 0.7)
        if !game.reduced, game.squash > 0.02 || long > 0.03 { g.rotate(by: .radians(angle)); g.scaleBy(x: sx, y: sy); g.rotate(by: .radians(-angle)) }
        g.rotate(by: .radians(b.turn))
        let r = SRHealWorld.ballRadius
        g.drawLayer { l in
            paint.ball(l, radius: r)
            guard misses > 0 else { return }
            l.blendMode = .destinationOut
            for i in 0..<min(9, misses) { let a = Double(i) * 2.4 - 0.7; l.fill(Path(ellipseIn: CGRect(x: cos(a) * r * 1.02 - r * 0.3, y: sin(a) * r * 1.02 - r * 0.3, width: r * 0.6, height: r * 0.6)), with: .color(.black)) }
        }
        if clean > 0 {
            let style = look == .stardust ? StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [0.1, r * 0.16]) : StrokeStyle(lineWidth: 1.2, lineCap: look == .paper ? .butt : .round)
            g.stroke(Path { $0.addArc(center: .zero, radius: r * 1.4, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(1, clean)), clockwise: false) }, with: .color(ink), style: style)
        }
    }
}

extension SRPetController {
    /// 站到右下角球会滚过去的地方。往里让 10 点：张开手说话时比站着宽，不让屏幕边切掉手。
    func stand(in world: SRHealWorld) {
        player.cuts = true
        let y = world.config.height - 30.7, d = camera.distance(atScreenY: y) + camera.push, k = camera.scale(at: d)
        tall = 110 / k
        put(at: DGGround(distance: d, x: (world.pet.x - 10 - camera.width / 2) / k + camera.pan))
    }
}

#if DEBUG
@MainActor private final class SRHealFake: SRHealServer {
    var fails = 0
    func heal(what: String, seq: Int) async throws { try await Task.sleep(for: .seconds(0.4)); if fails > 0 { fails -= 1; throw URLError(.notConnectedToInternet) } }
    func stats() async throws -> DGStats { try await Task.sleep(for: .seconds(0.3)); return DGStats(hp: 0, stamina: 0, luck: 2) }
}
private struct SRHealTry: View {
    let look: DGLook, stats: [DGStat], pet: DGPet, fails: Int
    @State private var server = SRHealFake()
    @State private var game: SRHealGame?
    @State private var body3: SRPetController?
    private var dark: Bool { look != .paper }
    var body: some View {
        GeometryReader { box in
            ZStack {
                (dark ? Color(white: 0.07) : Color(red: 0.93, green: 0.9, blue: 0.82)).ignoresSafeArea()
                if let game, let body3 { SRHealView(game: game, look: look, ink: dark ? .white : Color(white: 0.12), misses: 3, clean: 0.6) { SRPetView(controller: body3) } }
            }
            .onAppear {
                let w = Double(box.size.width), h = Double(box.size.height), g = SRHealGame(stats: stats, before: DGStats(hp: 0, stamina: 0, luck: 2), limit: (5, 10), config: .standard(stats, width: w, height: h), healsHp: 0, healsStamina: 0, seed: 3)
                let p = SRPetController(pet: pet, camera: DGCamera(width: w, height: h)); p.stand(in: g.world)
                server.fails = fails; g.server = server; g.pet = p; g.onClose = { self.game = nil }
                body3 = p; game = g
            }
        }.ignoresSafeArea()
    }
}
#Preview("心 · 星尘") { SRHealTry(look: .stardust, stats: [.hp], pet: .peng, fails: 0) }
#Preview("心 · 纸本") { SRHealTry(look: .paper, stats: [.hp], pet: .douya, fails: 0) }
#Preview("体力 · 末世") { SRHealTry(look: .survival, stats: [.stamina], pet: .gudu, fails: 0) }
#Preview("体力 · 城市") { SRHealTry(look: .cyber, stats: [.stamina], pet: .mashu, fails: 0) }
#Preview("两样都空 · 星尘") { SRHealTry(look: .stardust, stats: [.hp, .stamina], pet: .mian, fails: 0) }
#Preview("断网两次 · 纸本") { SRHealTry(look: .paper, stats: [.hp], pet: .peng, fails: 2) }
#endif
#endif
