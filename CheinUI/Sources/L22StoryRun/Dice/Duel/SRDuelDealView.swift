#if canImport(UIKit)
import SwiftUI

// MARK: 分点

/// 三个大数字各站在自己那一段上面，底下是光点排成的一条和两个把手。光点画在 SRDuelGrainLayer 上，这里只有数字、把手和能按的地方。
struct SRDuelDealView: View {
    @ObservedObject var director: SRDuelDirector
    let deal: SRDuelDirector.Deal
    @GestureState private var isTouching = false
    @State private var grabbed: Int?
    /// 外接键盘现在管哪个把手；手拨过哪个就是哪个。
    @FocusState private var focused: Int?
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 52
    @ScaledMetric(relativeTo: .subheadline) private var label: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            numbers
            bar
        }
        .onChange(of: isTouching) { _, on in
            guard !on else { return }
            grabbed = nil
            director.releaseHandle()
        }
    }

    private var numbers: some View {
        let x = deal.bar.tags(deal.stats), shown = deal.counted ?? deal.stats
        return ZStack(alignment: .topLeading) {
            ForEach(Array(DGStat.allCases.enumerated()), id: \.element) { i, stat in
                // 第一点拼好了，那个数才出来；一点都没分到的淡着。
                tag(stat, shown[stat])
                    .opacity(shown[stat] > 0 ? 1 : deal.isReady ? 0.45 : 0)
                    .animation(reduceMotion ? nil : .duelEase(0.2), value: shown[stat] > 0)
                    .frame(width: 92)
                    .offset(x: CGFloat(x[i]) - 46)
                    .animation(reduceMotion ? nil : Self.follow, value: deal.stats)
            }
        }
        .frame(width: CGFloat(deal.bar.width), height: 86, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SRDuelLines.spoken(deal.stats))
    }

    private func tag(_ stat: DGStat, _ value: Int) -> some View {
        let light = director.ink.isLight, tint = SRDuelInk.tint(stat, isLight: light), size = min(figure, 60)
        return VStack(spacing: 8) {
            Text("\(value)").font(.system(size: size, weight: .heavy)).monospacedDigit().tracking(size * -0.03).duelLine(size)
                .foregroundStyle(Color(duel: light ? tint.main : tint.bright))
                .modifier(SRDuelInked(isOn: light, width: 1.5))
            HStack(spacing: 5) {
                SRDuelStatShape(stat: stat).fill(Color(duel: tint.main))
                    .background { if light { SRDuelStatShape(stat: stat).stroke(Color(duel: SRDuelInk.edge), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round)) } }
                    .frame(width: 17, height: 17)
                Text(Self.name(stat)).font(.system(size: label, weight: .semibold)).duelLine(label).foregroundStyle(Color(duel: director.ink.ink))
            }
        }
        .lineLimit(1).minimumScaleFactor(0.5)
    }

    private var bar: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<2, id: \.self) { j in SRDuelHandle(grains: director.grains, j: j, ink: director.ink, isHeld: deal.held == j).modifier(handled(j)) }
        }
        .frame(width: CGFloat(deal.bar.width), height: CGFloat(SRDuelBar.height), alignment: .topLeading)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.barFrame = $0 }
        .gesture(drag, including: director.canDeal ? .all : .none)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($isTouching) { _, on, _ in on = true }
            .onChanged { g in
                if grabbed == nil { grabbed = director.grabHandle(at: Double(g.startLocation.x)); focused = grabbed }
                if let grabbed { director.pullHandle(grabbed, to: Double(g.location.x)) }
            }
            .onEnded { _ in grabbed = nil; director.releaseHandle() }
    }

    private func handled(_ j: Int) -> SRDuelHandleKeys { SRDuelHandleKeys(director: director, deal: deal, j: j, focused: $focused) }

    fileprivate static let follow = Animation.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.16)
    private static func name(_ stat: DGStat) -> String { switch stat { case .hp: "生命"; case .stamina: "体力"; case .luck: "幸运" } }
}

/// 字外面一圈深墨：亮底上才有。
private struct SRDuelInked: ViewModifier {
    let isOn: Bool, width: CGFloat
    func body(content: Content) -> some View {
        content.background {
            if isOn {
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        let a = Double(i) / 12 * 2 * .pi
                        content.offset(x: width * CGFloat(cos(a)), y: width * CGFloat(sin(a)))
                    }
                }
                .compositingGroup().colorMultiply(.black).accessibilityHidden(true)
            }
        }
    }
}

/// 一个把手：中间一根柱，两边的小箭头说「能往左右拨」。
private struct SRDuelHandle: View {
    @ObservedObject var grains: SRDuelGrainModel
    let j: Int, ink: SRDuelInk, isHeld: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let x = grains.value?.handleX(j) ?? 0
        ZStack {
            Path { p in
                p.move(to: CGPoint(x: 11, y: 33.5)); p.addLine(to: CGPoint(x: 7, y: 38)); p.addLine(to: CGPoint(x: 11, y: 42.5))
                p.move(to: CGPoint(x: 33, y: 33.5)); p.addLine(to: CGPoint(x: 37, y: 38)); p.addLine(to: CGPoint(x: 33, y: 42.5))
            }
            .stroke(Color(duel: ink.ink).opacity(0.75), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
            RoundedRectangle(cornerRadius: 7).fill(Color(duel: ink.ink)).frame(width: 14, height: 68).scaleEffect(x: isHeld ? 1.25 : 1)
            Path { p in for x in [20.0, 24] { p.move(to: CGPoint(x: x, y: 32)); p.addLine(to: CGPoint(x: x, y: 44)) } }
                .stroke(Color(duel: ink.bg).opacity(0.55), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        .frame(width: 44, height: 76)
        .compositingGroup()
        .shadow(color: .black.opacity(0.47), radius: 2.5, y: 1)
        .offset(x: CGFloat(x) - 22)
        // 拎着的跟手，没拎的那个让开时滑过去。
        .animation(reduceMotion || isHeld ? nil : SRDuelDealView.follow, value: grains.value?.stats)
    }
}

/// 把手的键盘、读屏，和什么时候看得见。
private struct SRDuelHandleKeys: ViewModifier {
    @ObservedObject var director: SRDuelDirector
    let deal: SRDuelDirector.Deal, j: Int
    var focused: FocusState<Int?>.Binding
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .focusable(director.canDeal)
            .focused(focused, equals: j)
            .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
                director.nudgeHandle(j, by: press.key == .rightArrow ? 1 : -1)
                return .handled
            }
            .accessibilityElement()
            .accessibilityLabel(j == 0 ? "生命和体力之间" : "体力和幸运之间")
            .accessibilityValue(SRDuelLines.spoken(deal.stats))
            .accessibilityAdjustableAction { way in
                switch way {
                case .increment: director.nudgeHandle(j, by: 1)
                case .decrement: director.nudgeHandle(j, by: -1)
                @unknown default: break
                }
            }
            .opacity(director.canDeal ? 1 : 0)
            .animation(reduceMotion ? nil : .duelEase(0.2), value: director.canDeal)
    }
}

// MARK: 光点

@MainActor final class SRDuelGrainModel: ObservableObject {
    @Published var value: SRDuelGrains?
    /// 画面用的钟，光点一闪一闪照它走。
    var now = 0.0

    /// 从三个小图标里各挑一把点。
    static func shapes(_ count: Int) -> [DGStat: [(x: Double, y: Double)]] {
        var out: [DGStat: [(x: Double, y: Double)]] = [:]
        for stat in DGStat.allCases {
            let path = SRDuelStatShape(stat: stat).path(in: CGRect(x: 0, y: 0, width: 48, height: 48))
            out[stat] = SRDuelGlyph.points(count) { path.contains(CGPoint(x: Double($0) + 0.5, y: Double($1) + 0.5)) }
        }
        return out
    }
}

/// 所有光点画在这一整张上，铺满全屏。
struct SRDuelGrainLayer: View {
    @ObservedObject var grains: SRDuelGrainModel
    let isLight: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, _ in
            guard let g = grains.value, g.isBroken, g.gone < 1 else { return }
            if isLight { seal(context, g) }
            var layer = context
            layer.blendMode = isLight ? .normal : .plusLighter
            var spots: [DGStat: GraphicsContext.ResolvedImage] = [:]
            for stat in DGStat.allCases { if let image = SRDuelSpark.image(stat, isLight: isLight) { spots[stat] = context.resolve(Image(decorative: image, scale: 1)) } }
            for grain in g.grains where grain.state != .waiting {
                let look = g.look(grain, at: grains.now, isStill: reduceMotion)
                guard look.opacity > 0.01, let spot = spots[grain.stat] else { continue }
                layer.opacity = look.opacity
                layer.draw(spot, in: CGRect(x: grain.x - look.radius, y: grain.y - look.radius, width: look.radius * 2, height: look.radius * 2))
            }
        }
    }

    /// 亮纸上：每个小图形底下垫一个同色的实心，外面一圈深墨，颜色没动，靠这圈墨和纸分开。
    private func seal(_ context: GraphicsContext, _ g: SRDuelGrains) {
        let size = g.bar.figure, wide = size < 18 ? 1.7 : 2.2
        for isFill in [false, true] {
            for i in 0..<g.bar.points where g.ink[i] > 0 {
                let stat = SRDuelBar.stat(i, g.stats), at = g.seat(i)
                // 图标本身没有占满 24 格，照它自己的长边放大。
                let raw = SRDuelStatShape(stat: stat).path(in: CGRect(x: 0, y: 0, width: 24, height: 24)), box = raw.boundingRect, k = size / max(1, Double(max(box.width, box.height)))
                let path = raw.applying(CGAffineTransform(translationX: at.x, y: at.y).scaledBy(x: k, y: k).translatedBy(x: -box.midX, y: -box.midY))
                var layer = context
                layer.opacity = g.ink[i] * (1 - g.gone)
                if isFill { layer.fill(path, with: .color(Color(duel: SRDuelInk.tint(stat, isLight: true).main))) } else {
                    layer.stroke(path, with: .color(Color(duel: SRDuelInk.edge)), style: StrokeStyle(lineWidth: wide * 2, lineJoin: .round))
                }
            }
        }
    }
}

/// 一粒光：中间亮、边上化开。亮底上是实的一点。画一次，留着用。
@MainActor private enum SRDuelSpark {
    private static var made: [String: CGImage] = [:]

    static func image(_ stat: DGStat, isLight: Bool) -> CGImage? {
        let key = "\(stat.rawValue)\(isLight)"
        if let old = made[key] { return old }
        let n = 32, tint = SRDuelInk.tint(stat, isLight: isLight), main = SRGroundRGB(hex: tint.main), bright = SRGroundRGB(hex: tint.bright)
        func stop(_ c: SRGroundRGB, _ a: Double) -> CGColor { CGColor(srgbRed: c.r / 255, green: c.g / 255, blue: c.b / 255, alpha: a) }
        let stops: [(Double, CGColor)] = isLight
            ? [(0, stop(bright, 1)), (0.42, stop(main, 1)), (0.56, stop(main, 1)), (0.72, stop(main, 0)), (1, stop(main, 0))]
            : [(0, stop(bright, 1)), (0.22, stop(bright, 1)), (0.34, stop(main, 0.816)), (0.6, stop(main, 0.188)), (1, stop(main, 0))]
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let gradient = CGGradient(colorsSpace: space, colors: stops.map(\.1) as CFArray, locations: stops.map { CGFloat($0.0) }),
              let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let middle = CGPoint(x: n / 2, y: n / 2)
        c.drawRadialGradient(gradient, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(n) / 2, options: [])
        let image = c.makeImage()
        made[key] = image
        return image
    }
}

// MARK: 纸条

/// 先躺在宠物脚前，推到你手里才立起来。
struct SRDuelPaper: View {
    let paper: SRDuelDirector.Paper, ink: SRDuelInk
    @ObservedObject var director: SRDuelDirector
    let size: CGSize
    @ScaledMetric(relativeTo: .title3) private var type: CGFloat = 21

    var body: some View {
        let wide = min(334, size.width - 48)
        // 示范：轻轻颠一下，说「收下我」。
        let nudge = paper.isMine ? max(0, sin((director.hint ?? 0) / SRDuelLayout.hintLength * .pi)) * 6 : 0
        SRDuelAtMost(height: size.height * 0.46) {
            Text(SRWrap.fold(paper.text, per: (wide - 44) / type)).font(.system(size: type, weight: .semibold)).lineSpacing(SRDuelFont.spacing(type, SRDuelType.clue)).multilineTextAlignment(.center)
                .minimumScaleFactor(0.4)
                .duelLine(type, SRDuelType.clue)
                .foregroundStyle(Color(duel: SRDuelInk.paperInk))
        }
        .padding(22)
        .frame(width: wide)
        .background { Rectangle().fill(Color(duel: SRDuelInk.paper)).shadow(color: .black.opacity(paper.isMine ? 0.333 : 0.267), radius: paper.isMine ? 20 : 7, y: paper.isMine ? 18 : 5) }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { director.paperSize = $0 }
        .scaleEffect(x: paper.scale, y: paper.scale * paper.scaleY)
        .rotationEffect(.degrees(paper.degrees))
        .rotation3DEffect(.degrees(paper.tilt), axis: (x: 1, y: 0, z: 0), perspective: wide / 900)
        .opacity(paper.isVisible ? 1 : 0)
        .position(x: paper.x, y: paper.y - nudge)
        .allowsHitTesting(false)
        .accessibilityHidden(!paper.isMine)
        .accessibilityLabel(paper.text)
    }
}

/// 最高到这里；再高就让里面的字自己缩小。放得下的时候几行字差不多长，不在最后剩一两个字，和网页的 text-wrap: balance 一样。
struct SRDuelAtMost: Layout {
    var height: CGFloat
    /// 纸条跟着宠物走时每一帧都来问，同样宽只量一次。
    func makeCache(subviews: Subviews) -> [CGFloat: CGSize] { [:] }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGSize]) -> CGSize {
        guard let one = subviews.first else { return .zero }
        let want = one.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        guard want.height <= height else { return one.sizeThatFits(ProposedViewSize(width: proposal.width, height: height)) }
        guard let width = proposal.width, width.isFinite, width > 0 else { return want }
        if let known = cache[width] { return known }
        // 行数不变，最窄能收到多窄。
        var low: CGFloat = 0, high = min(width, want.width.rounded(.up))
        while high - low > 1 {
            let middle = (low + high) / 2
            if one.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height <= want.height + 0.5 { high = middle } else { low = middle }
        }
        let snug = CGSize(width: min(width, high.rounded(.up)), height: want.height)
        cache[width] = snug
        return snug
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGFloat: CGSize]) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size))
    }
}

// MARK: 开场白

/// 「跟我摇骰子 / 决定你的点数」，一个字一个字弹起来；扔出去就往下沉着散掉。
struct SRDuelLeadView: View {
    let lines: [String], ink: SRDuelInk, width: CGFloat, isGone: Bool
    @State private var start: Date?
    @State private var isSettled = false
    @ScaledMetric(relativeTo: .largeTitle) private var type: CGFloat = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // 最长那一行也要放得下；再大就压到骰子了。
        let fit = SRPetTalk.lead(lines, width: Double(width), type: Double(type), measure: SRPetRuler.ems(lines.joined(), letter: 24, weight: .heavy)), size = CGFloat(fit.size)
        TimelineView(.animation(paused: reduceMotion || isSettled || start == nil)) { time in
            let t: Double = reduceMotion || isSettled ? .infinity : start.map { time.date.timeIntervalSince($0) } ?? 0
            VStack(spacing: 0) {
                ForEach(Array(fit.lines.enumerated()), id: \.offset) { j, line in
                    HStack(spacing: 0) {
                        ForEach(Array(line.enumerated()), id: \.offset) { i, letter in
                            let p = SRDuelLead.pose(at: t - SRDuelLead.delay(line: j, index: i))
                            Text(String(letter)).font(SRDuelFont.heavy(size, letter)).fixedSize().frame(height: size * SRDuelType.lead)
                                .modifier(SRDuelSpring(em: Double(size), y: p.y, skew: p.skew, scaleY: p.scaleY))
                                .blur(radius: p.blur)
                                .opacity(p.opacity)
                        }
                    }
                }
            }
        }
        .foregroundStyle(Color(duel: ink.ink))
        .frame(width: width).duelLowShade(ink)
        // 沉下去 0.3 秒，淡掉 0.22 秒，各走各的。
        .offset(y: isGone ? 26 : 0)
        .animation(reduceMotion ? nil : .easeIn(duration: 0.3), value: isGone)
        .opacity(isGone ? 0 : 1)
        .animation(reduceMotion ? nil : .duelEase(0.22), value: isGone)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.joined(separator: "，"))
        .accessibilityHidden(isGone)
        .task {
            start = Date()
            let last = SRDuelLead.delay(line: max(lines.count, SRPetTalk.rows), index: lines.map(\.count).max() ?? 0) + SRDuelLead.length
            try? await Task.sleep(for: .seconds(last))
            if !Task.isCancelled { isSettled = true }
        }
    }
}

/// 绕着字脚拉长、歪、往上顶。y 是几个字高，字高就是字号。
private struct SRDuelSpring: GeometryEffect {
    var em: Double, y: Double, skew: Double, scaleY: Double
    func effectValue(size: CGSize) -> ProjectionTransform {
        let foot = CGAffineTransform(translationX: -size.width / 2, y: -size.height)
        let bend = CGAffineTransform(a: 1, b: CGFloat(tan(skew * .pi / 180)), c: 0, d: CGFloat(scaleY), tx: 0, ty: 0)
        let back = CGAffineTransform(translationX: size.width / 2, y: size.height + CGFloat(em * y))
        return ProjectionTransform(foot.concatenating(bend).concatenating(back))
    }
}
#endif
