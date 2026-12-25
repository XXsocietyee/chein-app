import Testing
@testable import L15Account

// club-links-1224: 设置's 成为俱乐部主理人 and its 创建俱乐部 route where creating a club is closed (US market).

@MainActor struct SettingsClubHostingTests {
    @Test func hostRowStaysWhileApplyingOrCreatingIsOpen() {
        #expect(SettingsScreen.clubHostingOffered(apply: true, create: true))
        #expect(SettingsScreen.clubHostingOffered(apply: true, create: false))
        #expect(SettingsScreen.clubHostingOffered(apply: false, create: true))
        // Closed: no row.
        #expect(SettingsScreen.clubHostingOffered(apply: false, create: false) == false)
    }

    @Test func createRouteOpensCreateOnlyWhereItIsOpen() {
        #expect(SettingsScreen.clubTarget(.create, createOpen: true, applyOpen: true)?.page == "club-create")
        // Closed: 我的俱乐部 (which hides its own 创建俱乐部), never the closed page.
        let closed = SettingsScreen.clubTarget(.create, createOpen: false, applyOpen: false)
        #expect(closed?.page == "club-mine")
        #expect(closed?.params == [:])
    }

    @Test func applyRouteOpensApplyOnlyWhereItIsOpen() {
        #expect(SettingsScreen.clubTarget(.apply, createOpen: true, applyOpen: true)?.page == "club-apply")
        #expect(SettingsScreen.clubTarget(.apply, createOpen: false, applyOpen: false)?.page == "club-mine")
    }

    @Test func manageAndFailureAreUnchanged() {
        let manage = SettingsScreen.clubTarget(.manage(clubID: "41"), createOpen: false, applyOpen: false)
        #expect(manage?.page == "club-detail")
        #expect(manage?.params == ["id": "41"])
        #expect(SettingsScreen.clubTarget(.failed(message: "x"), createOpen: true, applyOpen: true) == nil)
    }

    @Test func reviewHostAndPreviewsKeepTheRows() {
        // The review host's settings answer true for every route; without a provider the rows are drawn.
        #if DEBUG
        #expect(L15HostLiveSettings().settingsHelpAvailable("club-create"))
        #expect(L15HostLiveSettings().settingsHelpAvailable("club-apply"))
        #endif
        if L15SettingsSource.data == nil {
            #expect(SettingsScreen.clubPageOpen("club-create"))
            #expect(SettingsScreen.clubPageOpen("club-apply"))
        }
    }
}
