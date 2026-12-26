import Foundation
import Testing
import CheinDesign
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

/// Pull to refresh on club-members / club-mine / club-badges / club-enroll / club-join-requests: a connection or server
/// failure keeps what is shown; a refusal changes the page as the first read does.
@Test func pullKeepsThePageOnlyForAConnectionOrServerFailure() {
    #expect(L08Refresh.keeps(L08LiveFail.offline) == true)
    #expect(L08Refresh.keeps("club.read.failed") == true)
    #expect(L08Refresh.keeps(L08LiveFail.signedOut) == false)
    #expect(L08Refresh.keeps(L08LiveFail.forbidden) == false)
    #expect(L08Refresh.keeps(L08LiveFail.gone) == false)
    #expect(L08Refresh.keeps(L08LiveFail.unavailable) == false)
}

/// club-members ban / remove / report: an unconfirmed write is never told as done or as refused.
@Test func memberWriteLostAnswerReadsAsNotConfirmed() {
    let lost: CheinCopy = L08MembersCopy.writeFailed(.unknown(message: nil))
    #expect(lost.zh == "结果未确认，请稍后刷新查看")
    #expect(lost != L08MembersCopy.writeFailed(.done))
    #expect(lost != L08MembersCopy.writeFailed(.rejected(message: nil)))
    #expect(lost != L08MembersCopy.writeFailed(.notSent(message: nil)))
}
