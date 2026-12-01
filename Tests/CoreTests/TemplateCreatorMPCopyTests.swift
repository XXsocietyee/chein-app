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

    /// MP temp/index.wxml:612-728 (预制人生 · 拍照审核); wire keys and order unchanged.
    func testProfileAndPhotoCheckUseMPCopy() throws {
        XCTAssertEqual(TemplateCreatorSchema.fields(.profile).map(\.id), ["title", "lead", "avatar", "questions", "xp"])
        XCTAssertEqual(field(.profile, "title")?.promptKey, "creator.mp.profile.title.prompt")
        XCTAssertEqual(field(.profile, "lead")?.labelKey, "creator.mp.profile.lead")
        guard case .object(let avatar) = try XCTUnwrap(field(.profile, "avatar")).kind else { return XCTFail("avatar is an object") }
        XCTAssertEqual(avatar.map(\.labelKey), ["creator.mp.profile.avatar.enabled", "creator.mp.profile.avatar.required"])
        guard case .rows(let question, _, _, let identity) = try XCTUnwrap(field(.profile, "questions")).kind else { return XCTFail("questions are rows") }
        XCTAssertEqual(identity, "key")
        XCTAssertEqual(question.map(\.id), ["key", "label", "kind", "maxLength", "required", "options", "override"])
        XCTAssertEqual(question.first { $0.id == "label" }?.promptKey, "creator.mp.profile.questionLabel.prompt")
        XCTAssertEqual(question.first { $0.id == "maxLength" }?.labelKey, "creator.mp.profile.maxLength")
        let override = try XCTUnwrap(question.first { $0.id == "override" })
        XCTAssertEqual(override.labelKey, "creator.mp.profile.override")
        XCTAssertEqual(override.initial, .null)
        guard case .object(let rewrite) = override.kind else { return XCTFail("override is an object") }
        XCTAssertEqual(rewrite.first { $0.id == "voice" }?.promptKey, "creator.mp.profile.override.voice.prompt")
        XCTAssertEqual(TemplateCreatorSchema.fields(.photoCheck).map(\.id), ["title", "mode", "cardTitle", "cardStyle", "shotNote", "requirement", "frameUrl", "frameOpacity", "minConfidence", "maxTries", "fallback", "xp"])
        XCTAssertEqual(field(.photoCheck, "requirement")?.labelKey, "creator.mp.photoCheck.requirement")
        XCTAssertEqual(field(.photoCheck, "maxTries")?.labelKey, "creator.mp.photoCheck.maxTries")
        XCTAssertEqual(field(.photoCheck, "fallback")?.labelKey, "creator.mp.photoCheck.fallback")
        XCTAssertEqual(field(.qa, "maxTries")?.labelKey, "creator.mp.tries")
    }

    /// MP temp/index.wxml:731-823 (检定); wire keys and order unchanged.
    func testCheckUsesMPCopy() throws {
        XCTAssertEqual(TemplateCreatorSchema.fields(.check).map(\.id), ["checkId", "skill", "tier", "successText", "failText", "successEffects", "failEffects", "critEffects", "fumbleEffects", "advantageIf", "disadvantageIf", "mods", "failCostTag"])
        XCTAssertEqual(field(.check, "skill")?.labelKey, "creator.mp.check.skill")
        XCTAssertEqual(field(.check, "tier")?.labelKey, "creator.field.tier")
        XCTAssertEqual(field(.check, "successText")?.labelKey, "creator.mp.check.successText")
        XCTAssertEqual(field(.check, "failText")?.labelKey, "creator.mp.check.failText")
        XCTAssertEqual(field(.check, "successEffects")?.labelKey, "creator.mp.check.successEffects")
        XCTAssertEqual(field(.check, "failEffects")?.labelKey, "creator.mp.check.failEffects")
        let mods = try XCTUnwrap(field(.check, "mods"))
        XCTAssertEqual(mods.labelKey, "creator.mp.check.mods")
        guard case .rows(let row, _, _, _) = mods.kind else { return XCTFail("mods are rows") }
        XCTAssertEqual(row.first { $0.id == "value" }?.labelKey, "creator.mp.check.mods.value")
        XCTAssertEqual(field(.check, "failCostTag")?.labelKey, "creator.field.failCostTag")
    }

    /// MP temp/index.wxml:870-914 (照片 · 留言 · 打字); wire keys and order unchanged.
    func testAlbumNoteAndTypeInUseMPCopy() throws {
        let images = try XCTUnwrap(field(.album, "images"))
        XCTAssertEqual(images.labelKey, "creator.mp.album.images")
        guard case .rows(let photo, let min, let max, _) = images.kind else { return XCTFail("images are rows") }
        XCTAssertEqual([min, max], [1, 6])
        XCTAssertEqual(photo.first { $0.id == "line" }?.promptKey, "creator.mp.album.line.prompt")
        XCTAssertEqual(TemplateCreatorSchema.fields(.note).map(\.id), ["title", "prompt", "maxLength", "showPrevious", "presets", "xp"])
        XCTAssertEqual(field(.note, "prompt")?.promptKey, "creator.mp.note.prompt.prompt")
        XCTAssertEqual(field(.note, "showPrevious")?.labelKey, "creator.mp.note.showPrevious")
        XCTAssertEqual(TemplateCreatorSchema.fields(.typeIn).map(\.id), ["title", "target", "seconds", "caseSensitive", "tries", "xp", "terminalSkin"])
        XCTAssertEqual(field(.typeIn, "target")?.labelKey, "creator.mp.typeIn.target")
        XCTAssertEqual(field(.typeIn, "target")?.promptKey, "creator.mp.typeIn.target.prompt")
        XCTAssertEqual(field(.typeIn, "terminalSkin")?.labelKey, "creator.mp.typeIn.terminalSkin")
        XCTAssertEqual(field(.typeIn, "caseSensitive")?.labelKey, "creator.field.caseSensitive")
    }

    /// MP temp/index.wxml:927-972 (闭眼盲品 · 今日城市签); wire keys unchanged, 开场签 before 开场签落款.
    func testBlindTasteAndDailySignUseMPCopy() throws {
        XCTAssertEqual(field(.blindTaste, "title")?.promptKey, "creator.mp.blindTaste.title.prompt")
        XCTAssertEqual(field(.blindTaste, "steps")?.labelKey, "creator.mp.blindTaste.steps")
        XCTAssertEqual(field(.blindTaste, "hint")?.labelKey, "creator.mp.blindTaste.hint")
        let options = try XCTUnwrap(field(.blindTaste, "options"))
        guard case .rows(let option, _, _, _) = options.kind else { return XCTFail("options are rows") }
        XCTAssertEqual(option.map(\.id), ["key", "label"])
        XCTAssertEqual(option.first { $0.id == "key" }?.promptKey, "creator.mp.blindTaste.key.prompt")
        XCTAssertEqual(TemplateCreatorSchema.fields(.dailySign).map(\.id), ["poems", "signer", "sealText"])
        XCTAssertEqual(field(.dailySign, "poems")?.labelKey, "creator.mp.dailySign.poems")
        XCTAssertEqual(field(.dailySign, "signer")?.promptKey, "creator.mp.dailySign.signer.prompt")
        XCTAssertEqual(field(.dailySign, "sealText")?.labelKey, "creator.field.sealText")
    }
}
