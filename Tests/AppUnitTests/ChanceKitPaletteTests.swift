import XCTest
import SwiftUI
@testable import Questify

/// G8-kits chance group: the kits that paint their own field follow the MP wxss fallbacks by default and the topic
/// look inside a theme (`--pk-embed-*` / `--lk-*`).
@MainActor final class ChanceKitPaletteTests: XCTestCase {
    /// playkit-random/index.js `themeFor`: blue / yellow / red, rotating by card position (same card, same colour).
    func testDeckThemeRotatesByPosition() {
        XCTAssertEqual(CYChanceKitPalette.deckTheme(0, look: nil), CYRGB(hex: 0x0B6ADC).swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(1, look: nil), CYRGB(hex: 0xD99A16).swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(2, look: nil), CYRGB(hex: 0xC5372F).swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(3, look: nil), CYChanceKitPalette.deckTheme(0, look: nil))
        XCTAssertEqual(CYChanceKitPalette.deckTheme(-1, look: nil), CYChanceKitPalette.deckTheme(2, look: nil))
    }

    /// In a theme: `--pk-embed-bg` (look bg), `--lk-card`, `--lk-pop`.
    func testDeckThemeReadsTheLook() {
        let look = CYThemeLook(style: .paper, palette: .yellow)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(0, look: look), look.colors.bg.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(1, look: look), look.colors.card.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(2, look: look), look.colors.pop.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckInk(look), look.colors.ink.swiftUIColor)
    }

    /// playkit-coinflip `.cf`: black field, #f2f3f5 ink; diceroll `.dz` ink #2a2540; in a theme the look bg / ink.
    func testCoinAndDiceFieldFallbacks() {
        XCTAssertEqual(CYChanceKitPalette.coinField(nil), CYRGB(hex: 0x000000).swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.coinInk(nil), CYRGB(hex: 0xF2F3F5).swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.diceInk(nil), CYRGB(hex: 0x2A2540).swiftUIColor)
        let look = CYThemeLook(style: .cyber, palette: .red)
        XCTAssertEqual(CYChanceKitPalette.coinField(look), look.colors.bg.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.diceInk(look), look.colors.ink.swiftUIColor)
    }

    /// playkit-dailysign `TEAR_PX` 80 / `DRAG_DAMP` 0.7 and playkit-random `SWIPE_RATIO` 0.22.
    func testGestureThresholdsMatchTheMiniProgram() {
        XCTAssertEqual(ChoiceDailySignKit.tearDistance, 80)
        XCTAssertEqual(ChoiceDailySignKit.dragDamp, 0.7, accuracy: 0.0001)
        XCTAssertEqual(ChanceRandomKit.swipeRatio, 0.22, accuracy: 0.0001)
    }
}
