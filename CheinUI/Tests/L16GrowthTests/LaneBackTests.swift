import Testing
@testable import L16Growth

// lane-back-1224: the lane's first page holds the edge swipe as its pushed pages do.

@Test func aCoverOrDialogHoldsTheSwipe() {
    #expect(!L16SwipeGate.holds(locked: false, coverDepth: 0, dialog: false))
    #expect(L16SwipeGate.holds(locked: true, coverDepth: 0, dialog: false))
    #expect(L16SwipeGate.holds(locked: false, coverDepth: 1, dialog: false))
    #expect(L16SwipeGate.holds(locked: false, coverDepth: 0, dialog: true))
}
