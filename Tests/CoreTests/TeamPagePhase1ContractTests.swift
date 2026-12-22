import XCTest
@testable import QuestifyCore

/// Team page phase 1 (chengyin r17-unit-reds 18dbd7f00): /api/team/info `topic` for members and `memberAvatar`,
/// /api/team/my `PlayTeamMyVO` extras. Every new field is optional; an older server decodes as before.
final class TeamPagePhase1ContractTests: XCTestCase {
    private func detail(_ json: String) throws -> TeamDetail { try JSONDecoder().decode(TeamDetail.self, from: Data(json.utf8)) }
    private func team(_ json: String) throws -> OwnedTeam { try JSONDecoder().decode(OwnedTeam.self, from: Data(json.utf8)) }

    func testMemberSeesTheRouteAndAvatars() throws {
        let read = try detail(#"{"team":{"id":5,"title":"雪夜","status":0,"maxMembers":4,"expireTime":"2026-12-24 20:00"},"joined":true,"leader":false,"topic":{"id":9915101,"name":"末日寒冬","cover":"https://cdn.example/c.jpg"},"members":[{"memberId":7,"role":1,"memberName":"甲","memberAvatar":"https://cdn.example/a.png"},{"memberId":8,"role":2,"memberName":"乙","avatar":"https://cdn.example/b.png"}]}"#)
        XCTAssertEqual(read.topic?.id, 9915101); XCTAssertEqual(read.topic?.name, "末日寒冬"); XCTAssertEqual(read.topic?.cover, "https://cdn.example/c.jpg")
        XCTAssertEqual(read.members.map(\.memberAvatar), ["https://cdn.example/a.png", "https://cdn.example/b.png"])
        XCTAssertEqual(read.team.status, .recruiting); XCTAssertEqual(read.team.expireTime, "2026-12-24 20:00")
    }

    func testTopicIsOptionalAndNeverForNonMembers() throws {
        XCTAssertNil(try detail(#"{"team":{"id":5,"status":1},"joined":true,"members":[]}"#).topic, "older server")
        XCTAssertNil(try detail(#"{"team":{"id":5,"status":1},"joined":true,"topic":null,"members":[]}"#).topic, "route not readable")
        XCTAssertNil(try detail(#"{"team":{"id":5,"status":0},"joined":false,"topic":{"id":1,"name":"x","cover":"https://cdn.example/c.jpg"},"members":[{"memberName":"甲"}]}"#).topic)
        let partial = try detail(#"{"team":{"id":5,"status":0},"joined":true,"topic":{"id":"x","cover":null},"members":[]}"#)
        XCTAssertNil(partial.topic?.id); XCTAssertNil(partial.topic?.cover)
    }

    func testMyTeamRowsCarryTheRoute() throws {
        let row = try team(#"{"id":5,"title":"","status":2,"topicId":9915101,"topicName":"末日寒冬","topicCover":"https://cdn.example/c.jpg","leaderName":"甲"}"#)
        XCTAssertEqual(row.topicID, 9915101); XCTAssertEqual(row.topicName, "末日寒冬"); XCTAssertEqual(row.leaderName, "甲")
        let old = try team(#"{"id":5,"title":"雪夜","status":0}"#)
        XCTAssertNil(old.topicID); XCTAssertNil(old.topicCover); XCTAssertNil(old.leaderName)
    }
}
