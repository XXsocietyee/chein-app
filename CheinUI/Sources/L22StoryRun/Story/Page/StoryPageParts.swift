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

/// 句子里给骰子留的空位。
private struct StoryTailMark: TextAttribute { let index: Int }

/// 一句话，骰子跟在最后一个字后面。空位写进句子里跟着一起断行，骰子再摆到空位上，所以压不到字。
struct StoryTailText: View {
    let row: StoryPageRow, layout: StoryPageLayout, cue: String?
    let onRoll: (String) -> Void
    @Environment(\.storySkin) private var skin

    private var sentence: String {
        if case .text(let text) = row.kind { StoryPageFlow.sentence(text, tails: row.tails) } else { "" }
    }
    /// 空位只有 1 点高，不把行距撑开；前面的连字符让它不会单独掉到下一行。
    private var written: Text {
        let room = CGSize(width: layout.dieSlot, height: 1)
        return row.tails.indices.reduce(Text(sentence)) { text, i in
            text + Text(verbatim: "\u{2060}") + Text(Image(size: room) { _ in }).customAttribute(StoryTailMark(index: i))
        }
    }

    var body: some View {
        written
            .font(skin.body())
            .lineSpacing(layout.lineSpacing)
            .foregroundStyle(skin.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: layout.dieSlot, alignment: .leading)
            .accessibilityLabel(Text(sentence))
            .accessibilityHidden(sentence.isEmpty)
            .overlayPreferenceValue(Text.LayoutKey.self, alignment: .topLeading) { found in
                GeometryReader { geo in
                    let slots = Self.slots(found, in: geo, count: row.tails.count, width: layout.dieSlot)
                    ForEach(Array(row.tails.enumerated()), id: \.element.id) { i, tail in
                        if let slot = slots[i] {
                            let hit = StoryTailPlace.hit(slotX: slot.minX, slotWidth: slot.width, lineMidY: slot.midY)
                            die(tail)
                                .frame(width: hit.w, height: hit.h)
                                .position(x: hit.x + hit.w / 2, y: hit.y + hit.h / 2)
                        }
                    }
                }
            }
    }

    /// 每个空位的左右边，上下取它所在那一行的整行高。记号读不到时按最后一行的末尾倒着数，骰子绝不能不见。
    private static func slots(_ found: Text.LayoutKey.Value, in geo: GeometryProxy, count: Int, width: Double) -> [Int: CGRect] {
        var last = CGRect(x: 0, y: geo.size.height - StoryPageLayout.tapMin, width: geo.size.width, height: StoryPageLayout.tapMin)
        var out: [Int: CGRect] = [:]
        for item in found {
            let origin = geo[item.origin]
            for line in item.layout {
                let tall = line.typographicBounds.rect
                last = tall.offsetBy(dx: origin.x, dy: origin.y)
                for run in line {
                    guard let mark = run[StoryTailMark.self] else { continue }
                    let wide = run.typographicBounds.rect
                    out[mark.index] = CGRect(x: origin.x + wide.minX, y: origin.y + tall.minY, width: wide.width, height: tall.height)
                }
            }
        }
        for i in 0..<count where out[i] == nil {
            out[i] = CGRect(x: max(0, last.maxX - width * Double(count - i)), y: last.minY, width: width, height: last.height)
        }
        return out
    }

    @ViewBuilder private func die(_ tail: StoryPageTail) -> some View {
        switch tail.kind {
        case .entry(let label):
            StoryPageDieButton(label: label, size: layout.die, cued: cue == tail.id) { onRoll(tail.id) }
        case .rolled(let roll):
            StoryPageDie(size: layout.die, roll: roll)
        }
    }
}

struct StoryPageDieButton: View {
    let label: String, size: Double, cued: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            StoryPageDie(size: size, roll: nil, strong: cued)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.card, haptic: false))
        .accessibilityLabel(Text(label))
    }
}

/// 句子里的小骰子：没掷的是一颗二十面，掷过的写着数。形状照原型 `dice.js` 的 D20（40 × 40）。
struct StoryPageDie: View {
    let size: Double, roll: DieResult?
    var strong = false
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let roll {
            shape.overlay {
                Text(verbatim: "\(roll.shown)")
                    .font(.system(size: size * 0.42, weight: .heavy)).monospacedDigit()
                    .foregroundStyle(skin.ground)
            }
            .opacity(roll.ok ? 1 : 0.62)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(StoryPageCopy.rolled(roll).text(lang)))
        } else {
            shape.accessibilityHidden(true)
        }
    }

    /// 外框到中间三角的棱：x1 y1 x2 y2。
    private static let edges: [[CGFloat]] = [[20, 1.5, 20, 9], [36.5, 11, 20, 9], [3.5, 11, 20, 9], [36.5, 11, 30.5, 27], [3.5, 11, 9.5, 27],
                                             [36.5, 29, 30.5, 27], [3.5, 29, 9.5, 27], [20, 38.5, 30.5, 27], [20, 38.5, 9.5, 27]]

    private var shape: some View {
        let fill = roll?.lucky == true ? Color(red: 0.914, green: 0.725, blue: 0.286) : skin.ink
        let edge = skin.ground
        let solid = roll != nil || strong
        return Canvas { ctx, box in
            let s = box.width / 40
            func path(_ points: [(CGFloat, CGFloat)]) -> Path {
                Path { p in
                    p.addLines(points.map { CGPoint(x: $0.0 * s, y: $0.1 * s) })
                    p.closeSubpath()
                }
            }
            ctx.fill(path([(20, 1.5), (36.5, 11), (36.5, 29), (20, 38.5), (3.5, 29), (3.5, 11)]), with: .color(fill.opacity(solid ? 1 : 0.8)))
            guard roll == nil else { return }
            var lines = path([(20, 9), (30.5, 27), (9.5, 27)])
            for e in Self.edges {
                lines.move(to: CGPoint(x: e[0] * s, y: e[1] * s)); lines.addLine(to: CGPoint(x: e[2] * s, y: e[3] * s))
            }
            ctx.stroke(lines, with: .color(edge.opacity(0.8)), style: StrokeStyle(lineWidth: (strong ? 1.8 : 1.1) * s, lineJoin: .round))
        }
        .frame(width: size, height: size)
    }
}

/// 一章的尽头：下一章的名字，或者滚过来的骰子。
struct StoryNextRow: View {
    let model: StoryPageModel, next: StoryPageContext.Next, theme: String
    let pending: StoryStop?, hasDice: Bool, layout: StoryPageLayout, cued: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var isDie: Bool { next == .ending && hasDice }

    var body: some View {
        let look = StoryNextLook(progress: model.progress, isDie: isDie, blocked: pending != nil, reduced: reduced)
        Button(action: action) {
            label
                .frame(maxWidth: .infinity, minHeight: 64, alignment: isDie ? .center : .top)
                .contentShape(Rectangle())
                .rotationEffect(.degrees(look.turn))
                .offset(x: look.x, y: look.y)
        }
        .buttonStyle(.cheinRow)
        .opacity(cued && pending == nil ? max(0.6, look.opacity) : look.opacity)
        .accessibilityLabel(Text(spoken.text(lang)))
    }

    @ViewBuilder private var label: some View {
        switch next {
        case .chapter(let number, let name):
            StoryChapterName(kicker: StoryPageCopy.kicker(number: number, theme: theme).text(lang), name: name)
        case .ending where hasDice:
            StoryPageDie(size: max(46, layout.die), roll: nil, strong: cued)
        case .ending:
            Text(StoryPageCopy.ending.text(lang)).font(.title2.weight(.bold)).foregroundStyle(skin.ink)
        }
    }

    private var spoken: CheinCopy {
        if let pending { return StoryPageCopy.pending(pending.name) }
        if case .chapter(_, let name) = next { return StoryPageCopy.enter(name) }
        return StoryPageCopy.enterEnding
    }
}
