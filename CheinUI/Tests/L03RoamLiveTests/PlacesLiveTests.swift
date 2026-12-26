import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L03RoamLive

// Places and routes with live data (ui-1 allin-04, 12-26): the rules a live player depends on.

/// 重试 after a lost network reuses the open attempt; without one it is a fresh check-in.
@Test func retryReusesTheOpenAttempt() {
    #expect(L03CheckInAgain.reusesOpenAttempt(L03ProgressSnapshot(failure: .network, pending: true)))
    #expect(!L03CheckInAgain.reusesOpenAttempt(L03ProgressSnapshot(failure: .rejected("答案不正确"))))
}

/// Back on 附近的局: a read that was cut off starts again, the sign-in box goes after 登录, a list that is there stays.
@Test func nearbyReadsAgainWhenItComesBack() {
    #expect(L03NearbyRule.readsOnReturn(mode: "loading", signedIn: true))
    #expect(L03NearbyRule.readsOnReturn(mode: "signed-out", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: "signed-out", signedIn: false))
    #expect(!L03NearbyRule.readsOnReturn(mode: "normal", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: "error", signedIn: true))
    #expect(!L03NearbyRule.readsOnReturn(mode: nil, signedIn: true))
}

/// A count, the list and the map view exist only once the read has answered.
@Test func nearbyCountsOnlyAnAnswer() {
    for mode in ["loading", "error", "signed-out", "no-permission"] {
        #expect(!L03NearbyRule.answered(mode: mode))
    }
    #expect(!L03NearbyRule.answered(mode: nil))
    for mode in ["normal", "empty", "list"] {
        #expect(L03NearbyRule.answered(mode: mode))
    }
}
