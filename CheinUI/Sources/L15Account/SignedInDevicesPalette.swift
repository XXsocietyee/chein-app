import SwiftUI

/// 登录的设备 (ui1-settings B1) neutrals. The design is black, white and grey only; CheinDesign has no tokens at these
/// exact greys, so they live here privately (listed for U10 in the PR). Red is used only for an error line.
enum SignedInDevicesPalette {
    /// `.dk` ground.
    static let ground = Color.black
    static let ink = Color.white
    /// `.gl` card #1c1c1e and the 退出其他全部设备 capsule.
    static let card = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    /// `.cp` pill #2c2c2e and the row rule.
    static let raised = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    /// `.gt`, `small`, `.dv span` #98989d.
    static let secondary = Color(red: 152 / 255, green: 152 / 255, blue: 157 / 255)
    /// Row icons and the drawn phone's frame #d1d1d6.
    static let glyph = Color(red: 209 / 255, green: 209 / 255, blue: 214 / 255)
    /// iOS dark system red, for an error line only.
    static let error = Color(red: 255 / 255, green: 69 / 255, blue: 58 / 255)
}

/// Sizes read from the design's CSS (`.dv`, `.dvp`, `.gl`, `.cp`, `.gbtn`).
enum SignedInDevicesMetrics {
    static let phoneWidth: CGFloat = 82
    static let phoneHeight: CGFloat = 168
    static let phoneRadius: CGFloat = 21
    static let phoneBorder: CGFloat = 2.5
    static let notchWidth: CGFloat = 25
    static let notchHeight: CGFloat = 7
    static let headerGap: CGFloat = 20
    static let headerSide: CGFloat = 22
    static let cardRadius: CGFloat = 18
    static let rowMin: CGFloat = 52
    static let rowSide: CGFloat = 14
    static let rowGap: CGFloat = 12
    static let pillHeight: CGFloat = 32
    static let pillSide: CGFloat = 14
    static let capsule: CGFloat = 52
    static let dot: CGFloat = 8
    static let groupTitleSide: CGFloat = 20
}
