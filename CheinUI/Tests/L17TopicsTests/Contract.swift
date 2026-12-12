import Testing
@testable import L17Topics

enum L17TopicsContract {
    static let ids = [
        "my-projects",
        "project-detail",
        "info-guide",
        "info-detail",
        "earnings",
        "income-detail",
        "earnings-analysis",
        "template-detail",
        "topic-preview",
        "topic-template-detail",
        "template-shelf",
        "topic-detail",
        "topic-tickets"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L17Topics.pages.map(\.id) == L17TopicsContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L17Topics.pages.count == L17TopicsContract.ids.count)
    for page in L17Topics.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
