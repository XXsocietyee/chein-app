import SwiftUI
import L19Games

// play-kit look tokens (GP-B). A token file: the `GP.tokens` values from proto `gameplay/_common.js`.

// MARK: - Look

/// The theme look the kits render inside: GP-A's `L19GameLook` (`GP.lookStyle`, L19Games), the one gameplay look
/// model. Kits read it through `@Environment(\.kitLook)` only; the game shell sets it from the theme.
extension L19GameLook {
    /// `stardust.default`, the look a kit shows when no theme sets one.
    static let kitDefault = L19GameLook(family: "stardust", palette: "default", font: "hand")
}

private struct KitLookKey: EnvironmentKey {
    static let defaultValue = L19GameLook.kitDefault
}

extension EnvironmentValues {
    var kitLook: L19GameLook {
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
