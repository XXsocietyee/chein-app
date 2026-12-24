#if canImport(UIKit)
import SwiftUI

// MARK: 分点

/// 三颗实心图形各配一个大数字，下面一根分三段的条，两根把手站在交界。飞着的光画在 SRDuelGrainLayer 上，别的都在这里。
struct SRDuelDealView: View {
    @ObservedObject var director: SRDuelDirector
    let deal: SRDuelDirector.Deal
    @GestureState private var isTouching = false
    @State private var grabbed: Int?
    /// 外接键盘现在管哪个把手；手拨过哪个就是哪个。
    @FocusState private var focused: Int?

    var body: some View {
        VStack(spacing: 8) {
            SRDuelNumbers(grains: director.grains, deal: deal, ink: director.ink)
            bar
        }
        .background { SRDuelFigureLayer(grains: director.grains).allowsHitTesting(false).accessibilityHidden(true) }
        .onChange(of: isTouching) { _, on in
            guard !on else { return }
            grabbed = nil
            director.releaseHandle()
        }
    }

    private var bar: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<2, id: \.self) { j in SRDuelHandle(grains: director.grains, deal: deal, j: j, ink: director.ink).modifier(handled(j)) }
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
}

/// 三个大数字和下面的名字。站在自己那颗图形右边，跟着图形走。
private struct SRDuelNumbers: View {
    @ObservedObject var grains: SRDuelGrainModel
    let deal: SRDuelDirector.Deal, ink: SRDuelInk
    @ScaledMetric(relativeTo: .subheadline) private var label: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let columns = deal.bar.columns(deal.stats), shown = deal.counted ?? deal.stats
        ZStack(alignment: .topLeading) {
            ForEach(Array(DGStat.allCases.enumerated()), id: \.element) { i, stat in
                column(stat, shown[stat], width: CGFloat(columns[i].width))
                    // 图形蹦出来，数字才跟着出来；一点都没分到的暗着。
                    .opacity(shade(i, stat))
                    .animation(reduceMotion ? nil : .duelEase(0.2), value: shade(i, stat))
                    .offset(x: CGFloat(left(i, columns)))
            }
        }
        .frame(width: CGFloat(deal.bar.width), height: CGFloat(SRDuelBar.rise) - 8, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SRDuelLines.spoken(deal.stats))
    }

    private func left(_ i: Int, _ columns: [(center: Double, width: Double)]) -> Double {
        grains.value.map { $0.figure(i).x - deal.bar.icon / 2 } ?? columns[i].center - columns[i].width / 2
    }
    private func shade(_ i: Int, _ stat: DGStat) -> Double {
        if deal.isReady { return deal.stats[stat] > 0 ? 1 : 0.45 }
        return grains.value?.heads[i].isOn == true ? 1 : 0
    }

    private func column(_ stat: DGStat, _ value: Int, width: CGFloat) -> some View {
        let size = min(label, 20)
        return ZStack(alignment: .topLeading) {
            SRDuelReel(value: value, size: CGFloat(deal.bar.figure), color: SRSolidTone.figure(stat, isLight: ink.isLight).hex)
                .offset(x: CGFloat(deal.bar.figureAt) + 2)
            Text(Self.name(stat)).font(.system(size: size, weight: .semibold)).lineLimit(1).fixedSize()
                .foregroundStyle(Color(duel: ink.ink))
                .frame(width: width, height: 17)
                .offset(y: 60)
        }
        .frame(width: width, height: CGFloat(SRDuelBar.rise) - 8, alignment: .topLeading)
    }

    private static func name(_ stat: DGStat) -> String { switch stat { case .hp: "HP"; case .stamina: "体力"; case .luck: "幸运" } }
}

/// 数字是一卷：涨了往上翻，少了往下翻。
private struct SRDuelReel: View {
    let value: Int, size: CGFloat, color: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let row: CGFloat = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<11, id: \.self) { n in
                Text("\(n)").font(.system(size: size, weight: .heavy)).monospacedDigit().tracking(size * -0.03).lineLimit(1).fixedSize()
                    .frame(height: Self.row)
            }
        }
        .fixedSize()
        .padding(.trailing, 5)
        .foregroundStyle(Color(duel: color))
        .offset(y: -Self.row * CGFloat(min(10, max(0, value))))
        .animation(reduceMotion ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.22), value: value)
        .frame(height: Self.row, alignment: .top)
        .clipped()
    }
}

/// 三颗图形和下面那根条。画在压暗的那一层上面，颜色不被它盖住。
private struct SRDuelFigureLayer: View {
    @ObservedObject var grains: SRDuelGrainModel
    /// 往外多画一圈，光、影子和出发时往上飘的都在里面。
    private static let side = 24.0, head = 48.0, foot = 12.0

    var body: some View {
        Canvas { context, _ in
            guard let g = grains.value else { return }
            var c = context
            c.translateBy(x: CGFloat(Self.side), y: CGFloat(Self.head + g.lift))
            let middle = SRDuelBar.rise + SRDuelBar.height / 2, wide = g.bar.unit - SRDuelBar.seam
            for i in g.cells.indices {
                let b = g.block(i), tall = SRDuelBar.thick * b.tall
                SRSolid.cell(c, g.cells[i].stat, in: CGRect(x: b.left, y: middle - tall / 2, width: b.width, height: tall),
                             wide: wide, tall: SRDuelBar.thick, unit: SRDuelBar.grid, look: g.look, isLight: g.isLight, opacity: b.opacity)
            }
            for j in g.heads.indices {
                let f = g.figure(j)
                SRSolid.draw(c, g.heads[j].stat, at: CGPoint(x: f.x, y: SRDuelBar.middle), size: g.bar.icon, look: g.look, isLight: g.isLight,
                             scale: f.scale, radians: f.radians, opacity: f.opacity, flash: f.flash)
            }
        }
        .padding(EdgeInsets(top: CGFloat(-Self.head), leading: CGFloat(-Self.side), bottom: CGFloat(-Self.foot), trailing: CGFloat(-Self.side)))
    }
}

/// 一根把手：同一叠材质的一块，里面左右各一个箭头，哪边动不了哪边淡。
private struct SRDuelHandle: View {
    @ObservedObject var grains: SRDuelGrainModel
    let deal: SRDuelDirector.Deal, j: Int, ink: SRDuelInk
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var display

    var body: some View {
        let g = grains.value, x = (g?.handleX(j) ?? 0) + (g?.sway ?? 0), isHeld = deal.held == j
        ZStack(alignment: .topLeading) {
            if let image = SRSolid.handle(ink: ink.ink, look: ink.look, isLight: ink.isLight, form: Self.form, wide: 44, tall: SRDuelBar.height, unit: SRDuelBar.grid, display: Double(display)) {
                Image(decorative: image, scale: display).resizable().frame(width: 44, height: CGFloat(SRDuelBar.height))
            }
            arrow([(8, 3.5), (3.5, 8), (8, 12.5)], isOn: deal.bar.canMove(j, by: -1, deal.stats)).offset(x: 11, y: 31)
            arrow([(4, 3.5), (8.5, 8), (4, 12.5)], isOn: deal.bar.canMove(j, by: 1, deal.stats)).offset(x: 22.5, y: 31)
        }
        .frame(width: 44, height: CGFloat(SRDuelBar.height), alignment: .topLeading)
        .scaleEffect(isHeld ? 1.1 : 1)
        .animation(reduceMotion ? nil : .linear(duration: 0.08), value: isHeld)
        .opacity(1 - (g?.gone ?? 0))
        .offset(x: CGFloat(x) - 22, y: CGFloat(g?.lift ?? 0))
    }

    /// 箭头写在 12 × 16 的格子里，画成 10.5 × 14。
    private func arrow(_ points: [(Double, Double)], isOn: Bool) -> some View {
        Path { p in p.addLines(points.map { CGPoint(x: $0.0 * 0.875, y: $0.1 * 0.875) }) }
            .stroke(Color(duel: ink.bg), style: StrokeStyle(lineWidth: 2.45, lineCap: .round, lineJoin: .round))
            .frame(width: 10.5, height: 14)
            .opacity(isOn ? 1 : 0.22)
            .animation(reduceMotion ? nil : .linear(duration: 0.15), value: isOn)
    }

    private static let form = SRSolidTone.block(wide: SRDuelBar.knobWide, tall: SRDuelBar.knobTall, radius: SRDuelBar.knobRadius)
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
            .accessibilityLabel(j == 0 ? "HP 和体力之间" : "体力和幸运之间")
            .accessibilityValue(SRDuelLines.spoken(deal.stats))
            .accessibilityAdjustableAction { way in
                switch way {
                case .increment: director.nudgeHandle(j, by: 1)
                case .decrement: director.nudgeHandle(j, by: -1)
                @unknown default: break
                }
            }
            .opacity(deal.isReady ? 1 : 0)   // 等服务器的时候也站在原处
            .animation(reduceMotion ? nil : .linear(duration: 0.2), value: deal.isReady)
    }
}

// MARK: 飞着的光

@MainActor final class SRDuelGrainModel: ObservableObject {
    @Published var value: SRDuelGrains?
}

/// 骰子碎成的光，铺满全屏。飞到图形上就没了，停稳以后这一层是空的。
struct SRDuelGrainLayer: View {
    @ObservedObject var grains: SRDuelGrainModel
    let isLight: Bool

    var body: some View {
        Canvas { context, _ in
            guard let g = grains.value, !g.grains.isEmpty else { return }
            var spots: [DGStat: GraphicsContext.ResolvedImage] = [:]
            for stat in DGStat.allCases { if let image = SRDuelSpark.image(stat, isLight: isLight) { spots[stat] = context.resolve(Image(decorative: image, scale: 1)) } }
            for grain in g.grains {
                guard let spot = spots[grain.stat] else { continue }
                context.draw(spot, in: CGRect(x: grain.x - grain.size * 2, y: grain.y - grain.size * 2, width: grain.size * 4, height: grain.size * 4))
            }
        }
    }
}

/// 一粒光：中间亮、边上化开。画一次，留着用。
@MainActor private enum SRDuelSpark {
    private static var made: [String: CGImage] = [:]

    static func image(_ stat: DGStat, isLight: Bool) -> CGImage? {
        let key = "\(stat.rawValue)\(isLight)"
        if let old = made[key] { return old }
        let n = 32, tint = SRDuelInk.tint(stat, isLight: isLight), main = SRGroundRGB(hex: tint.main), bright = SRGroundRGB(hex: tint.bright)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: [bright.cg(), main.cg(), main.cg(0)] as CFArray, locations: [0, 0.35, 1]),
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
