import XCTest
@testable import QuestifyCore

/// MP pages/team/utils/team-applicant-rows.js `ago` / `expireLeft` thresholds.
final class TeamApplicantSublineTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testTicketAlwaysLeadsAndMissingTimesHide() {
        XCTAssertEqual(TeamApplicantSubPart.parts(appliedAt: nil, expireAt: nil, now: now), [.ticket])
    }

    func testAgoThresholds() {
        func ago(_ seconds: TimeInterval) -> TeamApplicantSubPart? { TeamApplicantSubPart.ago(now.addingTimeInterval(-seconds), now: now) }
        XCTAssertEqual(ago(30), .justNow)
        XCTAssertEqual(ago(-120), .justNow)
        XCTAssertEqual(ago(59 * 60), .minutesAgo(59))
        XCTAssertEqual(ago(60 * 60), .hoursAgo(1))
        XCTAssertEqual(ago(1439 * 60), .hoursAgo(23))
        XCTAssertEqual(ago(1440 * 60 * 3), .daysAgo(3))
    }

    func testExpireLeftThresholds() {
        func left(_ seconds: TimeInterval) -> TeamApplicantSubPart? { TeamApplicantSubPart.expireLeft(now.addingTimeInterval(seconds), now: now) }
        XCTAssertNil(left(0))
        XCTAssertNil(left(-60))
        XCTAssertEqual(left(20), .expiresMinutes(1))
        XCTAssertEqual(left(59 * 60 + 30), .expiresMinutes(59))
        XCTAssertEqual(left(5 * 3600 + 120), .expiresHours(5))
    }

    func testOrder() {
        XCTAssertEqual(TeamApplicantSubPart.parts(appliedAt: now.addingTimeInterval(-600), expireAt: now.addingTimeInterval(7200), now: now),
                       [.ticket, .minutesAgo(10), .expiresHours(2)])
    }
}
