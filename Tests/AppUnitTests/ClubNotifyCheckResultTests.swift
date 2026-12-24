import XCTest
import L08Clubs
@testable import Questify

/// 查看结果 on the broadcast page: only this form's notice is painted; an earlier one is only named.
@MainActor final class ClubNotifyCheckResultTests: XCTestCase {
    private let receipt = ClubGovernanceFixtures.value(.notificationStatus)

    func testThisFormsNoticeIsPainted() {
        let check = L08ClubsLive.notifyCheck(.applied(ownRequest: true), receipt: receipt)
        guard case .sent(.sent(let campaign)) = check else { return XCTFail("\(check)") }
        XCTAssertEqual(campaign.id, "131")
        XCTAssertEqual(L08ClubsLive.notifyCheck(.applied(ownRequest: true), receipt: nil), .sent(.sentUnread))
    }

    /// After a restart the form holds another notice: the earlier one went out, this text never did.
    func testAnEarlierNoticeIsOnlyNamed() {
        XCTAssertEqual(L08ClubsLive.notifyCheck(.applied(ownRequest: false), receipt: receipt), .earlierSent)
        XCTAssertEqual(L08ClubsLive.notifyCheck(.applied(ownRequest: false), receipt: nil), .earlierSent)
    }

    /// Same request, but the form was edited since: the text sent is an earlier one. Unchanged: the campaign.
    func testAnEditedFormMakesTheSentNoticeAnEarlierOne() throws {
        let sent = try ClubGovernanceFixtures.command(.sendNotification)
        let audience = try XCTUnwrap(sent.fields["audienceType"]?.string)
        XCTAssertTrue(L08ClubsLive.notifyFormMatches(sent, audience: audience, title: "Fixture title", content: "Fixture content"))
        XCTAssertFalse(L08ClubsLive.notifyFormMatches(sent, audience: audience, title: "Corrected title", content: "Fixture content"))
        XCTAssertFalse(L08ClubsLive.notifyFormMatches(sent, audience: audience, title: "Fixture title", content: "Corrected"))
        XCTAssertFalse(L08ClubsLive.notifyFormMatches(sent, audience: "INACTIVE", title: "Fixture title", content: "Fixture content"))
        let changed = L08ClubsLive.notifyFormMatches(sent, audience: audience, title: "Corrected title", content: "Fixture content")
        XCTAssertEqual(L08ClubsLive.notifyCheck(.applied(ownRequest: true), receipt: receipt, formMatches: changed), .earlierSent)
        let same = L08ClubsLive.notifyFormMatches(sent, audience: audience, title: "Fixture title", content: "Fixture content")
        guard case .sent(.sent(let campaign)) = L08ClubsLive.notifyCheck(.applied(ownRequest: true), receipt: receipt, formMatches: same) else {
            return XCTFail("unchanged text shows the campaign")
        }
        XCTAssertEqual(campaign.id, "131")
    }

    /// After leaving the page or a restart, 预览受众 meets the lock: 未确认 with 查看结果, not 受众预览不可用.
    func testAPreviewThatMeetsTheLockIsUnconfirmed() {
        XCTAssertEqual(L08ClubsLive.previewFailure(.outcomeLocked), .unconfirmed)
        XCTAssertEqual(L08ClubsLive.previewFailure(.signedOut), .signedOut)
        XCTAssertEqual(L08ClubsLive.previewFailure(.forbidden), .failed(message: ClubGovernanceFailure.forbidden.message))
    }

    /// 创建俱乐部 where hosting is closed for the market: closed for a member account too (and for a guest), before
    /// any role or count read; where it is open a guest is signed out and an account reads its snapshot.
    func testClubCreateIsClosedInAClosedMarketForAMember() {
        XCTAssertEqual(L08ClubsLive.createAnswerBeforeRead(hostingOpen: false, signedIn: true), .closed)
        XCTAssertEqual(L08ClubsLive.createAnswerBeforeRead(hostingOpen: false, signedIn: false), .closed)
        XCTAssertEqual(L08ClubsLive.createAnswerBeforeRead(hostingOpen: true, signedIn: false), .signedOut)
        XCTAssertNil(L08ClubsLive.createAnswerBeforeRead(hostingOpen: true, signedIn: true))
    }

    func testNoAnswerIsNoResult() {
        for settlement: ClubGovernanceSettlement in [.unknown, .current(changed: false), .absent] {
            XCTAssertEqual(L08ClubsLive.notifyCheck(settlement, receipt: receipt), .noResult, "\(settlement)")
        }
    }
}
