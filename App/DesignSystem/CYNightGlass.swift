import SwiftUI

/// Night glass (spec 2.2): chrome over a map or photo only. `glassFill` over `.ultraThinMaterial`, a 1 pt
/// inner edge (14 % at the top, 4 % at the bottom) and a 12 pt shadow at 40 % ink0. Never on rows or content cards.
/// Reduce Transparency: a solid `ink2` with the same edge, no material.
private struct CYNightGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Mini-program parity (owner 12-11): the MP glass (`--cy-color-bg-glass` rgba(28,28,30,.82) over the backdrop
    /// blur), so controls over a map or photo stay legible. No gradient edge or shadow.
    func body(content: Content) -> some View {
        content
            .background { CYMPGlassFill(shape: shape) }
    }
}

extension View {
    func cyNightGlass<S: InsettableShape>(in shape: S) -> some View { modifier(CYNightGlassModifier(shape: shape)) }

    func cyNightGlass(cornerRadius: CGFloat = CYRadius.lg) -> some View {
        cyNightGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
