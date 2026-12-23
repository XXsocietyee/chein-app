import Testing
@testable import L15Account

enum L15AccountContract {
    static let ids = [
        "profile-edit",
        "crop",
        "user-profile",
        "follow-list",
        "address-list",
        "address-edit",
        "settings",
        "login-password",
        "about",
        "marketing",
        "privacy",
        "consent-record",
        "legal",
        "deregister",
        "signed-in-devices",
        "my-data-copy",
        "app-update",
        "support-requests",
        "age-gate",
        "minor-mode",
        "guardian-auth"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L15Account.pages.map(\.id) == L15AccountContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L15Account.pages.count == L15AccountContract.ids.count)
    for page in L15Account.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func socialDestinationsNeverTrustPreviewMemberIDs() {
    for id in ["p1", "123", "self"] {
        let other = L15Route(pageID: "user-profile", state: "normal", params: ["id": id])
        #expect(other.socialSessionID == nil)
    }
    #expect(L15Route(pageID: "user-profile", state: "self", params: [:]).socialSessionID == "user-profile-self")
    #expect(L15Route(pageID: "user-profile", state: "normal", params: ["self": "1", "id": "3"]).socialSessionID == "user-profile-self")
    #expect(L15Route(pageID: "follow-list", state: "normal", params: ["tab": "1"]).socialSessionID == "follow-list-followers")
    #expect(L15Route(pageID: "follow-list", state: "normal", params: ["tab": "other"]).socialSessionID == "follow-list")
}

/// A tap on a live follower opened `user-profile`, which has no member there and said 链接已失效.
@Test func liveFollowRowsOpenTheMemberPage() {
    #expect(FollowListScreen.profilePage(live: true) == "member-profile")
    #expect(FollowListScreen.profilePage(live: false) == "user-profile")
}
