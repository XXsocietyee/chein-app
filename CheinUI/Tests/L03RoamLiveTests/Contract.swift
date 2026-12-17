import Testing
@testable import L03RoamLive

enum L03RoamLiveContract {
    static let ids = [
        "roam-start",
        "roam-session",
        "roam-map",
        "roam-nearby",
        "poi-detail",
        "official-routes",
        "official-route"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L03RoamLive.pages.map(\.id) == L03RoamLiveContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L03RoamLive.pages.count == L03RoamLiveContract.ids.count)
    for page in L03RoamLive.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func l03Host() {
    for id in ["roam-map", "roam-start", "official-routes"] {
        #expect(L03Entry.resolve(id, hosted: true) == .session(id))
    }
    #expect(L03Entry.resolve("roam-session", hosted: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true) == .missingPOI)
    #expect(L03Entry.resolve("official-route", hosted: true) == .missingRoute)
    for id in L03RoamLiveContract.ids {
        #expect(L03Entry.resolve(id, hosted: false) == .local)
    }
    // Signed in with live data: only the walk itself stays on the app's walk recorder.
    for id in ["roam-map", "roam-start", "official-routes", "official-route", "roam-nearby"] {
        #expect(L03Entry.resolve(id, hosted: true, live: true) == .local)
    }
    #expect(L03Entry.resolve("roam-session", hosted: true, live: true) == .session("roam-start"))
    #expect(L03Entry.resolve("poi-detail", hosted: true, live: true) == .missingPOI)
}
