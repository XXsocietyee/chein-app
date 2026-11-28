import XCTest
@testable import Questify

@MainActor final class TopicThemeBadgeTests: XCTestCase {
    private func topic(_ extra: String) throws -> TopicDetail {
        try JSONDecoder().decode(TopicDetail.self, from: Data("{\"id\":7,\"name\":\"Synthetic topic\"\(extra)}".utf8))
    }

    func testMedalNameIsTheTopicsOwnNameOrNil() throws {
        XCTAssertEqual(TopicXcxThemeBadgeCell.medalName(try topic(",\"finishMedalName\":\" Lantern finder \"")), "Lantern finder")
        XCTAssertNil(TopicXcxThemeBadgeCell.medalName(try topic(",\"finishMedalName\":\"  \"")))
        XCTAssertNil(TopicXcxThemeBadgeCell.medalName(try topic("")))
    }

    func testSymbolFollowsTheProductType() {
        XCTAssertEqual(TopicXcxThemeBadgeCell.symbol(productType: 2), "storefront.fill")
        XCTAssertEqual(TopicXcxThemeBadgeCell.symbol(productType: 1), "flag.checkered")
    }
}
