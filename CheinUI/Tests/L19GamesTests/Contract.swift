import Testing
@testable import L19Games

enum L19GamesContract {
    static let ids = [
        "monopoly",
        "city-fog",
        "orienteering",
        "play-session",
        "theme-picker",
        "theme-editor",
        "xmas-intro",
        "xmas-hunt"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L19Games.pages.map(\.id) == L19GamesContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L19Games.pages.count == L19GamesContract.ids.count)
    for page in L19Games.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
