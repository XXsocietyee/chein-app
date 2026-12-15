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

@Test func l05Host() {
    for id in ["journey-landing", "journey-report", "journey-seats", "journey-settle", "p3-badge-3d"] {
        #expect(L05Entry.resolve(id, hosted: true) == .missing("missing-param"))
    }
    #expect(L05Entry.resolve("journey-xmas", hosted: true) == .session("journey-xmas"))
    #expect(L05Entry.resolve("journey-xmas-city", hosted: true) == .missing("notfound"))
    #expect(L05Entry.resolve("order-list", hosted: true) == .session("order-list"))
    #expect(L05Entry.resolve("p3-badge-wall", hosted: true) == .session("p3-badge-wall"))
    for id in L05JourneyContract.ids {
        #expect(L05Entry.resolve(id, hosted: false) == .local)
    }
}
