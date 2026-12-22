import Testing
@testable import L08Clubs

enum L08ClubsContract {
    static let ids = [
        "club-detail",
        "club-members",
        "club-mine",
        "club-badges",
        "club-apply",
        "club-create",
        "club-edit",
        "club-enroll",
        "club-join-requests",
        "club-roles",
        "club-group-code",
        "club-notify",
        "club-transfer",
        "club-ai-plan",
        "club-event",
        "club-calendar",
        "meetup-checkin"
        , "meetup-album"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L08Clubs.pages.map(\.id) == L08ClubsContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L08Clubs.pages.count == L08ClubsContract.ids.count)
    for page in L08Clubs.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func clubFixturesNeverSupplyARecordToTheHost() {
    for id in ["club-detail", "club-members", "club-badges", "club-mine"] {
        #expect(L08Clubs.sessionPath(for: id) == "pages/talent/list/index")
    }
    for id in ["club-edit", "club-join-requests", "club-roles", "club-group-code", "club-notify", "club-transfer", "club-ai-plan"] {
        #expect(L08Clubs.sessionPath(for: id) == "pages/club/workbench/index")
    }
}
