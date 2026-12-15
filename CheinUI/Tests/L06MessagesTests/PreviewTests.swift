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

@MainActor @Test func messageGuardDoesNotInterceptOtherDestinations() {
    for page in ["friend-profile", "social-privacy", "post-detail", "post-compose", "login"] {
        #expect(EnvironmentValues().l06Presentation.unavailableTitle(for: page) == nil)
    }
}
