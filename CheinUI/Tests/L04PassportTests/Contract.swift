import Testing
@testable import L04Passport

enum L04PassportContract {
    static let ids = [
        "roam-passport",
        "roam-history",
        "roam-record",
        "city-stamp",
        "citynode-code",
        "tools-monthly-recap",
        "tools-goals",
        "tools-anniversary",
        "tools-export"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L04Passport.pages.map(\.id) == L04PassportContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L04Passport.pages.count == L04PassportContract.ids.count)
    for page in L04Passport.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
