import Testing
@testable import L16Growth

enum L16GrowthContract {
    static let ids = [
        "character",
        "orient-score",
        "badges",
        "badge-3d",
        "growth",
        "leaderboard",
        "video-bounty",
        "collection-book",
        "report",
        "report-list",
        "report-detail",
        "complaint",
        "appeal",
        "invite"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L16Growth.pages.map(\.id) == L16GrowthContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L16Growth.pages.count == L16GrowthContract.ids.count)
    for page in L16Growth.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
