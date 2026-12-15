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

@Test func unboundTeamsKeepEveryPrototypeState() {
    for page in L10Teams.pages {
        #expect(L10Entry.resolve(page.id, hosted: false, registered: { _ in true }) == .preview)
    }
}

@Test func hostedTeamsRequireOwnedSelections() {
    let parents = ["team-create": "order-list", "team-detail": "my-teams",
                   "my-teams": "my-teams", "team-join": "team-join"]
    for (id, parent) in parents {
        #expect(L10Entry.resolve(id, hosted: true, registered: { $0 == parent }) == .routed(parent))
        #expect(L10Entry.resolve(id, hosted: true, registered: { _ in false }) == .missingTeam)
    }
}

@Test func hostedTeamsNeverAdmitUnverifiedTopicsOrFixtureIDs() {
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, registered: { _ in true }) == .missingTopic)
    #expect(L10Entry.resolve("club-topic-story", hosted: true, registered: { _ in true }) == .missingStory)
    #expect(L10Entry.resolve("team-detail?teamId=31", hosted: true, registered: { _ in true }) == .missingTeam)
}
