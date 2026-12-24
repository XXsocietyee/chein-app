import Foundation
import Testing
import CheinRoute
@testable import L03RoamLive

// poi-detail parts in the kit look (std-poi-parts-1224): report and block on a review, the photo of a check-in and the
// code scanner.

private func review(id: String = "88", member: Int? = 7) -> L03LiveReview {
    L03LiveReview(id: id, memberID: member, name: "林野", time: nil, stars: 5, text: "窗边的位置很好")
}

// MARK: Report and block

/// The report names its review: `api/comment/report` by the review's id; a review without a server id has no 举报.
@Test func reviewReportAlwaysNamesItsReview() {
    #expect(L03ReviewSafetyRule.target(review(id: "88")) == .review(id: 88))
    #expect(L03ReviewSafetyRule.target(review(id: "0")) == nil)
    #expect(L03ReviewSafetyRule.target(review(id: "r-1")) == nil)
}

/// ⋯ offers 屏蔽 and 举报 on another player's review, nothing on the player's own, and 屏蔽 only with an author id.
@Test func reviewMenuLeavesOutTheOwnReview() {
    #expect(L03ReviewSafetyRule.actions(review(), viewerID: 3) == [.block, .report])
    #expect(L03ReviewSafetyRule.actions(review(), viewerID: 7).isEmpty)
    #expect(L03ReviewSafetyRule.actions(review(member: nil), viewerID: 3) == [.report])
    #expect(L03ReviewSafetyRule.actions(review(id: "x", member: nil), viewerID: 3).isEmpty)
}

/// A blocked author's review is hidden; others stay.
@Test func blockedAuthorsReviewIsHidden() {
    #expect(L03ReviewSafetyRule.hidden(review(member: 7), blocked: [7]))
    #expect(!L03ReviewSafetyRule.hidden(review(member: 8), blocked: [7]))
    #expect(!L03ReviewSafetyRule.hidden(review(member: nil), blocked: [7]))
}

/// The thanks only after the server accepted the report; a refusal keeps the sheet open, an unknown result closes it
/// without sending again and never thanks.
@Test func reportThanksOnlyAfterTheServerAccepted() {
    #expect(L03ReviewSafetyRule.reportReply(.done) == L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.failed(message: nil)) != L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.unconfirmed) != L03SafetyCopy.reportSent)
    #expect(L03ReviewSafetyRule.reportReply(.failed(message: "已举报过")).zh == "已举报过")
    #expect(L03ReviewSafetyRule.reportCloses(.done))
    #expect(L03ReviewSafetyRule.reportCloses(.unconfirmed))
    #expect(!L03ReviewSafetyRule.reportCloses(.failed(message: nil)))
    #expect(!L03ReviewSafetyRule.reportCloses(.signedOut))
    #expect(L03ReviewSafetyRule.blockReply(.done) == L03SafetyCopy.blocked)
    #expect(L03ReviewSafetyRule.blockReply(.signedOut) != L03SafetyCopy.blocked)
}

/// The reasons are the HTML `report-reasons` list, in its order.
@Test func reportReasonsFollowTheHTML() {
    #expect(L03SafetyCopy.reasons.map { $0.title.zh } == ["垃圾广告或引流", "辱骂或人身攻击", "色情或低俗", "诈骗或虚假信息", "危险行为", "侵犯版权或隐私", "其他"])
}
