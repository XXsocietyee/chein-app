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

    /// After leaving the page or a restart, 预览受众 meets the lock: 未确认 with 查看结果, not 受众预览不可用.
    func testAPreviewThatMeetsTheLockIsUnconfirmed() {
        XCTAssertEqual(L08ClubsLive.previewFailure(.outcomeLocked), .unconfirmed)
        XCTAssertEqual(L08ClubsLive.previewFailure(.signedOut), .signedOut)
        XCTAssertEqual(L08ClubsLive.previewFailure(.forbidden), .failed(message: ClubGovernanceFailure.forbidden.message))
    }

    func testNoAnswerIsNoResult() {
        for settlement: ClubGovernanceSettlement in [.unknown, .current(changed: false), .absent] {
            XCTAssertEqual(L08ClubsLive.notifyCheck(settlement, receipt: receipt), .noResult, "\(settlement)")
        }
    }
}
