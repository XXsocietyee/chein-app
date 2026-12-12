import Testing
@testable import L10Teams

enum L10TeamsContract {
    static let ids = [
        "team-create",
        "team-detail",
        "team-join",
        "my-teams",
        "club-topic-detail",
        "club-topic-story"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L10Teams.pages.map(\.id) == L10TeamsContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L10Teams.pages.count == L10TeamsContract.ids.count)
    for page in L10Teams.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
