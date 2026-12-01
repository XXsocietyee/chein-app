import SwiftUI

/// The answer-group kits' own prop colours (G8-kits answer group). Hard-coded in the MP component (`ds-ok` game-prop
/// colours, not theme tokens), so they are copied 1:1.
enum CYAnswerKitPalette {
    // MARK: pricepair (playkit-pricepair/index.js:20-21 `TINTS` / `inkOn`)

    /// Poster tints in the prototype order: red, blue, dark, lavender, green, amber.
    static let pricePairTints: [UInt32] = [0xF0402F, 0x3563E9, 0x2A2A28, 0x8A6BF2, 0x0F7A55, 0xB7791F]

    /// Poster fill and ink for the poster at `index`; the dark one (index % 6 == 2) takes the light ink.
    static func pricePairPoster(_ index: Int) -> (fill: Color, ink: Color) {
        let fill = CYRGB(hex: pricePairTints[((index % pricePairTints.count) + pricePairTints.count) % pricePairTints.count]).swiftUIColor
        let ink = CYRGB(hex: index % 6 == 2 ? 0xE4DDD2 : 0x111114).swiftUIColor
        return (fill, ink)
    }
}
