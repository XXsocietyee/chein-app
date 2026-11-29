import XCTest
@testable import QuestifyCore

/// MP `subpackageRoam/utils/map-team.js:80` (L05-146) and `pages/topic/utils/topic-motion.js` `buildTeams`:
/// `/api/team/nearby` sends faces as the comma string `memberAvatarsJoined` and the team `startDate`.
final class NearbyTeamJoinedFacesTests: XCTestCase {
    private func row(_ fields: String) throws -> NearbyTeam {
        try JSONDecoder().decode(NearbyTeam.self, from: Data(("{\"teamId\":601" + fields + "}").utf8))
    }

    func testCommaStringFacesAreReadAndCappedAtThree() throws {
        let team = try row(",\"memberAvatarsJoined\":\"https://a.test/1.png, ,https://a.test/2.png,https://a.test/3.png,https://a.test/4.png\"")
        XCTAssertEqual(team.memberAvatars, ["https://a.test/1.png", "https://a.test/2.png", "https://a.test/3.png"])
    }

    func testArrayFacesStayTheFallback() throws {
        let team = try row(",\"memberAvatars\":[\"https://a.test/1.png\",\"\"]")
        XCTAssertEqual(team.memberAvatars, ["https://a.test/1.png"])
        let empty = try row(",\"memberAvatarsJoined\":\"\",\"memberAvatars\":[\"https://a.test/9.png\"]")
        XCTAssertEqual(empty.memberAvatars, ["https://a.test/9.png"])
    }

    func testStartDateIsKeptAndAbsentStaysAbsent() throws {
        let team = try row(",\"startDate\":\"2026-12-05 19:30:00\"")
        XCTAssertEqual(team.startDate, .text("2026-12-05 19:30:00"))
        let none = try row("")
        XCTAssertNil(none.startDate)
        XCTAssertTrue(none.memberAvatars.isEmpty)
    }
}
