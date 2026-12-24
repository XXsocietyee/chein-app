import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 一章的标题，和从底下升起来的下一章用同一个样子，所以走过去时看不出换了人。
struct StoryChapterName: View {
    let kicker: String, name: String
    /// 这一章自己的章名在末世和城市有影子；还没进去的那个没有。
    var isShaded = false
    /// 封面上的那行章名正往这里走：先让出来，把位置告诉它，到了换手。
    var arriving: ((CGRect) -> Void)?
    /// 只画章名那一行，走字用。
    var isAlone = false
    /// 章名的颜色，不给就是主题的字色。
    var ink: Color?
    @Environment(\.storySkin) private var skin
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    /// 网页量的：小字 12、行高 12、字距 2.88；章名 24、行高 31.2；中间 10，后面 34。
    static let kickerSize = 12.0, kickerLine = 12.0, kickerTracking = 2.88, nameSize = 24.0, nameLine = 31.2, gap = 10.0, after = 34.0

    var body: some View {
        // 纸本这两行也是楷体，和正文同一种字；楷体只有一种粗细，网页也没有加粗。
        VStack(alignment: .leading, spacing: Self.gap) {
            if !isAlone { line(kicker, Self.kickerSize, Self.kickerLine, Self.kickerTracking).foregroundStyle(skin.accent) }
            line(name, Self.nameSize, Self.nameLine, 0).foregroundStyle(ink ?? skin.ink).opacity(arriving == nil ? 1 : 0)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { arriving?($0) }
        }
        .modifier(StoryTitleShade(isOn: isShaded))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }
}

extension StoryChapterName {
    /// 一行字的高照网页定，不跟着字体自己的行高走。
    private func line(_ text: String, _ size: Double, _ height: Double, _ tracking: Double) -> some View {
        let font = StoryTypeStyle(text: "", fontName: skin.bodyFont, size: size * unit, bold: true, tracking: 0, lineHeight: 0, ink: skin.ink).font
        let extra = height * unit - (font.ascender - font.descender + font.leading)
        return Text(text)
            .font(skin.fixedBody(size * unit))
            .fontWeight(skin.bodyFont == nil ? .bold : .regular)
            .tracking(tracking * unit)
            .lineSpacing(max(0, extra))
            .padding(.vertical, extra / 2)
    }
}

/// 封面和第一章是同一行章名：从封面走到标题的位置，边走边变大小，不淡，也不会有两行。
/// 画的就是标题那一行，走到头和它一模一样，所以换手看不出来。
struct StoryTitleWalk: View {
    let name: String, from: CGRect, to: CGRect
    /// 走到了。按真走完算，不按钟点：页面搭得慢时，字不会半路跳过去。
    let onArrived: () -> Void
    @State private var hasArrived = false
    @Environment(\.storySkin) private var skin

    var body: some View {
        let start = StoryTitleStep(from: (from.midX, from.midY, from.width), to: (to.minX, to.minY, to.width, to.height))
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            StoryChapterName(kicker: "", name: name, isShaded: true, isAlone: true, ink: hasArrived || skin.look != .survival ? nil : StoryPaint.light)
                .frame(width: to.width + 1, alignment: .leading)
                .scaleEffect(hasArrived ? 1 : start.scale, anchor: .topLeading)
                .offset(x: (hasArrived ? to.minX : start.x) - origin.x, y: (hasArrived ? to.minY : start.y) - origin.y)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { withAnimation(.storyGateCarry, completionCriteria: .logicallyComplete) { hasArrived = true } completion: { onArrived() } }
    }
}

/// 章名后面的影子，照网页 `.chh *`：末世三层，城市两层，别的没有。
private struct StoryTitleShade: ViewModifier {
    let isOn: Bool
    @Environment(\.storySkin) private var skin

    @ViewBuilder func body(content: Content) -> some View {
        if isOn, skin.look == .survival, !skin.isLight {
            content
                .shadow(color: Color(RGBA(0x060C16, 0.85)), radius: 1, y: 1)
                .shadow(color: Color(RGBA(0x060C16, 0.75)), radius: 5)
                .shadow(color: Color(RGBA(0x060C16, 0.5)), radius: 12)
        } else if isOn, skin.look == .cyber {
            content
                .shadow(color: StoryPaint.dark.opacity(0.35), radius: 1, y: 1)
                .shadow(color: StoryPaint.dark.opacity(0.35), radius: 7)
        } else {
            content
        }
    }
}

/// 出场一次：从 `y` 那么远的地方走到位。起点在第一次创建时定下，之后不再变。
struct StoryArrive: ViewModifier {
    @State private var motion: Animation
    @State private var y: Double
    @State private var opacity: Double
    @State private var blur: Double

    init(y: Double, opacity: Double, blur: Double = 0, motion: Animation) {
        _motion = State(initialValue: motion)
        _y = State(initialValue: y); _opacity = State(initialValue: opacity); _blur = State(initialValue: blur)
    }

    func body(content: Content) -> some View {
        content.blur(radius: blur).offset(y: y).opacity(opacity).onAppear {
            guard y != 0 || opacity != 1 else { return }
            withAnimation(motion) { y = 0; opacity = 1; blur = 0 }
        }
    }
}

extension Animation {
    static var storyGateCarry: Animation {
        let c = StoryCarry.gateCurve
        return .timingCurve(c.0, c.1, c.2, c.3, duration: StoryCarry.gateDuration)
    }
    static var storyCarry: Animation {
        let c = StoryCarry.curve
        return .timingCurve(c.0, c.1, c.2, c.3, duration: StoryCarry.duration)
    }
}

struct StoryPageDieButton: View {
    let label: String, size: Double, cued: Bool
    let action: (CGRect) -> Void
    @State private var spot = CGRect.zero

    var body: some View {
        Button { action(spot) } label: {  // 验收放行 S11：外面按 StoryTailPlace.hit 给它一块不小于 44 的地方，它铺满
            StoryDie(roll: nil, size: size)
                .modifier(StoryDieSpot { spot = $0 })
                .storyCue(active: cued, kind: .tap)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.storyCardSilent)  // 点了自己会震
        .accessibilityLabel(Text(label))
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
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1

    private var isDie: Bool { next == .ending && hasDice }

    var body: some View {
        let look = StoryNextLook(progress: model.progress, isDie: isDie, reduced: reduced)
        Button(action: action) {
            label
                .frame(maxWidth: .infinity, minHeight: 64)
                .contentShape(Rectangle())
                .rotationEffect(.degrees(look.turn))
                .offset(x: look.x, y: look.y)
        }
        .buttonStyle(hold == nil ? .storyRowSilent : .storyRow)  // 真的进下一章时自己会震
        .opacity(look.opacity)
        .storyCue(active: cued, kind: .scroll)
        .accessibilityLabel(Text(spoken.text(lang)))
    }

    @ViewBuilder private var label: some View {
        switch next {
        case .chapter(let number, let name):
            StoryChapterName(kicker: StoryPageCopy.kicker(number: number, theme: theme).text(lang), name: name)
                .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { model.nameHeight = $0 }
        case .ending where hasDice:
            StoryDie(roll: nil, size: max(46, layout.die)).modifier(StoryDieSpot { model.dieSpot = $0 })
        case .ending:
            Text(StoryPageCopy.ending.text(lang)).font(skin.fixedBody(24 * unit)).fontWeight(skin.bodyFont == nil ? .bold : .regular).foregroundStyle(skin.ink).frame(maxWidth: .infinity)
        }
    }

    private var spoken: CheinCopy {
        if let hold { return StoryPageCopy.held(hold) }
        if case .chapter(_, let name) = next { return StoryPageCopy.enter(name) }
        return StoryPageCopy.enterEnding
    }
}
