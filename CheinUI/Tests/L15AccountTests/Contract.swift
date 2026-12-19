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
        "about",
        "marketing",
        "privacy",
        "legal",
        "deregister"
    ]

    /// v4 owner review pages, listed only while the Debug review gate is on.
    static var reviewIDs: [String] {
        L15Account.v4ReviewPages.count == 3 && L15Account.pages.count > ids.count ? ["age-gate", "minor-mode", "guardian-auth"] : []
    }
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L15Account.pages.map(\.id) == L15AccountContract.ids + L15AccountContract.reviewIDs)
}

@Test func everyPageDeclaresStates() {
    #expect(L15Account.pages.count == L15AccountContract.ids.count + L15AccountContract.reviewIDs.count)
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
