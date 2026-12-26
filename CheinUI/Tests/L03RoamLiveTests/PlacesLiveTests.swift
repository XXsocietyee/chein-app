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
