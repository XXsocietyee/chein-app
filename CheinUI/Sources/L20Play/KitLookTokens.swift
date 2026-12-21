import SwiftUI

// play-kit look tokens (GP-B). A token file: the `GP.tokens` values from proto `gameplay/_common.js`.

// MARK: - Look

/// The theme look the kits render inside (`GP.tokens(fam, pal)` in proto `gameplay/_common.js`:
/// `[bg, card, ink, ink2, accent, buttonBg, buttonInk]`). Kits read it through `@Environment(\.kitLook)` only,
/// so the L19Games GameLook model (GP-A) plugs in by setting this one value from the game shell.
struct KitLook: Equatable, Sendable {
    var family: String
    var palette: String
    var ground: Color
    var card: Color
    var ink: Color
    var ink2: Color
    var accent: Color
    var buttonFill: Color
    var buttonInk: Color

    /// `stardust.default`: `#05060A`, `rgba(255,255,255,.07)`, `#F4F1EA`, `rgba(244,241,234,.62)`, `#F2E6CF`,
    /// `#F4F1EA`, `#0A0A0A`.
    static let stardust = KitLook(
        family: "stardust",
        palette: "default",
        ground: Color(red: 5 / 255, green: 6 / 255, blue: 10 / 255),
        card: Color.white.opacity(0.07),
        ink: Color(red: 244 / 255, green: 241 / 255, blue: 234 / 255),
        ink2: Color(red: 244 / 255, green: 241 / 255, blue: 234 / 255).opacity(0.62),
        accent: Color(red: 242 / 255, green: 230 / 255, blue: 207 / 255),
        buttonFill: Color(red: 244 / 255, green: 241 / 255, blue: 234 / 255),
        buttonInk: Color(red: 10 / 255, green: 10 / 255, blue: 10 / 255)
    )
}

private struct KitLookKey: EnvironmentKey {
    static let defaultValue = KitLook.stardust
}

extension EnvironmentValues {
    var kitLook: KitLook {
        get { self[KitLookKey.self] }
        set { self[KitLookKey.self] = newValue }
    }
}

/// Fixed game paint the kits draw as content (not controls): the 城市随机卡 face and backs from `K.random`.
enum KitPaint {
    /// `.face` `#0A84FF`.
    static let cardFace = Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
    /// `CARDS[i][2]`: `#FFD60A`, `#FF453A`, `#0A84FF`.
    static let cardBacks: [Color] = [
        Color(red: 255 / 255, green: 214 / 255, blue: 10 / 255),
        Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255),
        Color(red: 10 / 255, green: 132 / 255, blue: 255 / 255)
    ]
    /// `.gameplay-steps`: `background:#1a1200`.
    static let stepsGround = Color(red: 26 / 255, green: 18 / 255, blue: 0)
}
