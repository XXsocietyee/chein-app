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
            .overlay(alignment: .topLeading) { StoryEchoDot().offset(x: -20, y: 6 * unit) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(name)
    }

    @ViewBuilder private var content: some View {
        switch answer {
        case .said(let all) where !all.isEmpty:
            VStack(alignment: .leading, spacing: 0) {
                done.padding(.top, 8).padding(.bottom, 10)
                ForEach(Array(all.enumerated()), id: \.offset) { _, one in
                    StoryInkView(echo: one, size: (one.fontSize ?? 26) * unit).padding(.top, 6).padding(.bottom, 22)
                    ForEach(Array(StoryEndingText.paragraphs(one.after).enumerated()), id: \.offset) { StoryEchoParagraph(text: $0.element) }
                }
            }
        case .text(let text):
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { answerText(text).fixedSize(); done }
                VStack(alignment: .leading, spacing: 6) { answerText(text); done }
            }
            .accessibilityElement(children: .combine)
        case .image(let url):
            VStack(alignment: .leading, spacing: 8) {
                CheinAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { skin.inkSoft.opacity(0.2) }
                }
                    .frame(width: 132, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: skin.look == .survival ? 8 : skin.look == .cyber ? 0 : 3))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(StoryEchoCopy.picked.text(lang))
                    .accessibilityAddTraits(.isImage)
                done
            }
        case .said, .none: done
        }
    }

    private func answerText(_ text: String) -> some View {
        Text(text).font(skin.body(16)).fontWeight(.semibold).foregroundStyle(skin.ink)
    }
    private var done: some View {
        Text(StoryEchoCopy.done.text(lang)).font(.caption.weight(.medium)).foregroundStyle(skin.ink.opacity(0.5))
    }
}

/// 回声、支线、结局里的正文，和故事页的正文同一种字。
struct StoryEchoParagraph: View {
    let text: String
    @Environment(\.storySkin) private var skin
    var body: some View { StoryTextView(text: text, revealed: false).padding(.bottom, StoryTextMetrics(look: skin.look, pal: skin.pal).gap) }
}

/// 行首外面那颗小记号，四种材料各一个。照原型 dot.js 的 `face(4.5)`。
private struct StoryEchoDot: View {
    @Environment(\.storySkin) private var skin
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
        }
        .frame(width: 14, height: 14)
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
            ForEach(Array(side.lines.enumerated()), id: \.offset) { StoryEchoParagraph(text: $0.element) }
            if side.done {
                StoryEchoBody(name: side.name, answer: side.answer).transition(.opacity)
                if !side.gift.isEmpty { StoryEchoParagraph(text: side.gift).transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 14))) }
            } else {
                entry
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.52), value: side.done)
        .onChange(of: cued, initial: true) { cuedAt = cued ? .now : nil }
    }

    private var entry: some View {
        Button { cuedAt = nil; onOpen() } label: {
            StoryLines(text: side.name, size: 17 * unit, trailing: 26 * unit, spacing: 4) { line, isLast in
                HStack(spacing: 9 * unit) {
                    Text(line).font(skin.fixedBody(17 * unit)).fontWeight(.semibold).foregroundStyle(skin.ink).fixedSize()
                        .padding(.bottom, 6)
                        .overlay(alignment: .bottom) { StorySideThread(cuedAt: cuedAt).frame(height: 6) }
                    if isLast { StorySideArrow(cuedAt: cuedAt, size: 13 * unit) }
                }
            }
            .padding(.vertical, 9)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(StoryEchoCopy.side(side.name).text(lang))
        .padding(.bottom, 26)
    }
}

private struct StorySideArrow: View {
    let cuedAt: Date?, size: Double
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion || cuedAt == nil)) { clock in
            Image(systemName: "chevron.right").font(.system(size: size, weight: reduceMotion && cuedAt != nil ? .black : .bold)).foregroundStyle(skin.ink)  // 验收放行 S10：同上
                .offset(x: reduceMotion ? 0 : StorySideDemo.frame(at: cuedAt.map { clock.date.timeIntervalSince($0) }).arrow)
        }
    }
}

/// 名字底下那道线：星尘是一串走着的光点，纸本是一笔朱线，末世是一道滑过的反光，城市是一根灯管。
private struct StorySideThread: View {
    let cuedAt: Date?
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { clock in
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
        let w = size.width, mid = size.height - 3
        switch skin.look {
        case .stardust:
            let shift = (time * 14).truncatingRemainder(dividingBy: 7), r = strong ? 1.9 : 1.2
            var dots = Path()
            for x in stride(from: shift - 3.5, to: w, by: 7) where x > r { dots.addEllipse(in: CGRect(x: x - r, y: mid - r, width: r * 2, height: r * 2)) }
            context.fill(dots, with: .color(skin.ink))
        case .paper:
            let k = w / 200, wave = sin(time * 1.6) * 0.5, thick = strong ? 1.2 : 0
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * k, y: y) }
            var stroke = Path()
            stroke.move(to: at(0, 3.6))
            stroke.addCurve(to: at(98, 2.9 - thick), control1: at(30, 1.7 + wave), control2: at(60, 4.7 + wave))
            stroke.addCurve(to: at(200, 3.3 - thick / 2), control1: at(136, 1.1 - wave), control2: at(160, 1.6 - wave))
            stroke.addLine(to: at(199, 4.7))
            stroke.addCurve(to: at(96, 4.5 + thick / 2), control1: at(160, 3.4 - wave), control2: at(130, 5.2 - wave))
            stroke.addCurve(to: at(1, 5), control1: at(62, 3.8 + wave), control2: at(30, 3.6 + wave))
            stroke.closeSubpath()
            context.fill(stroke, with: .color(skin.accent))
        case .survival:
            let height = strong ? 4.0 : 2.6, bar = Path(CGRect(x: 0, y: size.height - height, width: w, height: height)), ink = skin.ink
            context.fill(bar, with: .linearGradient(Gradient(stops: [.init(color: ink.opacity(0), location: 0), .init(color: ink.opacity(0.85), location: 0.08), .init(color: ink.opacity(0.5), location: 0.4),
                                                                     .init(color: ink.opacity(0.9), location: 0.7), .init(color: ink.opacity(0), location: 1)]),
                                                    startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
            let x = (time / 3.6).truncatingRemainder(dividingBy: 1) * (w + 80) - 40
            context.fill(bar, with: .linearGradient(Gradient(colors: [ink.opacity(0), ink.opacity(strong ? 1 : 0.7), ink.opacity(0)]), startPoint: CGPoint(x: x - 30, y: 0), endPoint: CGPoint(x: x + 30, y: 0)))
        case .cyber:
            let beat = time.truncatingRemainder(dividingBy: 4.2), dim = beat > 0.1 && beat < 0.16 || beat > 0.24 && beat < 0.28
            var tube = context
            tube.opacity = dim ? 0.35 : 1
            tube.addFilter(.shadow(color: skin.accent, radius: strong ? 4 : 2.5))
            tube.fill(Path(CGRect(x: 0, y: size.height - (strong ? 4 : 3), width: w, height: strong ? 3 : 2)), with: .color(skin.accent))
        }
    }
}
