#if DEBUG
import XCTest
@testable import Questify

final class StudioSiteBindingHoursTests: XCTestCase {
    private typealias Command = StudioSiteBindingRoute.Command
    private let submission = UUID(), project = UUID(), scene = UUID(), binding = UUID()

    private func candidate(end: String = "02:00", dates: [String]? = nil) -> Command {
        Command(submissionId: submission, projectId: project, version: 1, sceneId: scene,
                requestId: UUID(), expectedRevision: 0, mode: "candidate", placeId: 42,
                observation: "广场停稳", accessibleAlternative: "室内查档",
                opensAt: "22:00", closesAt: end, closedDates: dates)
    }

    func testOvernightSupportsRealCalendarDaysAndLegacyRequests() throws {
        XCTAssertTrue(candidate().valid)
        XCTAssertFalse(candidate(end: "22:00").valid)
        XCTAssertFalse(candidate(end: "24:00").valid)
        XCTAssertFalse(candidate(dates: ["2026-02-29"]).valid)
        XCTAssertFalse(candidate(dates: ["2028-02-29", "2028-02-29"]).valid)
        XCTAssertTrue(candidate(dates: ["2028-02-29"]).valid)
        let encoded = try JSONEncoder().encode(candidate())
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("closedDates"))
        XCTAssertTrue(try JSONDecoder().decode(Command.self, from: encoded).valid)
    }

    func testClosureConfirmationCannotReopenOtherDatesOrChangeVerifiedPlace() throws {
        func snapshot(_ revision: Int, _ dates: [String], place: Int = 42) throws -> StudioSiteBindingStatus {
            let json: [String: Any] = [
                "submissionId": submission.uuidString, "projectId": project.uuidString, "version": 1,
                "sceneId": scene.uuidString, "bindingId": binding.uuidString, "bindingRevision": revision,
                "placeId": place, "mode": "reviewed", "canVisit": false, "validUntil": 1_900_000_000_000,
                "opensAt": "22:00", "closesAt": "02:00", "closedDates": dates
            ]
            return try JSONDecoder().decode(StudioSiteBindingStatus.self,
                                            from: JSONSerialization.data(withJSONObject: json))
        }
        let previous = try snapshot(2, ["2026-12-24"])
        var restriction = Command(submissionId: submission, projectId: project, version: 1, sceneId: scene,
                                  requestId: UUID(), expectedRevision: 2, mode: "closures", placeId: nil,
                                  observation: nil, accessibleAlternative: nil, opensAt: nil, closesAt: nil)
        XCTAssertFalse(restriction.valid)
        restriction.closedDates = ["2026-12-25"]
        XCTAssertTrue(restriction.valid)
        let days = ["2026-12-24", "2026-12-25"]
        XCTAssertTrue(try snapshot(3, days).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(3, ["2026-12-25"]).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(3, days, place: 43).confirms(restriction, after: previous))
        XCTAssertFalse(try snapshot(4, days).confirms(restriction, after: previous))
    }
}
#endif
