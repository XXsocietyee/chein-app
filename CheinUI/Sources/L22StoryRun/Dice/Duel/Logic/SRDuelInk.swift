import Foundation

/// 第 5 层用的颜色：字、按钮、飞来飞去的小东西。数从网页的 --ink --bg --popc --acc 来。
struct SRDuelInk: Equatable, Sendable {
    var look: DGLook
    /// 字、最显眼的按钮底；bg 是压在最显眼按钮上的字；panel 是旁边那个按钮的底。
    var ink: String, bg: String, panel: String, accent: String
    /// 远处那一段底。把手外面那一圈用它，和两边的格子隔开。
    var sky: String

    static let hp = "#ff453a", stamina = "#f0b414", luck = "#34c759"
    static let paper = "#fbf4e2", paperInk = "#241a10", spark = "#fff6d8"
    static func bar(_ stat: DGStat) -> String { switch stat { case .hp: hp; case .stamina: stamina; case .luck: luck } }

    static func make(look: DGLook, palette: DGPalette) -> SRDuelInk {
        let tone = SRGroundTone.make(look: look, palette: palette), c = plate(look, palette)
        return SRDuelInk(look: look, ink: tone.ink, bg: c.bg, panel: c.panel, accent: tone.accent, sky: tone.sky)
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
