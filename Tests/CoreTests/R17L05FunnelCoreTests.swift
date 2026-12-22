import XCTest
@testable import QuestifyCore

/// r17-L05 funnel fixes: reveal wallet focus, quote iPhone flag decode, link rules for `ref` / `pub`.
final class R17L05FunnelCoreTests: XCTestCase {
    /// Self-check 2026-12-22: the reveal keeps 查看票夹 only (owner 2026-12-16); 查看票夹 lands on the ticket just bought.
    func testRevealWalletPrefersTheNewRegistration() throws {
        let raw = #"[{"id":70,"ownerType":1,"ownerId":3,"cmsTopic":{"id":11,"name":"Old"}},{"id":81,"ownerType":2,"ownerId":11},{"id":90,"ownerType":1,"ownerId":3,"cmsTopic":{"id":11,"name":"New"}}]"#
        let tickets = try JSONDecoder().decode([TicketWalletTicket].self, from: Data(raw.utf8))
        XCTAssertEqual(TicketWalletTopicFocus.index(in: tickets, topicID: 11, registrationID: 90), 2)
        XCTAssertEqual(TicketWalletTopicFocus.index(in: tickets, topicID: 11, registrationID: 81), 0, "a session ticket id falls back to the topic ticket")
        XCTAssertEqual(TicketWalletTopicFocus.index(in: tickets, topicID: 11, registrationID: 999), 0, "not listed yet: topic ticket, no error")
        XCTAssertEqual(TicketWalletTopicFocus.index(in: tickets, topicID: 11), 0, "callers without a registration keep the old behaviour")
        XCTAssertNil(TicketWalletTopicFocus.index(in: tickets, topicID: 0, registrationID: 90))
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
