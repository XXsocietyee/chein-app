import Testing
@testable import L05Journey

enum L05JourneyContract {
    static let ids = [
        "journey-report",
        "journey-landing",
        "journey-seats",
        "journey-promo",
        "journey-settle",
        "journey-xmas",
        "journey-xmas-city",
        "p3-badge-wall",
        "p3-badge-3d",
        "p3-stamp-album",
        "p3-stamp-camera",
        "p3-object-cards"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L05Journey.pages.map(\.id) == L05JourneyContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L05Journey.pages.count == L05JourneyContract.ids.count)
    for page in L05Journey.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
