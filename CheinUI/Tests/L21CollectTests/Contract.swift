import Testing
@testable import L21Collect

enum L21CollectContract {
    static let ids = ["sc-find", "sc-collection", "sc-item", "sc-merchant-home", "sc-make"]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L21Collect.pages.map(\.id) == L21CollectContract.ids)
}

@Test func everyPageDeclaresStates() {
    for page in L21Collect.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@MainActor @Test func coverPagesAreTheFindAndMakeFlows() {
    #expect(L21Nav.coverPages == ["sc-find", "sc-make"])
}
