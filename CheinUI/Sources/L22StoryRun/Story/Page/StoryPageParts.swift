import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 一章的标题，和从底下升起来的下一章用同一个样子，所以走过去时看不出换了人。
struct StoryChapterName: View {
    let kicker: String, name: String
    @Environment(\.storySkin) private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(kicker).font(.caption.weight(.bold)).tracking(2.9).foregroundStyle(skin.accent)
            Text(name).font(.title.weight(.bold)).foregroundStyle(skin.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }
}

/// 出场一次：从 `y` 那么远的地方走到位。起点在第一次创建时定下，之后不再变。
struct StoryArrive: ViewModifier {
    let motion: Animation
    @State private var y: Double
    @State private var opacity: Double

    init(y: Double, opacity: Double, motion: Animation) {
        self.motion = motion
        _y = State(initialValue: y); _opacity = State(initialValue: opacity)
    }

    func body(content: Content) -> some View {
        content.offset(y: y).opacity(opacity).onAppear {
            guard y != 0 || opacity != 1 else { return }
            withAnimation(motion) { y = 0; opacity = 1 }
        }
    }
}

extension Animation {
    static var storyCarry: Animation {
        let c = StoryCarry.curve
        return .timingCurve(c.0, c.1, c.2, c.3, duration: StoryCarry.duration)
    }
}

struct StoryPageDieButton: View {
    let label: String, size: Double, cued: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {  // 验收放行 S11：外面按 StoryTailPlace.hit 给它一块不小于 44 的地方，它铺满
            StoryPageDie(size: size, strong: cued)
                .storyCue(active: cued, kind: .tap)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card, haptic: false))
        .accessibilityLabel(Text(label))
    }
}

/// 还没掷的那一颗。形状照原型 `dice.js` 的 D20（40 × 40）。
struct StoryPageDie: View {
    let size: Double
    var strong = false
    @Environment(\.storySkin) private var skin

    /// 外框到中间三角的棱：x1 y1 x2 y2。
    private static let edges: [[CGFloat]] = [[20, 1.5, 20, 9], [36.5, 11, 20, 9], [3.5, 11, 20, 9], [36.5, 11, 30.5, 27], [3.5, 11, 9.5, 27],
                                             [36.5, 29, 30.5, 27], [3.5, 29, 9.5, 27], [20, 38.5, 30.5, 27], [20, 38.5, 9.5, 27]]

    var body: some View {
        let fill = skin.ink, edge = skin.ground
        Canvas { ctx, box in
            let s = box.width / 40
            func path(_ points: [(CGFloat, CGFloat)]) -> Path {
                Path { p in
                    p.addLines(points.map { CGPoint(x: $0.0 * s, y: $0.1 * s) })
                    p.closeSubpath()
                }
            }
            ctx.fill(path([(20, 1.5), (36.5, 11), (36.5, 29), (20, 38.5), (3.5, 29), (3.5, 11)]), with: .color(fill.opacity(strong ? 1 : 0.8)))
            var lines = path([(20, 9), (30.5, 27), (9.5, 27)])
            for e in Self.edges {
                lines.move(to: CGPoint(x: e[0] * s, y: e[1] * s)); lines.addLine(to: CGPoint(x: e[2] * s, y: e[3] * s))
            }
            ctx.stroke(lines, with: .color(edge.opacity(0.8)), style: StrokeStyle(lineWidth: (strong ? 1.8 : 1.1) * s, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 一章的尽头：下一章的名字，或者滚过来的骰子。
struct StoryNextRow: View {
    let model: StoryPageModel, next: StoryPageContext.Next, theme: String
    let hold: StoryHold?, hasDice: Bool, layout: StoryPageLayout, cued: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var isDie: Bool { next == .ending && hasDice }

    var body: some View {
        let look = StoryNextLook(progress: model.progress, isDie: isDie, blocked: hold != nil, reduced: reduced)
        Button(action: action) {
            label
                .frame(maxWidth: .infinity, minHeight: 64, alignment: isDie ? .center : .top)
                .contentShape(Rectangle())
                .rotationEffect(.degrees(look.turn))
                .offset(x: look.x, y: look.y)
        }
        .buttonStyle(.cheinRow)
        .opacity(cued && hold == nil ? max(0.6, look.opacity) : look.opacity)
        .storyCue(active: cued, kind: .scroll)
        .accessibilityLabel(Text(spoken.text(lang)))
    }

    @ViewBuilder private var label: some View {
        switch next {
        case .chapter(let number, let name):
            StoryChapterName(kicker: StoryPageCopy.kicker(number: number, theme: theme).text(lang), name: name)
        case .ending where hasDice:
            StoryPageDie(size: max(46, layout.die), strong: cued)
        case .ending:
            Text(StoryPageCopy.ending.text(lang)).font(.title2.weight(.bold)).foregroundStyle(skin.ink)
        }
    }

    private var spoken: CheinCopy {
        if let hold { return StoryPageCopy.held(hold) }
        if case .chapter(_, let name) = next { return StoryPageCopy.enter(name) }
        return StoryPageCopy.enterEnding
    }
}
