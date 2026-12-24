import Foundation

/// 第 5 层用的颜色：字、按钮、飞来飞去的小东西。数从网页的 --ink --bg --popc --acc 来。
struct SRDuelInk: Equatable, Sendable {
    var look: DGLook
    /// 字、最显眼的按钮底；bg 是压在最显眼按钮上的字；panel 是旁边那个按钮的底。
    var ink: String, bg: String, panel: String, accent: String
    /// 远处那一段底。
    var sky: String
    /// 地是不是亮的。
    var isLight: Bool
    /// 顶栏、下面那几行字背后压多暗。数照网页：末世才压，顶上白天那格不压，下面只压黄、红、蓝三格。
    var top = 0.0, low = 0.0

    static let hp = "#ff453a", luck = "#34c759"
    static let paper = "#fbf4e2", paperInk = "#241a10", spark = "#fff6d8"
    /// 亮底上，数字、小图标和那一条外面的一圈深墨。
    static let edge = "#1a1008"
    /// 分点那一屏三样东西的颜色：main 是它本来的，bright 是光点中间和数字。
    static func tint(_ stat: DGStat, isLight: Bool) -> (main: String, bright: String) {
        switch stat {
        case .hp: isLight ? ("#b23a2e", "#c9503f") : ("#ff8d7e", "#ffe3dc")
        case .stamina: isLight ? ("#94660a", "#ad7c18") : ("#f5c66a", "#fff1cf")
        case .luck: isLight ? ("#1d7a45", "#2f9158") : ("#7fdca0", "#e2ffe9")
        }
    }

    static func make(look: DGLook, palette: DGPalette) -> SRDuelInk {
        let tone = SRGroundTone.make(look: look, palette: palette), c = plate(look, palette)
        return SRDuelInk(look: look, ink: tone.ink, bg: c.bg, panel: c.panel, accent: tone.accent, sky: tone.sky, isLight: tone.isLight,
                         top: look == .survival && palette != .white ? 0.55 : 0, low: look == .survival ? [.yellow: 0.28, .red: 0.1, .blue: 0.08][palette] ?? 0 : 0)
    }

    private static func plate(_ look: DGLook, _ palette: DGPalette) -> (bg: String, panel: String) {
        switch (look, palette) {
        case (.stardust, .standard): ("#0a0a0a", "#2a2a2a")
        case (.stardust, .red): ("#2a0e12", "#482e32")
        case (.stardust, .yellow): ("#2a2208", "#484028")
        case (.stardust, .blue): ("#0e1914", "#2d3732")
        case (.stardust, .white): ("#f5f6f8", "#d5d6d9")
        case (.paper, .standard): ("#1c1a18", "#302c28")
        case (.paper, .red): ("#f2ead8", "#f7f1e4")
        case (.paper, .yellow): ("#e4d0a6", "#edddba")
        case (.paper, .blue): ("#d2b286", "#c2a27a")
        case (.paper, .white): ("#f4f0e6", "#faf7f1")
        case (.survival, .standard): ("#0e1012", "#2c2e30")
        case (.survival, .red): ("#1c0a0a", "#3a2828")
        case (.survival, .yellow): ("#2a1d0c", "#483b29")
        case (.survival, .blue): ("#111a14", "#2f3831")
        case (.survival, .white): ("#e3e9ee", "#c6cdd3")
        case (.cyber, .standard): ("#0b0b0f", "#2b2a2d")
        case (.cyber, .red): ("#2a2442", "#3f3860")
        case (.cyber, .yellow): ("#2a1712", "#462c24")
        case (.cyber, .blue): ("#1c2128", "#2e353e")
        case (.cyber, .white): ("#1a2230", "#2c384b")
        }
    }
}
