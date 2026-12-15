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

@Test func hostedPlayStartsFromOwnedRecordsWithoutFixtureIDs() {
    let entries = [
        "play-arrive": "participation-list", "play-scan": "participation-list",
        "play-proof": "participation-list", "play-merchant": "participation-list",
        "play-lead": "my-teams", "fe-play": "order-list", "free-explore": "order-list"
    ]
    for page in L20Play.pages {
        #expect(L20Play.entry(for: page.id, hosted: true) == entries[page.id])
        #expect(L20Play.entry(for: page.id, hosted: false) == nil)
    }
}

@Test func hostedKitsRequireARealStationForScanningAndProofOnly() throws {
    let kits = try #require(L20Play.pages.first { $0.id == "play-kit" })
    for kit in kits.states {
        #expect(L20Play.needsStation(kit, hosted: true) == ["scan", "photo"].contains(kit))
        #expect(!L20Play.needsStation(kit, hosted: false))
    }
}
