import CheinDesign
import SwiftUI

/// The pet cabinet's own greys, read from the approved phones B1-B3 (`design/ui1-1222`, `ui1-citygame`, `.pet`, `.bub`,
/// `.shf`, `.obj`, `.two`, `.rem`, `.lt`). Roles come from `CheinColor` (neutral once #724 lands). Only the shades no
/// role fits (glow, plank, frame, dashed line, row, paper) live here privately, listed in the PR under "For U10". Black, white and grey only; the
/// pictures of found things and the character keep their own colour.
enum L19CityPetPalette {
    private static func grey(_ v: Double, _ a: Double = 1) -> Color {
        Color(red: v / 255, green: v / 255, blue: v / 255, opacity: a)
    }

    /// `.pet` radial ground: #3a3a3e → #1a1a1c → #070708.
    static let glowInner = Color(red: 58 / 255, green: 58 / 255, blue: 62 / 255)
    static let glowMiddle = Color(red: 26 / 255, green: 26 / 255, blue: 28 / 255)
    static let glowOuter = Color(red: 7 / 255, green: 7 / 255, blue: 8 / 255)
    /// `.bub`: white bubble, black ink.
    static let bubble = CheinColor.primaryFill
    static let bubbleInk = CheinColor.primaryText
    /// `.shf` plank: #77777c → #39393c → #1f1f21.
    static let plankTop = Color(red: 119 / 255, green: 119 / 255, blue: 124 / 255)
    static let plankMiddle = Color(red: 57 / 255, green: 57 / 255, blue: 60 / 255)
    static let plankBottom = Color(red: 31 / 255, green: 31 / 255, blue: 33 / 255)
    static let plankShadow = grey(0, 0.75)
    /// `.obj div`: the white frame around a found thing, and `.obj div.e`, the dashed empty place.
    static let frame = grey(244)
    static let frameShadow = grey(0, 0.6)
    static let dashed = Color(red: 106 / 255, green: 106 / 255, blue: 110 / 255)
    /// `.ask span` / `.two div` / `.rem`: chip, card and row fills.
    static let chip = CheinColor.raised
    static let card = CheinColor.surface
    static let row = Color(red: 35 / 255, green: 35 / 255, blue: 38 / 255)
    static let rowLine = Color(red: 50 / 255, green: 50 / 255, blue: 54 / 255)
    static let rowButton = CheinColor.strong
    static let sheet = CheinColor.sheet
    static let ink = CheinColor.textPrimary
    static let mute = CheinColor.textSecondary
    /// `.lt`: the letter paper and its ink, `.pm` the postmark.
    static let paper = Color(red: 247 / 255, green: 247 / 255, blue: 245 / 255)
    static let paperInk = grey(17)
    static let postmark = grey(51)
    static let paperShadow = grey(0, 0.7)
}
