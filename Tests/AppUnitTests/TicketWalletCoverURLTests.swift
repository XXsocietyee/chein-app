import XCTest
@testable import Questify

/// mp-mine-b r3 (20:40 sweep): the wallet cover follows MP `app.getImgUrl` (V-15). Synthetic URLs only.
@MainActor final class TicketWalletCoverURLTests: XCTestCase {
    private func ticket(cover: String) throws -> TicketWalletTicket {
        let json = "{\"id\":41,\"registrationStatus\":2,\"verificationStatus\":0,\"cmsActivity\":{\"name\":\"Synthetic\",\"imgUrl\":\"\(cover)\"}}"
        return try JSONDecoder().decode(TicketWalletTicket.self, from: Data(json.utf8))
    }
    func testHTTPSCoverIsKept() throws {
        XCTAssertEqual(try ticket(cover: "https://oss.example.test/a.jpg").walletHTTPSCoverURL?.absoluteString, "https://oss.example.test/a.jpg")
    }
    func testStoredHTTPCoverIsReadOverHTTPS() throws {
        XCTAssertEqual(try ticket(cover: "http://oss.example.test/a.jpg?sig=1").walletHTTPSCoverURL?.absoluteString, "https://oss.example.test/a.jpg?sig=1")
        XCTAssertEqual(try ticket(cover: "HTTP://oss.example.test/b.jpg").walletHTTPSCoverURL?.absoluteString, "https://oss.example.test/b.jpg")
    }
    func testOtherSchemesAndBlanksStayOnTheRouteArt() throws {
        XCTAssertNil(try ticket(cover: "").walletHTTPSCoverURL)
        XCTAssertNil(try ticket(cover: "ftp://oss.example.test/a.jpg").walletHTTPSCoverURL)
        XCTAssertNil(try ticket(cover: "http://").walletHTTPSCoverURL)
        XCTAssertNil(try ticket(cover: "https://user:pw@oss.example.test/a.jpg").walletHTTPSCoverURL)
    }
}
