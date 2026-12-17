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
        "topic-tickets",
        "my-templates"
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

@Test func topicPagesReselectTrustedRecordsInTheirOwnCatalogs() {
    #expect(L17Topics.sessionEntry(for: "info-detail") == "info-guide")
    #expect(L17Topics.sessionEntry(for: "project-detail") == "my-projects")
    for id in ["template-detail", "template-shelf", "topic-preview", "topic-template-detail"] {
        #expect(L17Topics.sessionEntry(for: id) == "template-shelf")
    }
    for id in ["topic-detail", "topic-tickets"] {
        #expect(L17Topics.sessionEntry(for: id) == "topic-list")
    }
    #expect(L17Topics.sessionEntry(for: "topic-detail?id=3") == nil)
    #expect(L17Topics.sessionEntry(for: "my-templates") == nil)
}
