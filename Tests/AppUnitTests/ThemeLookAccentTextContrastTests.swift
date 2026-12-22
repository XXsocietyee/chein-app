import XCTest
@testable import Questify

/// r17-L20 (c4 P2-1): the look accent, when used as small text, reads at 4.5:1 on ground and card in every look.
@MainActor
final class ThemeLookAccentTextContrastTests: XCTestCase {
    func testAccentTextIsLegibleInEveryLook() {
        for style in CYThemeLook.Style.allCases {
            for palette in CYThemeLook.Palette.allCases {
                let c = CYThemeLook(style: style, palette: palette).colors
                let t = c.accentText
                XCTAssertGreaterThanOrEqual(t.contrastRatio(against: c.bg), 4.5, "\(style) \(palette) bg")
                XCTAssertGreaterThanOrEqual(t.contrastRatio(against: c.card), 4.5, "\(style) \(palette) card")
            }
        }
    }

    func testLegibleAccentIsUnchanged() {
        let c = CYThemeLook(style: .stardust, palette: .black).colors
        XCTAssertEqual(c.accentText, c.a, "an accent that already reads stays the same colour")
    }
}
