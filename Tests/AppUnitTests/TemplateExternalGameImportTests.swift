import XCTest
import Foundation
@testable import Questify

/// 外部游戏 in the play-template editor: pass score, publish route, the import card's state machine and the stub.
final class TemplateExternalGameImportTests: XCTestCase {
    private typealias Machine = TemplateExternalGameImportMachine
    private let game = TemplateExternalGameDraft.Game(name: "Star Hop", version: "1.0.0", packageBytes: 3_200_000, origin: "https://g.example.com/star-hop.zip")

    // MARK: 过关分数

    func testPassScoreOptionsAndDefault() {
        XCTAssertEqual(TemplateExternalGamePassScore.options, [3, 5, 6, 8, 10])
        XCTAssertEqual(TemplateExternalGameDraft().passScore, 6)
    }

    func testScoreAtOrAbovePassScoreIsSuccess() {
        XCTAssertEqual(TemplateExternalGamePassScore.outcome(score: 6, passScore: 6), .success)
        XCTAssertEqual(TemplateExternalGamePassScore.outcome(score: 9, passScore: 6), .success)
        XCTAssertEqual(TemplateExternalGamePassScore.outcome(score: 5, passScore: 6), .failure)
        XCTAssertEqual(TemplateExternalGamePassScore.outcome(score: 0, passScore: 3), .failure)
    }

    // MARK: Draft and publish

    func testMissingGameIsTheFirstIssue() {
        XCTAssertEqual(TemplateExternalGameDraft().issues, [TemplateExternalGameDraft.missingGameIssue])
        XCTAssertEqual(TemplateExternalGameDraft(game: game).issues, [])
        XCTAssertEqual(TemplateExternalGameDraft(game: game, passScore: 7).issues, ["templateExternalGame.issue.passScore"])
    }

    func testPublishRoute() {
        var draft = completeDraft()
        XCTAssertEqual(TemplateExternalGamePublishRoute.route(for: draft), .regular, "not an external game")
        draft.selectExternalGameplay()
        XCTAssertEqual(TemplateExternalGamePublishRoute.route(for: draft), .blocked(firstIssue: TemplateExternalGameDraft.missingGameIssue))
        draft.externalGame?.game = game
        XCTAssertEqual(TemplateExternalGamePublishRoute.route(for: draft), .submitForReview)
        draft.title = ""
        XCTAssertEqual(TemplateExternalGamePublishRoute.route(for: draft), .blocked(firstIssue: "templateAuthor.validation.title"))
    }

    func testSelectingExternalTurnsOffBuiltInGames() {
        var draft = completeDraft()
        draft.advanced.setGameEnabled(.dice, true)
        draft.advanced.setCreatorEnabled(.qa, true)
        draft.validationMethod = .text
        draft.selectExternalGameplay()
        XCTAssertFalse(draft.advanced.enabled("diceRoll"))
        XCTAssertFalse(draft.advanced.enabled("qa"))
        XCTAssertEqual(draft.validationMethod, .manual)
        XCTAssertNotNil(draft.externalGame)
    }

    func testReselectingExternalKeepsTheImportedGame() {
        var draft = TemplateAuthoringDraft(title: "T")
        draft.externalGame = TemplateExternalGameDraft(game: game, passScore: 8)
        draft.selectExternalGameplay()
        XCTAssertEqual(draft.externalGame?.game, game)
        XCTAssertEqual(draft.externalGame?.passScore, 8)
    }

    func testExternalGameStaysOffTheWireAndSurvivesLocalCoding() throws {
        var draft = completeDraft()
        draft.externalGame = TemplateExternalGameDraft(game: game, passScore: 8, allowsSave: false, allowsHaptics: true, ageRating: .twelvePlus)
        let payload = try TemplateAuthoringContract.payload(draft)
        XCTAssertNil(payload["externalGame"])
        let text = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
        XCTAssertFalse(text.contains("Star Hop"), "the game never reaches the template wire")
        let decoded = try JSONDecoder().decode(TemplateAuthoringDraft.self, from: JSONEncoder().encode(draft))
        XCTAssertEqual(decoded.externalGame, draft.externalGame)
    }

    func testOldDraftsDecodeWithoutExternalGame() throws {
        var old = TemplateAuthoringDraft(title: "Old")
        old.externalGame = nil
        let decoded = try JSONDecoder().decode(TemplateAuthoringDraft.self, from: JSONEncoder().encode(old))
        XCTAssertNil(decoded.externalGame)
    }

    // MARK: 成功反馈 / 失败反馈

    func testFeedbackSwitchesAndText() {
        var external = TemplateExternalGameDraft(game: game)
        XCTAssertNil(external.feedback(for: .success), "both switches start off, as in the prototype")
        XCTAssertNil(external.feedback(for: .failure))
        external.setFeedbackText(.success, "ignored while off")
        XCTAssertNil(external.successFeedback)
        external.setFeedback(.success, on: true)
        XCTAssertEqual(external.feedback(for: .success), "")
        external.setFeedbackText(.success, "Well played")
        external.setFeedback(.success, on: true)
        XCTAssertEqual(external.successFeedback, "Well played", "switching on again keeps the text")
        XCTAssertNil(external.failureFeedback, "the other outcome is untouched")
        external.setFeedback(.success, on: false)
        XCTAssertNil(external.successFeedback)
    }

    func testDraftsWithoutFeedbackFieldsStillDecode() throws {
        let json = #"{"passScore":8,"allowsSave":true,"allowsHaptics":false,"ageRating":"9+"}"#
        let decoded = try JSONDecoder().decode(TemplateExternalGameDraft.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.passScore, 8)
        XCTAssertNil(decoded.successFeedback)
        XCTAssertNil(decoded.failureFeedback)
        var withFeedback = decoded
        withFeedback.setFeedback(.failure, on: true)
        withFeedback.setFeedbackText(.failure, "Try again")
        let roundTrip = try JSONDecoder().decode(TemplateExternalGameDraft.self, from: JSONEncoder().encode(withFeedback))
        XCTAssertEqual(roundTrip.failureFeedback, "Try again")
    }

    // MARK: The card

    func testPickerGoesOnToImportOnlyForExternalWithoutAGame() {
        var machine = Machine.picker(selection: "qaText")
        XCTAssertEqual(machine.confirmPicker(hasImportedGame: false), .close)
        machine.pickerSelection = Machine.externalItemID
        XCTAssertEqual(machine.confirmPicker(hasImportedGame: true), .close)
        XCTAssertEqual(machine.page, .picker)
        XCTAssertEqual(machine.confirmPicker(hasImportedGame: false), .importGame)
        XCTAssertEqual(machine.page, .importGame)
    }

    func testSwipesOnlyBetweenPickerAndImport() {
        var machine = Machine.picker(selection: "qaText")
        XCTAssertFalse(machine.canMove(to: .importGame), "only 外部游戏 has an import page")
        machine.pickerSelection = Machine.externalItemID
        XCTAssertTrue(machine.canMove(to: .importGame))
        XCTAssertFalse(machine.canMove(to: .result))
        machine.swipe(to: .importGame)
        XCTAssertEqual(machine.page, .importGame)
        XCTAssertTrue(machine.canMove(to: .picker))
        machine.editLink("https://g.example.com/star-hop.zip")
        _ = machine.tapButton()
        XCTAssertFalse(machine.canMove(to: .picker), "never while reading")
    }

    func testOpenedOnImportHasNoWayBack() {
        var machine = Machine.importing()
        XCTAssertEqual(machine.page, .importGame)
        XCTAssertFalse(machine.canMove(to: .picker))
        XCTAssertFalse(machine.back())
    }

    func testButtonFollowsTheSource() {
        var machine = Machine.importing()
        XCTAssertEqual(machine.button, .read)
        XCTAssertFalse(machine.buttonEnabled, "an empty link cannot be read")
        machine.selectSource(.scan)
        XCTAssertEqual(machine.button, .openScanner)
        XCTAssertEqual(machine.tapButton(), .pick(.scan))
        machine.selectSource(.file)
        XCTAssertEqual(machine.button, .chooseFile)
        XCTAssertEqual(machine.tapButton(), .pick(.file))
        XCTAssertEqual(Machine.picker(selection: nil).button, .hidden)
    }

    func testLinkMustBeHTTPS() {
        var machine = Machine.importing()
        machine.editLink("http://g.example.com/a.zip")
        XCTAssertNil(machine.tapButton())
        XCTAssertEqual(machine.linkProblem, .notHTTPS)
        machine.editLink("https://g.example.com/a.zip")
        XCTAssertNil(machine.linkProblem, "editing clears the problem")
        XCTAssertFalse(Machine.isReadableLink("https://localhost/a.zip"))
        XCTAssertFalse(Machine.isReadableLink("https://g.example.com/a b.zip"))
    }

    func testButtonMorphsThroughReadCheckAcceptDone() {
        var machine = Machine.importing()
        machine.editLink(" https://g.example.com/star-hop.zip ")
        XCTAssertEqual(machine.tapButton(), .read(.link, origin: "https://g.example.com/star-hop.zip"))
        XCTAssertEqual(machine.button, .reading(0))
        machine.readProgress(0.5)
        XCTAssertEqual(machine.button, .reading(0.5))
        XCTAssertFalse(machine.buttonEnabled)
        machine.readFinished()
        XCTAssertEqual(machine.button, .checking)
        machine.checkFinished(accepted: true)
        XCTAssertEqual(machine.page, .result)
        XCTAssertEqual(machine.button, .accepted)
        machine.settle()
        XCTAssertEqual(machine.button, .done)
        XCTAssertEqual(machine.tapButton(), .finish)
    }

    func testRejectionOffersRetry() {
        var machine = Machine.importing()
        machine.editLink("https://g.example.com/pay-game.zip")
        _ = machine.tapButton()
        machine.readFinished()
        machine.checkFinished(accepted: false)
        XCTAssertEqual(machine.page, .importGame)
        XCTAssertEqual(machine.button, .retry)
        XCTAssertEqual(machine.tapButton(), .read(.link, origin: "https://g.example.com/pay-game.zip"))
    }

    func testScannedTextIsRead() {
        var machine = Machine.importing()
        machine.selectSource(.scan)
        XCTAssertEqual(machine.received(origin: "GAME:star-hop"), .read(.scan, origin: "GAME:star-hop"))
        XCTAssertNil(machine.received(origin: "again"), "not while reading")
    }

    // MARK: Stub reader

    func testStubRejectsPayAndNamesTheGame() {
        XCTAssertEqual(TemplateExternalGameStubReader.read(origin: "https://g.example.com/PayDay.zip"), .rejectedPaymentCode)
        guard case .accepted(let value) = TemplateExternalGameStubReader.read(origin: "https://g.example.com/games/star-hop.zip") else {
            return XCTFail("accepted")
        }
        XCTAssertEqual(value.name, "Star Hop")
        XCTAssertEqual(value, (TemplateExternalGameStubReader.read(origin: "https://g.example.com/games/star-hop.zip")).game, "stable")
        XCTAssertTrue((1_200_000...8_900_000).contains(value.packageBytes))
    }

    func testSizeText() {
        XCTAssertEqual(TemplateExternalGameSizeText.megabytes(3_200_000), "3.2 MB")
        XCTAssertEqual(TemplateExternalGameSizeText.megabytes(-5), "0.0 MB")
    }

    // MARK: Picker catalog

    @MainActor func testPickerListsExternalGameAndEditorShowsIt() {
        let items = TemplateGameplayPickerSheet.catalogItems(current: .manual)
        XCTAssertEqual(items.last?.id, Machine.externalItemID)
        XCTAssertEqual(items.last?.category, .external)
        XCTAssertFalse(TemplateGameplayPickerSheet.catalogItems(current: .manual, includeExternal: false).contains { $0.id == Machine.externalItemID })
        var draft = TemplateAuthoringDraft(title: "T")
        draft.selectExternalGameplay()
        XCTAssertEqual(TemplateGameplayPickerSheet.activeItem(for: draft).id, Machine.externalItemID)
    }

    /// App 传感器 can never be completed: no new choice, but a template that has it still shows it and can leave it.
    @MainActor func testPickerListsSensorOnlyForATemplateThatHasIt() {
        for method in TemplateAuthoringMethod.allCases {
            let ids = TemplateGameplayPickerSheet.catalogItems(current: method).map(\.id)
            XCTAssertEqual(ids.contains("method.sensor"), method == .sensor)
            XCTAssertTrue(ids.contains("method.gps"))
        }
        var draft = TemplateAuthoringDraft(title: "T")
        draft.validationMethod = .sensor
        XCTAssertEqual(TemplateGameplayPickerSheet.activeItem(for: draft).id, "method.sensor")
    }

    // MARK: Helpers

    private func completeDraft() -> TemplateAuthoringDraft {
        var draft = TemplateAuthoringDraft(title: "Night walk")
        draft.description = "A short walk"
        draft.players = "2"
        draft.duration = 30
        draft.categoryId = 1
        draft.rewardEnabled = false
        return draft
    }
}

private extension TemplateExternalGameStubReader.Result {
    var game: TemplateExternalGameDraft.Game? {
        if case .accepted(let value) = self { return value }
        return nil
    }
}
