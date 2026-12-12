import Testing
@testable import L07Discord

enum L07DiscordContract {
    static let ids = [
        "dc-events",
        "dc-event",
        "dc-calendar",
        "dc-event-create",
        "dc-channel-create",
        "dc-category-create",
        "dc-channel-settings",
        "dc-server-create",
        "dc-join",
        "dc-search",
        "dc-notify",
        "dc-roles",
        "dc-role-edit",
        "dc-server-profile"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L07Discord.pages.map(\.id) == L07DiscordContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L07Discord.pages.count == L07DiscordContract.ids.count)
    for page in L07Discord.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
