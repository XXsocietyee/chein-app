import XCTest
import SwiftUI
@testable import Questify

/// G8-kits chance group: the kits that paint their own field follow the MP wxss fallbacks by default and the topic
/// look inside a theme (`--pk-embed-*` / `--lk-*`).
@MainActor final class ChanceKitPaletteTests: XCTestCase {
    /// Outside a theme look the deck has no coloured field: every position is the player's page (games lead 12-25).
    func testDeckFieldIsThePageOutsideALook() {
        for index in [-1, 0, 1, 2, 3] {
            XCTAssertEqual(CYChanceKitPalette.deckTheme(index, look: nil), CYDS.Tone.bg)
        }
        XCTAssertEqual(CYChanceKitPalette.deckInk(nil), CYDS.Tone.text)
    }

    /// In a theme: `--pk-embed-bg` (look bg), `--lk-card`, `--lk-pop`, rotating by card position.
    func testDeckThemeReadsTheLook() {
        let look = CYThemeLook(style: .paper, palette: .yellow)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(0, look: look), look.colors.bg.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(1, look: look), look.colors.card.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(2, look: look), look.colors.pop.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.deckTheme(3, look: look), CYChanceKitPalette.deckTheme(0, look: look))
        XCTAssertEqual(CYChanceKitPalette.deckTheme(-1, look: look), CYChanceKitPalette.deckTheme(2, look: look))
        XCTAssertEqual(CYChanceKitPalette.deckInk(look), look.colors.ink.swiftUIColor)
    }

    /// Coin and dice outside a look: the player's page and its text (no lit dice floor); in a theme the look bg / ink.
    func testCoinAndDiceFieldFallbacks() {
        XCTAssertEqual(CYChanceKitPalette.coinField(nil), CYDS.Tone.bg)
        XCTAssertEqual(CYChanceKitPalette.coinInk(nil), CYDS.Tone.text)
        XCTAssertEqual(CYChanceKitPalette.diceField(nil), CYDS.Tone.bg)
        XCTAssertEqual(CYChanceKitPalette.diceInk(nil), CYDS.Tone.text)
        let look = CYThemeLook(style: .cyber, palette: .red)
        XCTAssertEqual(CYChanceKitPalette.coinField(look), look.colors.bg.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.diceField(look), look.colors.bg.swiftUIColor)
        XCTAssertEqual(CYChanceKitPalette.diceInk(look), look.colors.ink.swiftUIColor)
    }

    /// playkit-dailysign `TEAR_PX` 80 / `DRAG_DAMP` 0.7. (playkit-random has no swipe any more: tap to flip.)
    func testGestureThresholdsMatchTheMiniProgram() {
        XCTAssertEqual(ChoiceDailySignKit.tearDistance, 80)
        XCTAssertEqual(ChoiceDailySignKit.dragDamp, 0.7, accuracy: 0.0001)
    }
}
