#if DEBUG
import Testing
@testable import L20Play

/// QA-290: with the Debug fixture world (`--fixture-world`) a hosted L20 page renders its own native view. The tests
/// pass `fixture:` explicitly and install no fixture, so nothing global changes and nothing can leak into other tests.

@Test func fixtureWorldOpensEveryHostedPlayPageNatively() {
    for page in L20Play.pages {
        #expect(L20Play.entry(for: page.id, hosted: true, fixture: true) == nil)
        #expect(L20Play.entry(for: page.id, hosted: true, live: true, fixture: true) == nil)
        #expect(L20Play.entry(for: page.id, hosted: false, fixture: true) == nil)
    }
    // Ids the lane does not own still go to the host.
    #expect(L20Play.entry(for: "roam-history", hosted: true, fixture: true) == "roam-history")
    #expect(L20Play.entry(for: "participation-list", hosted: true, fixture: true) == "participation-list")
}

@Test func withoutTheFixtureWorldHostedPlayPagesKeepTodaysRedirects() {
    #expect(L20Play.entry(for: "play-arrive", hosted: true, fixture: false) == "participation-list")
    #expect(L20Play.entry(for: "play-lead", hosted: true, fixture: false) == "my-teams")
    #expect(L20Play.entry(for: "play-recap", hosted: true, fixture: false) == "roam-history")
    #expect(L20Play.entry(for: "fe-play", hosted: true, fixture: false) == "order-list")
    #expect(L20Play.entry(for: "play-circle", hosted: true, live: false, fixture: false) == "play-circle")
    #expect(L20Play.needsStation("scan", hosted: true, fixture: false))
}

@Test func fixtureWorldRunsTheScanAndPhotoKitsHostedOnly() throws {
    let kits = try #require(L20Play.pages.first { $0.id == "play-kit" })
    for kit in kits.states {
        #expect(!L20Play.needsStation(kit, hosted: true, fixture: true))
    }
}

@MainActor @Test func fixtureWorldShowsPreviewOnlyPagesWhenHosted() {
    for id in L20Play.previewOnly.union(["play-scan"]) {
        #expect(!L20Play.showsUnavailable(id, hosted: true, fixture: true))
    }
}
#endif
