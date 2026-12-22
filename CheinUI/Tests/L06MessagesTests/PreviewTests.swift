import SwiftUI
import Testing
@testable import L06Messages

@MainActor @Test func messageFixturesRequireExplicitPreview() {
    let environment = EnvironmentValues()
    let protectedPages = ["im-list", "im-chat", "im-new", "channel-create", "channel-chat", "channel-info"]
    for page in protectedPages {
        #expect(environment.l06Presentation.unavailableTitle(for: page) != nil)
        #expect(L06Presentation.preview.unavailableTitle(for: page) == nil)
    }
}

@MainActor @Test func socialSettingsRequireExplicitPreview() {
    let environment = EnvironmentValues()
    for (page, zh, en) in [("blocked-users", "黑名单", "Blocked"), ("social-privacy", "私信与帖文隐私", "DM and post privacy")] {
        let title = environment.l06Presentation.unavailableTitle(for: page)
        #expect(title?.zh == zh)
        #expect(title?.en == en)
        #expect(L06Presentation.preview.unavailableTitle(for: page) == nil)
    }
}

@MainActor @Test func messageGuardDoesNotInterceptOtherDestinations() {
    for page in ["post-detail", "post-compose", "login"] {
        #expect(EnvironmentValues().l06Presentation.unavailableTitle(for: page) == nil)
    }
}

@MainActor @Test func unverifiedProfileNeverOpensScriptedActionsOutsidePreview() {
    let title = EnvironmentValues().l06Presentation.unavailableTitle(for: "friend-profile")
    #expect(title?.zh == "个人主页")
    #expect(title?.en == "Profile")
    #expect(L06Presentation.preview.unavailableTitle(for: "friend-profile") == nil)
}

@MainActor @Test func missingFriendProfileReturnsToItsActualPresenter() {
    let session = L06Session(pageID: "post-detail", state: "normal")
    let parent = L06Session(pageID: "post-detail", state: "normal")
    parent.go("friend-profile")
    session.go("friend-profile", state: "blocked", context: ["id": "31"])
    let inside = session.friendProfileBack(local: { parent.back() })
    inside?()
    #expect(session.stack.count == 1)
    #expect(parent.stack.count == 2)
    let outside = session.friendProfileBack(local: { parent.back() })
    outside?()
    #expect(parent.stack.count == 1)
    #expect(session.toastText == nil)
}

/// Over a game the frame's exit belongs to the page under the game: a chat that leaves by itself pops its own page.
@Test @MainActor func aHostedChatLeavesItsOwnPageNotTheFrame() {
    let session = L06Session(pageID: "channel-chat", state: "normal")
    var left = 0
    session.leave = { left += 1 }
    session.stack.append(L06Route(pageID: "member-profile", state: "normal"))
    session.back()
    #expect(session.stack.count == 1 && left == 0)
    session.back()
    #expect(session.stack.count == 1 && left == 1)
}
