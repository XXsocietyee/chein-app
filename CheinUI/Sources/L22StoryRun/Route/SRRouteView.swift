#if canImport(UIKit)
import SRCore
import SRSkins
import SwiftUI

/// 整条路线：线一站站亮过去，镜头跟着走，走完拉远看全程，再按按钮往下。点一下跳到亮好的样子。
/// 开局用在第一章封面以前，结局用在护照以前；两次是同一份摆放。
public struct SRRouteView: View {
    /// 开局那次只亮路线；结局那次走过的站都亮着。
    public enum Moment: Sendable { case start, end }

    private let stops: [SRRouteStop], title: String, moment: Moment, look: Look, palette: Palette, onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.storyStill) private var storyStill
    @State private var plan: Plan?
    @State private var since = Date()
    @State private var isLit = false
    @State private var hasLeft = false

    private struct Plan { var stops: [SRRouteStop], size: CGSize, map: SRRouteMap, clock: SRRouteClock }

    public init(stops: [SRRouteStop], title: String, moment: Moment, look: Look, palette: Palette, onDone: @escaping () -> Void) {
        self.stops = stops; self.title = title; self.moment = moment; self.look = look; self.palette = palette; self.onDone = onDone
    }

    private var ink: SRRouteInk { SRRouteInk(look: look, isEnd: moment == .end, accent: Skin.of(look, palette).accent) }
    /// 用旁白的人不等画面走完。
    private var still: Bool { reduceMotion || storyStill || voiceOver }

    public var body: some View {
        GeometryReader { box in
            ZStack(alignment: .top) {
                ink.ground
                if let plan { map(plan) }
                if moment == .start { heading(box.size) }
                button.position(x: box.size.width / 2, y: box.size.height - 57)
            }
            .contentShape(Rectangle())
            .onTapGesture { isLit = true }
            .onChange(of: box.size, initial: true) { _, size in make(size) }
            .onChange(of: stops) { make(box.size) }
        }
        .ignoresSafeArea()
        .task(id: plan?.clock.total) {
            guard let total = plan?.clock.total, (try? await Task.sleep(for: .milliseconds(total))) != nil else { return }
            isLit = true
        }
    }

    private func make(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        // 结局那次网页不写标题，站名可以一直摆到状态栏底下
        let top = moment == .start ? 112 + 40 * Double(titleLines(size).count) : 96
        let map = SRRouteMap(stops: stops, width: size.width, height: size.height, top: top)
        if plan == nil { since = Date() }
        plan = Plan(stops: stops, size: size, map: map, clock: SRRouteClock(map: map, isEnd: moment == .end, width: size.width, height: size.height))
    }

    private func titleLines(_ size: CGSize) -> [String] { SRWrap.lines(title, per: (size.width - 40) / 33) }
    private func heading(_ size: CGSize) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(titleLines(size).enumerated()), id: \.offset) { Text(verbatim: $0.element).frame(height: 40) }
        }
        .font(look == .paper ? .custom("NotoSerifSC-Bold", fixedSize: 32) : .system(size: 32, weight: .heavy))  // 验收放行 S10：下面的站名按这几行有多高来摆
        .foregroundStyle(ink.text)
        .shadow(color: ink.halo.opacity(0.6), radius: 9)
        .padding(.top, 104)
        .accessibilityHidden(true)
    }

    private var button: some View {
        Button {
            guard !hasLeft else { return }
            hasLeft = true
            onDone()
        } label: {
            Text(verbatim: moment == .start ? "进入第一章" : "继续")
                .font(.system(.callout, weight: .bold)).tracking(1.9)
                .foregroundStyle(Color(RGBA(0x111111)))
                .frame(width: 239, height: 54)
                .background(.white, in: Capsule())
        }
        .buttonStyle(.storyPress)
        .opacity(isLit || still ? 1 : 0)
        .disabled(!(isLit || still))
        .animation(still ? nil : .easeInOut(duration: 0.25), value: isLit)
    }

    // MARK: 画

    private func map(_ plan: Plan) -> some View {
        TimelineView(.animation(minimumInterval: isLit ? 1 / 30 : nil, paused: still)) { now in
            Canvas { c, _ in draw(c, plan, seconds: max(0, now.date.timeIntervalSince(since))) }
        }
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityChildren {
            ForEach(Array(plan.stops.enumerated()), id: \.offset) { Text(verbatim: "\($0.element.name)，\($0.element.isDone ? "走过" : "没走过")") }
        }
    }

    private func draw(_ c: GraphicsContext, _ plan: Plan, seconds: Double) {
        let clock = plan.clock, map = plan.map, ink = ink
        let t = isLit || still ? clock.total : min(clock.total, seconds * 1000), step = clock.step(t), eye = clock.eye(t)
        let width = Double(plan.size.width), height = Double(plan.size.height)
        func screen(_ p: SRRoutePoint) -> SRRoutePoint { SRRoutePoint(x: width / 2 + (p.x - eye.x) * eye.zoom, y: height / 2 + (p.y - eye.y) * eye.zoom) }

        if !map.path.isEmpty, step > SRRouteClock.first * 0.3 {
            let reach = clock.reach(step), whole = Int(reach * Double(map.path.count - 1)), head = screen(clock.point(reach))
            // 网页那条线全长 2330 个刻度，在全景里一点合 1.95 个
            ink.line(c, map.path.prefix(whole + 1).map(screen) + [head], unit: 2 * 1.95, near: eye.near)
            stations(c, plan, step, eye, screen)
            ink.here(c, at: head, beat: still ? 0.35 : (seconds * 0.55).truncatingRemainder(dividingBy: 1), near: eye.near)
        } else { stations(c, plan, step, eye, screen) }

        for name in map.names {
            guard let i = map.order.firstIndex(of: name.stop) else { continue }
            let late = step - clock.arrive[i] + (i == 0 ? 140 : 60)
            guard late > 0 else { continue }
            let a = screen(SRRoutePoint(x: name.box.left, y: name.box.top)), b = screen(SRRoutePoint(x: name.box.right, y: name.box.bottom))
            // 碰到屏幕边就先淡掉，不留半个字
            let inside = SRRouteClock.part(min(a.x, width - b.x, a.y, height - b.y), -10, 6)
            write(c, name, at: a.mixed(b, 0.5), scale: eye.zoom * SRRouteClock.spring(late / 620), alpha: inside * min(1, late / 160))
        }
        let listed = map.path.isEmpty ? 1 : SRRouteClock.part(step, SRRouteClock.last - 40, SRRouteClock.walk - 40)
        for name in map.listed { write(c, name, at: SRRoutePoint(x: (name.box.left + name.box.right) / 2, y: (name.box.top + name.box.bottom) / 2), scale: 1, alpha: listed) }
    }

    private func stations(_ c: GraphicsContext, _ plan: Plan, _ step: Double, _ eye: SRRouteClock.Eye, _ screen: (SRRoutePoint) -> SRRoutePoint) {
        for (i, stop) in plan.map.order.enumerated() {
            guard let spot = plan.map.spots[stop] else { continue }
            let lit = moment == .end && plan.stops[stop].isDone ? SRRouteClock.part(step - plan.clock.arrive[i], i == 0 ? -140 : -60, i == 0 ? 20 : 100) : 0
            ink.stop(c, at: screen(spot), lit: lit, index: i, near: eye.near)
        }
    }

    private func write(_ c: GraphicsContext, _ name: SRRouteMap.Name, at p: SRRoutePoint, scale: Double, alpha: Double) {
        guard alpha > 0, scale > 0 else { return }
        var c = c
        c.opacity = alpha
        c.translateBy(x: p.x, y: p.y); c.scaleBy(x: scale, y: scale)
        c.addFilter(.shadow(color: ink.halo, radius: 2))
        let font: Font = look == .paper ? .custom("NotoSerifSC-Bold", fixedSize: name.size) : .system(size: name.size, weight: .heavy)  // 验收放行 S10：图上的字按摆好的框画，大了会压线；旁白另外念
        for (i, line) in name.lines.enumerated() {
            c.draw(Text(verbatim: line).font(font).foregroundStyle(ink.text), at: CGPoint(x: 0, y: (Double(i) - Double(name.lines.count - 1) / 2) * name.size * SRRouteMap.lineHeight))
        }
    }
}

#if DEBUG
private struct SRRouteSample: View {
    let look: Look, moment: SRRouteView.Moment
    private static let names = ["没有签的那一件", "渡口", "末班船", "收音机", "旧信箱", "写着名字的课本", "对岸的灯", "失物柜台"]
    /// 坐标是编的，在海中间。
    private static let spots = [(0.010, 0.002), (0.0085, 0.004), (0.007, 0.0025), (0.006, 0.006), (0.004, 0.005), (0.003, 0.008), (0.0015, 0.006), (0, 0.009)]
    var body: some View {
        SRRouteView(stops: Self.names.indices.map { SRRouteStop(id: $0 + 1, name: Self.names[$0], latitude: Self.spots[$0].0, longitude: Self.spots[$0].1, isDone: $0 != 4, hasRoll: false) },
                    title: "最后一件失物", moment: moment, look: look, palette: .standard) {}
    }
}
#Preview("星尘 · 开局") { SRRouteSample(look: .stardust, moment: .start) }
#Preview("纸本 · 开局") { SRRouteSample(look: .paper, moment: .start) }
#Preview("末世 · 结局") { SRRouteSample(look: .survival, moment: .end) }
#Preview("城市 · 结局") { SRRouteSample(look: .cyber, moment: .end) }
#endif
#endif
