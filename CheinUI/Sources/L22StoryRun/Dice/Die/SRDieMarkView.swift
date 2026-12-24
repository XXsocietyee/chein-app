import SwiftUI

/// 故事里的小骰子。大小：段尾等人点 34，掷完 40，三颗并排 32，结尾 60、主角那颗 88。
struct SRDieMarkView: View {
    let skin: SRDieSkin, state: SRDieMark.State
    var size = 40.0
    /// 结尾那一排：暗底，里面透出绿光、红光、金光。
    var glowing = false

    var body: some View {
        let mark = SRDieMark.make(skin: skin, state: state, glowing: glowing)
        ZStack {
            Canvas { context, area in
                let k = area.width / 40
                func path(_ points: [(Double, Double)], closed: Bool) -> Path {
                    Path { p in p.addLines(points.map { CGPoint(x: $0.0 * k, y: $0.1 * k) }); if closed { p.closeSubpath() } }
                }
                context.fill(path(SRDieMark.outline, closed: true), with: .color(Self.color(mark.body)))
                context.fill(path(SRDieMark.middle, closed: true), with: .color(Self.color(mark.face)))
                if let glow = mark.glow {
                    let c = CGPoint(x: 20 * k, y: 21 * k)
                    context.fill(path(SRDieMark.outline, closed: true), with: .radialGradient(Gradient(colors: [Self.color(glow).opacity(0.42), Self.color(glow).opacity(0)]), center: c, startRadius: 0, endRadius: 15 * k))
                }
                for line in SRDieMark.edges { context.stroke(path(line, closed: false), with: .color(Self.color(mark.edge).opacity(glowing ? 1 : 0.8)), style: StrokeStyle(lineWidth: 1.1 * k, lineCap: .round, lineJoin: .round)) }
                if glowing { context.stroke(path(SRDieMark.outline, closed: true), with: .color(Self.color(mark.edge)), style: StrokeStyle(lineWidth: 1.3 * k, lineJoin: .round)) }
            }
            if let number { Text(number).font(.system(size: size * 0.375, weight: .heavy)).monospacedDigit().foregroundStyle(Self.color(mark.ink)).shadow(color: glowing ? Self.color(mark.ink).opacity(0.75) : .clear, radius: size * 0.06) }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
    private var number: String? {
        switch state { case .waiting: nil; case .passed(let n), .failed(let n), .lucky(let n): String(n) }
    }
    private var label: String {
        switch state { case .waiting: "骰子"; case .passed(let n): "掷出 \(n)，过了"; case .failed(let n): "掷出 \(n)，没过"; case .lucky(let n): "掷出 \(n)，幸运" }
    }
    private static func color(_ hex: String) -> Color { let c = SRDieSkin.rgb(hex); return Color(red: c.x, green: c.y, blue: c.z) }
}

/// 段尾等人点的那颗：隔三秒多自己晃一下，就知道能点。点了把自己在屏幕上的位置交出去，大骰子从那儿飞起来。
struct SRDieMarkButton: View {
    let skin: SRDieSkin
    /// 念给读屏听的：这一掷在问什么。
    let ask: String
    var isEnabled = true
    let onTap: (_ from: CGRect) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var frame = CGRect.zero

    var body: some View {
        Button { onTap(frame) } label: {
            die.background { GeometryReader { g in Color.clear.onChange(of: g.frame(in: .global), initial: true) { _, now in frame = now } } }
                .padding(9).contentShape(Rectangle())   // 手指点得到的有 52
        }
        .buttonStyle(.storyPress).padding(-9)
        .disabled(!isEnabled).opacity(isEnabled ? 1 : 0.55)
        .accessibilityLabel(ask).accessibilityHint("掷骰")
    }
    @ViewBuilder private var die: some View {
        let mark = SRDieMarkView(skin: skin, state: .waiting, size: 34)
        if reduced || !isEnabled { mark } else {
            mark.keyframeAnimator(initialValue: 0.0, repeating: true) { view, angle in
                view.rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.5, y: 0.6))
            } keyframes: { _ in
                LinearKeyframe(0, duration: 2.38)
                CubicKeyframe(-16, duration: 0.204); CubicKeyframe(12, duration: 0.272); CubicKeyframe(-5, duration: 0.272); CubicKeyframe(0, duration: 0.272)
            }
        }
    }
}
