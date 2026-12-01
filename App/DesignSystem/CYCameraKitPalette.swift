import SwiftUI

/// The camera-group kits' own colours (G8-kits camera group), copied 1:1 from each MP component's wxss (marked
/// `ds-ok` there). Where the MP reads `var(--alb-*, fallback)`, the in-theme value comes from the topic look
/// (`CYThemeLook`), exactly as `look-tokens.wxss` sets those variables.
enum CYCameraKitPalette {
    // MARK: album (playkit-album/index.wxss `.album`, `.album__*`)

    /// `.album` background `var(--alb-bg, #F4F4F6)`: the owner's white album space; in a theme the look bg.
    static func albumBg(_ look: CYThemeLook?) -> Color { look?.colors.bg.swiftUIColor ?? CYRGB(hex: 0xF4F4F6).swiftUIColor }
    /// Title / lines / CTA fill `var(--alb-ink, #1C1C1E)`; in a theme the look ink.
    static func albumInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYRGB(hex: 0x1C1C1E).swiftUIColor }
    /// Page count `var(--alb-sub, rgba(28,28,30,.45))`; in a theme the look mute.
    static func albumSub(_ look: CYThemeLook?) -> Color { look?.colors.mute.swiftUIColor ?? CYRGB(hex: 0x1C1C1E, alpha: 0.45).swiftUIColor }

    // MARK: journey-check (playkit-journey-check/index.wxss `.jc__nat.is-gold`)

    /// 天然 20 gold `#F2C14E`, the same as the die's gilding.
    static let natGold = CYRGB(hex: 0xF2C14E).swiftUIColor
}
