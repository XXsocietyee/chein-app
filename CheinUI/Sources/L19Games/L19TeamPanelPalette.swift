import SwiftUI

/// The neutral greys of the approved team-panel phones (design/ui1-1222, ui1-roam B1 / B2). The player palette in
/// CheinDesign is warm-tinted; these are the iOS system greys the phones use. Private to the team panel until U10
/// decides whether CheinDesign gets a neutral dark set (listed under "For U10" in the PR).
enum L19TeamPanelPalette {
    private static func grey(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// `.pls` sheet ground #161618.
    static let sheet = grey(0x161618)
    /// `.tmb` button and `.bcb` message card #1C1C1E.
    static let control = grey(0x1C1C1E)
    /// `.bcf` field #2C2C2E.
    static let field = grey(0x2C2C2E)
    /// `.gl` group, `.qk` chips, `.hde` hold #232326.
    static let group = grey(0x232326)
    /// `.tmr i` avatar fill #3A3A3C.
    static let avatar = grey(0x3A3A3C)
    /// The ring of a teammate still on the way, the disabled send #48484A.
    static let away = grey(0x48484A)
    /// Secondary text #98989D.
    static let secondary = grey(0x98989D)
    /// Chevron #636366.
    static let tertiary = grey(0x636366)
    /// Message text #D1D1D6.
    static let messageText = grey(0xD1D1D6)
}
