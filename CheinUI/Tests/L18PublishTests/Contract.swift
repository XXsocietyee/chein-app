import Testing
@testable import L18Publish

enum L18PublishContract {
    static let ids = [
        "publish-template",
        "template-editor",
        "publish-activity",
        "publish-topic",
        "project-edit",
        "publish-map",
        "topic-pricing",
        "topic-pricing-partner",
        "topic-merchant-info",
        "topic-merchant-apply"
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
