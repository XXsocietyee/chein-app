import SwiftUI

// MARK: r17-L20 (c4 P2-1) accent used as small text

extension CYThemeLookColors {
    /// Mirror of the mini program `--lk-a-text` (`scripts/gen-look-palettes.js` `aText`): the look accent is only
    /// tuned to 3:1 (large text and graphics). When it is set as small text (speaker names, chapter kickers) it must
    /// read at 4.5:1 on both the ground and the card (WCAG 1.4.3), so it is pushed toward the ink in 1% steps.
    /// Already legible accents come back unchanged.
    var accentText: CYRGB {
        let grounds = [bg, card]
        func worst(_ c: CYRGB) -> Double { grounds.map { c.contrastRatio(against: $0) }.min() ?? 21 }
        if worst(a) >= 4.5 { return a }
        let to: Double = bg.relativeLuminance > 0.18 ? 0 : 1
        for k in 1...100 {
            let t = Double(k) / 100
            let c = CYRGB(r: a.r + (to - a.r) * t, g: a.g + (to - a.g) * t, b: a.b + (to - a.b) * t)
            if worst(c) >= 4.5 { return c }
        }
        return CYRGB(r: to, g: to, b: to)
    }
}

extension View {
    /// Small text in the look accent (`var(--lk-a-text, var(--lk-a))`). Outside a theme look the fallback is used.
    func cyLookAccentText(fallback: Color = CYColor.textSecondary) -> some View {
        modifier(CYLookAccentText(fallback: fallback))
    }
}

private struct CYLookAccentText: ViewModifier {
    let fallback: Color
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        content.foregroundStyle(look?.colors.accentText.swiftUIColor ?? fallback)
    }
}
