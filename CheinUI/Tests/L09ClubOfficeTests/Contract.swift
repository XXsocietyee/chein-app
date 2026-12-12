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
        "club-governance"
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
