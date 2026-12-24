import Testing
@testable import L18Publish

enum L18PublishContract {
    static let ids = [
        "studio2-public",
        "studio2-site",
        "studio2-results",
        "studio2-invite",
        "studio2-invite-join",
        "studio2-editor",
        "studio2-versions",
        "studio2-place",
        "publish-template",
        "template-editor",
        "publish-activity",
        "publish-topic",
        "project-edit",
        "publish-map",
        "topic-pricing",
        "topic-pricing-partner",
        "topic-merchant-info",
        "topic-merchant-apply",
        "game-import",
        "ar-import"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L18Publish.pages.map(\.id) == L18PublishContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L18Publish.pages.count == L18PublishContract.ids.count)
    for page in L18Publish.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func stopTapUsesThePrototypeMovementThreshold() {
    #expect(L18TopicEdDnD.hold == 0.35)
    #expect(!L18TopicEdDnD.exceededTapSlop(dx: -8, dy: 8))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 8.1, dy: 0))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 0, dy: -8.1))
}

@Test func editorsOpenAsFullScreenCovers() {
    for id in ["template-editor", "publish-activity", "publish-topic", "project-edit"] {
        #expect(L18Publish.isEditor(id))
    }
    #expect(!L18Publish.isEditor("game-import"))
    #expect(!L18Publish.isEditor("ar-import"))
}

@Test func templateEditorRoutesOwnTemplatesAndCopies() {
    #expect(L18PublishScreen.ownTemplateID(["id": "12", "scope": "my"]) == 12)
    #expect(L18PublishScreen.ownTemplateID(["id": "live-template-12", "scope": "my"]) == 12)
    #expect(L18PublishScreen.ownTemplateID(["id": "12"]) == nil)
    #expect(L18PublishScreen.ownTemplateID(["id": "12", "scope": "my", "from": "9"]) == nil)
    #expect(L18PublishScreen.adoptsTemplate(["from": "9"]))
    #expect(L18PublishScreen.adoptsTemplate(["game": "import"]))
    #expect(!L18PublishScreen.adoptsTemplate([:]))
}

@Test func projectEditReadsLiveTopicIDs() {
    #expect(L18PublishScreen.editTopicID(["topicId": "7"]) == 7)
    #expect(L18PublishScreen.editTopicID(["id": "live-topic-12"]) == 12)
    #expect(L18PublishScreen.editTopicID(["id": "pj1"]) == nil)
}
