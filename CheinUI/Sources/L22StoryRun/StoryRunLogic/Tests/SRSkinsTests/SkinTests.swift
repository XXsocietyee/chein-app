import SRCore
import XCTest
@testable import SRSkins

final class SkinTests: XCTestCase {
    func testEveryLookAndPaletteHasASkin() {
        for look in Look.allCases { for palette in Palette.allCases {
            let skin = Skin.of(look, palette)
            XCTAssertEqual(skin.look, look); XCTAssertEqual(skin.palette, palette)
        } }
    }
}
