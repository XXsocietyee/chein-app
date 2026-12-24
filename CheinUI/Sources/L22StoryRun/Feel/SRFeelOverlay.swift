#if canImport(UIKit)
import SRCore
import SRStory
import SwiftUI
import UIKit

/// 扣一点、加一点、得幸运、掷出 20：外面只叫名字，画什么、什么时候震、顶上那一颗什么时候走都在这里。题不抖，题面不让开。
@MainActor final class SRFeelStage: ObservableObject {
    struct Show: Equatable { var scene: SRFeelScene, start: Double }
    @Published private(set) var shows: [Show] = []
    @Published private(set) var row = SRFeelRow()
    @Published private var clock = SRFeelClock()
    /// 挨了一下：四边红一下。
    fileprivate var hitAt = -10.0
    let look: DGLook
    /// HP 叫什么，作者起过名字的照作者的。
    @Published var hpName = StoryHPName.plain
    var reduced = false { didSet { if reduced != oldValue { row.reduced = reduced; if reduced { shows = [] }; run() } } }
    weak var feel: DGFeelSink?
    private var running: Task<Void, Never>?, isAsking = false
    /// 最后一次听到的 HP。
    private var hp: Int?

    init(look: DGLook, feel: DGFeelSink? = nil) { self.look = look; self.feel = feel }
    func now() -> Double { clock.now(ProcessInfo.processInfo.systemUptime) }

    /// 服务器说现在 HP 是几；不演，只记着。
    func know(hp now: Int) { hp = now }
    /// 各最多几点，照服务器给的。
    func limit(_ caps: [DGStat: Int]) { row.caps = caps }
    func lose(from old: Int, to new: Int) {
        guard new < old, old >= 1 else { return }
        add(SRFeelEvent(stat: .hp, from: old, to: new))
    }
    /// 满了还得：from 和 to 一样，只胀一下。
    func gain(_ stat: DGStat, from old: Int, to new: Int) {
        guard new >= old, new >= 1 else { return }
        add(SRFeelEvent(stat: stat, from: old, to: new))
    }
    /// 二十的那一下震归输赢那边报，这里只画。
    func critical(at point: SRFeelPoint) {
        let scene = SRFeelScene(look: look, center: point, reduced: reduced)
        if scene.duration > 0 { shows.append(Show(scene: scene, start: now())); run() }
    }
    /// 打开了一道题。HP 本来就只剩 1 的，那一颗直接在，一直跳。
    func questionOpened() {
        guard !isAsking else { return }
        isAsking = true
        play(row.open(hp: hp, now: now())); run()
    }
    /// 这道题做完了。
    func questionFinished() { isAsking = false; row.finish(now: now()); run() }
    /// 切到后台就停在那一刻，回来接着演。
    func pause() { clock.stop(ProcessInfo.processInfo.systemUptime); running?.cancel(); running = nil }
    func resume() { guard clock.isStopped else { return }; clock.go(ProcessInfo.processInfo.systemUptime); run() }
    func close() { running?.cancel(); running = nil; shows = []; row.close() }

    private func add(_ event: SRFeelEvent) {
        if event.stat == .hp { hp = event.to }
        if !isAsking { row.finish(now: now()) }   // 不在题里，剩 1 点的也不一直留着
        row.push(event); run()
    }
    private func play(_ cues: [SRFeelRow.Cue]) {
        for cue in cues {
            switch cue {
            case .say(let e): UIAccessibility.post(notification: .announcement, argument: Self.spoken(e, hp: hpName))
            case .loss: if !reduced { hitAt = now() }; feel?.buzz(.heartHit)
            case .crack: feel?.buzz(.heartBreak)
            case .gain: feel?.buzz(.gain)
            case .last: feel?.feel(.lastHeart, strength: 1)
            }
        }
    }
    static func name(_ stat: DGStat, hp: String) -> String { switch stat { case .hp: hp; case .stamina: "体力"; case .luck: "幸运" } }
    static func spoken(_ e: SRFeelEvent, hp: String) -> String {
        let called = Self.name(e.stat, hp: hp)
        return e.isLoss ? StoryHPName.line("{hp}还剩 \(e.to)", called) : "\(called) \(e.to)"
    }

    /// 走到下一件事再醒，没事了就停；画面跟着停表。
    private func run() {
        running?.cancel()
        guard !clock.isStopped else { return }
        running = Task { [weak self] in
            while let self, !Task.isCancelled {
                let now = self.now()
                var row = self.row
                let cues = row.step(now)
                if row != self.row { self.row = row }
                self.play(cues)
                let left = self.shows.filter { now - $0.start < $0.scene.duration }
                if left != self.shows { self.shows = left }
                let due = left.map { $0.start + $0.scene.duration } + [self.row.due(now: now)].compactMap { $0 }
                guard let next = due.min() else { return }
                try? await Task.sleep(for: .seconds(max(0.004, next - now)))
            }
        }
    }
    /// 这一刻要不要一帧帧画。
    fileprivate var isMoving: Bool { !clock.isStopped && (!shows.isEmpty || row.meter != nil && !reduced || now() - hitAt < 0.7) }
}

/// 铺满全屏、不挡手指的一层。什么都没演的时候不重画。
struct SRFeelOverlay: View {
    @ObservedObject var stage: SRFeelStage
    var ink = Color.primary
    /// 题面自己有颜色（圆点选择题）就用题面的。
    var tint: Color?
    /// 正在做题。不在题里时那个位置是标题，那一颗底下垫一块底色，不和标题叠在一起，剩 1 点也不一直留着。
    var hasStrip = true
    /// 停在某一刻，看图用：一件事，从换数那一刻起过了几秒。
    var freeze: (event: SRFeelEvent, time: Double)?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.storySkin) private var skin

    var body: some View {
        GeometryReader { box in
            TimelineView(.animation(minimumInterval: nil, paused: freeze != nil || !stage.isMoving)) { _ in
                let now = stage.now(), k = box.size.width / 390
                ZStack(alignment: .topLeading) {
                    Canvas { c, size in
                        c.scaleBy(x: k, y: k)
                        red(now - stage.hitAt, size, k, c)
                        for show in stage.shows { draw(show.scene.marks(at: now - show.start), &c) }
                    }
                    if let freeze {
                        row(frozen(freeze.event), freeze.time, (0, 1), k)
                    } else if let meter = stage.row.meter { row(meter, now, stage.row.place(now: now), k) }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: reduced, initial: true) { _, on in stage.reduced = on }
        .onChange(of: phase, initial: true) { _, now in if now == .active { stage.resume() } else if now == .background { stage.pause() } }
        .onChange(of: hasStrip, initial: true) { _, on in if on { stage.questionOpened() } else { stage.questionFinished() } }
    }

    private func frozen(_ e: SRFeelEvent) -> SRFeelMeter {
        var m = SRFeelMeter(e.stat, e.from, most: stage.row.caps[e.stat] ?? e.stat.cap, now: 0)
        if e.from != e.to { m.turn(to: e.to, now: 0) }
        return m
    }

    private func row(_ meter: SRFeelMeter, _ now: Double, _ place: (rise: Double, alpha: Double), _ k: CGFloat) -> some View {
        // 题面换了字色：背后是它的反面；没换就是这一套的底色。
        let own = tint.flatMap { $0 == ink ? nil : $0 }, back = own?.feelOpposite ?? (color: skin.ground, isLight: skin.isLight)
        let name = SRFeelStage.name(meter.stat, hp: stage.hpName), at = SRFeelMeterSize.origin(name, most: meter.most)
        return SRFeelMeterView(meter: meter, now: now, name: name, look: stage.look, isLight: back.isLight, ink: own ?? ink, back: back.color, reduced: reduced)
            .background { if !hasStrip { Capsule().fill(skin.ground.opacity(0.94)).padding(.horizontal, -8) } }
            .offset(x: CGFloat(at.x), y: CGFloat(at.y + place.rise))
            .scaleEffect(k, anchor: .topLeading)
            .opacity(place.alpha)
    }

    /// 二十道光，照幸运的颜色。
    private func draw(_ marks: [SRFeelMark], _ c: inout GraphicsContext) {
        let own = tint ?? (stage.look == .cyber ? Color(red: 0.365, green: 1, blue: 0.69) : Color(red: 0.204, green: 0.78, blue: 0.349))
        for m in marks where m.alpha > 0.004 {
            var g = c
            g.opacity = m.alpha
            if m.glow > 0 { g.addFilter(.shadow(color: own, radius: m.glow / 4)) }   // 网页的画布是两倍大，光晕按画布的点算；CSS 的模糊又是这里的两倍
            switch m.shape {
            case .dot(let p, let r): g.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(own))
            case .stroke(let l, let w): g.stroke(Path { $0.addLines(l.map { CGPoint(x: $0.x, y: $0.y) }) }, with: .color(own), style: StrokeStyle(lineWidth: w, lineCap: stage.look == .paper ? .butt : .round, lineJoin: .round))
            }
        }
    }
    /// 四边红一下，0.6 秒退干净。网页是往里晕 90、先占 14 的一圈，越往里越淡，这里照那条曲线取几点。
    private static let glow = Gradient(stops: zip([0.0, 20, 40, 60, 80, 100, 120], [0.528, 0.38, 0.239, 0.13, 0.06, 0.024, 0]).map { .init(color: Color(red: 1, green: 0.176, blue: 0.125).opacity($1), location: $0 / 120) })
    private func red(_ age: Double, _ size: CGSize, _ k: Double, _ c: GraphicsContext) {
        guard age >= 0, age < 0.6 else { return }
        let w = size.width / k, h = size.height / k, reach = 120.0
        var c = c
        c.opacity = 1 - SRFeelEase.out(age / 0.6)
        for (rect, a, b) in [(CGRect(x: 0, y: 0, width: w, height: reach), CGPoint(x: 0, y: 0), CGPoint(x: 0, y: reach)), (CGRect(x: 0, y: h - reach, width: w, height: reach), CGPoint(x: 0, y: h), CGPoint(x: 0, y: h - reach)),
                             (CGRect(x: 0, y: 0, width: reach, height: h), CGPoint(x: 0, y: 0), CGPoint(x: reach, y: 0)), (CGRect(x: w - reach, y: 0, width: reach, height: h), CGPoint(x: w, y: 0), CGPoint(x: w - reach, y: 0))] {
            c.fill(Path(rect), with: .linearGradient(Self.glow, startPoint: a, endPoint: b))
        }
    }
}

extension View {
    /// 题那一块：挨一下抖一抖，8 个点，0.3 秒停。开了掷骰的不抖。
    func feelShake(_ hits: Int) -> some View { modifier(SRFeelShake(hits: hits)) }
}
private struct SRFeelShake: ViewModifier {
    let hits: Int
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.feelIsDice) private var isDice
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: reduced || isDice ? 0 : hits) { view, v in view.offset(x: v * 8, y: -abs(v) * 2.4) } keyframes: { _ in
            // 网页的 ease-out 管的是整段，五步就不一样长：前面快，最后一步慢慢停。
            KeyframeTrack { LinearKeyframe(-1, duration: 0.038); LinearKeyframe(0.85, duration: 0.042); LinearKeyframe(-0.55, duration: 0.048); LinearKeyframe(0.3, duration: 0.057); LinearKeyframe(0, duration: 0.115) }
        }
    }
}

#if DEBUG
/// 每行一套主题，一格一个时刻（换数以后几秒）。
private struct SRFeelSheet: View {
    let event: SRFeelEvent
    var body: some View {
        VStack(spacing: 4) {
            ForEach(DGLook.allCases, id: \.self) { look in
                HStack(spacing: 4) {
                    ForEach([0.0, 0.14, 0.36, 0.7], id: \.self) { t in
                        let skin = StorySkin(Look(rawValue: look.rawValue)!)
                        SRFeelOverlay(stage: SRFeelStage(look: look), ink: skin.ink, freeze: (event, t))
                            .environment(\.storySkin, skin).frame(width: 390, height: 110).background(skin.ground)
                    }
                }
            }
        }
        .scaleEffect(0.25).frame(width: 393, height: 120)
    }
}
private struct SRFeelTry: View {
    let look: DGLook
    @StateObject private var stage: SRFeelStage
    init(_ look: DGLook) { self.look = look; _stage = StateObject(wrappedValue: SRFeelStage(look: look)) }
    var body: some View {
        let skin = StorySkin(Look(rawValue: look.rawValue)!)
        ZStack {
            skin.ground
            VStack(spacing: 24) {
                Button("扣一点") { stage.lose(from: 4, to: 3) }
                Button("只剩 1") { stage.lose(from: 2, to: 1) }
                Button("加回来") { stage.gain(.hp, from: 0, to: 2) }
                Button("得幸运") { stage.gain(.luck, from: 2, to: 3) }
                Button("满了") { stage.gain(.luck, from: 5, to: 5) }
                Button("二十") { stage.critical(at: SRFeelPoint(x: 195, y: 440)) }
                Button("做完这题") { stage.questionFinished() }
            }
            SRFeelOverlay(stage: stage, ink: skin.ink)
        }
        .environment(\.storySkin, skin).ignoresSafeArea()
    }
}
#Preview("扣一点 · 四主题") { SRFeelSheet(event: SRFeelEvent(stat: .hp, from: 4, to: 3)) }
#Preview("得幸运 · 四主题") { SRFeelSheet(event: SRFeelEvent(stat: .luck, from: 2, to: 3)) }
#Preview("动一动 · 星尘") { SRFeelTry(.stardust) }
#Preview("动一动 · 纸本") { SRFeelTry(.paper) }
#Preview("动一动 · 末世") { SRFeelTry(.survival) }
#Preview("动一动 · 城市") { SRFeelTry(.cyber) }
#endif
#endif
