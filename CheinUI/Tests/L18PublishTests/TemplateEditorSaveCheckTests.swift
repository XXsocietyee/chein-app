import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L18Publish

// template-editor · the page's own check before a save: from a story only the title and the game.

@Test func storyCheckIsTitleAndGameOnly() {
    let bare = L18TemplateDraft(title: "门牌年份观察", game: "coin")
    #expect(TemplateEditorScreen.issues(bare, mode: .story).isEmpty)
    // Highlights, categories and rules are not asked for from a story; 发布 asks for all of them.
    let publish = TemplateEditorScreen.issues(bare, mode: .publish)
    #expect(publish["desc"] != nil)
    #expect(publish["cats"] != nil)
    #expect(publish["rules"] != nil)
}

@Test func storyCheckNeedsATitleAndAGame() {
    #expect(TemplateEditorScreen.issues(L18TemplateDraft(title: "", game: "coin"), mode: .story).keys.sorted() == ["title"])
    #expect(TemplateEditorScreen.issues(L18TemplateDraft(title: "门牌", game: ""), mode: .story).keys.sorted() == ["finish"])
    #expect(TemplateEditorScreen.issues(L18TemplateDraft(title: "门牌", modules: ["reward"], game: "coin"), mode: .story).keys.sorted() == ["finish"])
}

@Test func storyCheckKeepsTheGamesRequiredFields() {
    let text = L18TemplateDraft(title: "门牌", game: "qaText", question: "哪一年？", answer: "")
    #expect(TemplateEditorScreen.issues(text, mode: .story)["finish"] == "请填写问题和正确答案")
    let pick = L18TemplateDraft(title: "门牌", game: "qaPick", question: "哪一年？",
                                options: [L18TemplateOption(text: "1926", correct: false), L18TemplateOption(text: "1937", correct: false)])
    #expect(TemplateEditorScreen.issues(pick, mode: .story)["finish"] == "请设置正确答案")
}

@Test func draftCheckIsTheTitle() {
    #expect(TemplateEditorScreen.issues(L18TemplateDraft(title: "门牌"), mode: .draft).isEmpty)
    #expect(TemplateEditorScreen.issues(L18TemplateDraft(title: " "), mode: .draft).keys.sorted() == ["title"])
}

@Test func unsupportedPartsAreNamedInTheFormsWords() {
    let names = TemplateEditorScreen.names(["categories", "coupon", "coupon", "objectCard", "someField"])
    #expect(names.zh == "玩法类别、优惠券、拍物成卡、其他设置")
    #expect(names.en == "Gameplay category, Coupon, Turn objects into cards, Other settings")
}

@MainActor @Test func defaultProviderSendsNothing() async {
    final class Bare: L18PublishData {
        var l18SignedIn: Bool { true }
        func l18ActivityAccess() async -> L18PublishAccess { .allowed }
        func l18Options(_ kind: L18PublishOptionKind) async -> CheinLoad<[L18PublishOption]> { .empty }
        func l18MerchantAccess() async -> L18MerchantAccess { .allowed }
        func l18SearchPlaces(_ query: String) async -> CheinLoad<[L18PublishPlace]> { .empty }
        func l18SubmitActivity(_ draft: L18ActivityDraft) async -> L18PublishWriteResult { .unknown }
        func l18UploadActivityCover(_ image: Data) async -> L18CoverUploadResult { .unavailable }
        func l18SubmitTopic(_ draft: L18TopicDraft) async -> L18TopicSubmitResult { .unknown }
        func l18Partner(topicID: Int, type: String, partnerID: Int) async -> CheinLoad<L18PartnerInfo> { .empty }
        func l18UploadImage(_ image: Data, use: L18ImageUse) async -> L18CoverUploadResult { .unavailable }
        func l18MerchantTopic(topicID: Int) async -> CheinLoad<L18MerchantTopicInfo> { .empty }
        func l18MerchantApplyTarget(topicID: Int, nodeID: Int) async -> CheinLoad<L18MerchantApplyTarget> { .empty }
        func l18SubmitMerchantApply(_ draft: L18MerchantApplyDraft) async -> L18MerchantApplyResult { .unknown }
    }
    let result = await Bare().l18SaveTemplate(L18TemplateDraft(title: "门牌", game: "coin"), as: .story, visit: UUID())
    #expect(result == .notSent)
}
