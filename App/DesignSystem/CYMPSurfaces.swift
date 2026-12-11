import SwiftUI

// Mini-program surface parity (owner 12-11, docs/cloud-1209/mp-tokens.md; design system v3 §12).
//
// The mini-program draws its translucent surfaces as ONE flat tint over a backdrop blur:
//   glass (nav back pill, ghost button, inline glass)   --cy-color-bg-glass      rgba(28,28,30,.82)
//   player sheet / scene sheet / drawer                 --cy-comp-sheet-player-glass rgba(44,44,46,.98)
//   tab bar                                             rgba(28,28,30,.82) under a bottom scrim
// with no refraction, no specular rim and no ambient glow. These helpers draw exactly that, so every Liquid Glass /
// system material in the design system resolves to the same MP look. SwiftUI exposes no backdrop blur radius:
// the backdrop is the thinnest system material (the MP blur is 12 pt under an 82 % tint, so the radius barely
// shows); the tint is the MP value. Reduce Transparency draws the solid MP elevated surface.

/// The MP surface colours the design system draws with (player domain; merchant keeps `CYDomainPalette`).
enum CYMPSurface {
    /// `--cy-color-bg-glass` rgba(28,28,30,.82): inline glass (round icon buttons, chips over media, bars).
    static var glass: Color { CYMP.Color.colorBgGlass.swiftUIColor }
    /// `--cy-comp-sheet-player-glass` rgba(44,44,46,.98): every player sheet, drawer and floating card.
    static var sheet: Color { CYMP.Color.compSheetPlayerGlass.swiftUIColor }
    /// The sheet colour of the current role: the player glass above in dark, the merchant white
    /// (`--cy-comp-sheet-merchant-glass` #FFFFFF) in light.
    static let sheetRole = CYColor.dynamic(light: CYMP.Color.compSheetMerchantGlass, dark: CYMP.Color.compSheetPlayerGlass)
    /// `--cy-comp-sheet-player-card` #3A3A3C: a card inside a sheet.
    static var sheetCard: Color { CYMP.Color.compSheetPlayerCard.swiftUIColor }
    /// `--cy-comp-sheet-player-overlay` rgba(0,0,0,.50): the scrim behind a player sheet.
    static var sheetOverlay: Color { CYMP.Color.compSheetPlayerOverlay.swiftUIColor }
    /// `--cy-color-overlay` rgba(0,0,0,.56): the scrim behind a centred modal.
    static var overlay: Color { CYMP.Color.colorOverlay.swiftUIColor }
    /// `--cy-comp-modal-panel` #4D4D4D: the centred (T2) danger-confirm panel.
    static var modalPanel: Color { CYMP.Color.compModalPanel.swiftUIColor }
    /// `--cy-color-sheet-handle` #8E8E93.
    static var sheetHandle: Color { CYMP.Color.colorSheetHandle.swiftUIColor }
    /// Reduce Transparency fallback: `--cy-color-bg-elevated` #1C1C1E.
    static var solid: Color { CYMP.Color.colorBgElevated.swiftUIColor }
    /// `--cy-comp-tabbar-pill` rgba(122,92,255,.22): the selected tab's soft capsule.
    static var tabPill: Color { CYMP.Color.compTabbarPill.swiftUIColor }
}

/// One MP translucent surface: the MP tint over the backdrop blur, clipped to `shape`.
struct CYMPGlassFill<S: Shape>: View {
    let shape: S
    var tint: Color = CYMPSurface.glass

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            shape.fill(CYMPSurface.solid)
        } else {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(tint)
            }
            .environment(\.colorScheme, .dark)
        }
    }
}

extension View {
    /// The MP player sheet lift (`--cy-comp-sheet-player-lift`): a 1 px white .18 top highlight and a soft shadow
    /// cast upwards, so a #2C2C2E panel reads as a layer over the dimmed page.
    func cyMPSheetLift<S: InsettableShape>(in shape: S) -> some View {
        let layers = CYMP.Shadow.compSheetPlayerLift
        let highlight = layers.first { $0.inset } ?? CYMPShadow(inset: true, x: 0, y: 1, blur: 0, spread: 0, color: CYRGB(hex: 0xFFFFFF, alpha: 0.18))
        let drop = layers.first { !$0.inset } ?? CYMPShadow(inset: false, x: 0, y: -12, blur: 40, spread: 0, color: CYRGB(hex: 0x000000, alpha: 0.55))
        return overlay {
            shape
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: highlight.color.swiftUIColor, location: 0),
                            .init(color: highlight.color.swiftUIColor.opacity(0), location: 0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(highlight.y, 0.5)
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .shadow(color: drop.color.swiftUIColor, radius: drop.radius, x: drop.x, y: drop.y)
    }
}

// MARK: - Bottom bar buttons

private struct CYMPBottomBarKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True inside a page's bottom action bar (`cyFloatingPrimary`, `cyBottomCTA`). The MP footer bar turns its
    /// buttons into pills (`--cy-comp-bottom-btn-radius`) with the squash press (`--cy-comp-pill-btn-press`);
    /// in-page buttons keep `--cy-comp-btn-radius` and the even 0.97 press.
    var cyMPBottomBar: Bool {
        get { self[CYMPBottomBarKey.self] }
        set { self[CYMPBottomBarKey.self] = newValue }
    }
}
