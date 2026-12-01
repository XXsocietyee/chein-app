import XCTest
@testable import QuestifyCore

/// MP wave2 pages/index/index.js 首页 chips and stats line (cc2e9485 / 898094d2).
final class HomeTopicFeedFactsTests: XCTestCase {
    private func topic(_ fields: String) throws -> TopicSummary {
        try JSONDecoder().decode(TopicSummary.self, from: Data("{\"id\":7,\"name\":\"预制人生\"\(fields)}".utf8))
    }

    func testTierLabelAndStatsLine() throws {
        let value = try topic(#", "difficulty":"movie","totalTime":5400,"mileage":3200,"averageRating":4.66"#)
        XCTAssertEqual(value.feedFacts.tierLabel, "★★电影剧情")
        XCTAssertEqual(value.feedFacts.statsLine, "1.5h · 3.2km · ★★电影剧情 · ★4.7")
        XCTAssertEqual(try topic(#", "totalTime":600,"mileage":2.5,"averageRating":0"#).feedFacts.statsLine, "15min · 2.5km")
        // `"#` ended the raw string before the closing JSON quote (141de1e3b); `##` keeps it.
        XCTAssertEqual(try topic(##", "subtitle":"★★★ 深度推理""##).feedFacts.tierLabel, "★★★深度推理")
        XCTAssertNil(try topic("").feedFacts.statsLine)
    }

    func testChipRules() throws {
        let solo = try topic(#", "soloPlayable":true,"cityCode":"310100""#)
        XCTAssertTrue(HomeTopicChip.solo.matches(solo))
        XCTAssertTrue(HomeTopicChip.shanghai.matches(solo))
        XCTAssertFalse(HomeTopicChip.hardcore.matches(solo))
        let roam = try topic(#", "subtitle":"城市漫游","minPeople":2"#)
        XCTAssertTrue(HomeTopicChip.light.matches(roam))
        XCTAssertFalse(HomeTopicChip.solo.matches(roam))
        XCTAssertTrue(HomeTopicChip.all.matches(roam, query: "漫游"))
        XCTAssertFalse(HomeTopicChip.all.matches(roam, query: "外滩"))
    }
}
