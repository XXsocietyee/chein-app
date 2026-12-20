import XCTest
import SwiftUI
@testable import Questify

/// G8-kits: MP play-skins.wxss per kit and the route-look override (look-tokens.wxss `--pk-embed-*`).
@MainActor final class NativeGameSkinTests: XCTestCase {
    /// QA-094: MP rolls on the tap and the dice stage shows the roll itself, with no confirm or result sheet over it.
    func testDiceRollsDirectlyAndDrawsItsOwnOutcome() {
        XCTAssertTrue(NativeGameKits.sendsDirectly(kind: .diceRoll, action: "ROLL_DICE", accusation: false))
        XCTAssertTrue(NativeGameKits.ownsOutcome.contains(.diceRoll))
    }

    func testKitSkinNamesFollowMiniProgramStages() {
        XCTAssertEqual(NativeGameSkin.name(for: .qa), .qadark)
        XCTAssertEqual(NativeGameSkin.name(for: .qa, qaLight: true), .qa)
        XCTAssertEqual(NativeGameSkin.name(for: .estimate), .estimate)
        XCTAssertEqual(NativeGameSkin.name(for: .pricePair), .guess)
        XCTAssertEqual(NativeGameSkin.name(for: .hiddenObject), .hidden)
        XCTAssertEqual(NativeGameSkin.name(for: .predict), .predict)
        XCTAssertEqual(NativeGameSkin.name(for: .bingo), .bingo)
        XCTAssertEqual(NativeGameSkin.name(for: .random), .draw)
        XCTAssertEqual(NativeGameSkin.name(for: .branch), .branch)
        XCTAssertEqual(NativeGameSkin.name(for: .stopwatch), .glass)
        XCTAssertEqual(NativeGameSkin.name(for: .diceRoll, d20: true), .qadark)
        XCTAssertEqual(NativeGameSkin.name(for: .sort), .qadark)
        XCTAssertEqual(NativeGameSkin.name(for: .coinFlip), .none)
    }

    func testSkinValuesAndSchemes() {
        XCTAssertEqual(NativeGameSkin.named(.qadark).bg, CYRGB(hex: 0x0D0D10))
        XCTAssertEqual(NativeGameSkin.named(.none), NativeGameSkin.named(.qadark))
        XCTAssertEqual(NativeGameSkin.named(.bingo).accent, CYRGB(hex: 0xFC7EBD))
        XCTAssertEqual(NativeGameSkin.named(.qadark).colorScheme, .dark)
        for light in [NativeGameSkin.Name.estimate, .bingo, .draw, .qa, .glass] {
            XCTAssertEqual(NativeGameSkin.named(light).colorScheme, .light, light.rawValue)
        }
    }

    func testRouteLookOverridesSkin() {
        let look = CYThemeLook(style: .paper, palette: .yellow)
        let skin = NativeGameSkin.resolve(.qadark, look: look)
        XCTAssertEqual(skin.bg, CYRGB(hex: 0xE4D0A6))
        XCTAssertEqual(skin.ink, CYRGB(hex: 0x2E2416))
        XCTAssertEqual(skin.sub, CYRGB(hex: 0x47381F))
        XCTAssertEqual(skin.accent, CYRGB(hex: 0x8A2B1C))
        XCTAssertEqual(skin.ok, NativeGameSkin.success)
        XCTAssertEqual(skin.colorScheme, .light)
        XCTAssertEqual(NativeGameSkin.resolve(.bingo, look: nil), NativeGameSkin.named(.bingo))
    }

    func testFailWordReadsTimeUpOnlyAfterTheLimit() {
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.notPassed, timedOut: true), "playVerdict.timeUp")
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.notPassed), "playVerdict.failed")
        XCTAssertEqual(NativeGameShell<EmptyView, EmptyView>.verdictKey(.passed, timedOut: true), "playVerdict.passed")
    }
}
