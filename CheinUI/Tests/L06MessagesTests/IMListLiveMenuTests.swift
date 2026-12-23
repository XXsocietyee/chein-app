import Testing
@testable import L06Messages

/// The live 消息 list offers only what the server does: no local-only edits, no way into a page without live data.
@MainActor
struct IMListLiveMenuTests {
    @Test func liveMoreMenuLeavesOutPagesWithoutLiveData() {
        #expect(IMListView.morePages(live: true) == ["notify-settings", "blocked-users", "report-list"])
        #expect(!IMListView.morePages(live: true).contains("social-privacy"))
    }

    @Test func sampleMoreMenuKeepsThePrototypeEntries() {
        #expect(IMListView.morePages(live: false) == ["read-all", "notify-settings", "social-privacy", "blocked-users", "report-list"])
    }

    @Test func liveRowsOfferNoLocalOnlyDelete() {
        #expect(IMListView.offersLocalEdits(live: true) == false)
        #expect(IMListView.offersLocalEdits(live: false) == true)
    }
}
