#if DEBUG
import Testing
@testable import L19Games

/// QA-290: the Debug fixture world (`--fixture-world`) opens the local Christmas hunt in the live app. The tests pass
/// `fixture:` explicitly and install no fixture, so nothing global changes and nothing can leak into other tests.

@Test func fixtureWorldOpensTheChristmasHuntNativelyWhenHosted() {
    for page in L19Games.pages {
        for state in page.states {
            #expect(L19Games.entry(for: page.id, state: state, hosted: true, fixture: true) == nil)
            #expect(L19Games.entry(for: page.id, state: state, hosted: false, fixture: true) == nil)
        }
    }
    // The host's own page still belongs to the host.
    #expect(L19Games.entry(for: "journey-xmas", state: "normal", hosted: true, fixture: true) == "journey-xmas")
}

@Test func fixtureHelperNeedsAHostedPage() {
    #expect(L19FixtureWorld.opensNative(hosted: true, fixture: true))
    // CheinHost: not hosted (no session page), so nothing changes there.
    #expect(!L19FixtureWorld.opensNative(hosted: false, fixture: true))
    #expect(!L19FixtureWorld.opensNative(hosted: true, fixture: false))
}

@Test func fixturePagesNeedTheLaunchArgument() {
    // A test process is never launched with `--fixture-world`, so even an installed fixture (CheinHost, other tests)
    // leaves every redirect as it is today.
    #expect(!L19FixtureWorld.launchRequested)
    #expect(!L19FixtureWorld.opensPages)
}
#endif
