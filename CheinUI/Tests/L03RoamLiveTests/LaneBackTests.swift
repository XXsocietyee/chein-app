import Testing
@testable import L03RoamLive

// lane-back-1224: one back on the lane's first page. Pushed by another lane, it keeps the system back (and its swipe)
// and draws none of its own; at the bottom of its stack it draws its own only when it can exit.

@Test func aPushedFirstPageKeepsTheSystemBack() {
    #expect(!L03Back.hidesSystemBack(isRoot: true, pushed: true, enabled: true))
    #expect(!L03Back.drawsOwnBack(isRoot: true, pushed: true, enabled: true, canExit: true))
}

@Test func aFirstPageAtTheStackBottomDrawsItsOwnBack() {
    #expect(L03Back.hidesSystemBack(isRoot: true, pushed: false, enabled: true))
    #expect(L03Back.drawsOwnBack(isRoot: true, pushed: false, enabled: true, canExit: true))
    #expect(!L03Back.drawsOwnBack(isRoot: true, pushed: false, enabled: true, canExit: false))
}

@Test func pushedPagesAndDisabledBacks() {
    #expect(!L03Back.hidesSystemBack(isRoot: false, pushed: true, enabled: true))
    #expect(!L03Back.drawsOwnBack(isRoot: false, pushed: true, enabled: true, canExit: true))
    // A sheet on the page: no back at all until it closes.
    #expect(L03Back.hidesSystemBack(isRoot: false, pushed: true, enabled: false))
    #expect(L03Back.hidesSystemBack(isRoot: true, pushed: true, enabled: false))
}

// ui-1 on #1102: full-screen pages hide the bar, so UIKit does not begin the swipe on its own.
@Test func fullScreenPagesSwipeBackWheneverAPopIsThere() {
    // roam-map / roam-nearby / the live walk as the first page the frame pushed.
    #expect(L03Back.swipe(isRoot: true, pushed: true) == true)
    // Pushed inside the lane.
    #expect(L03Back.swipe(isRoot: false, pushed: true) == true)
    // At the bottom of the stack: UIKit's rule.
    #expect(L03Back.swipe(isRoot: true, pushed: false) == nil)
}

@Test func theWalkHoldsTheSwipeWhereItsBackAsks() {
    #expect(L03Back.sessionAsks("normal"))
    #expect(L03Back.sessionAsks("no-permission"))
    #expect(!L03Back.sessionAsks("signed-out"))
    #expect(!L03Back.sessionAsks("recap"))
    #expect(L03Back.swipe(isRoot: true, pushed: true, asks: true) == false)
    #expect(L03Back.swipe(isRoot: false, pushed: true, asks: true) == false)
    #expect(L03Back.swipe(isRoot: true, pushed: true, asks: L03Back.sessionAsks("recap")) == true)
}
