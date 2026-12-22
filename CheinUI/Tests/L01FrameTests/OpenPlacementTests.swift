import Testing
@testable import L01Frame

/// sys-shortcuts (review of #780): an outside open request never stacks a second copy of the page.
struct OpenPlacementTests {
    private let run = ["topicId": "12"]

    @Test func samePageOnTopWithTheSameParamsStays() {
        let placement = L01OpenPlacement.decide(stack: ["ticket-wallet", "play-session"], rootID: "home",
                                                params: ["play-session": run], page: "play-session", requested: run)
        #expect(placement == .stay)
    }

    @Test func samePageDeeperWithTheSameParamsGoesBackToIt() {
        let placement = L01OpenPlacement.decide(stack: ["play-session", "ticket-wallet", "my-teams"], rootID: "home",
                                                params: ["play-session": run], page: "play-session", requested: run)
        #expect(placement == .back(to: 0))
    }

    @Test func anotherPageOpensAsBefore() {
        let placement = L01OpenPlacement.decide(stack: ["play-session"], rootID: "home",
                                                params: ["play-session": run], page: "my-teams", requested: [:])
        #expect(placement == .open)
    }

    @Test func samePageWithOtherParamsOpensAsBefore() {
        let placement = L01OpenPlacement.decide(stack: ["play-session"], rootID: "home",
                                                params: ["play-session": run], page: "play-session",
                                                requested: ["activityId": "7"])
        #expect(placement == .open)
    }

    // sys-spotlight: `openOver` (open over the theme list) is never compared and never reaches the page.
    private let theme = ["id": "5"]
    private let searchTap = ["id": "5", "openOver": "topic-list"]

    @Test func themeOnScreenStaysForASearchTap() {
        let placement = L01OpenPlacement.decide(stack: ["topic-list", "topic-detail"], rootID: "home",
                                                params: ["topic-detail": theme], page: "topic-detail", requested: searchTap)
        #expect(placement == .stay)
    }

    @Test func themeDeeperIsGoneBackToForASearchTap() {
        let placement = L01OpenPlacement.decide(stack: ["topic-list", "topic-detail", "club-detail"], rootID: "home",
                                                params: ["topic-detail": theme], page: "topic-detail", requested: searchTap)
        #expect(placement == .back(to: 1))
    }

    @Test func anotherThemeOpensForASearchTap() {
        let placement = L01OpenPlacement.decide(stack: ["topic-list", "topic-detail"], rootID: "home",
                                                params: ["topic-detail": ["id": "6"]], page: "topic-detail",
                                                requested: searchTap)
        #expect(placement == .open)
    }

    @Test func openOverIsTakenOutOfThePageParams() {
        let split = L01OpenPlacement.split(searchTap)
        #expect(split.params == theme)
        #expect(split.openOver == "topic-list")
        #expect(L01OpenPlacement.split(theme).openOver == nil)
    }

    @Test func rootPageOnScreenStays() {
        #expect(L01OpenPlacement.decide(stack: [], rootID: "roam", params: [:], page: "roam", requested: [:]) == .stay)
    }
}
