import Testing
@testable import L02Discover

enum L02DiscoverContract {
    static let ids = [
        "home-feed",
        "topic-list",
        "activity-list",
        "merchant-intro",
        "search",
        "search-results",
        "search-map",
        "city-picker",
        "square",
        "my-likes",
        "notifications",
        "notify-settings",
        "scan-entry"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L02Discover.pages.map(\.id) == L02DiscoverContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L02Discover.pages.count == L02DiscoverContract.ids.count)
    for page in L02Discover.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
