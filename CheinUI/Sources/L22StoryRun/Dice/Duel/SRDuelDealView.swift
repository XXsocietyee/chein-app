#if canImport(UIKit)
import SwiftUI

// MARK: 分点

/// 三个大数字，一条横杠，两个把手。
struct SRDuelDealView: View {
    @ObservedObject var director: SRDuelDirector
    let deal: SRDuelDirector.Deal
    @GestureState private var isTouching = false
    @State private var grabbed: Int?
    /// 外接键盘现在管哪个把手；手拨过哪个就是哪个。
    @FocusState private var focused: Int?
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 44
    @ScaledMetric(relativeTo: .subheadline) private var label: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            numbers
            bar
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.dealFrame = $0 }
        .onChange(of: isTouching) { _, on in
            director.isTouchingBar = on
            if !on { grabbed = nil }
        }
    }

    private var shown: DGStats {
        guard let t = deal.poured else { return deal.stats }
        return SRDuelBar.counted(deal.bar.landed(at: t), deal.stats)
    }

    private var numbers: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(DGStat.allCases, id: \.self) { stat in
                VStack(spacing: 7) {
                    Text("\(shown[stat])").font(.system(size: min(figure, 76), weight: .heavy)).monospacedDigit().tracking(min(figure, 76) * -0.03).duelLine(min(figure, 76))
                    HStack(spacing: 5) {
                        SRDuelStatIcon(stat: stat).frame(width: 17, height: 17)
                        Text(Self.name(stat)).font(.system(size: label, weight: .semibold)).duelLine(label)
                    }
                }
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(Color(duel: director.ink.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SRDuelLines.spoken(deal.stats))
    }

    private var bar: some View {
        let shape = deal.bar, ends = shape.handles(deal.stats)
        return ZStack(alignment: .topLeading) {
            ForEach(0..<shape.points, id: \.self) { cell($0) }
            ForEach(0..<2, id: \.self) { j in handle(j, at: j == 0 ? ends.first : ends.second) }
        }
        .frame(width: shape.width, height: 56, alignment: .topLeading)
        .contentShape(Rectangle())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.barFrame = $0 }
        .gesture(drag, including: director.canDeal ? .all : .none)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($isTouching) { _, on, _ in on = true }
            .onChanged { g in
                let j = grabbed ?? deal.bar.nearest(to: Double(g.startLocation.x), stats: deal.stats)
                if grabbed == nil { grabbed = j; focused = j }
                // 光按住不算拨，挪了才动。
                if g.translation != .zero { director.moveHandle(j, to: deal.bar.value(at: Double(g.location.x))) }
            }
            .onEnded { _ in grabbed = nil }
    }

    @ViewBuilder private func cell(_ i: Int) -> some View {
        let shape = deal.bar, x = shape.left + Double(i) * shape.unit + 1, wide = max(1, shape.unit - 2), color = Color(duel: SRDuelInk.bar(SRDuelBar.stat(i, deal.stats)))
        let die = director.die.onScreen
        let dx = die.x - (Double(director.barFrame.minX) + x - 1 + shape.unit / 2), dy = die.y - (Double(director.barFrame.minY) + 28)
        if let pose = shape.pose(i, at: deal.poured ?? .infinity, dx: dx, dy: dy) {
            let isFlying = pose.y != 0
            RoundedRectangle(cornerRadius: isFlying ? 9 : 3).fill(color)
                .frame(width: wide, height: 28)
                // 飞着的时候周围一圈光，先往外多铺三点再化开。
                .background { if isFlying { RoundedRectangle(cornerRadius: 12).fill(color).padding(-3).blur(radius: 7) } }
                .animation(reduceMotion ? nil : .duelEase(0.12), value: deal.stats)
                .scaleEffect(x: pose.scaleX, y: pose.scaleY)
                .offset(x: x + pose.x, y: 14 + pose.y)
                .accessibilityHidden(true)
        }
    }

    private func handle(_ j: Int, at x: Double) -> some View {
        let slide = (director.hint.map { SRDuelLayout.hintSlide($0) } ?? 0) * (j == 0 ? 1 : -1)
        return Capsule().fill(Color(duel: director.ink.ink))
            .frame(width: 14, height: 48)
            .background { Capsule().fill(Color(duel: director.ink.sky)).padding(-3) }
            // 不会动就一直亮一圈，说的是同一件事：拨我。
            .overlay { if reduceMotion, deal.isReady { Capsule().strokeBorder(Color(duel: director.ink.accent), lineWidth: 3).padding(-4) } }
            .frame(width: 44, height: 56)
            .contentShape(Rectangle())
            .focusable(director.canDeal)
            .focused($focused, equals: j)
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
            .opacity(deal.isReady ? 1 : 0)
            .animation(reduceMotion ? nil : .duelEase(0.18), value: deal.isReady)
            .offset(x: x - 22 + slide)
    }

    private static func name(_ stat: DGStat) -> String { switch stat { case .hp: "生命"; case .stamina: "体力"; case .luck: "幸运" } }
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
            Text(paper.text).font(.system(size: type, weight: .semibold)).lineSpacing(SRDuelFont.spacing(type, SRDuelType.clue)).multilineTextAlignment(.center)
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
        let longest = CGFloat(max(1, lines.map(\.count).max() ?? 1)), size = min(type, 42, width / longest * 0.98)
        TimelineView(.animation(paused: reduceMotion || isSettled || start == nil)) { time in
            let t: Double = reduceMotion || isSettled ? .infinity : start.map { time.date.timeIntervalSince($0) } ?? 0
            VStack(spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { j, line in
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
            let last = SRDuelLead.delay(line: lines.count, index: lines.map(\.count).max() ?? 0) + SRDuelLead.length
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
