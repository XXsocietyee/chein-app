import Testing
@testable import L09ClubOffice

enum L09ClubOfficeContract {
    static let ids = [
        "club-workbench",
        "club-checkin",
        "club-customers",
        "club-customer-detail",
        "club-settlement",
        "club-payout",
        "club-event-ops",
        "club-governance",
        "club-director",
        "invite-log",
        "club-live-board"
        , "station-codes"
        , "lead-group"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L09ClubOffice.pages.map(\.id) == L09ClubOfficeContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L09ClubOffice.pages.count == L09ClubOfficeContract.ids.count)
    for page in L09ClubOffice.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func hostedOfficeRequiresRealClubSelectionForManagement() {
    for id in ["club-workbench", "club-checkin", "club-customers", "club-customer-detail", "club-event-ops", "club-governance"] {
        #expect(L09ClubOffice.hostedDestination(for: id) == "club-workbench")
    }
}

@Test func hostedMoneyPagesCannotSelectSamplePaymentFlows() {
    #expect(L09ClubOffice.hostedDestination(for: "club-settlement") == "club-settlement")
    #expect(L09ClubOffice.hostedDestination(for: "club-payout") == nil)
    #expect(L09ClubOffice.hostedDestination(for: "club-payout?state=bound") == nil)
}

@Test func directorDeclaresThePrototypeStates() {
    let spec = L09ClubOffice.pages.first { $0.id == "club-director" }
    #expect(spec?.states == [
        "running", "confirmed", "selfrun", "ended", "preparing", "recap", "series", "loading", "error", "network", "empty",
        "merchants", "merchant-invite", "merchant-confirm", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"
    ])
    // Old links keep the prototype's aliases.
    #expect(DirectorScreen.canonical("live") == "running")
    #expect(DirectorScreen.canonical("not-started") == "confirmed")
    #expect(DirectorScreen.canonical("offline") == "network")
    // No live provider for the console yet: a signed-in account must not get sample data from the host either.
    #expect(L09ClubOffice.livePageIDs.contains("club-director") == false)
    #expect(L09ClubOffice.hostedDestination(for: "club-director") == nil)
}

@Test func liveBoardReadsTheDirectorSessionOnly() {
    let spec = L09ClubOffice.pages.first { $0.id == "club-live-board" }
    #expect(spec?.title == "队伍状态")
    #expect(spec?.states.contains("missing-param") == true)
    #expect(spec?.states.contains("team") == true)
    #expect(L09ClubOffice.livePageIDs.contains("club-live-board"))
}
