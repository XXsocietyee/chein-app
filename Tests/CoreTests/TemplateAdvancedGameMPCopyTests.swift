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

    func testCompassShoutAndSortUseMPCopy() {
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "compass", key: "compassHint"), "templateAuthor.mp.compass.hint")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "compass", key: "compassHint"), "templateAuthor.mp.compass.hintLabel")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "shout", key: "seconds"), "templateAuthor.mp.shout.seconds")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "sort", key: "items"), "templateAuthor.mp.sort.item")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "sort", key: "add"), "templateAuthor.mp.sort.add")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "match", key: "left"), "templateAuthor.mp.match.left")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.prompt(section: "classify", key: "bins"), "templateAuthor.mp.classify.bin")
        XCTAssertEqual(TemplateAdvancedGameMPCopy.label(section: "classify", key: "items"), "templateAuthor.mp.classify.items")
        XCTAssertNil(TemplateAdvancedGameMPCopy.label(section: "match", key: "left"))
        XCTAssertNil(TemplateAdvancedGameMPCopy.label(section: "compass", key: "tolerance"))
    }
}
