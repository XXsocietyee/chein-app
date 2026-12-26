import Testing
@testable import L10Teams

/// A team link opens that team; every other param of another lane is dropped.
@Test func aTeamLinkKeepsItsTeam() {
    let pushed: [String: String] = ["teamId": "42", "code": "AB23CD", "topicId": "8", "status": "leader"]
    #expect(L10Teams.rootParams("team-detail", pushed) == ["teamId": "42"])
    #expect(L10Teams.rootParams("team-join", pushed) == ["code": "AB23CD"])
    #expect(L10Teams.rootParams("my-teams", pushed) == ["code": "AB23CD"])
    #expect(L10Teams.rootParams("club-topic-detail", pushed) == ["topicId": "8"])
    #expect(L10Teams.rootParams("pickup-teams", pushed).isEmpty)
}

@Test func aTeamLinkWithoutATeamOpensTheList() {
    let team = L10Entry.resolve("team-detail", hosted: true, live: true, teamID: 42) { _ in true }
    #expect(team == .liveTeam(42))
    let none = L10Entry.resolve("team-detail", hosted: true, live: true, teamID: 0) { _ in true }
    #expect(none == .live("my-teams"))
}
