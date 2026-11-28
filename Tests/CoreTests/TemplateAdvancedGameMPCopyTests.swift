import XCTest
@testable import QuestifyCore

/// mp-publish-b: built-in game card copy from MP `publish/temp/index.wxml:418-519`.
final class TemplateAdvancedGameMPCopyTests: XCTestCase {
    func testKickerPlaceholdersFollowTheGameAndDiceMode() {
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "coinFlip", key: "kicker"), "templateAuthor.mp.coinFlip.kicker")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "diceRoll", key: "kicker", diceMode: "d6"), "templateAuthor.mp.diceRoll.kicker")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "diceRoll", key: "kicker", diceMode: "d20"), "templateAuthor.mp.diceRoll.kicker.d20")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "coinFlip", key: "tails.action"), "templateAuthor.mp.coinFlip.tails.action")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "stopwatch", key: "kicker"), "templateAuthor.mp.stopwatch.kicker")
        XCTAssertNil(TemplateAdvancedGameMPCopy.prompt(section: "reaction", key: "rounds"))
    }

    func testLabelsOnlyChangeWhereTheMPCardDiffers() {
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "quietHold", key: "seconds"), "templateAuthor.mp.quietHold.seconds")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "countdown", key: "seconds"), "templateAuthor.mp.countdown.seconds")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "ballShake", key: "timed"), "templateAuthor.mp.ballShake.timed")
        XCTAssertNil(TemplateAdvancedGameMPCopy.label(section: "countdown", key: "doneText"))
        XCTAssertNil(TemplateAdvancedGameMPCopy.label(section: "reaction", key: "goalMs"))
    }
}
