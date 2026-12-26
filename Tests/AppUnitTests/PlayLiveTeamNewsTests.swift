import XCTest
@testable import Questify

/// What the live play page says about the team, and what the team's own bag shows. No request is sent.
@MainActor final class PlayLiveTeamNewsTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }

    private func lead(leader: Bool = false, chapter: Int = 1, broadcast: String = "", stuck: [Int] = []) throws -> PlayLeadProgress {
        let rows = stuck.map { "{\"memberId\":\($0),\"nodeId\":7,\"nickname\":\"M\($0)\"}" }.joined(separator: ",")
        return try PlayLeadProgress(wire("{\"exists\":true,\"isLeader\":\(leader),\"status\":2,\"currentChapterId\":\(chapter),\"chapterName\":\"C\(chapter)\",\"broadcast\":\"\(broadcast)\",\"members\":[],\"skipRequests\":[\(rows)]}"))
    }

    func testAMemberHearsEachMessageAndEachReleaseOnce() throws {
        let cues = PlayLiveTeamCues()
        XCTAssertEqual(cues.take(try lead(broadcast: "集合"), stopName: { _ in nil }), [PlayLiveTeamWords.said("集合")])
        XCTAssertEqual(cues.take(try lead(broadcast: "集合"), stopName: { _ in nil }), [])
        XCTAssertEqual(cues.take(nil, stopName: { _ in nil }), [], "A read in between is no news")
        XCTAssertEqual(cues.take(try lead(chapter: 2, broadcast: "集合"), stopName: { _ in nil }).count, 1)
        XCTAssertEqual(cues.take(try lead(chapter: 2, broadcast: "集合"), stopName: { _ in nil }), [])
    }

    func testTheLeaderHearsWhoIsStuckNotTheirOwnMessage() throws {
        let cues = PlayLiveTeamCues()
        XCTAssertEqual(cues.take(try lead(leader: true, broadcast: "集合", stuck: [4]), stopName: { $0 == 7 ? "Tower" : nil }),
                       [PlayLiveTeamWords.stuck("M4", at: "Tower")])
        XCTAssertEqual(cues.take(try lead(leader: true, stuck: [4, 5]), stopName: { _ in nil }), [PlayLiveTeamWords.stuck("M5", at: nil)])
        XCTAssertEqual(cues.take(try lead(leader: true), stopName: { _ in nil }), [])
    }

    private func snapshot(_ player: String) throws -> PlayTeamBackpackSnapshot {
        let raw = "{\"activityId\":5,\"sessionId\":61,\"revision\":7,\"status\":\"RUNNING\",\"availableActions\":[],\"player\":{\"playMode\":\"ROUTE\",\"scope\":\"TEAM\",\"teamId\":3,\"authorityEpoch\":2,\"used\":1,\"capacity\":6,\"contents\":[],\(player)}}"
        return try XCTUnwrap(PlayTeamBackpackSnapshot(projection: try wire(raw), activityID: 5))
    }

    func testATeamTaskIsNamedAfterItsStopAndHintsNeedACooperativeTask() throws {
        let bag = try snapshot("\"quests\":[{\"questKey\":\"q1\",\"nodeId\":7}]")
        let rows = PlayTeamBackpackSections.tasks(in: bag, stops: [PlayThemeRouteNodeRef(nodeId: 7, name: "Tower")])
        XCTAssertEqual(rows.map(\.title), ["Tower"])
        XCTAssertFalse(PlayTeamBackpackSections.offersHints(try XCTUnwrap(rows.first), in: bag))
        XCTAssertTrue(PlayTeamBackpackSections.isCode("SOME_NEW_REASON"))
        XCTAssertFalse(PlayTeamBackpackSections.isCode("可接取"))
    }

    func testAPausedRunAndATeamThatLeftSaySo() throws {
        XCTAssertNil(PlayTeamBackpackSections.runLine(try snapshot("\"run\":{\"authorityMode\":\"ONLINE\"}").view))
        XCTAssertNotNil(PlayTeamBackpackSections.runLine(try snapshot("\"run\":{\"operationStatus\":\"PAUSED\",\"authorityMode\":\"ONLINE\"}").view))
        XCTAssertNil(PlayTeamBackpackSections.runLine(try snapshot("\"run\":{\"operationStatus\":\"PAUSED\",\"authorityMode\":\"MANUAL\"}").view))
        XCTAssertNotNil(PlayTeamBackpackSections.runLine(try snapshot("\"run\":{\"exitedTeams\":{\"3\":true}}").view))
    }
}
