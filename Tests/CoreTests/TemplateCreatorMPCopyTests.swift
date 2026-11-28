import XCTest
@testable import QuestifyCore

/// mp-publish-b: 玩法设置 field copy from MP `publish/temp/index.wxml:136-174` (random · steps · estimate).
final class TemplateCreatorMPCopyTests: XCTestCase {
    private func field(_ family: TemplateCreatorFamily, _ id: String) -> TemplateCreatorField? {
        TemplateCreatorSchema.fields(family).first { $0.id == id }
    }

    func testRandomFieldsUseMPLabelsAndPlaceholders() throws {
        XCTAssertEqual(field(.random, "deckName")?.labelKey, "creator.mp.random.deckName")
        XCTAssertEqual(field(.random, "deckName")?.promptKey, "creator.mp.random.deckName.prompt")
        XCTAssertEqual(field(.random, "drawCount")?.labelKey, "creator.mp.random.drawCount")
        let items = try XCTUnwrap(field(.random, "items"))
        guard case .rows(let card, _, _, let identity) = items.kind else { return XCTFail("items are rows") }
        XCTAssertEqual(identity, "id")
        XCTAssertEqual(card.first { $0.id == "id" }?.promptKey, "creator.mp.random.id.prompt")
        XCTAssertEqual(card.first { $0.id == "id" }?.labelKey, "creator.field.id")
        XCTAssertEqual(card.first { $0.id == "weight" }?.labelKey, "creator.mp.random.weight")
        XCTAssertEqual(card.first { $0.id == "content" }?.promptKey, "creator.mp.random.content.prompt")
    }

    func testStepsAndEstimateUseMPCopyWithoutChangingWireFields() {
        XCTAssertEqual(field(.steps, "eyebrow")?.labelKey, "creator.mp.steps.eyebrow")
        XCTAssertNil(field(.steps, "goal")?.promptKey)
        XCTAssertEqual(TemplateCreatorSchema.fields(.estimate).map(\.id), ["title", "unit", "min", "max", "answer", "tolerance", "reveal", "xp"])
        XCTAssertEqual(field(.estimate, "answer")?.labelKey, "creator.mp.estimate.answer")
        XCTAssertEqual(field(.estimate, "reveal")?.promptKey, "creator.mp.estimate.reveal.prompt")
        XCTAssertEqual(field(.estimate, "tolerance")?.labelKey, "creator.field.tolerance")
        // MP 作答规则 (editor-layout.js:39-40): 次数用完后 亮出正确答案 · 次数上限.
        XCTAssertEqual(field(.qa, "reveal")?.labelKey, "creator.mp.qa.reveal")
        XCTAssertEqual(field(.qa, "maxTries")?.labelKey, "creator.mp.tries")
        XCTAssertEqual(field(.pricePair, "maxTries")?.labelKey, "creator.mp.tries")
        XCTAssertEqual(field(.hiddenObject, "maxTries")?.labelKey, "creator.mp.tries")
        XCTAssertEqual(field(.qa, "multi")?.labelKey, "creator.field.multi")
        // MP 猜预测 card (temp/index.wxml:397-416).
        XCTAssertEqual(field(.predict, "question")?.labelKey, "creator.field.question")
        XCTAssertEqual(field(.predict, "question")?.promptKey, "creator.mp.predict.question.prompt")
        XCTAssertEqual(field(.predict, "hint")?.labelKey, "creator.mp.predict.hint")
        XCTAssertEqual(field(.predict, "revealDays")?.labelKey, "creator.mp.predict.revealDays")
        XCTAssertEqual(TemplateCreatorSchema.fields(.predict).map(\.id), ["question", "hint", "options", "closeAtHour", "revealDays", "revealHour", "xp"])
    }

    func testPricePairHiddenObjectAndQAUseMPCopy() throws {
        XCTAssertEqual(field(.pricePair, "title")?.labelKey, "creator.mp.pricePair.title")
        XCTAssertEqual(field(.pricePair, "title")?.promptKey, "creator.mp.pricePair.title.prompt")
        XCTAssertEqual(field(.hiddenObject, "imageUrl")?.labelKey, "creator.mp.hiddenObject.imageUrl")
        XCTAssertEqual(field(.hiddenObject, "hint")?.labelKey, "creator.field.hint")
        let hotspots = try XCTUnwrap(field(.hiddenObject, "hotspots"))
        guard case .rows(let target, _, _, _) = hotspots.kind else { return XCTFail("hotspots are rows") }
        XCTAssertEqual(target.first { $0.id == "label" }?.promptKey, "creator.mp.hiddenObject.label.prompt")
        XCTAssertEqual(TemplateCreatorSchema.fields(.qa).map(\.id), ["mode", "title", "lead", "imageUrl", "audioUrl", "answerText", "reveal", "shotNote", "maxTries", "xp", "multi", "options"])
    }

    func testQAPromptFollowsAnswerMode() throws {
        let title = try XCTUnwrap(field(.qa, "title"))
        XCTAssertEqual(TemplateCreatorSchema.prompt(title, family: .qa, mode: nil), "creator.mp.qa.title.prompt.TYPE")
        XCTAssertEqual(TemplateCreatorSchema.prompt(title, family: .qa, mode: "PICK"), "creator.mp.qa.title.prompt.PICK")
        XCTAssertEqual(TemplateCreatorSchema.prompt(title, family: .qa, mode: "SHOT"), "creator.mp.qa.title.prompt.SHOT")
        XCTAssertEqual(TemplateCreatorSchema.prompt(title, family: .qa, mode: "OTHER"), "creator.mp.qa.title.prompt.TYPE")
        let shotNote = try XCTUnwrap(field(.qa, "shotNote"))
        XCTAssertEqual(TemplateCreatorSchema.prompt(shotNote, family: .qa, mode: "SHOT"), "creator.mp.qa.shotNote.prompt")
        XCTAssertNil(TemplateCreatorSchema.prompt(try XCTUnwrap(field(.qa, "maxTries")), family: .qa, mode: "SHOT"))
    }
}
