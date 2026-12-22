import XCTest
@testable import Questify

/// r17 #8 (c4 P1-2): the "correct" green and "wrong" red must read at 4.5:1 on every light look.
@MainActor
final class ThemeLookVerdictContrastTests: XCTestCase {
    func testEveryLightLookHasLegibleVerdictColours() {
        var lightLooks = 0
        for style in CYThemeLook.Style.allCases {
            for palette in CYThemeLook.Palette.allCases {
                let look = CYThemeLook(style: style, palette: palette)
                guard look.colorScheme == .light else {
                    XCTAssertNil(look.lightVerdictSuccess, "dark looks keep their regular colours")
                    continue
                }
                lightLooks += 1
                let c = look.colors
                for verdict in [look.lightVerdictSuccess, look.lightVerdictDanger] {
                    let colour = try! XCTUnwrap(verdict)
                    XCTAssertGreaterThanOrEqual(colour.contrastRatio(against: c.bg), 4.5, "\(style) \(palette) bg")
                    XCTAssertGreaterThanOrEqual(colour.contrastRatio(against: c.card), 4.5, "\(style) \(palette) card")
                }
                XCTAssertGreaterThan(look.lightVerdictSuccess!.g, look.lightVerdictSuccess!.r, "success stays green")
                XCTAssertGreaterThan(look.lightVerdictDanger!.r, look.lightVerdictDanger!.g, "danger stays red")
            }
        }
        XCTAssertGreaterThanOrEqual(lightLooks, 5)
    }
}
