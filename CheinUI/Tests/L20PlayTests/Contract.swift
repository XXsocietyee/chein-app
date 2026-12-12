import Testing
@testable import L20Play

enum L20PlayContract {
    static let ids = [
        "play-kit",
        "play-arrive",
        "play-scan",
        "play-proof",
        "play-lead",
        "play-sensor",
        "play-merchant",
        "play-circle",
        "play-hub",
        "play-recap",
        "fe-play",
        "free-explore",
        "poi-challenge"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L20Play.pages.map(\.id) == L20PlayContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L20Play.pages.count == L20PlayContract.ids.count)
    for page in L20Play.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
