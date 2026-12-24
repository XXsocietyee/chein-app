import CheinAssets
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 做完的一站：没有站名，没有框。行首外面一个小记号，后面是玩家的答案或写过的话。
public struct StoryStopMark: View {
    private let stop: StoryStop
    public init(stop: StoryStop) { self.stop = stop }

    public var body: some View {
        if case .done(let answer) = stop.state { StoryEchoBody(name: stop.name, answer: answer) }
    }
}

struct StoryEchoBody: View {
    let name: String, answer: StoryAnswer
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) { StoryEchoDot().offset(x: StoryEchoMetrics.markX, y: StoryEchoMetrics.markY(scale: unit)) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(name)
    }

    @ViewBuilder private var content: some View {
        switch answer {
        case .said(let all) where !all.isEmpty:
            VStack(alignment: .leading, spacing: 0) {
                done(line: StoryEchoMetrics.doneSize).padding(.top, StoryEchoMetrics.doneTop).padding(.bottom, StoryEchoMetrics.doneBelow)
                ForEach(Array(all.enumerated()), id: \.offset) { i, one in
                    let after = StoryEndingText.paragraphs(one.after), isEnd = i == all.count - 1
                    StoryInkView(echo: one, size: (one.fontSize ?? 26) * unit)
                        .padding(.bottom, isEnd && after.isEmpty ? 0 : StoryEchoMetrics.inkBelow)
                    ForEach(Array(after.enumerated()), id: \.offset) { n, text in
                        StoryEchoParagraph(text: text, below: isEnd && n == after.count - 1 ? StoryEchoMetrics.lastBelow - StoryEchoMetrics.pageBelow : nil, revealed: true)
                    }
                }
            }
        case .text(let text):
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: StoryEchoMetrics.doneInset) { answerText(text).fixedSize(); done() }
                VStack(alignment: .leading, spacing: 0) { answerText(text); done().padding(.leading, StoryEchoMetrics.doneInset) }
            }
            .frame(minHeight: StoryEchoMetrics.answerLine * unit)
            .accessibilityElement(children: .combine)
        case .image(let url):
            VStack(alignment: .leading, spacing: 0) {
                CheinAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { skin.inkSoft.opacity(0.2) }
                }
                    .frame(width: StoryEchoMetrics.picture.width, height: StoryEchoMetrics.picture.height)
                    .clipShape(RoundedRectangle(cornerRadius: StoryEchoMetrics.pictureRadius(skin.look)))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(StoryEchoCopy.picked.text(lang))
                    .accessibilityAddTraits(.isImage)
                done(line: StoryEchoMetrics.doneLine).padding(.leading, StoryEchoMetrics.doneInset)
            }
        case .said, .none: done(line: StoryEchoMetrics.doneLine).padding(.leading, StoryEchoMetrics.doneInset)
        }
    }

    private func answerText(_ text: String) -> some View {
        Text(text).font(skin.fixedBody(StoryEchoMetrics.answerSize * unit)).fontWeight(.semibold).foregroundStyle(skin.ink)
            .lineSpacing((StoryEchoMetrics.answerLine - StoryEchoMetrics.answerSize * 1.2) * unit)
    }
    /// `line`：自己占一行时这一行多高；跟在答案后面时不管高。
    private func done(line: Double? = nil) -> some View {
        Text(StoryEchoCopy.done.text(lang)).font(.system(size: unit * StoryEchoMetrics.doneSize, weight: .medium)).foregroundStyle(skin.ink.opacity(0.5))
            .frame(height: line.map { CGFloat($0) * unit })
    }
}

/// 回声、支线、结局里的正文，和故事页的正文同一种字。
struct StoryEchoParagraph: View {
    let text: String
    /// 后面空多少；nil 是平常的段距。
    var below: Double?
    /// 从题里带回来的、支线自己的话，网页都是直接在那里，不再一个字一个字出来。
    var revealed = false
    @Environment(\.storySkin) private var skin
    var body: some View { StoryTextView(text: text, revealed: revealed).padding(.bottom, below ?? StoryTextMetrics(look: skin.look, pal: skin.pal).gap) }
}

private struct StoryEchoMarksKey: EnvironmentKey { static let defaultValue = StoryEchoMarks.none }
extension EnvironmentValues {
    var storyEchoMarks: StoryEchoMarks { get { self[StoryEchoMarksKey.self] } set { self[StoryEchoMarksKey.self] = newValue } }
}

/// 行首外面那颗小记号，四种材料各一个，加上这一路留下的圈和口。照原型 dot.js 的 `face(4.5)`。
private struct StoryEchoDot: View {
    @Environment(\.storySkin) private var skin
    @Environment(\.storyEchoMarks) private var marks
    var body: some View {
        Canvas { context, size in
            let r = 4.5, c = CGPoint(x: size.width / 2, y: size.height / 2)
            func noise(_ i: Int) -> Double { let v = sin(Double(i) * 127.1 + 311.7) * 43758.5; return v - v.rounded(.down) }
            func disc(_ radius: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)) }
            func ring(_ radius: (Double, Int) -> Double, turns: Double = 1) -> Path {
                var path = Path()
                for j in 0...40 {
                    let a = Double(j) / 40 * 2 * .pi * turns, d = radius(a, j), at = CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d)
                    if j == 0 { path.move(to: at) } else { path.addLine(to: at) }
                }
                return path
            }
            switch skin.look {
            case .stardust:
                context.fill(disc(r * 0.92), with: .color(skin.ink.opacity(0.28)))
                for i in 0..<70 {
                    let a = noise(i) * 2 * .pi, d = pow(noise(i + 500), 0.62) * r, s = (0.5 + noise(i + 70) * 0.9) * 0.6
                    context.fill(Path(ellipseIn: CGRect(x: c.x + cos(a) * d - s, y: c.y + sin(a) * d - s, width: s * 2, height: s * 2)),
                                 with: .color(skin.ink.opacity(0.45 + 0.55 * noise(i + 900))))
                }
            case .paper:
                context.fill(ring { a, _ in r * (0.95 + 0.05 * sin(a * 3 + 1) + 0.03 * sin(a * 7)) }, with: .color(skin.ink))
            case .survival:
                for i in 0..<4 {
                    context.stroke(ring({ _, j in r * (0.97 - Double(i) * 0.24) + (noise(i * 41 + j) - 0.5) * r * 0.16 }, turns: 1.08), with: .color(skin.ink.opacity(0.9)), lineWidth: 1.1)
                }
            case .cyber:
                var glow = context
                glow.addFilter(.shadow(color: skin.ink, radius: 2.5))
                glow.stroke(disc(r * 0.82), with: .color(skin.ink), lineWidth: 1.6)
                glow.fill(disc(r * 0.34), with: .color(skin.ink))
            }
            context.blendMode = .destinationOut
            for i in 0..<marks.nicks {
                let a = Double(i) * 2.4 - 0.7, at = CGPoint(x: c.x + cos(a) * r * 1.02, y: c.y + sin(a) * r * 1.02)
                context.fill(Path(ellipseIn: CGRect(x: at.x - r * 0.3, y: at.y - r * 0.3, width: r * 0.6, height: r * 0.6)), with: .color(.black))
            }
            context.blendMode = .normal
            if marks.ring > 0 {
                var arc = Path()
                arc.addArc(center: c, radius: r * 1.4, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * marks.ring), clockwise: false)
                context.stroke(arc, with: .color(skin.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: skin.look == .paper ? .butt : .round, dash: skin.look == .stardust ? [0.1, r * 0.16] : []))
            }
        }
        .frame(width: StoryEchoMetrics.markSize, height: StoryEchoMetrics.markSize)
        .opacity(0.9)
        .accessibilityHidden(true)
    }
}

// MARK: - 自己断行的一句

/// 每一行单独排，底下能画线，最后一行后面能跟东西而不会单独掉下去。
struct StoryLines<Row: View>: View {
    let text: String, size: Double
    var trailing: Double = 0, alignment: HorizontalAlignment = .leading, spacing: Double = 0
    @ViewBuilder let row: (_ line: String, _ isLast: Bool) -> Row
    @Environment(\.storySkin) private var skin
    @State private var width: CGFloat = 330

    var body: some View {
        let rows = StoryInkLayout.rows(text, fontSize: size, width: width * 0.98, trailing: trailing, measure: StoryInkType.measure(skin.bodyFont))
        VStack(alignment: alignment, spacing: spacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, line in row(line, index == rows.count - 1) }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { width = $0 } }
    }
}

extension StorySkin {
    /// 界面上的字：四套主题都用系统字体。`size` 已经乘过系统字号的倍数。
    static func ui(_ size: Double, _ weight: Font.Weight = .regular, serif: Bool = false) -> Font { .system(size: size, weight: weight, design: serif ? .serif : .default) }  // 验收放行 S10：传进来的字号已经按系统字号放大过
    /// 已经按系统字号放大过的正文字体。
    func fixedBody(_ size: Double) -> Font { bodyFont.map { .custom($0, fixedSize: size) } ?? .system(size: size) }  // 验收放行 S10：传进来的字号已经按系统字号放大过
}

// MARK: - 支线

/// 支线：正文里的一行字，底下那道线是活的。做完以后变成回声，再接一句 `gift`。
/// `cued`：轮到它了，自己示范一次，五秒没动再示范一次。
public struct StorySideRow: View {
    private let side: StorySide, cued: Bool, onOpen: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var cuedAt: Date?

    public init(side: StorySide, onOpen: @escaping () -> Void) { self.init(side: side, cued: false, onOpen: onOpen) }
    public init(side: StorySide, cued: Bool, onOpen: @escaping () -> Void) { self.side = side; self.cued = cued; self.onOpen = onOpen }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(side.lines.enumerated()), id: \.offset) { StoryEchoParagraph(text: $0.element, revealed: true) }
            if side.done {
                StoryEchoBody(name: side.name, answer: side.answer).padding(.bottom, StoryEchoMetrics.pageBelow).transition(.opacity)
                if !side.gift.isEmpty { StoryEchoParagraph(text: side.gift, revealed: true).transition(giftIn) }
            } else {
                entry
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.52), value: side.done)
        .onChange(of: cued, initial: true) { cuedAt = cued ? .now : nil }
    }

    private var giftIn: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity.combined(with: .offset(y: StorySideLook.giftRise)).animation(.easeOut(duration: StorySideLook.giftTime).delay(StorySideLook.giftDelay))
    }

    private var entry: some View {
        Button { cuedAt = nil; onOpen() } label: {
            StoryLines(text: side.name, size: StorySideLook.size * unit, trailing: 26 * unit) { line, isLast in
                HStack(spacing: StorySideLook.arrowGap * unit) {
                    Text(line).font(skin.fixedBody(StorySideLook.size * unit)).fontWeight(.semibold).foregroundStyle(skin.ink).fixedSize()
                        .background(alignment: .bottom) {
                            StorySideThread(cuedAt: cuedAt).frame(height: StorySideLook.band).offset(y: StorySideLook.underText)
                        }
                        // 城市：整行字和灯管一起发光。
                        .shadow(color: skin.look == .cyber ? skin.accent : .clear, radius: skin.look == .cyber ? 5 : 0)
                    if isLast { StorySideArrow(cuedAt: cuedAt, unit: unit) }
                }
                .frame(minHeight: StorySideLook.line * unit)
            }
            .padding(.vertical, StorySideLook.inset)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.storyPress)
        .accessibilityLabel(StoryEchoCopy.side(side.name).text(lang))
        .padding(.top, StorySideLook.above)
        .padding(.bottom, StorySideLook.below)
    }
}

/// 名字后面的箭头，一直轻轻往前探。减弱动态时不动，轮到它就画粗一点。
private struct StorySideArrow: View {
    let cuedAt: Date?, unit: Double
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var since = Date.now

    var body: some View {
        // 方块转 45 度以后，尖角在正右边。
        let side = StorySideLook.arrowSide * unit, stroke = StorySideLook.arrowStroke * unit, root = 2.0.squareRoot()
        let half = (side - stroke / 2) / root, tip = side / 2 + side / root - stroke / 2 * root, top = stroke
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { clock in
            let t = clock.date.timeIntervalSince(since), shown = StorySideDemo.frame(at: cuedAt.map { clock.date.timeIntervalSince($0) })
            Path { p in
                p.move(to: CGPoint(x: tip - half, y: top)); p.addLine(to: CGPoint(x: tip, y: top + half)); p.addLine(to: CGPoint(x: tip - half, y: top + half * 2))
            }
            .stroke(skin.ink, style: StrokeStyle(lineWidth: reduceMotion && cuedAt != nil ? stroke * 1.6 : stroke, lineCap: .butt, lineJoin: .miter))
            .offset(x: reduceMotion ? 0 : max(StorySideLook.arrow(at: t), shown.arrow))
        }
        .frame(width: tip + stroke, height: half * 2 + stroke * 2)
        .accessibilityHidden(true)
    }
}

/// 名字底下那道线：星尘是一串走着的光点，纸本是一笔朱砂，末世是一道白的反光，城市是一根灯管。只有星尘那串自己会走，其余轮到时才亮一遍。
private struct StorySideThread: View {
    let cuedAt: Date?
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // 不会自己动的三种，没轮到就不用逐帧画。
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || (skin.look != .stardust && cuedAt == nil))) { clock in
            let time = reduceMotion ? 0 : clock.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            let sweep = reduceMotion ? nil : StorySideDemo.frame(at: cuedAt.map { clock.date.timeIntervalSince($0) }).sweep
            Canvas { context, size in
                paint(context, size, time, strong: reduceMotion && cuedAt != nil) // 减弱动态：轮到时只是更粗更亮
                if let sweep { // 示范：从左到右亮一遍
                    let band = 54.0, x = -band + (size.width + band * 2) * sweep
                    context.drawLayer { layer in
                        layer.clip(to: Path(CGRect(x: x - band / 2, y: 0, width: band, height: size.height)))
                        paint(layer, size, time, strong: true)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func paint(_ context: GraphicsContext, _ size: CGSize, _ time: Double, strong: Bool) {
        let w = size.width, mid = size.height - 3, color = Color(StorySideLook.thread(skin.base))
        switch skin.look {
        case .stardust:
            let step = StorySideLook.dotStep, r = strong ? 1.9 : StorySideLook.dotRadius
            let shift = (time * StorySideLook.dotSpeed).truncatingRemainder(dividingBy: step)
            var dots = Path()
            for x in stride(from: shift - step / 2, to: w, by: step) where x > r { dots.addEllipse(in: CGRect(x: x - r, y: mid - r, width: r * 2, height: r * 2)) }
            context.fill(dots, with: .color(color))
        case .paper:
            let k = w / 200, thick = strong ? 1.2 : 0
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * k, y: y) }
            var stroke = Path()
            stroke.move(to: at(0, 3.6))
            stroke.addCurve(to: at(98, 2.9 - thick), control1: at(30, 1.7), control2: at(60, 4.7))
            stroke.addCurve(to: at(200, 3.3 - thick / 2), control1: at(136, 1.1), control2: at(160, 1.6))
            stroke.addLine(to: at(199, 4.7))
            stroke.addCurve(to: at(96, 4.5 + thick / 2), control1: at(160, 3.4), control2: at(130, 5.2))
            stroke.addCurve(to: at(1, 5), control1: at(62, 3.8), control2: at(30, 3.6))
            stroke.closeSubpath()
            context.fill(stroke, with: .color(color))
        case .survival:
            let height = strong ? 4.0 : 3.0, bar = Path(CGRect(x: 0, y: size.height - height, width: w, height: height))
            context.fill(bar, with: .linearGradient(Gradient(stops: [.init(color: color.opacity(0), location: 0), .init(color: color.opacity(0.85), location: 0.08), .init(color: color.opacity(0.5), location: 0.4),
                                                                     .init(color: color.opacity(0.9), location: 0.7), .init(color: color.opacity(0), location: 1)]),
                                                    startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
        case .cyber:
            let height = strong ? 3.0 : 2.0
            context.fill(Path(CGRect(x: 0, y: size.height - height, width: w, height: height)), with: .color(color))
        }
    }
}
