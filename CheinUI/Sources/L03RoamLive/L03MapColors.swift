import SwiftUI
import CheinDesign

/// Map-art palette (content drawing, not UI chrome): the prototype's stylised city map colours
/// (`RJ.map` in proto/pages/roam-journey/_base.js and `.§street`, `.§blk`, `.§river`, fog pattern, glow, route walk),
/// the POI pin tones, the walker dot and the runner halos. Kept in one lane token file so the views carry no literals.
/// Kit request: U10 to adopt these as `CheinMapInk` in CheinDesign.
enum L03MapInk {
    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }
    static let street = rgb(44, 44, 46)
    static let block = rgb(22, 22, 24)
    static let river = rgb(30, 30, 32)
    static let riverDash = rgb(58, 58, 60)
    static let fog = rgb(44, 44, 46)
    static let fogDotA = rgb(58, 58, 60)
    static let fogDotB = rgb(50, 50, 52)
    static let glow = rgb(255, 255, 255, 0.08)
    static let label = rgb(255, 255, 255, 0.22)
    static let labelLit = rgb(255, 255, 255, 0.85)
    static let routeBase = rgb(255, 255, 255, 0.35)
    static let walk = rgb(255, 255, 255)
    static let pinDone = rgb(255, 255, 255)
    /// Backing disc of the mist ring (zz-mist.js `.mi-ring`); the progress stroke is `CheinColor.primaryFill` (pictures 27).
    static let mistBack = rgb(16, 16, 20, 0.62)
    /// `.§dot`: the walker / current location, #0A84FF with a white ring; `.§dotpulse` at 25 %.
    static let me = rgb(10, 132, 255)
    /// `.ro-run` halos: other explorers blue at 25 %, team-mates green at 35 %.
    static let runnerHalo = rgb(142, 142, 147, 0.25)
    static let teamHalo = rgb(255, 255, 255, 0.35)
    /// `.xcxn-card em.team`: the 主题队伍 badge on a nearby photo card.
    static let teamBadge = rgb(255, 255, 255)

    /// `RJ.POIS[].tone`: 河畔咖啡 / 弄堂照相馆 orange, 外滩源 green, 老门柱 blue, 巷口豆浆 red, 苏州河书店 purple.
    static func pin(_ poi: L03POI) -> Color {
        if poi.id == "p5" { return rgb(142, 142, 147) }
        switch poi.tone {
        case .warning: return rgb(142, 142, 147)
        case .success: return rgb(142, 142, 147)
        case .accent: return rgb(142, 142, 147)
        case .destructive: return rgb(142, 142, 147)
        }
    }
}
