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
        "club-live-board"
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
    #expect(spec?.states == ["not-started", "live", "paused", "ended", "no-permission", "offline", "loading", "error", "empty"])
    // No live provider for the console yet: a signed-in account must not get sample data from the host either.
    #expect(L09ClubOffice.livePageIDs.contains("club-director") == false)
    #expect(L09ClubOffice.hostedDestination(for: "club-director") == nil)
}

@Test func liveBoardReadsTheDirectorSessionOnly() {
    let spec = L09ClubOffice.pages.first { $0.id == "club-live-board" }
    #expect(spec?.title == "队伍状态")
    #expect(spec?.states.contains("missing-param") == true)
    #expect(L09ClubOffice.livePageIDs.contains("club-live-board"))
}
