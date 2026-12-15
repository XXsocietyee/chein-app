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
    for page in ["friend-profile", "post-detail", "post-compose", "login"] {
        #expect(EnvironmentValues().l06Presentation.unavailableTitle(for: page) == nil)
    }
}
