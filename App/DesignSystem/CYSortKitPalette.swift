import SwiftUI

/// The sort-group kits' own prop colours (G8-kits sort group: match, classify, bingo). These values are hard-coded in
/// each MP component's wxss (marked `ds-ok` there: game-prop colours, not theme tokens), so they are copied 1:1.
/// Where the MP reads `var(--lk-*, fallback)`, the in-theme value comes from the topic look (`CYThemeLook`).
enum CYSortKitPalette {
    // MARK: match (playkit-match/index.wxss:114-119 `.ma__c0` … `.ma__c5`)

    /// One colour per pair in turn; the line and both anchors share it.
    static let matchPairs: [Color] = [0x7C9CFF, 0xF2A65A, 0x5BD1B0, 0xE58BD7, 0xF2C14E, 0x9AA0A6].map { CYRGB(hex: $0).swiftUIColor }

    // MARK: classify (playkit-classify/index.wxss:64-74 `.cf__card`)

    /// Paper card face `#E6E3E4` (same colour as the draw card `.paper`).
    static let classifyPaper = CYRGB(hex: 0xE6E3E4).swiftUIColor
    /// Card ink `#111114`.
    static let classifyInk = CYRGB(hex: 0x111114).swiftUIColor
    /// `.cf__card-n` secondary numerals `#6f6f78`.
    static let classifyCount = CYRGB(hex: 0x6F6F78).swiftUIColor

    // MARK: bingo (playkit-bingo/index.wxss:71-117)

    /// Cell border and solid side wall `#000`.
    static let bingoEdge = CYRGB(hex: 0x000000).swiftUIColor
    /// `.bg__cell.pale`: `var(--lk-ink, #ffffff)` face, `var(--lk-bg, #111114)` text.
    static func bingoPaleFace(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYRGB(hex: 0xFFFFFF).swiftUIColor }
    static func bingoPaleInk(_ look: CYThemeLook?) -> Color { look?.colors.bg.swiftUIColor ?? CYRGB(hex: 0x111114).swiftUIColor }
    /// `.bg__cell.dark`: `var(--lk-ctl, #111114)` face, `var(--lk-ink, #ffffff)` text.
    static func bingoDarkFace(_ look: CYThemeLook?) -> Color { look?.colors.ctl.swiftUIColor ?? CYRGB(hex: 0x111114).swiftUIColor }
    static func bingoDarkInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYRGB(hex: 0xFFFFFF).swiftUIColor }
    /// `.bg__cell.done`: lit cell `#3fd2d2` / `#00363a`.
    static let bingoDoneFace = CYRGB(hex: 0x3FD2D2).swiftUIColor
    static let bingoDoneInk = CYRGB(hex: 0x00363A).swiftUIColor
    /// `.bg__cell.line`: the three cells of a finished line `#fc7ebd` / `#5c0030`.
    static let bingoLineFace = CYRGB(hex: 0xFC7EBD).swiftUIColor
    static let bingoLineInk = CYRGB(hex: 0x5C0030).swiftUIColor
    /// `.bg__ribbon`: `#fc7ebd` banner, `#111114` text, black border and wall.
    static let bingoRibbonFace = CYRGB(hex: 0xFC7EBD).swiftUIColor
    static let bingoRibbonInk = CYRGB(hex: 0x111114).swiftUIColor
}
