#if DEBUG
import CryptoKit
import XCTest
@testable import Questify

final class StudioSiteBindingHoursTests: XCTestCase {
    private typealias Command = StudioSiteBindingRoute.Command
    private let submission = UUID(), project = UUID(), scene = UUID(), binding = UUID()

    func testApprovedSiteAccessRequiresSameOwnerCopyAndFreshStatusEvenBeyondVaultLimit() throws {
        let story = StudioStory.ferry()
        let data = try story.encodedFile()
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let other = String(repeating: "0", count: 64)
        let vault = UUID()
        let item = StudioReleasePage.Item(id: 20, submissionId: submission, title: story.title, version: 7,
                                          digest: hash, revision: 0, listed: false, runs: nil, completed: nil)
        func source(_ id: UUID? = nil, version: Int = 7, digest: String? = nil,
                    suffix: String = "", owner: Int = 23) -> StudioReleaseSiteSource? {
            let copy = StudioManuscript(submissionId: id ?? submission, vaultId: vault, projectId: project,
                                        version: version, digest: digest ?? hash,
                                        document: String(decoding: data, as: UTF8.self) + suffix)
            return StudioReleaseSiteSource(owner: owner, item: item, copy: copy)
        }
        XCTAssertNil(source(UUID()))
        XCTAssertNil(source(version: 6))
        XCTAssertNil(source(digest: other))
        XCTAssertNil(source(suffix: " "))
        XCTAssertNil(source(owner: 0))
        let bound = try XCTUnwrap(source())
        guard case .submissionStatus(let lineage, let work, let number) = bound.statusRoute else {
            return XCTFail("Expected retained submission lookup")
        }
        XCTAssertEqual(lineage, vault)
        XCTAssertEqual(work, project)
        XCTAssertEqual(number, 7)
        func accepts(_ status: StudioReviewReceipt.Status = .approved, id: UUID? = nil,
                     lineage: UUID? = nil, work: UUID? = nil, version: Int = 7,
                     digest: String? = nil, viewer: Int? = 23) -> Bool {
            bound.matches(.init(submissionId: id ?? submission, vaultId: lineage ?? vault, projectId: work ?? project,
                                version: version, status: status, digest: digest ?? hash, feedback: nil), viewer: viewer)
        }
        XCTAssertTrue(accepts())
        XCTAssertFalse(accepts(.pending))
        XCTAssertFalse(accepts(.withdrawn))
        XCTAssertFalse(accepts(.rejected))
        XCTAssertFalse(accepts(viewer: nil))
        XCTAssertFalse(accepts(viewer: 24))
        XCTAssertFalse(accepts(id: UUID()))
        XCTAssertFalse(accepts(lineage: UUID()))
        XCTAssertFalse(accepts(work: UUID()))
        XCTAssertFalse(accepts(version: 8))
        XCTAssertFalse(accepts(digest: other))
    }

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
