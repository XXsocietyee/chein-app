import Testing
@testable import L06Messages

enum L06MessagesContract {
    static let ids = [
        "im-list",
        "im-chat",
        "im-new",
        "im-requests",
        "friend-profile",
        "blocked-users",
        "social-privacy",
        "channel-create",
        "channel-chat",
        "channel-info",
        "chat-photos",
        "post-detail",
        "post-compose"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L06Messages.pages.map(\.id) == L06MessagesContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L06Messages.pages.count == L06MessagesContract.ids.count)
    for page in L06Messages.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
