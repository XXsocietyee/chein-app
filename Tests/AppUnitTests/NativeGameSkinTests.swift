import XCTest
import SwiftUI
@testable import Questify

/// One black task page as in the approved HTML (kits.js), light paper only for a question the author made light, and the
/// route-look override (look-tokens.wxss `--pk-embed-*`). The test names are pinned in the CI list, so they stay.
@MainActor final class NativeGameSkinTests: XCTestCase {
    func testKitSkinNamesFollowMiniProgramStages() {
        for kind in PlayKitScreenKind.allCases {
            XCTAssertEqual(NativeGameSkin.name(for: kind), .page, "\(kind)")
        }
        XCTAssertEqual(NativeGameSkin.name(for: .qa, qaLight: true), .light)
        XCTAssertEqual(NativeGameSkin.name(for: .bingo, qaLight: true), .page)
    }

    func testSkinValuesAndSchemes() {
        let page = NativeGameSkin.named(.page)
        XCTAssertEqual(page.bg, CYMP.Color.colorBgPage)
        XCTAssertEqual(page.colorScheme, .dark)
        XCTAssertEqual(NativeGameSkin.named(.light).colorScheme, .light)
        for name in NativeGameSkin.Name.allCases {
            let skin = NativeGameSkin.named(name)
            // Black, white and grey only: red is for errors, green for a pass mark, both outside the page palette.
            for colour in [skin.bg, skin.ink, skin.sub, skin.soft, skin.accent, skin.ok] {
                XCTAssertLessThan(max(colour.r, colour.g, colour.b) - min(colour.r, colour.g, colour.b), 0.02, name.rawValue)
            }
            for text in [skin.ink, skin.sub, skin.accent, skin.ok] {
                XCTAssertGreaterThanOrEqual(text.contrastRatio(against: skin.bg), 4.5, name.rawValue)
            }
        }
    }

    func testRouteLookOverridesSkin() {
        let look = CYThemeLook(style: .paper, palette: .yellow)
        let skin = NativeGameSkin.resolve(.page, look: look)
        XCTAssertEqual(skin.bg, CYRGB(hex: 0xE4D0A6))
        XCTAssertEqual(skin.ink, CYRGB(hex: 0x2E2416))
        XCTAssertEqual(skin.sub, CYRGB(hex: 0x47381F))
        XCTAssertEqual(skin.accent, CYRGB(hex: 0x8A2B1C))
        XCTAssertEqual(skin.ok, NativeGameSkin.success)
        XCTAssertEqual(skin.colorScheme, .light)
        XCTAssertEqual(NativeGameSkin.resolve(.page, look: nil), NativeGameSkin.named(.page))
    }

    func testFailWordReadsTimeUpOnlyAfterTheLimit() {
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.notPassed, timedOut: true), "playVerdict.timeUp")
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.notPassed), "playVerdict.failed")
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.passed, timedOut: true), "playVerdict.passed")
    }
}
