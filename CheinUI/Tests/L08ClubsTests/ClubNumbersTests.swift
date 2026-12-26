import Testing
@testable import L08Clubs

/// A number the server did not send is left out of 成员与活动概况, never drawn as 0.
@Test func missingClubNumbersAreLeftOut() {
    let none: [L08ClubNumberCell] = L08ClubNumbersRules.cells(L08ClubNumbers(plays: nil, completions: nil, ratePercent: nil))
    #expect(none.isEmpty)
    let some: [L08ClubNumberCell] = L08ClubNumbersRules.cells(L08ClubNumbers(plays: 12, completions: nil, ratePercent: nil))
    #expect(some.map(\.id) == ["plays"])
    #expect(some.first?.value == "12")
    #expect(some.first?.spoken.en == "12 plays")
    let one: [L08ClubNumberCell] = L08ClubNumbersRules.cells(L08ClubNumbers(plays: 1, completions: 1, ratePercent: 100))
    #expect(one.map(\.spoken.en) == ["1 play", "1 completion", "Completion rate 100.0%"])
}

/// The rate keeps the server's percentage with one decimal; an impossible value is no cell.
@Test func completionRateKeepsTheServerPercentage() {
    #expect(L08ClubNumbersRules.rateText(75.8) == "75.8%")
    #expect(L08ClubNumbersRules.rateText(0) == "0.0%")
    #expect(L08ClubNumbersRules.rateText(nil) == nil)
    #expect(L08ClubNumbersRules.rateText(120) == nil)
    #expect(L08ClubNumbersRules.rateText(.nan) == nil)
}

/// An answer for an earlier account, club or pull never replaces the numbers on screen.
@Test func lateClubNumbersAreDropped() {
    let shown: L08ClubNumbersKey = L08ClubNumbersKey(account: "7|1", clubID: 12, pull: 2)
    #expect(L08ClubNumbersRules.accepts(shown, current: shown, account: "7|1"))
    #expect(!L08ClubNumbersRules.accepts(L08ClubNumbersKey(account: "7|1", clubID: 12, pull: 1), current: shown, account: "7|1"))
    #expect(!L08ClubNumbersRules.accepts(L08ClubNumbersKey(account: "7|1", clubID: 13, pull: 2), current: shown, account: "7|1"))
    #expect(!L08ClubNumbersRules.accepts(shown, current: shown, account: "8|1"))
    #expect(!L08ClubNumbersRules.accepts(shown, current: nil, account: "7|1"))
}

/// Live numbers only for the owner of a live club where the reader can answer; a live manager's 项目 row carries the
/// club and theme to the console (L10 falls back to the theme page).
@Test func clubNumbersAndConsoleRouteFollowTheRole() {
    #expect(L08ClubNumbersRules.shown(owner: true, live: true, available: true))
    #expect(!L08ClubNumbersRules.shown(owner: false, live: true, available: true))
    #expect(!L08ClubNumbersRules.shown(owner: true, live: false, available: true))
    #expect(!L08ClubNumbersRules.shown(owner: true, live: true, available: false))
    let route: L08ManageRoute = L08ManageLive.consoleRoute(id: "57", clubID: "12")
    #expect(route.page == "club-topic-detail")
    #expect(route.params == ["topicId": "57", "clubId": "12"])
}
