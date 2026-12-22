import CoreGraphics

/// 登录的设备 sizes read from the design's CSS (`.dvp`, `.cp`, `.gbtn`). Colours, ground, cards, side margin and
/// section titles come from the settings pages' own components (`AccountScreen`, `AccountGroup`, `CheinPaper`).
enum SignedInDevicesMetrics {
    static let phoneWidth: CGFloat = 82
    static let phoneHeight: CGFloat = 168
    static let phoneRadius: CGFloat = 21
    static let phoneBorder: CGFloat = 2.5
    static let notchWidth: CGFloat = 25
    static let notchHeight: CGFloat = 7
    static let headerGap: CGFloat = 20
    static let rowMin: CGFloat = 52
    /// `.r5a .cell` padding, as `AccountRow`.
    static let rowSide: CGFloat = 18
    static let rowGap: CGFloat = 12
    static let pillHeight: CGFloat = 32
    static let pillSide: CGFloat = 14
    static let capsule: CGFloat = 52
    static let dot: CGFloat = 8
}
