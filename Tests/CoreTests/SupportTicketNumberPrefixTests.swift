import XCTest
@testable import QuestifyCore

/// st-support (ui-1 1222, 客服记录): backend #438 numbers start with `CK`; older tickets keep `CS`.
final class SupportTicketNumberPrefixTests: XCTestCase {
    func testBothPrefixesAreAccepted() {
        XCTAssertTrue(SupportTicketReadRoute.validNumber("CS20261021-000123"))
        XCTAssertTrue(SupportTicketReadRoute.validNumber("CK20261222001"))
        XCTAssertTrue(SupportTicketReadRoute.validNumber("CK_1"))
    }

    func testOtherPrefixesAndBareOrBadNumbersAreRefused() {
        for value in ["", "CS", "CK", "ck20261222001", "cs123", "KC123", "XK123", "C123", "20261222001",
                      "CK 123", "CK123/1", "CK123?x", "CK1234567890123456789012345"] {
            XCTAssertFalse(SupportTicketReadRoute.validNumber(value), value)
        }
    }

    func testRoutesTakeACKNumber() throws {
        let base = try XCTUnwrap(URL(string: "https://example.invalid"))
        XCTAssertTrue(SupportTicketReadRoute.detail(number: "CK20261222001", after: 0).isValid)
        XCTAssertTrue(SupportTicketReadRoute.timeline(number: "CK20261222001", before: 0).isValid)
        var request = URLRequest(url: base.appendingPathComponent("api/support/tickets/detail"))
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.httpBody = Data(#"{"cursor":0,"ticket_no":"CK20261222001"}"#.utf8)
        XCTAssertEqual(SupportTicketReadRoute(request: request, baseURL: base), .detail(number: "CK20261222001", after: 0))
    }
}
