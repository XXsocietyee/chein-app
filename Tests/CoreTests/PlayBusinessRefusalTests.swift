import XCTest
@testable import QuestifyCore

/// r17 #8: same mapping as `pages/play/utils/business-refusal.js`; only the machine `errorCode` counts.
final class PlayBusinessRefusalTests: XCTestCase {
    func testEntitlementCodesMapToRegainNextStep() {
        XCTAssertEqual(PlayBusinessRefusal.state(errorCode: "QUALIFICATION_LOST", message: "当前报名资格已失效", selfPlay: false),
                       .init(tip: "当前报名资格已失效", next: .signup))
        XCTAssertEqual(PlayBusinessRefusal.state(errorCode: "PASS_REQUIRED", message: nil, selfPlay: true),
                       .init(tip: "当前自玩资格已失效", next: .needPass))
        XCTAssertEqual(PlayBusinessRefusal.state(errorCode: "SEAT_SOURCE_REFUNDED", message: "x", selfPlay: false)?.tip,
                       "同行资格已失效（购买人已退款）")
    }
    func testSessionEndedAndOtherCodes() {
        XCTAssertEqual(PlayBusinessRefusal.state(errorCode: "SESSION_ENDED", message: "活动已结束", selfPlay: false),
                       .init(tip: "本场已结束", next: .missing))
        XCTAssertNil(PlayBusinessRefusal.state(errorCode: nil, message: "活动已结束", selfPlay: false), "never match on text")
        XCTAssertNil(PlayBusinessRefusal.state(errorCode: "CHECK_REJECTED", message: nil, selfPlay: false))
    }
}
