#if canImport(UIKit)
import SwiftUI
import UIKit

/// 掉一颗、得一颗、掷出 20：外面只叫名字，画什么、什么时候震、顶上那一排什么时候走都在这里。
@MainActor final class SRFeelStage: ObservableObject {
    struct Show: Equatable { var scene: SRFeelScene, start: Double }
    @Published private(set) var shows: [Show] = []
    @Published private(set) var strip = SRFeelStrip()
    /// 挨了一下：题那一块抖一抖，四边红一下。
    @Published private(set) var hits = 0
    fileprivate var hitAt = -10.0
    /// 心正在碎：题面这时退到两成（网页的 .fl-q），由题那一层套 feelHush。
    @Published private(set) var isBreaking = false
    let look: DGLook
    var reduced = false
    weak var feel: DGFeelSink?
    private var tasks: [Task<Void, Never>] = [], sweeping: Task<Void, Never>?

    init(look: DGLook, feel: DGFeelSink? = nil) { self.look = look; self.feel = feel }
    static func now() -> Double { ProcessInfo.processInfo.systemUptime }

    func lose(from old: Int, to new: Int) {
        guard new < old, old >= 1 else { return }
        hits += 1; hitAt = Self.now()
        feel?.buzz(.heartHit)
        let scene = add(.lose(from: old, to: new), slot: old - 1)
        if let at = scene.breaksAt {   // 碎开那一下再闷闷地震一次，题面让到后面去
            after(at) { $0.feel?.buzz(.heartBreak); $0.isBreaking = true }
            after(at + SRFeelScene.breaking(look) * 0.6) { $0.isBreaking = false }
        }
        if new == 1 { after(scene.duration) { $0.feel?.feel(.lastHeart, strength: 1) } }
    }
    /// 满了还得：from 和 to 一样，只跳一下。
    func gain(_ stat: DGStat, from old: Int, to new: Int, origin: SRFeelPoint? = nil) {
        guard new >= old, new >= 1 else { return }
        let scene = add(.gain(stat, from: old, to: new), slot: new - 1, origin: origin)
        after(scene.duration) { $0.feel?.buzz(.gain) }
    }
    /// 二十的那一下震归输赢那边报，这里只画。
    func critical(at point: SRFeelPoint) { _ = add(.critical(at: point), slot: 0) }
    /// 这道题做完了。
    func questionFinished() { strip.finished(now: Self.now()); sweep() }
    func close() { tasks.forEach { $0.cancel() }; tasks = []; sweeping?.cancel(); shows = []; strip.close(); isBreaking = false }

    private func add(_ kind: SRFeelScene.Kind, slot: Int, origin: SRFeelPoint? = nil) -> SRFeelScene {
        let scene = SRFeelScene(kind: kind, look: look, slot: SRFeelStrip.place(slot), origin: origin, reduced: reduced)
        strip.show(scene, now: Self.now())
        if case .critical = kind {} else { UIAccessibility.post(notification: .announcement, argument: strip.spoken) }
        if scene.duration > 0 { shows.append(Show(scene: scene, start: Self.now())) }
        sweep()
        return scene
    }
    private func after(_ seconds: Double, _ work: @escaping (SRFeelStage) -> Void) {
        tasks.removeAll { $0.isCancelled }
        tasks.append(Task { [weak self] in
            if seconds > 0 { try? await Task.sleep(for: .seconds(seconds)) }
            if let self, !Task.isCancelled { work(self) }
        })
    }
    /// 演完了就收掉，画面跟着停表。
    private func sweep() {
        sweeping?.cancel()
        sweeping = Task { [weak self] in
            while let self, !Task.isCancelled {
                let now = Self.now()
                let left = self.shows.filter { now - $0.start < $0.scene.duration }
                if left != self.shows { self.shows = left }
                var strip = self.strip
                let alpha = strip.opacity(now: now)
                if strip != self.strip { self.strip = strip }
                if left.isEmpty, alpha == 0 || strip.isLast { return }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
    fileprivate var isMoving: Bool { var s = strip; return !shows.isEmpty || s.opacity(now: Self.now()) > 0 || Self.now() - hitAt < 0.7 }
}

extension SRFeelStrip {
    /// 右上角一排五个，按 390 宽算；第几个的中心。
    static func place(_ index: Int) -> SRFeelPoint { SRFeelPoint(x: 183 + Double(min(4, max(0, index))) * 21 + 8.5, y: 71.5) }
    /// 只剩一颗时怎么跳：1.05 秒一轮，两下。
    static func pulse(_ now: Double) -> Double {
        let t = (now / 1.05).truncatingRemainder(dividingBy: 1), keys: [(Double, Double)] = [(0, 1), (0.12, 1.42), (0.24, 1.04), (0.30, 1.26), (0.40, 1), (1, 1)]
        for i in 1..<keys.count where t <= keys[i].0 { let a = keys[i - 1], b = keys[i]; return a.1 + (b.1 - a.1) * (t - a.0) / (b.0 - a.0) }
        return 1
    }
}

/// 铺满全屏、不挡手指的一层。什么都没演的时候不重画。
struct SRFeelOverlay: View {
    @ObservedObject var stage: SRFeelStage
    var ink = Color.primary
    /// 题面自己有颜色（圆点选择题）就用题面的。
    var tint: Color?
    /// 上面那一排五颗画不画。只有做题时画，故事里那个位置是标题。
    var hasStrip = true
    /// 停在某一刻，看图用。
    var freeze: (scene: SRFeelScene, time: Double)?
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: freeze != nil || !stage.isMoving)) { _ in
            Canvas { c, size in
                let now = SRFeelStage.now(), k = size.width / 390
                c.scaleBy(x: k, y: k)
                if let freeze { draw(freeze.scene.marks(at: freeze.time), stat(freeze.scene), &c); return }
                red(now - stage.hitAt, size, k, c)
                if hasStrip { strip(now, &c) }
                for show in stage.shows { draw(show.scene.marks(at: now - show.start), stat(show.scene), &c) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: reduced, initial: true) { _, on in stage.reduced = on }
    }

    private func stat(_ scene: SRFeelScene) -> DGStat { if case .gain(let s, _, _) = scene.kind { s } else if case .critical = scene.kind { .luck } else { .hp } }
    private func color(_ stat: DGStat) -> Color {
        if let tint { return tint }
        return stat == .hp ? Color(red: 1, green: 0.271, blue: 0.227) : stage.look == .cyber ? Color(red: 0.365, green: 1, blue: 0.69) : Color(red: 0.204, green: 0.78, blue: 0.349)
    }

    private func draw(_ marks: [SRFeelMark], _ stat: DGStat, _ c: inout GraphicsContext) {
        let own = color(stat)
        for m in marks where m.alpha > 0.004 {
            let paint: Color = switch m.paint {
            case .tint: own
            case .ink: ink
            case .back: Color(red: 0.659, green: 0.196, blue: 0.165)   // #a8322a
            case .tube: Color(red: 0.435, green: 0.455, blue: 0.502)
            case .white: .white
            case .spark: Color(red: 1, green: 0.824, blue: 0.478)
            }
            var g = c
            g.opacity = m.alpha
            if m.glow > 0 { g.addFilter(.shadow(color: own, radius: m.glow / 4)) }   // 网页的画布是两倍大，光晕按画布的点算；CSS 的模糊又是这里的两倍
            switch m.shape {
            case .dot(let p, let r): g.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(paint))
            case .square(let p, let side): g.fill(Path(CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)), with: .color(paint))
            case .fill(let l):
                if stage.look == .paper { g.addFilter(.shadow(color: .black.opacity(0.4), radius: 2, y: 2)) }
                g.fill(path(l, closed: true), with: .color(paint))
            case .stroke(let l, let w): g.stroke(path(l, closed: false), with: .color(paint), style: StrokeStyle(lineWidth: w, lineCap: stage.look == .paper ? .butt : .round, lineJoin: .round))
            }
        }
    }
    private func path(_ l: [SRFeelPoint], closed: Bool) -> Path {
        Path { p in p.addLines(l.map { CGPoint(x: $0.x, y: $0.y) }); if closed { p.closeSubpath() } }
    }

    private func strip(_ now: Double, _ c: inout GraphicsContext) {
        var s = stage.strip
        let alpha = s.opacity(now: now)
        guard alpha > 0 else { return }
        let own = color(s.stat), line = SRFeelShape.make(s.stat).line, come = s.entrance(now: now), pop = s.popScale(now: now)
        for i in 0..<5 {
            let spot = SRFeelStrip.place(i), at = SRFeelPoint(x: spot.x, y: spot.y - 10 * (1 - come)), full = i < s.filled, k = SRFeelScene.small * (s.isLast && full && !reduced ? SRFeelStrip.pulse(now) : 1) * (i == s.slot ? pop : 1)
            let shape = path(line.map { SRFeelPoint(x: at.x + $0.x * k, y: at.y + $0.y * k) }, closed: true)
            var g = c
            g.opacity = alpha * come * (full ? 1 : 0.42)
            if full { g.fill(shape, with: .color(own)) }
            g.stroke(shape, with: .color(own), style: StrokeStyle(lineWidth: 1.15, lineJoin: .round))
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
    /// 题那一块：挨一下抖一抖，8 个点，0.3 秒停。
    func feelShake(_ hits: Int) -> some View { modifier(SRFeelShake(hits: hits)) }
    /// 套在题面上：心碎的那一会儿题面退到两成，让出中间。
    func feelHush(_ stage: SRFeelStage) -> some View { modifier(SRFeelHush(stage: stage)) }
}
private struct SRFeelHush: ViewModifier {
    @ObservedObject var stage: SRFeelStage
    func body(content: Content) -> some View { content.opacity(stage.isBreaking ? 0.2 : 1).animation(.easeInOut(duration: 0.25), value: stage.isBreaking) }
}
private struct SRFeelShake: ViewModifier {
    let hits: Int
    @Environment(\.accessibilityReduceMotion) private var reduced
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: reduced ? 0 : hits) { view, v in view.offset(x: v * 8, y: -abs(v) * 2.4) } keyframes: { _ in
            // 网页的 ease-out 管的是整段，五步就不一样长：前面快，最后一步慢慢停。
            KeyframeTrack { LinearKeyframe(-1, duration: 0.038); LinearKeyframe(0.85, duration: 0.042); LinearKeyframe(-0.55, duration: 0.048); LinearKeyframe(0.3, duration: 0.057); LinearKeyframe(0, duration: 0.115) }
        }
    }
}

#if DEBUG
/// 每行一套主题，一格一个时刻。
private struct SRFeelSheet: View {
    let kind: SRFeelScene.Kind
    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(118), spacing: 4), count: 3), spacing: 4) {
                ForEach(DGLook.allCases, id: \.self) { look in
                    ForEach([0.3, 0.55, 0.8], id: \.self) { u in
                        let scene = SRFeelScene(kind: kind, look: look, slot: SRFeelStrip.place(1))
                        SRFeelOverlay(stage: SRFeelStage(look: look), ink: look == .paper ? .black : .white, freeze: (scene, u * scene.duration))
                            .frame(width: 118, height: 255).background(look == .paper ? Color(white: 0.9) : Color(white: 0.08)).clipped()
                    }
                }
            }
        }
    }
}
private struct SRFeelTry: View {
    let look: DGLook
    @StateObject private var stage: SRFeelStage
    init(_ look: DGLook) { self.look = look; _stage = StateObject(wrappedValue: SRFeelStage(look: look)) }
    var body: some View {
        ZStack {
            VStack(spacing: 24) {
                Button("掉一颗") { stage.lose(from: 3, to: 2) }
                Button("只剩一颗") { stage.lose(from: 2, to: 1) }
                Button("得一颗星") { stage.gain(.luck, from: 2, to: 3) }
                Button("满了") { stage.gain(.luck, from: 5, to: 5) }
                Button("二十") { stage.critical(at: SRFeelPoint(x: 195, y: 440)) }
                Button("做完这题") { stage.questionFinished() }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).feelShake(stage.hits)
            SRFeelOverlay(stage: stage)
        }.ignoresSafeArea()
    }
}
#Preview("掉一颗 · 四主题") { SRFeelSheet(kind: .lose(from: 3, to: 2)) }
#Preview("得一颗 · 四主题") { SRFeelSheet(kind: .gain(.luck, from: 1, to: 2)) }
#Preview("二十 · 四主题") { SRFeelSheet(kind: .critical(at: SRFeelPoint(x: 195, y: 420))) }
#Preview("动一动 · 星尘") { SRFeelTry(.stardust) }
#Preview("动一动 · 纸本") { SRFeelTry(.paper) }
#Preview("动一动 · 末世") { SRFeelTry(.survival) }
#Preview("动一动 · 城市") { SRFeelTry(.cyber) }
#endif
#endif
