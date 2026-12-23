import Testing
import CheinDesign
import CheinRoute
@testable import L01Frame

/// impact-memory without sample data: the live session opens the native page, never the old 漫游记录 screen.
@Test func impactMemoryIsNativeWhenLive() {
    #expect(CheinSessionPage.nativeWhenLive.contains("impact-memory"))
    #expect(L01Frame.pages.contains { $0.id == "impact-memory" })
    // Guests without providers, previews and CheinHost keep the old mapping.
    #expect(CheinSessionPage.path(for: "impact-memory") == "subpackageRoam/history/index")
}

@MainActor
@Test func impactMemoryShowsTheSamplePageOnlyWhereSamplesAreAllowed() {
    for state in ["normal", "mine-empty", "loading", "error"] {
        #expect(L01ImpactMemoryLivePage.usesSamplePage(samplesAllowed: true, state: state))
        #expect(!L01ImpactMemoryLivePage.usesSamplePage(samplesAllowed: false, state: state))
    }
    // CheinHost picture state of the live page.
    #expect(!L01ImpactMemoryLivePage.usesSamplePage(samplesAllowed: true, state: "live"))
}

@MainActor
@Test func impactMemoryLivePageKeepsTheApprovedEmptyCopy() {
    #expect(L01ImpactMemoryLivePage.title.zh == "老城记忆")
    #expect(L01ImpactMemoryLivePage.title.en == "Old City Memory")
    #expect(L01ImpactMemoryLivePage.emptyTitle.zh == "还没有贡献年份")
    #expect(L01ImpactMemoryLivePage.emptyTitle.en == "No years found yet")
}

@MainActor
@Test func impactMemoryLiveActionGoesToDiscover() {
    // The app's existing wording for going to Discover (L13StateCopy.explore) and its link.
    #expect(L01ImpactMemoryLivePage.actionTitle.zh == "去发现")
    #expect(L01ImpactMemoryLivePage.actionTitle.en == "Explore")
    #expect(L01ImpactMemoryLivePage.destination == "topic-list")
    #expect(CheinSessionPage.nativeWhenLive.contains(L01ImpactMemoryLivePage.destination))
    #expect(CheinLink.to(L01ImpactMemoryLivePage.destination) == "topic-list")
}

@MainActor
@Test func impactMonthHidesTheMemoryRowWithoutSamples() {
    #expect(ImpactMonthPage.showsMemoryRow(samplesAllowed: true, state: "empty"))
    #expect(!ImpactMonthPage.showsMemoryRow(samplesAllowed: false, state: "empty"))
    // CheinHost picture state of a live empty month.
    #expect(!ImpactMonthPage.showsMemoryRow(samplesAllowed: true, state: "empty-live"))
}
