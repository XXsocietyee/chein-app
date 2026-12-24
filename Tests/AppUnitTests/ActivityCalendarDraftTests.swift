import CheinRoute
import XCTest
@testable import Questify

final class ActivityCalendarDraftTests: XCTestCase {
    private func summary(start: String?, end: String?, addressName: String? = "老城门") throws -> ActivitySummary {
        var json: [String: Any] = ["id": 7, "name": "西湖夜游"]
        if let start { json["startDate"] = start }
        if let end { json["endDate"] = end }
        if let addressName { json["addressName"] = addressName }
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(ActivitySummary.self, from: data)
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testUpcomingActivityGivesTitleRangeAndPlace() throws {
        let draft = ActivityCalendarDraft.make(summary: try summary(start: "2027-01-15T10:00:00Z", end: "2027-01-15T12:00:00Z"), now: now)
        XCTAssertEqual(draft?.title, "西湖夜游")
        XCTAssertEqual(draft?.location, "老城门")
        XCTAssertEqual(draft.map { $0.end.timeIntervalSince($0.start) }, 7200)
    }

    func testMissingEndDefaultsToOneHour() throws {
        let draft = ActivityCalendarDraft.make(summary: try summary(start: "2027-01-15T10:00:00Z", end: nil), now: now)
        XCTAssertEqual(draft.map { $0.end.timeIntervalSince($0.start) }, 3600)
    }

    func testEndedOrUndatedActivityOffersNoCalendarAction() throws {
        XCTAssertNil(ActivityCalendarDraft.make(summary: try summary(start: "2020-01-15T10:00:00Z", end: "2020-01-15T12:00:00Z"), now: now))
        XCTAssertNil(ActivityCalendarDraft.make(summary: try summary(start: nil, end: nil), now: now))
    }

    /// QA-437: a text without a zone is China time; it was read as UTC, eight hours late.
    func testTextWithoutAZoneIsChinaTime() throws {
        let draft = ActivityCalendarDraft.make(summary: try summary(start: "2027-01-16 19:30:00", end: "2027-01-16 21:30:00"), now: now)
        XCTAssertEqual(draft?.start, HomeFeedDate.parse("2027-01-16T11:30:00Z"))
        XCTAssertEqual(draft?.end, HomeFeedDate.parse("2027-01-16T13:30:00Z"))
    }

    /// The sign-up sheet's time: China market as written, US market on the phone's clock, a day never moves.
    func testCardTextFollowsTheEventRule() {
        let newYork = TimeZone(identifier: "America/New_York")!, zh = Locale(identifier: "zh-Hans")
        func text(_ raw: String, _ market: String) -> String {
            QuestifyCardText.date(raw, locale: zh, displayTimeZone: newYork, market: market) ?? ""
        }
        XCTAssertTrue(text("2026-12-21 08:30:00", "CN").contains("21日") && text("2026-12-21 08:30:00", "CN").hasSuffix("08:30"))
        XCTAssertTrue(text("2026-12-21 08:30:00", "US").contains("20日") && text("2026-12-21 08:30:00", "US").hasSuffix("19:30"))
        XCTAssertTrue(text("2026-12-21", "US").contains("21日"))
    }
}
