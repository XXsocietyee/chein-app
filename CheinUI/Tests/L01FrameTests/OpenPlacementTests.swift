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

    @Test func rootPageOnScreenStays() {
        #expect(L01OpenPlacement.decide(stack: [], rootID: "roam", params: [:], page: "roam", requested: [:]) == .stay)
    }
}
