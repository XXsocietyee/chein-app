import SwiftUI

// cloud-1209 gameplay pieces · the reading view (prototype `design/prototype-web`, `intro.js` revealText,
// `games.css:251, 394, 412-415, 920`, `world.css:205-206`). Each look brings a paragraph in its own way:
//   星尘 focus: each line pulls into focus (opacity 0 + blur 10 → sharp, .9 s cubic .2,.8,.2,1, lines 140 ms apart);
//   纸本 ink:   the pen runs along each line, left to right, one line after another (46 ms per character);
//   末世 fog:   the paragraph condenses out of a white fog (opacity, blur 10 → 4 → 0, 1.4 s);
//   城市 step:  typed in uneven steps, no caret (18-52 ms per character, 120 ms on punctuation).
// Reduce Motion: the paragraph is simply there. Text stays real SwiftUI Text (selectable, Dynamic Type, VoiceOver
// reads whole sentences: the reveal is a mask / opacity / blur over the finished layout, never split text).

enum CYGameplayLineEntrance {
    /// Prototype speeds for paragraphs after the first (`intro.js` inkIO: paper 2.4, survival 1.4, stardust 1.6, cyber 1.8).
    static func laterSpeed(_ style: CYThemeLook.Style?) -> Double {
        switch style {
        case .paper?: return 2.4
        case .survival?: return 1.4
        case .cyber?: return 1.8
        default: return 1.6
        }
    }

    /// How long the reveal of a paragraph of `characters` characters and about `lines` lines takes (seconds).
    static func duration(_ style: CYThemeLook.Style?, characters: Int, lines: Int, speed: Double) -> Double {
        let speed = max(speed, 0.1), n = Double(max(characters, 1))
        switch style {
        case .paper?: return n * 0.046 / speed
        case .survival?: return (min(1.4, 0.5 + n * 0.009) / speed) + 0.8
        case .cyber?: return n * 0.035 / speed
        default: return Double(max(lines - 1, 0)) * max(0.14, n / Double(max(lines, 1)) * 0.014 / speed) + 0.9
        }
    }
}

extension View {
    /// The look's paragraph entrance. `revealed` false → hidden in the look's start state; flipping it to true plays
    /// the reveal once. `characters` (the paragraph length) and `lineHeight` (the paragraph's line height, 17 pt × 1.95
    /// in the story reader) pace it. Reduce Motion, or a topic with no look: shown at once.
    func cyLookLineEntrance(_ style: CYThemeLook.Style?, characters: Int, revealed: Bool, speed: Double = 1,
                            lineHeight: CGFloat = 33) -> some View {
        modifier(CYLookLineEntranceModifier(style: style, characters: characters, revealed: revealed, speed: speed,
                                            lineHeight: lineHeight))
    }
}

private struct CYLookLineEntranceModifier: ViewModifier {
    let style: CYThemeLook.Style?
    let characters: Int
    let revealed: Bool
    let speed: Double
    let lineHeight: CGFloat
    @QuestifyReduceMotion private var reduceMotion
    /// 0 = start state, 1 = finished.
    @State private var progress: Double = 0
    @State private var lines = 1

    func body(content: Content) -> some View {
        if reduceMotion || style == nil {
            content
        } else {
            styled(content)
                .onGeometryChange(for: Int.self) { proxy in
                    max(1, Int((proxy.size.height / max(lineHeight, 1)).rounded()))
                } action: { lines = $0 }
                .onAppear { if revealed { play() } }
                .onChange(of: revealed) { _, now in if now { play() } }
        }
    }

    @ViewBuilder
    private func styled(_ content: Content) -> some View {
        switch style {
        case .paper?:
            content.mask { CYLineWipeMask(progress: progress, lineHeight: lineHeight, steps: nil) }
        case .cyber?:
            content.mask { CYLineWipeMask(progress: progress, lineHeight: lineHeight, steps: max(characters, 1)) }
        case .survival?:
            // `fogIn`: from a white blur (opacity 0, blur 10, ink washed to white) to sharp ink.
            content
                .opacity(progress)
                .blur(radius: 10 * (1 - progress))
                .brightness(0.45 * (1 - progress))
        default:
            // `chFocus`: opacity 0 + blur 10 → sharp.
            content
                .opacity(progress)
                .blur(radius: 10 * (1 - progress))
        }
    }

    private func play() {
        guard progress < 1 else { return }
        let total = CYGameplayLineEntrance.duration(style, characters: characters, lines: lines, speed: speed)
        switch style {
        case .paper?, .cyber?:
            withAnimation(.linear(duration: total)) { progress = 1 }
        case .survival?:
            withAnimation(.easeOut(duration: total)) { progress = 1 }
        default:
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: total)) { progress = 1 }
        }
    }
}

/// A mask that uncovers a block of text line by line, left to right. `progress` runs 0…1 over all lines; `steps`
/// (the character count) makes it jump in character-sized steps (the cyber typing), nil glides (the paper pen).
struct CYLineWipeMask: View, Animatable {
    var progress: Double
    var lineHeight: CGFloat
    var steps: Int?

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let count = max(1, Int((geo.size.height / max(lineHeight, 1)).rounded()))
            let rowHeight = geo.size.height / CGFloat(count)
            let shown = quantized(progress) * Double(count)
            VStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { row in
                    let local = Swift.min(Swift.max(shown - Double(row), 0), 1)
                    Rectangle()
                        .frame(width: geo.size.width, height: rowHeight)
                        .scaleEffect(x: CGFloat(local), y: 1, anchor: .leading)
                }
            }
        }
    }

    private func quantized(_ value: Double) -> Double {
        guard let steps, steps > 0 else { return value }
        return (value * Double(steps)).rounded(.down) / Double(steps)
    }
}

/// The chapter's hero image blended into the story text: an elliptical radial mask (`#000 55 % → transparent`, the
/// prototype's `.op__plane` / `.rd` hero) and a fade into the look ground at the bottom, so the picture melts into the
/// page instead of sitting in a box.
struct CYGameplayHeroBlend<Picture: View>: View {
    var look: CYThemeLook?
    var height: CGFloat = 300
    @ViewBuilder var picture: () -> Picture

    var body: some View {
        let ground = (look?.colors.bg ?? CYThemeLook.legacyColors.bg).swiftUIColor
        picture()
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            .mask {
                EllipticalGradient(stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)],
                                   center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                    .scaleEffect(x: 1.25, y: 1.15)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: height * 0.35)
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }
}

/// A story paragraph in the reading view: the look's body face, ink and line entrance. Used by the fixtures and by
/// the reader once the lead turns `NativeR2Flags.gameplayPieces` on.
struct CYGameplayParagraph: View {
    var look: CYThemeLook?
    var text: Text
    var characters: Int
    var revealed: Bool
    var speed: Double = 1

    var body: some View {
        let colors = look?.colors ?? CYThemeLook.legacyColors
        text
            // The look's face (星尘 / 纸本 serif, 末世 / 城市 system), as `CYThemeLook.titleDesign`.
            .fontDesign(look?.titleDesign ?? .default)
            .cyText(.body)
            .foregroundStyle(colors.ink.swiftUIColor)
            .lineSpacing(CYGameplayParagraph.extraLineSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cyLookLineEntrance(look?.style, characters: characters, revealed: revealed, speed: speed,
                                lineHeight: CYGameplayParagraph.lineHeight)
    }

    /// 17 pt × 1.95 (`.chfull__para`), as line spacing on top of the natural line.
    static let extraLineSpacing: CGFloat = 12
    static let lineHeight: CGFloat = 33
}

extension CYGameplayParagraph {
    /// A story string: Chinese in the look's reading face (`.rd .ln`: 星尘 Noto Serif SC, 纸本 CY WenKai), the rest in
    /// the look's body face, through `CYCJKText`.
    init(look: CYThemeLook?, string: String, revealed: Bool, speed: Double = 1) {
        self.init(look: look, text: CYCJKText.text(string, look: look, role: .reading, style: .body),
                  characters: string.count, revealed: revealed, speed: speed)
    }
}

/// The page ground of a look for the opening and the fixtures: the look's own ground colour, or #151's knitted 圣诞
/// page (`CYKnitTexture`) for the 圣诞 look. A topic without a look keeps the legacy dark.
struct CYGameplayLookGround: View {
    var look: CYThemeLook?

    var body: some View {
        if look?.isXmas == true {
            CYKnitTexture().ignoresSafeArea()
        } else {
            (look?.colors.bg ?? CYThemeLook.legacyColors.bg).swiftUIColor.ignoresSafeArea()
        }
    }
}
