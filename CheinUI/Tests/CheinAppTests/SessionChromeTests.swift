import Testing
import CheinRoute
@testable import CheinApp

/// QA-257: a member 主页 or club chat the frame pushed itself (no stack above) carries the lane back in its own
/// system bar, so it never stacks a back row over that bar. Pushed or hosted pages keep the old chrome.
@Test func memberProfileAndClubChatAtTheFrameRootPutTheBackInTheirSystemBar() {
    for path in [CheinSessionPage.memberProfile(id: "42"), CheinSessionPage.clubChat(id: "7")] {
        #expect(CheinSessionChrome.backInSystemBar(path: path, pushed: false, hosted: false))
        #expect(!CheinSessionChrome.backInSystemBar(path: path, pushed: true, hosted: false))
        #expect(!CheinSessionChrome.backInSystemBar(path: path, pushed: false, hosted: true))
        #expect(!CheinSessionChrome.backInSystemBar(path: path, pushed: true, hosted: true))
    }
}

@Test func otherSessionPagesKeepTheirBackRow() {
    for path in [CheinSessionPage.orders, CheinSessionPage.externalGameImport, "pages/index/index", "member-profile"] {
        #expect(!CheinSessionChrome.backInSystemBar(path: path, pushed: false, hosted: false))
    }
}
