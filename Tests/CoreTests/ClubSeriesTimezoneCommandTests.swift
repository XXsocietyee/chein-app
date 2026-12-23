import Foundation
import XCTest
@testable import QuestifyCore

/// `club-event-ops` series bodies: `timezone` (IANA) is optional and only valid as a real zone; without it the body is
/// exactly what the server read before (China time). The `clubEventTimezone` switch is a known, off-by-default flag.
final class ClubSeriesTimezoneCommandTests: XCTestCase {
    private let scope = ClubGovernanceScope(clubID: 7, topicID: 11)

    private func values(_ extra: [String: ClubGovernanceValue] = [:]) -> [String: ClubGovernanceValue] {
        var values: [String: ClubGovernanceValue] = [
            "recurrenceType": .string("ONCE"), "startDate": .string("2026-12-01"), "startTime": .string("11:00"),
            "occurrenceCount": .integer(1), "customDates": .null, "capacity": .null, "defaultLeadMemberId": .null,
            "waitlistEnabled": .bool(true), "offerMinutes": .integer(30), "requestId": .string("req-1")
        ]
        values.merge(extra) { _, new in new }
        return values
    }

    func testCreateWithoutTimezoneSendsNoZone() throws {
        let command = try ClubGovernanceCommand(operation: .createSeries, scope: scope, values: values())
        XCTAssertNil(command.fields["timezone"])
        XCTAssertEqual(command.fields["startDate"], .string("2026-12-01"))
        XCTAssertEqual(command.fields["startTime"], .string("11:00"))
        XCTAssertEqual(command.fields["defaultLeadMemberId"], .null)
        XCTAssertEqual(command.fields["clubId"], .integer(7))
        XCTAssertEqual(command.fields["topicId"], .integer(11))
    }

    func testCreateCarriesAnIANAZone() throws {
        let command = try ClubGovernanceCommand(operation: .createSeries, scope: scope, values: values([
            "startDate": .string("2026-11-30"), "startTime": .string("19:00"), "timezone": .string("America/Los_Angeles")
        ]))
        XCTAssertEqual(command.fields["timezone"], .string("America/Los_Angeles"))
        XCTAssertEqual(command.fields["startDate"], .string("2026-11-30"))
    }

    func testUpdateFutureCarriesAnIANAZone() throws {
        var update = values(["timezone": .string("America/New_York"), "defaultLeadMemberId": .integer(5), "expectedVersion": .integer(3)])
        update["requestId"] = nil
        let command = try ClubGovernanceCommand(operation: .updateSeries,
                                                scope: ClubGovernanceScope(clubID: 7, topicID: 11, seriesID: 21), values: update)
        XCTAssertEqual(command.fields["timezone"], .string("America/New_York"))
        XCTAssertEqual(command.fields["seriesId"], .integer(21))
    }

    func testRejectsAZoneThatIsNotOne() {
        for bad: ClubGovernanceValue in [.string("PST"), .string("Not/AZone"), .string(""), .integer(8), .null] {
            XCTAssertThrowsError(try ClubGovernanceCommand(operation: .createSeries, scope: scope, values: values(["timezone": bad])), "\(bad)")
        }
    }

    func testOtherCommandsStillRefuseATimezone() {
        XCTAssertThrowsError(try ClubGovernanceCommand(
            operation: .cancelOccurrence, scope: ClubGovernanceScope(clubID: 7, activityID: 9),
            values: ["reason": .string("讲解员临时生病"), "requestId": .string("r"), "timezone": .string("Asia/Shanghai")]
        ))
    }

    func testTimezoneRequiredIsAConflictSoTheSeriesIsReadAgain() {
        let body = Data(#"{"code":400,"msg":"请选择时区","errorCode":"TIMEZONE_REQUIRED","data":null}"#.utf8)
        XCTAssertThrowsError(try ClubGovernanceService.decodeEnvelope(data: body, status: 200, mutation: true)) { error in
            XCTAssertEqual(error as? ClubGovernanceFailure, .conflict(message: "请选择时区"))
        }
        let other = Data(#"{"code":400,"msg":"日期无效","errorCode":"DATE_INVALID","data":null}"#.utf8)
        XCTAssertThrowsError(try ClubGovernanceService.decodeEnvelope(data: other, status: 200, mutation: true)) { error in
            XCTAssertEqual(error as? ClubGovernanceFailure, .rejected(code: 400, message: "日期无效"))
        }
    }

    func testSwitchIsKnownAndOffUnlessExactlyTrue() throws {
        XCTAssertEqual(ClubLoopFeature.clubEventTimezone.rawValue, "clubEventTimezone")
        XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains("clubEventTimezone"))
        XCTAssertFalse(LaunchFeatureFlags.allOff.isOn("clubEventTimezone"))
        let on = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"clubEventTimezone":true}}"#.utf8))
        XCTAssertTrue(on.isOn("clubEventTimezone"))
        let text = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"clubEventTimezone":"true"}}"#.utf8))
        XCTAssertFalse(text.isOn("clubEventTimezone"))
        let missing = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{}}"#.utf8))
        XCTAssertFalse(missing.isOn("clubEventTimezone"))
    }
}
