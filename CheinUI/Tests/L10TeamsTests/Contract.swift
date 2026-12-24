import Testing
@testable import L10Teams

enum L10TeamsContract {
    static let ids = [
        "team-create",
        "team-detail",
        "team-join",
        "my-teams",
        "club-topic-detail",
        "club-topic-story",
        "pickup-teams"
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
    // A live 项目 console link with a topic id opens the live theme page; without live data or an id it stays 链接已失效.
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: true, topicID: 12, registered: { _ in true }) == .liveTopic(12))
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: true, topicID: 0, registered: { _ in true }) == .missingTopic)
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: true, registered: { _ in true }) == .missingTopic)
    #expect(L10Entry.resolve("club-topic-detail", hosted: true, live: false, topicID: 12, registered: { _ in true }) == .missingTopic)
    #expect(L10Entry.resolve("club-topic-story", hosted: true, live: true, topicID: 12, registered: { _ in true }) == .liveTopic(12))
    #expect(L10Entry.resolve("club-topic-story", hosted: true, live: true, registered: { _ in true }) == .missingStory)
    #expect(L10Entry.resolve("team-detail?teamId=31", hosted: true, registered: { _ in true }) == .missingTeam)
}

@Test func hostedLiveTeamsOpenTheNativePages() {
    #expect(L10Entry.resolve("my-teams", hosted: true, live: true, registered: { _ in false }) == .live("my-teams"))
    #expect(L10Entry.resolve("team-detail", hosted: true, live: true, registered: { _ in false }) == .live("my-teams"))
    #expect(L10Entry.resolve("team-join", hosted: true, live: true, registered: { _ in false }) == .live("team-join"))
    #expect(L10Entry.resolve("team-create", hosted: true, live: true, registered: { _ in true }) == .live("team-create"))
    #expect(L10Entry.resolve("team-detail", hosted: true, live: true, teamID: 31, registered: { _ in false }) == .liveTeam(31))
    #expect(L10Entry.resolve("team-detail", hosted: true, live: true, teamID: 0, registered: { _ in false }) == .live("my-teams"))
    #expect(L10Entry.resolve("team-detail", hosted: true, teamID: 31, registered: { _ in true }) == .routed("my-teams"))
    #expect(L10TeamLimits.sizes == [2, 3, 4])
    #expect(L10Entry.resolve("roam-map", hosted: true, live: true, registered: { _ in true }) == .external)
    #expect(L10Entry.resolve("team-detail?teamId=31", hosted: true, live: true, registered: { _ in true }) == .missingTeam)
    #expect(L10Entry.resolve("my-teams", hosted: false, live: true, registered: { _ in true }) == .preview)
}

@Test func liveCopyNeverInventsCounts() {
    #expect(L10LiveCopy.teamed(joined: 2, max: 4).zh == "已组 2/4")
    #expect(L10LiveCopy.teamed(joined: nil, max: 4).zh == "人数加载失败")
    #expect(L10LiveCopy.distance(nil) == nil)
    #expect(L10LiveCopy.distance(1234) == "1.2 km")
    #expect(L10LiveCopy.distance(80) == "80 m")
}
