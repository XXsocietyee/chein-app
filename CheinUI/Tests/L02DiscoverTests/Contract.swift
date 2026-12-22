import Testing
@testable import L02Discover

enum L02DiscoverContract {
    static let ids = [
        "home-feed",
        "topic-list",
        "activity-list",
        "official-inbox",
        "official-mine",
        "official-organizer",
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

@Test func merchantFormsAndReceiptsStayInPreview() throws {
    let page = try #require(L02Discover.pages.first { $0.id == "merchant-intro" })
    let hosted = L02MerchantAccess(hosted: true)
    let preview = L02MerchantAccess(hosted: false)
    for state in page.states + ["unknown"] {
        #expect(hosted.previewState(state) == nil)
        #expect(preview.previewState(state) == state)
    }
    #expect(!hosted.showsNotice(page: page.id))
    #expect(preview.showsNotice(page: page.id))
    #expect(hosted.showsNotice(page: "activity-list"))
    #expect(hosted.publishIndex == 3)
    #expect(preview.publishIndex == 4)
}

@MainActor @Test func usageCountsSearchResultsAndLeavesAFailedSearchUnknown() {
    let row = L02LiveResult(id: "1", type: "topic", title: "")
    #expect(L02Live.count(.loaded(L02LiveResults(results: [row, row]))) == 2)
    #expect(L02Live.count(.empty) == 0)
    #expect(L02Live.count(.failed(message: "offline")) == nil)
}
