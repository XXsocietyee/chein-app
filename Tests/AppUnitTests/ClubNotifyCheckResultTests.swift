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

    func testNoAnswerIsNoResult() {
        for settlement: ClubGovernanceSettlement in [.unknown, .current(changed: false), .absent] {
            XCTAssertEqual(L08ClubsLive.notifyCheck(settlement, receipt: receipt), .noResult, "\(settlement)")
        }
    }
}
