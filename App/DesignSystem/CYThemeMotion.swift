import SwiftUI

// Theme motion signatures (docs/design-ref/DESIGN-MOTION-SPEC.md §6.4; docs/design-ref/game-proto/look.js and
// page.css `.lt*`, `.fx-*`, `popIn`). Apple has none of these, so they live here, once, in the theme layer:
// the chapter transition, the story text effects and the pop-up entry of each look. Pages do not rebuild them.
//
// | look | transition | text (title / options / body pool) | pop-up entry |
// | STARDUST | iris closes and opens | gather / rise / gather, rise, glow | glass grows from the centre, blur 8 → 0 |
// | PAPER | page turn | ink / drop / type, ink, drop | paper slides up with a slight turn, then settles |
// | SURVIVAL | wind gust | wind / signal / wind, signal, fog, drop | metal plate slides in from the edge, one rigid tap |
// | CYBER | surge | neon / scan / decode, neon, scan, wipe | cut panel scans open |
//
// Reduce Motion: the transition is a 0.2 s cross-fade, text appears at once, a pop-up fades.

enum CYThemeMotion {
    // MARK: Chapter transition

    /// look.js `STYLES[style].tx`.
    enum Transition: String, CaseIterable, Sendable {
        case iris = "IRIS", page = "PAGE", gust = "GUST", surge = "SURGE"
        /// Reduce Motion: a plain cross-fade layer.
        static let reducedKind = "FADE"
    }

    static func transition(for style: CYThemeLook.Style) -> Transition {
        switch style {
        case .stardust: return .iris
        case .paper: return .page
        case .survival: return .gust
        case .cyber: return .surge
        }
    }

    /// page.css `.lt.is-in`: 0.46 s, cubic (0.6, 0, 0.3, 1).
    static let cover = Animation.timingCurve(0.6, 0, 0.3, 1, duration: CYMotion.Duration.themeCover)
    /// page.css `.lt.is-out`: 0.56 s, cubic (0.4, 0, 0.2, 1).
    static let uncover = Animation.timingCurve(0.4, 0, 0.2, 1, duration: CYMotion.Duration.themeUncover)
    /// look.js `tx`: the content is swapped 520 ms after the cover starts.
    static let swapAfter: Double = 0.52
    /// Opening the reader starts covered; the uncover begins after one frame.
    static let openAfter: Double = 0.03
    /// Reduce Motion: 0.2 s in all, half down and half up.
    static let reducedHalf = Animation.easeInOut(duration: CYMotion.Duration.themeReduced / 2)

    /// One phase change of the cover layer.
    struct Step: Equatable, Sendable {
        var coverage: Double
        var uncovering: Bool
    }

    /// Runs cover → (swap) → uncover and reports each step through `apply`. `fromCovered` starts covered and only
    /// uncovers (opening the reader). Reduce Motion: a 0.2 s dip through the fade layer.
    @MainActor static func run(fromCovered: Bool, reduceMotion: Bool, apply: @escaping (Step) -> Void) async {
        if reduceMotion {
            if fromCovered {
                apply(Step(coverage: 1, uncovering: true))
            } else {
                withAnimation(reducedHalf) { apply(Step(coverage: 1, uncovering: false)) }
                try? await Task.sleep(for: .seconds(CYMotion.Duration.themeReduced / 2))
            }
            withAnimation(reducedHalf) { apply(Step(coverage: 0, uncovering: true)) }
            return
        }
        if fromCovered {
            apply(Step(coverage: 1, uncovering: false))
            try? await Task.sleep(for: .seconds(openAfter))
        } else {
            withAnimation(cover) { apply(Step(coverage: 1, uncovering: false)) }
            try? await Task.sleep(for: .seconds(swapAfter))
        }
        // The direction flips without animation while fully covered, then the layer leaves on the other side.
        apply(Step(coverage: 1, uncovering: true))
        withAnimation(uncover) { apply(Step(coverage: 0, uncovering: true)) }
    }

    // MARK: Story text

    /// look.js `ALLFX`.
    enum TextEffect: String, CaseIterable, Sendable {
        case rise, type, ink, gather, glow, wipe, drop, wind, signal, fog, neon, scan, decode
    }

    enum TextRole: Sendable { case title, option, body }

    struct TextSet: Equatable, Sendable {
        let title: TextEffect
        let options: TextEffect
        let pool: [TextEffect]
    }

    /// look.js `STYLE_TEXT`.
    static func text(for style: CYThemeLook.Style) -> TextSet {
        switch style {
        case .stardust: return TextSet(title: .gather, options: .rise, pool: [.gather, .rise, .glow])
        case .paper: return TextSet(title: .ink, options: .drop, pool: [.type, .ink, .drop])
        case .survival: return TextSet(title: .wind, options: .signal, pool: [.wind, .signal, .fog, .drop])
        case .cyber: return TextSet(title: .neon, options: .scan, pool: [.decode, .neon, .scan, .wipe])
        }
    }

    /// look.js `playFx`: the title and the options have one fixed effect; body paragraphs rotate through the pool.
    /// The rotation never repeats a neighbour as long as the pool has two or more effects.
    static func effect(for style: CYThemeLook.Style, role: TextRole, paragraph: Int = 0) -> TextEffect {
        let set = text(for: style)
        switch role {
        case .title: return set.title
        case .option: return set.options
        case .body:
            guard !set.pool.isEmpty else { return .rise }
            return set.pool[abs(paragraph) % set.pool.count]
        }
    }

    /// look.js `GLYPH`: the stand-in glyphs of `decode` (half-width katakana ｱ…ｺ, decoration, not copy).
    static let glyphs: [Character] = Array("\u{FF71}\u{FF72}\u{FF73}\u{FF74}\u{FF75}\u{FF76}\u{FF77}\u{FF78}\u{FF79}\u{FF7A}01#%&*<>/=+")

    /// The `decode` text at `progress` 0…1: characters settle from the start; the rest are stand-in glyphs.
    /// Whitespace and line breaks are kept so the layout does not jump.
    static func decoded(_ text: String, progress: Double, frame: Int) -> String {
        let characters = Array(text)
        guard progress < 1, !characters.isEmpty else { return text }
        let settled = Int(Double(characters.count) * max(0, progress))
        var out = String()
        for (index, character) in characters.enumerated() {
            if index < settled || character.isWhitespace || character.isNewline {
                out.append(character)
            } else {
                let pick = abs(index * 7 + frame * 3) % glyphs.count
                out.append(glyphs[pick])
            }
        }
        return out
    }

    /// The `type` text at `progress` 0…1 (70 ms per character in look.js).
    static func typed(_ text: String, progress: Double) -> String {
        guard progress < 1 else { return text }
        let characters = Array(text)
        let count = Int(Double(characters.count) * max(0, progress))
        return String(characters.prefix(count))
    }

    /// How long an effect runs for a line of `length` characters (page.css `.fx-*` times, capped).
    static func duration(of effect: TextEffect, length: Int) -> Double {
        let count = Double(max(1, length))
        switch effect {
        case .rise, .glow: return 1.2
        case .gather: return 1.4
        case .ink: return min(2.4, 1.1 + count * 0.045)
        case .wind: return min(2.0, 0.9 + count * 0.035)
        case .drop: return min(1.8, 0.7 + count * 0.04)
        case .type: return min(4.0, count * 0.07)
        case .decode: return min(2.4, 0.3 + count * 0.03)
        case .signal: return 0.9
        case .fog: return 2.0
        case .neon: return 0.6
        case .wipe: return 1.3
        case .scan: return 1.0
        }
    }

    // MARK: Pop-up entry

    /// page.css `popIn`: 0.36 s on the settle curve. The plain player pop-up uses the same time.
    static let pop = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.36)
}

// MARK: - Story text effect

private struct CYSkew: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: amount, d: 1, tx: 0, ty: 0))
    }
}

/// Reveals its content from the leading edge (`wipe`) or from the top (`scan`).
private struct CYRevealMask: Shape {
    var progress: CGFloat
    var vertical: Bool
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let p = min(1, max(0, progress))
        if vertical {
            return Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * p))
        }
        return Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width * p, height: rect.height))
    }
}

/// One line of story text entering with a look's effect. The whole line moves as one piece (the per-character
/// offsets of the web prototype need `TextRenderer`, iOS 18); `type` and `decode` do change character by character.
/// The effect plays once, when the line first appears. Reduce Motion: the text is simply there.
struct CYThemeText: View {
    let text: String
    let effect: CYThemeMotion.TextEffect
    var accent: Color = CYDS.Tone.text

    @State private var shown = false
    @State private var started: Date?
    @QuestifyReduceMotion private var reduceMotion

    init(_ text: String, effect: CYThemeMotion.TextEffect, accent: Color = CYDS.Tone.text) {
        self.text = text
        self.effect = effect
        self.accent = accent
    }

    /// The effect of `role` in `look` (nil look: a plain rise).
    init(_ text: String, look: CYThemeLook?, role: CYThemeMotion.TextRole, paragraph: Int = 0) {
        self.text = text
        if let look {
            self.effect = CYThemeMotion.effect(for: look.style, role: role, paragraph: paragraph)
            self.accent = look.colors.a.swiftUIColor
        } else {
            self.effect = .rise
            self.accent = CYDS.Tone.text
        }
    }

    private var on: Bool { shown || reduceMotion }
    private var seconds: Double { CYThemeMotion.duration(of: effect, length: text.count) }
    private var steps: Bool { effect == .type || effect == .decode }

    var body: some View {
        line
            .accessibilityLabel(Text(verbatim: text))
            .onAppear(perform: start)
    }

    private func start() {
        guard !shown else { return }
        if reduceMotion { shown = true; return }
        started = Date()
        withAnimation(curve) { shown = true }
    }

    private var curve: Animation {
        switch effect {
        case .drop: return CYMotion.celebrate
        case .wipe: return Animation.timingCurve(0.65, 0, 0.35, 1, duration: seconds)
        case .scan, .type, .decode: return CYMotion.progress(seconds)
        default: return CYMotion.settle(seconds)
        }
    }

    @ViewBuilder private var line: some View {
        if steps && !reduceMotion {
            stepped
        } else {
            styled(Text(verbatim: text))
        }
    }

    /// `type` and `decode`: the string itself changes on a 60 ms clock until the time is up.
    private var stepped: some View {
        TimelineView(.periodic(from: .now, by: 0.06)) { timeline in
            let origin = started ?? timeline.date
            let elapsed = timeline.date.timeIntervalSince(origin)
            let progress = min(1, max(0, elapsed / max(0.01, seconds)))
            let frame = Int(elapsed / 0.06)
            ZStack(alignment: .topLeading) {
                // The full text holds the layout so nothing jumps while the characters arrive.
                Text(verbatim: text).hidden()
                Text(verbatim: current(progress: progress, frame: frame))
                    .opacity(progress < 1 && effect == .decode ? 0.75 : 1)
            }
        }
    }

    private func current(progress: Double, frame: Int) -> String {
        if effect == .decode { return CYThemeMotion.decoded(text, progress: progress, frame: frame) }
        return CYThemeMotion.typed(text, progress: progress)
    }

    @ViewBuilder private func styled(_ label: Text) -> some View {
        switch effect {
        case .rise:
            label.blur(radius: on ? 0 : CYMotion.Blur.text).offset(y: on ? 0 : 14).opacity(on ? 1 : 0)
        case .gather:
            label.blur(radius: on ? 0 : CYMotion.Blur.soft).scaleEffect(on ? 1 : 0.3).opacity(on ? 1 : 0)
        case .ink:
            label.blur(radius: on ? 0 : 7).scaleEffect(on ? 1 : 1.35).opacity(on ? 1 : 0)
        case .wind:
            label.blur(radius: on ? 0 : 3).modifier(CYSkew(amount: on ? 0 : -0.32)).offset(x: on ? 0 : 34).opacity(on ? 1 : 0)
        case .drop:
            label.offset(y: on ? 0 : -16).opacity(on ? 1 : 0)
        case .fog:
            label.blur(radius: on ? 0 : 14).opacity(on ? 1 : 0)
        case .glow:
            label.shadow(color: accent.opacity(on ? 0.25 : 0.8), radius: on ? 6 : 18).opacity(on ? 1 : 0)
        case .neon:
            label.shadow(color: accent.opacity(on ? 0.7 : 0), radius: 14).opacity(on ? 1 : 0)
        case .signal:
            label.opacity(on ? 1 : 0)
        case .wipe:
            label.mask { CYRevealMask(progress: on ? 1 : 0, vertical: false) }
        case .scan:
            label.mask { CYRevealMask(progress: on ? 1 : 0, vertical: true) }
        case .type, .decode:
            label
        }
    }
}

// MARK: - Pop-up entry

private struct CYThemePopEntry: ViewModifier {
    @Environment(\.cyThemeLook) private var look
    @QuestifyReduceMotion private var reduceMotion
    @State private var shown = false
    @State private var landed = 0

    private var on: Bool { shown || reduceMotion }

    func body(content: Content) -> some View {
        entered(content)
            .opacity(shown ? 1 : 0)
            .onAppear(perform: enter)
            .cyHaptic(.impactRigid, trigger: landed)
    }

    private func enter() {
        guard !shown else { return }
        if reduceMotion {
            withAnimation(CYMotion.fade) { shown = true }
            return
        }
        // cloud-1209 springs item 5: the plain pop-up grows on the soft spring (overshoots about 1 %, once); a look
        // keeps its own signature curve.
        withAnimation(look == nil ? CYMotion.Strength.soft.animation : CYThemeMotion.pop) { shown = true }
        // SURVIVAL: one rigid tap as the plate lands.
        if look?.style == .survival { landed += 1 }
    }

    @ViewBuilder private func entered(_ content: Content) -> some View {
        switch look?.style {
        case .some(.stardust):
            // Glass grows from the centre, blur 8 → 0.
            content.scaleEffect(on ? 1 : 0.9).blur(radius: on ? 0 : CYMotion.Blur.text)
        case .some(.paper):
            // Paper slides up with a slight turn and settles flat.
            content.rotationEffect(.degrees(on ? 0 : -2.5), anchor: .bottomLeading).offset(y: on ? 0 : 28)
        case .some(.survival):
            // A metal plate slides in from the edge.
            content.offset(x: on ? 0 : -44)
        case .some(.cyber):
            // The cut panel scans open from the top.
            content.mask { CYRevealMask(progress: on ? 1 : 0, vertical: true) }
        case nil:
            // Plain player pop-up: `scale.modal`.
            content.scaleEffect(on ? 1 : CYMotion.Scale.modal).offset(y: on ? 0 : CYMotion.Distance.medium)
        }
    }
}

extension View {
    /// The pop-up entry of the look in the environment (plain `scale.modal` outside a look). Put it on the panel,
    /// not on the scrim. Reduce Motion: the panel fades in.
    func cyThemePopEntry() -> some View {
        modifier(CYThemePopEntry())
    }
}
