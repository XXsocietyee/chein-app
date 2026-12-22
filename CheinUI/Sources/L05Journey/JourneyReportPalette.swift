import SwiftUI

/// 本局战报 (ui-1 run-report, design/ui1-1222 C1/C2): the approved phones are black, white and grey only, while the
/// shared player palette is the warm 朱印 ramp. These are the design's own neutrals, kept private to this page until
/// U10 adds a neutral ramp to CheinDesign (listed in the PR under "For U10").
enum JourneyReportPalette {
    private static func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    /// `.dk` page ground and the hero fade's end.
    static let ground = rgb(0x000000)
    /// `.g3` / `.gl` cards.
    static let card = rgb(0x141416)
    /// `.gl .r` hairline, `.no` number tile, photo placeholder.
    static let line = rgb(0x232326)
    /// `.gbtn` 结算 capsule.
    static let secondaryFill = rgb(0x1C1C1E)
    /// White ink: titles, values, 分享 capsule, needle, walked line.
    static let ink = rgb(0xFFFFFF)
    /// `.g3 small`, `.stp small`, `.gl small`, row values.
    static let ink2 = rgb(0x98989D)
    /// Title block subline over the map (`.tt p`).
    static let ink2OnMap = rgb(0xB8B8BD)
    /// `.gl .r u` chevrons.
    static let ink3 = rgb(0x636366)
    /// Ruler: minor tick, stop tick, label.
    static let tickMinor = rgb(0x4A4A4E)
    static let tickMajor = rgb(0x8E8E93)
    /// Route not walked yet (`#r0`).
    static let routeLeft = rgb(0x8A8A8F)
    /// Black text on the white pill and the white 分享 capsule.
    static let onInk = rgb(0x000000)
    /// Hero fade: 72 % black at the top (status bar legibility), clear in the middle, ground at the bottom.
    static let fadeTop = rgb(0x000000, 0.72)
    static let fadeClear = rgb(0x000000, 0)
    /// Walker halo (`.wk` 26 px ring at 14 %).
    static let halo = rgb(0xFFFFFF, 0.14)
}
