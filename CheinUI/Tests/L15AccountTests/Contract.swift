import Testing
@testable import L15Account

enum L15AccountContract {
    static let ids = [
        "profile-edit",
        "crop",
        "user-profile",
        "follow-list",
        "address-list",
        "address-edit",
        "settings",
        "about",
        "marketing",
        "privacy",
        "legal",
        "deregister"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L15Account.pages.map(\.id) == L15AccountContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L15Account.pages.count == L15AccountContract.ids.count)
    for page in L15Account.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
