import Foundation
import Testing
@testable import L08Clubs

// club-members group (club-members, club-mine, club-badges, club-enroll, club-join-requests, club-apply, club-create,
// club-edit): rules a mistake would break without anything on screen looking wrong.

/// club-join-requests: a lost answer (`.unknown`) may have gone through, so it never shows 未能处理…请重试.
@Test func joinReviewLostAnswerIsNoFailure() {
    #expect(L08JoinReview.showsFailure(.unknown(message: nil)) == false)
    #expect(L08JoinReview.showsFailure(.done) == false)
    #expect(L08JoinReview.showsFailure(.rejected(message: nil)) == true)
    #expect(L08JoinReview.showsFailure(.notSent(message: nil)) == true)
    #expect(L08JoinReview.showsFailure(.signedOut) == true)
}
