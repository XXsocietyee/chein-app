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
    /// `.sd1-me` side padding: the drawn phone starts 22 pt from the edge.
    static let headerSide: CGFloat = 22
    /// `.sd1-me b`: 25 pt bold device name.
    static let nameSize: CGFloat = 25
    /// `.sd1-gt` top padding.
    static let groupTitleTop: CGFloat = 20
    static let rowMin: CGFloat = 52
    /// `.sd1-r` padding: 14 pt at the sides, 11 pt above and below.
    static let rowSide: CGFloat = 14
    static let rowPad: CGFloat = 11
    static let rowGap: CGFloat = 12
    /// `.sd1-r > svg.i`: the icon column.
    static let icon: CGFloat = 20
    /// `.sd1-foot` top padding.
    static let footTop: CGFloat = 28
    static let pillHeight: CGFloat = 32
    static let pillSide: CGFloat = 14
    static let capsule: CGFloat = 52
    static let dot: CGFloat = 8
    /// `.sd1-line`: 14 pt corners, 14 pt under the header.
    static let lineRadius: CGFloat = 14
    static let lineTop: CGFloat = 14
    /// `.sd1-sk`: the list while it loads.
    static let loadingList: CGFloat = 156
    static let busyOpacity: Double = 0.5
}
