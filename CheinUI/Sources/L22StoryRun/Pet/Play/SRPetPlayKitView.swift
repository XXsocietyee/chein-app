#if canImport(UIKit)
import SwiftUI
import UIKit

/// 五个动手模块，也能接着玩几个。拆开、数一数在这里重画了材质和看图；删字、对照、拼合用 SRPetModeKitView 画好的。
struct SRPetPlayKitView: View {
    struct Step: Equatable, Sendable { var title: String?, content: SRPetModeKitContent; init(_ content: SRPetModeKitContent, title: String? = nil) { self.content = content; self.title = title } }
    let steps: [Step], look: DGLook, colors: SRPetModeColors
    /// 这套主题的第几种材质：0 是默认的。
    var variant = 0
    let feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    @State private var chain: SRPetPlayChain
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(steps: [Step], look: DGLook, colors: SRPetModeColors, variant: Int = 0, feel: @escaping (DGFeel) -> Void, say: @escaping (String) -> Void, onSolved: @escaping () -> Void) {
        self.steps = steps; self.look = look; self.colors = colors; self.variant = variant; self.feel = feel; self.say = say; self.onSolved = onSolved
        _chain = State(initialValue: SRPetPlayChain(count: steps.count))
    }
    private var material: SRPetModeMaterial { let all = SRPetModeMaterial.all(look); return all[min(all.count - 1, max(0, variant))] }

    var body: some View {
        let at = min(chain.at, steps.count - 1)
        ZStack {
            if steps.indices.contains(at) {
                VStack(spacing: 14) {
                    if let title = steps[at].title, !title.isEmpty { Text(title).font(.headline).foregroundStyle(colors.ink.color).multilineTextAlignment(.center) }
                    module(steps[at].content)
                }
                .offset(x: chain.isLeaving && !reduced ? SRPetPlayChain.shift : 0).opacity(chain.isLeaving ? 0 : 1).id(at).transition(.opacity)
            }
        }
        .animation(reduced ? nil : .easeInOut(duration: 0.35), value: chain)
        .task(id: chain.isLeaving) {
            guard chain.isLeaving else { return }
            try? await Task.sleep(for: .seconds(SRPetPlayChain.swap))
            if !Task.isCancelled { chain.next() }
        }
    }
    @ViewBuilder private func module(_ content: SRPetModeKitContent) -> some View {
        switch content {
        case .unpack(let screws, let items): SRPetPlayUnpack(rule: .init(screws: screws), items: items, m: material, feel: feel, onSolved: solved)
        case .dial(let rows, let known, let picture): SRPetPlayDial(rule: .init(answers: rows.map(\.answer)), rows: Array(rows.prefix(4)), known: known, picture: picture, m: material, colors: colors, feel: feel, say: say, onSolved: solved)
        case .trim, .overlay, .join: SRPetModeKitView(content: content, look: look, colors: colors, variant: variant, feel: feel, say: say, onSolved: solved)
        }
    }
    private func solved() { if !chain.solved(), chain.isOver { onSolved() } }
}

private func shade(_ hex: String) -> Color { SRGroundRGB(hex: hex).color }

/// 东西自己先动一下；五秒没碰再来一次，手一碰就停。减弱动态时一直亮着不动。
private struct SRPetPlayShow: ViewModifier {
    let isBusy: Bool
    @Binding var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    func body(content: Content) -> some View {
        content.task(id: isBusy) {
            guard !isBusy else { isOn = false; return }
            if reduced { isOn = true; return }
            var nudge = DGNudge()
            try? await Task.sleep(for: .seconds(0.6))
            while !Task.isCancelled {
                if nudge.tick(now: ProcessInfo.processInfo.systemUptime, busy: false) { isOn = true; try? await Task.sleep(for: .seconds(0.5)); isOn = false }
                try? await Task.sleep(for: .seconds(0.3))
            }
        }
    }
}

// MARK: 拆开

/// 盖子的样子：四套主题各三种，一种材质一种做工。
private struct SRPetPlayLid: View {
    let m: SRPetModeMaterial
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height, box = CGRect(origin: .zero, size: size), ink = shade(m.ink), mark = shade(m.mark)
            c.fill(Path(box), with: .linearGradient(Gradient(stops: [.init(color: SRGroundRGB(hex: m.light).mixed(.white, 0.12).color, location: 0), .init(color: shade(m.light), location: 0.3), .init(color: shade(m.dark), location: 1)]), startPoint: CGPoint(x: w * 0.2, y: 0), endPoint: CGPoint(x: w * 0.8, y: h)))
            func line(_ p: [CGPoint], _ color: Color, _ width: CGFloat, dash: [CGFloat] = []) { var path = Path(); path.addLines(p); c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)) }
            let inner = CGRect(x: 62, y: 44, width: w - 124, height: h - 88)
            switch m.name {
            case "书信", "档案":   // 信封：两道折痕往中间收
                let tip = CGPoint(x: w / 2, y: h * 0.62)
                line([CGPoint(x: 0, y: 0), tip, CGPoint(x: w, y: 0)], .black.opacity(0.2), 1.6); line([CGPoint(x: 0, y: 2), CGPoint(x: tip.x, y: tip.y + 2), CGPoint(x: w, y: 2)], .white.opacity(0.22), 1)
                if m.name == "档案" { for i in 0..<26 { let y = Double(i * 71 % 300), x = Double(i * 113 % 306); line([CGPoint(x: x, y: y), CGPoint(x: x + 9, y: y + 2)], .black.opacity(0.09), 1) } }
            case "星图", "神话":   // 一圈虚线，几颗星，中间那颗亮
                let ring = CGRect(x: w / 2 - 132, y: 18, width: 264, height: h - 36)
                c.stroke(Path(ellipseIn: ring), with: .color(ink.opacity(0.34)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                let stars: [(Double, Double, Double)] = [(0.30, 0.32, 1.9), (0.62, 0.24, 2.4), (0.74, 0.58, 1.8), (0.42, 0.66, 2.2), (0.5, 0.44, 3.4)]
                let points = stars.map { CGPoint(x: ring.minX + ring.width * $0.0, y: ring.minY + ring.height * $0.1) }
                line([points[0], points[4], points[1]], ink.opacity(0.2), 1); line([points[3], points[4], points[2]], ink.opacity(0.2), 1)
                for (i, s) in stars.enumerated() { c.fill(Path(ellipseIn: CGRect(x: points[i].x - s.2, y: points[i].y - s.2, width: s.2 * 2, height: s.2 * 2)), with: .color(i == 4 ? mark : .white)) }
            case "夜市", "机房", "街机":   // 一圈亮边，里头一行行扫描线
                let frame = Path(roundedRect: inner, cornerRadius: 9)
                for y in stride(from: inner.minY + 7, to: inner.maxY, by: 8) { line([CGPoint(x: inner.minX + 2, y: y), CGPoint(x: inner.maxX - 2, y: y)], mark.opacity(0.16), 1) }
                var glow = c; glow.addFilter(.blur(radius: 9)); glow.stroke(frame, with: .color(mark.opacity(0.7)), lineWidth: 5)
                c.stroke(frame, with: .color(mark), lineWidth: 1.5)
            case "旧物":   // 铁皮，中间一条投币的缝
                grain(c, size, ink: .white, long: true)
                let slot = Path(roundedRect: CGRect(x: 78, y: 128, width: w - 156, height: 16), cornerRadius: 8)
                c.fill(slot, with: .color(shade("#0b0d0b"))); c.stroke(slot, with: .color(shade("#1a2c20")), lineWidth: 1.5)
            default:   // 锈铁、木头、钢
                grain(c, size, ink: m.name == "避难所" ? .black : .white, long: m.name != "荒野")
                c.stroke(Path(roundedRect: inner, cornerRadius: 9), with: .color(ink.opacity(0.26)), lineWidth: 1.5)
            }
            line([CGPoint(x: 10, y: 1), CGPoint(x: w - 10, y: 1)], .white.opacity(0.3), 1.5); c.fill(Path(CGRect(x: 0, y: h - 3, width: w, height: 3)), with: .color(.black.opacity(0.35)))
        }
        .clipShape(RoundedRectangle(cornerRadius: 14)).shadow(color: .black.opacity(0.35), radius: 12, y: 10)
    }
    /// 贴图还没有，先画纹路：木头和铁皮是长丝，锈是短斑。
    private func grain(_ c: GraphicsContext, _ size: CGSize, ink: Color, long: Bool) {
        for i in 0..<48 {
            let x = Double(i * 97 % 306), y = Double(i * 61 % 300), w = long ? 60.0 + Double(i * 37 % 120) : 4 + Double(i * 13 % 9)
            var path = Path(); path.move(to: CGPoint(x: x - w / 2, y: y)); path.addQuadCurve(to: CGPoint(x: x + w / 2, y: y + 2), control: CGPoint(x: x, y: y - 4))
            c.stroke(path, with: .color(ink.opacity(0.05 + Double(i % 4) * 0.02)), lineWidth: long ? 1.2 : 3)
        }
    }
}

/// 扣件：火漆、铜钉、螺丝、金星、宝石、灯。
private struct SRPetPlayFastener: View {
    let m: SRPetModeMaterial
    var body: some View {
        Canvas { c, size in
            let o = CGPoint(x: size.width / 2, y: size.height / 2), mark = shade(m.mark)
            func disc(_ rx: Double, _ ry: Double) -> Path { Path(ellipseIn: CGRect(x: o.x - rx, y: o.y - ry, width: rx * 2, height: ry * 2)) }
            func shine(_ colors: [Color], _ r: Double) -> GraphicsContext.Shading { .radialGradient(Gradient(colors: colors), center: CGPoint(x: o.x - r * 0.28, y: o.y - r * 0.42), startRadius: 0, endRadius: r * 1.5) }
            switch m.fastener {
            case .screw:
                c.fill(disc(20, 20), with: shine([shade("#f4e7cf"), shade("#b49a72"), shade("#5b472d"), shade("#2c2115")], 20))
                c.fill(Path(roundedRect: CGRect(x: o.x - 14, y: o.y - 3, width: 28, height: 6), cornerRadius: 2), with: .color(shade("#1b130b"))); c.fill(Path(CGRect(x: o.x - 13, y: o.y + 3, width: 26, height: 1)), with: .color(.white.opacity(0.35)))
            case .wax:
                var blob = Path()
                blob.addLines((0..<28).map { i in let a = Double(i) / 28 * 2 * .pi, r = 24 + sin(a * 3 + 0.6) * 1.5 + sin(a * 5) * 0.9; return CGPoint(x: o.x + cos(a) * r, y: o.y + sin(a) * r * 0.95) }); blob.closeSubpath()
                c.fill(blob, with: shine([shade("#d9695b"), shade("#a03226"), shade("#5f1912")], 24))
                c.stroke(disc(14, 14), with: .color(shade("#3c0804").opacity(0.55)), lineWidth: 2)
                var cross = Path(); for s in [-1.0, 1] { cross.move(to: CGPoint(x: o.x - 9 * s, y: o.y - 9)); cross.addLine(to: CGPoint(x: o.x + 9 * s, y: o.y + 9)) }
                c.stroke(cross, with: .color(shade("#3c0804").opacity(0.5)), lineWidth: 3)
            case .pin:
                c.fill(disc(18, 18), with: shine([shade("#fff3d2"), shade("#d8a64c"), shade("#7a5315")], 18)); c.fill(Path(roundedRect: CGRect(x: o.x - 13, y: o.y - 6, width: 26, height: 12), cornerRadius: 4), with: .color(shade("#462805").opacity(0.42)))
            case .star:
                let p: [(Double, Double)] = [(50, 0), (62, 36), (100, 38), (70, 60), (80, 98), (50, 76), (20, 98), (30, 60), (0, 38), (38, 36)]
                var star = Path(); star.addLines(p.map { CGPoint(x: o.x + ($0.0 - 50) * 0.44, y: o.y + ($0.1 - 50) * 0.44) }); star.closeSubpath()
                c.fill(star, with: shine([.white, shade("#ffe5a6"), shade("#c78b25")], 20))
            case .gem:
                let gem = Path(roundedRect: CGRect(x: o.x - 17, y: o.y - 17, width: 34, height: 34), cornerRadius: 9), low = SRGroundRGB(hex: m.mark).mixed(.black, 0.55).color
                c.fill(gem, with: .conicGradient(Gradient(colors: [.white, mark, low, mark, .white]), center: o, angle: .degrees(-45)))
                var cut = Path(); cut.move(to: CGPoint(x: o.x - 9, y: o.y - 9)); cut.addLine(to: CGPoint(x: o.x + 9, y: o.y + 9)); cut.move(to: CGPoint(x: o.x + 9, y: o.y - 9)); cut.addLine(to: CGPoint(x: o.x - 9, y: o.y + 9)); c.stroke(cut, with: .color(.white.opacity(0.35)), lineWidth: 1)
            case .led:
                var glow = c; glow.addFilter(.blur(radius: 7)); glow.fill(disc(20, 20), with: .color(mark.opacity(0.75)))
                c.fill(disc(20, 20), with: .color(shade("#0a0d12")))
                for a in [-90.0, 90] { var arc = Path(); arc.addArc(center: o, radius: 9, startAngle: .degrees(a), endAngle: .degrees(a + 90), clockwise: false); c.stroke(arc, with: .color(mark), lineWidth: 8) }
            }
        }
        .frame(width: 60, height: 60).shadow(color: .black.opacity(m.fastener == .led ? 0 : 0.45), radius: 3, y: 3)
    }
}

private struct SRPetPlayUnpack: View {
    @State var rule: SRPetModeKit.Unpack
    let items: [String], m: SRPetModeMaterial, feel: (DGFeel) -> Void, onSolved: () -> Void
    @State private var isTouching = false
    @State private var stuck = 0
    @State private var demo = false
    @State private var ticks = 0
    @State private var begun = 0.0
    @State private var nudged: Int?
    @State private var held: Int?
    @Environment(\.accessibilityReduceMotion) private var reduced
    private static let width = SRPetModeKit.width, height = SRPetModeKit.Unpack.height

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [shade("#0c0a08"), shade("#221a12")], startPoint: .top, endPoint: .bottom)
            inside
            ZStack(alignment: .topLeading) {
                SRPetPlayLid(m: m).frame(width: Self.width, height: Self.height)
                ForEach(rule.places.indices, id: \.self, content: fastener)
            }
            // 能掀了，自己往上浮一下；掀开就往上飞出去。
            .rotationEffect(.degrees(rule.isOpen ? -9 : rule.lid * 0.03 + (rule.left == 0 && demo ? -0.6 : 0)))
            .offset(y: rule.isOpen ? -Self.height * 1.25 : rule.lid + (rule.left == 0 && demo ? -9 : 0))
            .modifier(SRPetPlayShake(times: Double(reduced ? 0 : stuck)))
            .animation(reduced ? nil : .easeIn(duration: 0.6), value: rule.isOpen).animation(reduced ? nil : .easeInOut(duration: 0.4), value: demo).animation(reduced ? nil : .linear(duration: 0.3), value: stuck)
        }
        .frame(width: Self.width, height: Self.height).clipShape(RoundedRectangle(cornerRadius: 14)).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged(drag).onEnded { _ in
            isTouching = false; rule.up()
            // 只点不转：它自己扭一下，告诉你要转。
            if let i = held, !rule.isOff(i), rule.turned[i] - begun < 5 { nudged = i; Task { try? await Task.sleep(for: .milliseconds(220)); nudged = nil } }
            held = nil
        })
        .modifier(SRPetPlayShow(isBusy: isTouching || rule.isOpen, isOn: $demo))
        .accessibilityElement(children: .ignore).accessibilityLabel(rule.left > 0 ? "拧开，还有 \(rule.left) 颗" : "掀开盖子").accessibilityAddTraits(.isButton).accessibilityAction { rule.assist(); feel(.tap) }
        .task(id: rule.isOpen) {
            guard rule.isOpen else { return }
            feel(.bonusLeap); if UIAccessibility.isVoiceOverRunning { UIAccessibility.post(notification: .announcement, argument: (["打开了"] + items).joined(separator: "，")) }
            try? await Task.sleep(for: .seconds(items.isEmpty ? 0.7 : 1.5))
            if !Task.isCancelled { onSolved() }
        }
    }
    private func drag(_ g: DragGesture.Value) {
        if !isTouching {
            isTouching = true
            let at = g.startLocation
            if !rule.down(at.x, at.y) { stuck += 1; feel(.answerWrong) }
            held = rule.places.indices.first { !rule.isOff($0) && hypot(rule.places[$0].x - at.x, rule.places[$0].y - at.y) < 32 }
            begun = held.map { rule.turned[$0] } ?? 0
        }
        let left = rule.left
        rule.move(g.location.x, g.location.y)
        if rule.left < left { feel(.dieSettle); return }
        let now = Int(rule.turned.reduce(0, +) / 24)
        if now != ticks { ticks = now; feel(.tap) }
    }
    private func fastener(_ i: Int) -> some View {
        let off = rule.isOff(i), isNext = i == rule.turned.indices.first { !rule.isOff($0) }, twist = nudged == i || demo && isNext ? 46.0 : 0
        return SRPetPlayFastener(m: m)
            .scaleEffect(1 + min(1, rule.turned[i] / SRPetModeKit.Unpack.loose) * 0.22).rotationEffect(.degrees(rule.angle[i]))
            .rotationEffect(.degrees(twist)).animation(reduced ? nil : .easeInOut(duration: 0.25), value: twist)
            .frame(width: 64, height: 64).rotationEffect(.degrees(off ? 50 : 0)).offset(y: off ? 240 : 0).opacity(off ? 0 : 1).animation(reduced ? nil : .easeIn(duration: 0.55), value: off)
            .offset(x: rule.places[i].x - 32, y: rule.places[i].y - 32)
    }
    private var inside: some View {
        let shown = Array(items.prefix(7)), step = shown.count > 5 ? 34.0 : 46, isDark = [.star, .gem, .led].contains(m.fastener)
        let paper = isDark ? [SRGroundRGB(hex: m.light).mixed(.white, 0.3).color, shade(m.light)] : [shade("#f7edd6"), shade("#e2cfa6")]
        return ZStack {
            ForEach(shown.indices, id: \.self) { i in
                let k = Double(i) - Double(shown.count - 1) / 2
                Text(shown[i].map { String($0) }.joined(separator: "\n")).font(.system(size: 17, weight: .semibold)).lineSpacing(1).minimumScaleFactor(0.5).padding(.top, 12)
                    .foregroundStyle(isDark ? shade(m.ink) : shade("#33241a")).frame(width: 92, height: 138, alignment: .top)
                    .background(LinearGradient(colors: paper, startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(shade(m.mark).opacity(isDark ? 0.6 : 0), lineWidth: 1)).shadow(color: .black.opacity(0.45), radius: 8, y: 6)
                    .rotationEffect(.degrees(rule.isOpen ? k * 5 : 0)).offset(x: rule.isOpen ? k * step : 0, y: rule.isOpen ? abs(k) * 6 : 60).scaleEffect(rule.isOpen ? 1 : 0.86)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).animation(reduced ? nil : .spring(duration: 0.7, bounce: 0.2), value: rule.isOpen)
    }
}
/// 推不动：左右抖两下。
private struct SRPetPlayShake: GeometryEffect {
    var times: Double
    var animatableData: Double { get { times } set { times = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: sin(times * 4 * .pi) * 3, y: 0)) }
}

// MARK: 数一数

private struct SRPetPlayDial: View {
    @State var rule: SRPetModeKit.Dial
    let rows: [SRPetModeRow], known: String?, picture: URL?, m: SRPetModeMaterial, colors: SRPetModeColors, feel: (DGFeel) -> Void, say: (String) -> Void, onSolved: () -> Void
    @State private var image: CGImage?
    @State private var active: Int?
    @State private var stuck: [Int]
    @State private var demo = false
    @State private var isLooking = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(rule: SRPetModeKit.Dial, rows: [SRPetModeRow], known: String?, picture: URL?, m: SRPetModeMaterial, colors: SRPetModeColors, feel: @escaping (DGFeel) -> Void, say: @escaping (String) -> Void, onSolved: @escaping () -> Void) {
        _rule = State(initialValue: rule); self.rows = rows; self.known = known; self.picture = picture; self.m = m; self.colors = colors; self.feel = feel; self.say = say; self.onSolved = onSolved
        _stuck = State(initialValue: rows.map { _ in 0 })
    }
    var body: some View {
        VStack(spacing: 14) {
            if picture != nil {
                Button { if image != nil { feel(.tap); isLooking = true } } label: {
                    ZStack { Rectangle().fill(colors.pad.color); if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }.frame(width: SRPetModeKit.width, height: 236, alignment: .top).clipShape(RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
                }.buttonStyle(SRPetModePress()).accessibilityLabel("看大图")
            }
            HStack(alignment: .bottom, spacing: 10) {
                if let known, !known.isEmpty {
                    column("已知") { Text(known).font(.system(size: 38, weight: .bold)).monospacedDigit().minimumScaleFactor(0.4).lineLimit(1).foregroundStyle(shade(m.ink)).frame(maxWidth: .infinity).frame(height: 112).background(drum, in: RoundedRectangle(cornerRadius: 14)).opacity(0.75) }.accessibilityElement(children: .combine)
                }
                ForEach(rows.indices, id: \.self) { i in column(rows[i].ask) { wheel(i) } }
            }
            if !rule.isSolved {
                SRPetModeAction(title: "打开", colors: colors, isPrimary: true) {
                    guard let i = rule.submit() else { feel(.answerRight); return }
                    stuck[i] += 1; feel(.answerWrong); say("「\(rows[i].ask)」再数一次")
                }
            }
        }
        .frame(width: SRPetModeKit.width)
        .animation(reduced ? nil : .easeInOut(duration: 0.35), value: demo)
        .modifier(SRPetPlayShow(isBusy: !rule.touched.isEmpty || active != nil, isOn: $demo))
        .task(id: picture) { if let picture { image = await SRPetLoader.image(picture) } }
        .task(id: rule.isSolved) { guard rule.isSolved else { return }; try? await Task.sleep(for: .seconds(0.7)); if !Task.isCancelled { onSolved() } }
        .fullScreenCover(isPresented: $isLooking) { if let image { SRPetPlayBigPicture(image: image) { isLooking = false } } }
    }
    private var drum: LinearGradient { LinearGradient(colors: [shade(m.dark), shade(m.light), shade(m.dark)], startPoint: .top, endPoint: .bottom) }
    private func column(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 8) { Text(title).font(.footnote.weight(.medium)).foregroundStyle(colors.ink.color).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6); content() }.frame(maxWidth: 110)
    }
    private func wheel(_ i: Int) -> some View {
        let shift = rule.offset[i] + (demo && i == 0 ? 0.35 : 0), base = Int(shift.rounded())
        return ZStack {
            ForEach(-2...2, id: \.self) { k in
                let row: Int = base + k
                let digit: Int = ((rule.values[i] + row) % 10 + 10) % 10
                let distance: CGFloat = CGFloat(Double(row) - shift) * 56
                Text(verbatim: String(digit))
                    .font(.system(size: 38, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(shade(m.ink))
                    .offset(y: distance)
            }
            // 上下两头暗下去，看得出是个滚轮。
            LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .clear, location: 0.22), .init(color: .clear, location: 0.78), .init(color: .black.opacity(0.35), location: 1)], startPoint: .top, endPoint: .bottom)
        }
        .frame(maxWidth: .infinity).frame(height: 112).background(drum).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(shade(m.mark), lineWidth: rule.isSolved ? 2 : 0))
        .modifier(SRPetPlayShake(times: Double(reduced || !stuck.indices.contains(i) ? 0 : stuck[i]))).animation(reduced ? nil : .linear(duration: 0.3), value: stuck).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
            if active != i { active = i; rule.down(i, g.startLocation.y) }
            if rule.move(g.location.y) { feel(.tap) }
        }.onEnded { _ in active = nil; rule.up(); feel(.tap) })
        .accessibilityElement(children: .ignore).accessibilityLabel(rows[i].ask).accessibilityValue("\(rule.values[i])")
        .accessibilityAdjustableAction { way in rule.nudge(i, way == .increment ? 1 : -1); feel(.tap) }
    }
}
/// 放大看：两指放大、拖着看，点一下收起来。
private struct SRPetPlayBigPicture: View {
    let image: CGImage, close: () -> Void
    @State private var zoom = 1.0
    @State private var shift = CGSize.zero
    @GestureState private var pinch = 1.0
    @GestureState private var drag = CGSize.zero
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(decorative: image, scale: 1).resizable().scaledToFit().scaleEffect(min(4, max(1, zoom * pinch))).offset(x: shift.width + drag.width, y: shift.height + drag.height)
                .gesture(MagnifyGesture().updating($pinch) { g, p, _ in p = g.magnification }.onEnded { zoom = min(4, max(1, zoom * $0.magnification)); if zoom == 1 { shift = .zero } }
                    .simultaneously(with: DragGesture(minimumDistance: 8).updating($drag) { g, d, _ in if zoom > 1 { d = g.translation } }.onEnded { if zoom > 1 { shift.width += $0.translation.width; shift.height += $0.translation.height } }))
        }
        .contentShape(Rectangle()).onTapGesture(perform: close)
        .accessibilityElement().accessibilityLabel("大图").accessibilityAddTraits(.isButton).accessibilityAction { close() }.accessibilityAction(.escape) { close() }
    }
}
#endif
