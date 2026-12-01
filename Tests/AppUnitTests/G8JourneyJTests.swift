import XCTest
@testable import Questify

/// G8-journey sub-lane J: tests for the MP-vs-app comparison fixes (docs/parity-g8/journey.md).
@MainActor final class G8JourneyJTests: XCTestCase {
    private func ok(_ json: String) -> JourneyEnvelope {
        JourneyEnvelope(httpStatus: 200, code: "200", netFail: false, message: nil, dataJSON: Data(json.utf8), receiptReread: false)
    }

    func testTableNameIsStable() {
        XCTAssertEqual(G8JJ.table, "ParityG8JourneyJ")
    }

    // MP journey-view.js:337: an inviter record without a nickname is still drawn, named 朋友.
    func testReferralInviterWithoutNicknameIsFriend() {
        let link = JourneyLandingLink(query: ["k": "r", "t": "tok"])!
        let json = #"{"state":"VALID","inviter":{"avatar":""},"target":{"type":1,"id":9,"title":"城"},"nextAction":"VIEW_TARGET"}"#
        guard case .ready(let content) = PlayerJourneyProjection.landing(link: link, envelope: ok(json), choices: nil, activeMode: nil) else {
            return XCTFail("ready")
        }
        XCTAssertEqual(content.inviter?.name, G8JJ.string("g8jj.landing.friend"))
        let noInviter = #"{"state":"VALID","target":{"type":1,"id":9},"nextAction":"VIEW_TARGET"}"#
        guard case .ready(let bare) = PlayerJourneyProjection.landing(link: link, envelope: ok(noInviter), choices: nil, activeMode: nil) else {
            return XCTFail("ready")
        }
        XCTAssertNil(bare.inviter)
    }

    // MP landing/index.js:120: a refused landing read is 链接暂未读取 (retry), not 链接已失效.
    func testRefusedLandingReadIsRetryableError() {
        let link = JourneyLandingLink(query: ["k": "g", "t": "tok"])!
        let notFound = JourneyEnvelope(httpStatus: 404, code: "404", netFail: false, message: nil, dataJSON: nil, receiptReread: false)
        XCTAssertEqual(PlayerJourneyProjection.landing(link: link, envelope: notFound, choices: nil, activeMode: nil), .failed)
    }

    // MP landing/index.js:192: the claimed seat fact reads 席位 · 第 N 席; no seat number, no fact.
    func testSeatClaimedFact() {
        let facts = PlayerJourneyProjection.seatClaimedFacts("3")
        XCTAssertEqual(facts.map(\.kind), [.seat])
        XCTAssertEqual(facts.first?.value, G8JJ.string("g8jj.landing.seatNo \("3")"))
        XCTAssertTrue(PlayerJourneyProjection.seatClaimedFacts(nil).isEmpty)
        XCTAssertTrue(PlayerJourneyProjection.seatClaimedFacts("").isEmpty)
    }

    // MP wave2 settle/index.js:327-332: the rating owner is the topic first, then the activity.
    func testRatingOwnerIsTopicFirst() {
        let both = JourneyRunScope(activityID: "31", topicID: "9", runID: "77")
        XCTAssertEqual(PlayerJourneyProjection.ratingOwner(report: nil, scope: both)?.type, 1)
        XCTAssertEqual(PlayerJourneyProjection.ratingOwner(report: nil, scope: both)?.id, "9")
        XCTAssertEqual(PlayerJourneyProjection.ratingOwner(report: nil, scope: JourneyRunScope(activityID: "31"))?.type, 2)
        XCTAssertNil(PlayerJourneyProjection.ratingOwner(report: nil, scope: JourneyRunScope(runID: "77")))
    }

    // MP pages/team/utils/team-seats.js:5-16, 48-51: the first blocker with copy, in server order, incl. invite expiry.
    func testJoinBlockerCopyFollowsServerOrder() {
        func viewer(_ codes: [String]) -> TeamViewerFacts {
            TeamViewerFacts(joined: false, leader: false, role: nil, applicationStatus: nil, applyExpireTime: nil,
                            canApply: nil, canJoinWithCode: nil, applyBlockers: [], joinBlockers: codes)
        }
        XCTAssertEqual(TeamJoinBlockerCopy.first(viewer(["INVITE_EXPIRED", "TEAM_FULL"]))?.key, "g8jj.team.inviteExpired")
        XCTAssertEqual(TeamJoinBlockerCopy.first(viewer(["INVITE_EXPIRED"]))?.table, G8JJ.table)
        XCTAssertEqual(TeamJoinBlockerCopy.first(viewer(["INVITE_REVOKED"]))?.key, "team.blocker.INVITE_UNAVAILABLE")
        XCTAssertEqual(TeamJoinBlockerCopy.first(viewer(["UNKNOWN_CODE", "TEAM_FULL"]))?.key, "team.blocker.TEAM_FULL")
        XCTAssertNil(TeamJoinBlockerCopy.first(viewer(["UNKNOWN_CODE"])))
        XCTAssertNil(TeamJoinBlockerCopy.first(nil))
    }

    // MP team/detail index.js:228-240 and team/join index.js:158-168: a refused read goes back, it is not a reload.
    func testRefusedTeamReadGoesBack() {
        let detail = TeamPagePresentation.blockingState(kind: .detail, messageKey: "team.loadFailed", hasDetail: false, failure: .data, refused: true)
        XCTAssertEqual(detail?.titleKey, "g8jj.team.refused")
        XCTAssertEqual(detail?.detailKey, "")
        XCTAssertEqual(detail?.action, .goBack)
        let join = TeamPagePresentation.blockingState(kind: .invitation, messageKey: "team.loadFailed", hasDetail: false, failure: .data, refused: true)
        XCTAssertEqual(join?.titleKey, "team.invite.unavailable")
        XCTAssertEqual(join?.detailKey, "g8jj.team.reshare")
        // Not refused: unchanged reload state.
        XCTAssertEqual(TeamPagePresentation.blockingState(kind: .detail, messageKey: "team.loadFailed", hasDetail: false, failure: .data)?.action, .reload)
    }
}
