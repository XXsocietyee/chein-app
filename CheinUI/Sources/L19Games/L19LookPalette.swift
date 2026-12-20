import CheinDesign
import SwiftUI

/// A theme look's own palette (gameplay `_common.js` `T`: bg, card, ink, ink2, accent, buttonBg, buttonInk).
/// These are the theme's content colours — what the author picked for the story world — not app chrome, so they
/// live here as data the way a cover photo does; app UI around them still uses CheinColor.
struct L19LookTokens {
    let bg: Color
    let card: Color
    let ink: Color
    let ink2: Color
    let accent: Color
    let button: Color
    let buttonInk: Color

    init(_ bg: Color, _ card: Color, _ ink: Color, _ ink2: Color, _ accent: Color, _ button: Color, _ buttonInk: Color) {
        self.bg = bg
        self.card = card
        self.ink = ink
        self.ink2 = ink2
        self.accent = accent
        self.button = button
        self.buttonInk = buttonInk
    }
}

enum L19LookColor {
    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }
}

enum L19LookPalette {
    /// `GP.tokens(fam, pal)`: unknown family → stardust, unknown palette → the family's first.
    static func tokens(family: String, palette: String) -> L19LookTokens {
        if let hit = table(family, palette) { return hit }
        let fam = ["stardust", "paper", "survival", "cyber"].contains(family) ? family : "stardust"
        let first = L19LookPalette.first[fam] ?? "default"
        return table(fam, palette) ?? table(fam, first) ?? table("stardust", "default")!
    }

    private static let first: [String: String] = ["stardust": "default", "paper": "white", "survival": "yellow", "cyber": "white"]

    private static func table(_ family: String, _ palette: String) -> L19LookTokens? {
        switch (family, palette) {
        case ("stardust", "default"): return L19LookTokens(L19LookColor.rgb(5, 6, 10), L19LookColor.rgb(255, 255, 255, 0.07), L19LookColor.rgb(244, 241, 234), L19LookColor.rgb(244, 241, 234, 0.62), L19LookColor.rgb(242, 230, 207), L19LookColor.rgb(244, 241, 234), L19LookColor.rgb(10, 10, 10))
        case ("stardust", "blue"): return L19LookTokens(L19LookColor.rgb(4, 17, 14), L19LookColor.rgb(140, 220, 190, 0.08), L19LookColor.rgb(234, 245, 240), L19LookColor.rgb(234, 245, 240, 0.6), L19LookColor.rgb(127, 214, 180), L19LookColor.rgb(234, 245, 240), L19LookColor.rgb(5, 33, 26))
        case ("stardust", "red"): return L19LookTokens(L19LookColor.rgb(18, 6, 10), L19LookColor.rgb(255, 140, 140, 0.08), L19LookColor.rgb(248, 236, 236), L19LookColor.rgb(248, 236, 236, 0.6), L19LookColor.rgb(255, 122, 122), L19LookColor.rgb(248, 236, 236), L19LookColor.rgb(42, 10, 10))
        case ("stardust", "yellow"): return L19LookTokens(L19LookColor.rgb(14, 11, 3), L19LookColor.rgb(255, 214, 10, 0.08), L19LookColor.rgb(248, 242, 222), L19LookColor.rgb(248, 242, 222, 0.6), L19LookColor.rgb(255, 214, 10), L19LookColor.rgb(255, 214, 10), L19LookColor.rgb(26, 20, 0))
        case ("stardust", "white"): return L19LookTokens(L19LookColor.rgb(244, 243, 240), L19LookColor.rgb(0, 0, 0, 0.05), L19LookColor.rgb(17, 17, 17), L19LookColor.rgb(0, 0, 0, 0.55), L19LookColor.rgb(17, 17, 17), L19LookColor.rgb(17, 17, 17), L19LookColor.rgb(244, 243, 240))
        case ("stardust", "xmas"): return L19LookTokens(L19LookColor.rgb(26, 37, 80), L19LookColor.rgb(255, 255, 255, 0.08), L19LookColor.rgb(244, 246, 252), L19LookColor.rgb(174, 184, 214), L19LookColor.rgb(242, 204, 107), L19LookColor.rgb(242, 230, 207), L19LookColor.rgb(26, 37, 80))
        case ("paper", "white"): return L19LookTokens(L19LookColor.rgb(243, 238, 227), L19LookColor.rgb(60, 40, 20, 0.06), L19LookColor.rgb(43, 34, 25), L19LookColor.rgb(43, 34, 25, 0.6), L19LookColor.rgb(155, 45, 32), L19LookColor.rgb(43, 34, 25), L19LookColor.rgb(243, 238, 227))
        case ("paper", "red"): return L19LookTokens(L19LookColor.rgb(246, 236, 228), L19LookColor.rgb(155, 45, 32, 0.07), L19LookColor.rgb(58, 31, 24), L19LookColor.rgb(58, 31, 24, 0.6), L19LookColor.rgb(178, 58, 42), L19LookColor.rgb(178, 58, 42), L19LookColor.rgb(255, 246, 238))
        case ("paper", "yellow"): return L19LookTokens(L19LookColor.rgb(234, 219, 184), L19LookColor.rgb(80, 60, 20, 0.08), L19LookColor.rgb(51, 39, 15), L19LookColor.rgb(51, 39, 15, 0.62), L19LookColor.rgb(138, 90, 18), L19LookColor.rgb(51, 39, 15), L19LookColor.rgb(234, 219, 184))
        case ("paper", "blue"): return L19LookTokens(L19LookColor.rgb(217, 194, 154), L19LookColor.rgb(70, 45, 15, 0.09), L19LookColor.rgb(47, 34, 16), L19LookColor.rgb(47, 34, 16, 0.62), L19LookColor.rgb(107, 62, 18), L19LookColor.rgb(47, 34, 16), L19LookColor.rgb(232, 214, 180))
        case ("paper", "default"): return L19LookTokens(L19LookColor.rgb(23, 19, 14), L19LookColor.rgb(230, 200, 140, 0.08), L19LookColor.rgb(235, 221, 191), L19LookColor.rgb(235, 221, 191, 0.6), L19LookColor.rgb(217, 164, 65), L19LookColor.rgb(217, 164, 65), L19LookColor.rgb(23, 19, 14))
        case ("survival", "yellow"): return L19LookTokens(L19LookColor.rgb(27, 26, 18), L19LookColor.rgb(229, 190, 70, 0.08), L19LookColor.rgb(239, 230, 200), L19LookColor.rgb(239, 230, 200, 0.6), L19LookColor.rgb(224, 178, 58), L19LookColor.rgb(224, 178, 58), L19LookColor.rgb(27, 26, 18))
        case ("survival", "blue"): return L19LookTokens(L19LookColor.rgb(16, 24, 32), L19LookColor.rgb(200, 225, 245, 0.08), L19LookColor.rgb(230, 238, 245), L19LookColor.rgb(230, 238, 245, 0.6), L19LookColor.rgb(156, 198, 232), L19LookColor.rgb(230, 238, 245), L19LookColor.rgb(16, 24, 32))
        case ("survival", "default"): return L19LookTokens(L19LookColor.rgb(15, 16, 17), L19LookColor.rgb(255, 255, 255, 0.06), L19LookColor.rgb(231, 227, 216), L19LookColor.rgb(231, 227, 216, 0.6), L19LookColor.rgb(215, 166, 58), L19LookColor.rgb(215, 166, 58), L19LookColor.rgb(15, 16, 17))
        case ("survival", "red"): return L19LookTokens(L19LookColor.rgb(30, 18, 11), L19LookColor.rgb(230, 140, 80, 0.08), L19LookColor.rgb(241, 224, 207), L19LookColor.rgb(241, 224, 207, 0.6), L19LookColor.rgb(224, 131, 74), L19LookColor.rgb(224, 131, 74), L19LookColor.rgb(30, 18, 11))
        case ("survival", "white"): return L19LookTokens(L19LookColor.rgb(42, 44, 46), L19LookColor.rgb(255, 255, 255, 0.08), L19LookColor.rgb(236, 236, 234), L19LookColor.rgb(236, 236, 234, 0.62), L19LookColor.rgb(201, 204, 207), L19LookColor.rgb(236, 236, 234), L19LookColor.rgb(42, 44, 46))
        case ("cyber", "white"): return L19LookTokens(L19LookColor.rgb(233, 237, 242), L19LookColor.rgb(10, 20, 40, 0.06), L19LookColor.rgb(11, 16, 32), L19LookColor.rgb(11, 16, 32, 0.6), L19LookColor.rgb(10, 132, 255), L19LookColor.rgb(11, 16, 32), L19LookColor.rgb(245, 229, 10))
        case ("cyber", "blue"): return L19LookTokens(L19LookColor.rgb(13, 21, 32), L19LookColor.rgb(120, 180, 255, 0.08), L19LookColor.rgb(228, 238, 250), L19LookColor.rgb(228, 238, 250, 0.6), L19LookColor.rgb(90, 200, 250), L19LookColor.rgb(90, 200, 250), L19LookColor.rgb(13, 21, 32))
        case ("cyber", "red"): return L19LookTokens(L19LookColor.rgb(23, 12, 20), L19LookColor.rgb(255, 90, 140, 0.08), L19LookColor.rgb(249, 230, 238), L19LookColor.rgb(249, 230, 238, 0.6), L19LookColor.rgb(255, 90, 140), L19LookColor.rgb(255, 90, 140), L19LookColor.rgb(23, 12, 20))
        case ("cyber", "yellow"): return L19LookTokens(L19LookColor.rgb(22, 18, 10), L19LookColor.rgb(255, 170, 40, 0.08), L19LookColor.rgb(255, 241, 214), L19LookColor.rgb(255, 241, 214, 0.6), L19LookColor.rgb(255, 170, 40), L19LookColor.rgb(255, 170, 40), L19LookColor.rgb(22, 18, 10))
        case ("cyber", "default"): return L19LookTokens(L19LookColor.rgb(10, 10, 12), L19LookColor.rgb(255, 255, 255, 0.06), L19LookColor.rgb(242, 242, 242), L19LookColor.rgb(242, 242, 242, 0.6), L19LookColor.rgb(245, 229, 10), L19LookColor.rgb(245, 229, 10), L19LookColor.rgb(10, 10, 12))
        default: return nil
        }
    }
}

/// The 圣诞寻树 navy token set (`.gameplay-xm`, from xm-tokens.wxss) — the Christmas theme's content palette.
enum L19XmasInk {
    static let bg = L19LookColor.rgb(26, 37, 80)          // --xm-bg #1A2550
    static let ink = L19LookColor.rgb(244, 246, 252)      // --xm-ink #F4F6FC
    static let mute = L19LookColor.rgb(174, 184, 214)     // --xm-mute #AEB8D6
    static let cream = L19LookColor.rgb(242, 230, 207)    // --xm-cream #F2E6CF
    static let gold = L19LookColor.rgb(242, 204, 107)     // --xm-gold #F2CC6B
    static let mint = L19LookColor.rgb(155, 232, 207)     // --xm-mint #9BE8CF
    static let pink = L19LookColor.rgb(242, 160, 164)     // --xm-pink #F2A0A4
    static let scrim = L19LookColor.rgb(10, 14, 34)       // film / tile scrims rgba(10,14,34,…)
    static let map = L19LookColor.rgb(20, 29, 68)         // map ground #141d44
    static let deep = L19LookColor.rgb(16, 22, 51)        // flip ground, pin ink #101633
    static let tile = L19LookColor.rgb(34, 48, 92)        // city tile ground #22305C
    static let sheet = L19LookColor.rgb(18, 26, 58, 0.72) // .gameplay-xmsheet
    static let book = L19LookColor.rgb(30, 40, 80, 0.92)  // 图鉴 card
    static let knitRed = L19LookColor.rgb(184, 51, 58)    // sweater #B8333A
    static let knitCream = L19LookColor.rgb(239, 231, 214) // sweater #EFE7D6
    static let card = L19LookColor.rgb(247, 241, 227)     // card face #F7F1E3
    static let water = L19LookColor.rgb(42, 58, 122)      // map river #2a3a7a
    static let routeCase = L19LookColor.rgb(11, 18, 48)   // route casing #0b1230
    /// `RC`: route colours A–E.
    static let routes: [Color] = [
        L19LookColor.rgb(242, 160, 164), L19LookColor.rgb(155, 232, 207), L19LookColor.rgb(242, 204, 107),
        L19LookColor.rgb(143, 184, 255), L19LookColor.rgb(201, 167, 255),
    ]

    static func route(_ index: Int) -> Color { routes[abs(index) % routes.count] }
}

/// nav-turn.js turn-by-turn map colours.
enum L19NavInk {
    static let casing = L19LookColor.rgb(8, 49, 92)       // route casing #08315c
}
