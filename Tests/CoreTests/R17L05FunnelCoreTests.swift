import XCTest
@testable import QuestifyCore

/// r17-L05 funnel fixes: carol reveal rule, quote iPhone flag decode, link rules for `ref` / `pub`.
final class R17L05FunnelCoreTests: XCTestCase {
    func testCarolTopicsKeepWalletOnlyReveal() {
        XCTAssertTrue(CarolTopicIDs.isCarol(9_920_001))
        XCTAssertTrue(CarolTopicIDs.isCarol(9_920_101))
        XCTAssertFalse(CarolTopicIDs.isCarol(9_920_002))
        XCTAssertFalse(CarolTopicIDs.isCarol(9_913_001))
        XCTAssertTrue(CarolTopicIDs.revealCanPlay(topicID: 9_913_001, hasRegistration: true))
        XCTAssertFalse(CarolTopicIDs.revealCanPlay(topicID: 9_920_001, hasRegistration: true))
        XCTAssertFalse(CarolTopicIDs.revealCanPlay(topicID: 9_913_001, hasRegistration: false))
    }

    func testQuoteDecodesIosBlockedReason() {
        let blocked = PlatformPassQuote.decode(["availablePayModes": [2], "quoteSign": "s", "quoteExpiresAt": 1,
                                                "iosBlocked": true, "cashUnavailableReason": "IOS_CASH_UNAVAILABLE"],
                                               productID: "10", fulfillmentKind: 1)
        XCTAssertTrue(blocked.iosBlocked)
        XCTAssertEqual(blocked.cashReasonKey, "mp.pass.buy.iosCash")
        let old = PlatformPassQuote.decode(["availablePayModes": [1, 2]], productID: "10", fulfillmentKind: 1)
        XCTAssertFalse(old.iosBlocked, "an older server without the field reads as not blocked")
        XCTAssertNil(old.cashReasonKey)
    }

    func testLinkRulesAcceptRefAndPub() {
        XCTAssertNotNil(MiniProgramPageLink(path: "pages/topic/index/index", query: ["id": "9", "ref": "tok"]))
        XCTAssertNotNil(MiniProgramPageLink(path: "pages/activity/detail/index", query: ["id": "4", "ref": "tok"]))
        XCTAssertNil(MiniProgramPageLink(path: "pages/activity/detail/index", query: ["id": "4", "other": "x"]))
        XCTAssertNotNil(MiniProgramPageLink(path: "subpackageJourney/pages/settle/index", query: ["pub": "1", "topicId": "9", "ref": "tok"]))
    }
}
