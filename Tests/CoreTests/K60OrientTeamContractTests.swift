import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the orient team reads (receipt `docs/release/receipts/k60-contracts-c-r3.md`):
/// `api/orient/team/detail`, `api/orient/team/ranking`, `api/orient/team/lobby`.
/// Drives the real `TeamOrientBoardHTTPAccess` (MP `pages/team/detail` 队伍进度 / 本场队伍排名) and
/// `OrientSessionService` (MP `subpackageRoam/my-teams` 本场招募) through a recording transport. Read-only.
@MainActor final class K60OrientTeamContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies[request.url?.lastPathComponent ?? ""] ?? Data(), 200)
        }
    }

    private let base = URL(string: "https://orient-team.test/")!
    private let token = "test-token"
    private let detailJSON = #"{"team":{"teamId":88,"ownerType":2,"ownerId":21},"threshold":{"required":2,"activeCount":3},"summary":{"teamDoneCount":1,"totalTasks":3},"tasks":[{"taskId":10,"name":"外滩钟楼","completedCount":2,"teamDone":true},{"taskId":20,"name":"和平饭店","completedCount":1,"teamDone":false}],"members":[{"memberId":101,"name":"阿明","doneTaskIds":[10,20]},{"memberId":102,"name":"小林","doneTaskIds":[10]}]}"#
    private let rankingJSON = #"[{"rank":1,"teamId":88,"title":"晨跑小队","activeCount":3,"teamDoneCount":3,"totalTasks":3,"mine":true},{"rank":2,"teamId":91,"title":"外滩探路者","activeCount":4,"teamDoneCount":1,"totalTasks":3,"mine":false}]"#

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func access(_ t: Recorder) throws -> TeamOrientBoardHTTPAccess {
        TeamOrientBoardHTTPAccess(configuration: try APIConfiguration(baseURL: base), transport: t,
                                  session: { (accountID: 7, token: "test-token") })
    }

    private func service(_ t: Recorder) throws -> OrientSessionService {
        OrientSessionService(configuration: try APIConfiguration(baseURL: base), transport: t, contract: .currentC6)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first { $0.name == key }?.value
    }

    // MARK: api/orient/team/detail

    func testTeamDetailIsGetWithTeamIDAndDecodesBoard() async throws {
        let t = Recorder()
        t.replies["detail"] = envelope(detailJSON)
        let loaded = try await access(t).loadBoard(teamID: 88)
        let board = try XCTUnwrap(loaded)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/team/detail")
        XCTAssertEqual(queryNames(request), ["teamId"])
        XCTAssertEqual(queryValue(request, "teamId"), "88")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(board.tasks.map(\.id), [10, 20])
        XCTAssertEqual(board.tasks.first?.title, "外滩钟楼")
        XCTAssertEqual(board.tasks.first?.completedCount, 2)
        XCTAssertEqual(board.members.count, 2)
        XCTAssertEqual(board.members.first?.name, "阿明")
        XCTAssertTrue(board.members[1].hasCompleted(taskID: 10))
        XCTAssertFalse(board.members[1].hasCompleted(taskID: 20))
        XCTAssertEqual(board.reportedCompletedCount, 1)
        XCTAssertEqual(board.reportedTotalTasks, 3)
        XCTAssertEqual(board.requiredPerTask, 2)
        XCTAssertEqual(board.summaryText, "全队已完成 1 / 3 个节点")
    }

    func testSessionTeamDetailIsGetWithTeamIDAndKeepsServerTeam() async throws {
        let t = Recorder()
        t.replies["detail"] = envelope(detailJSON)
        let value = try await service(t).teamDetail(teamID: 88, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/team/detail")
        XCTAssertEqual(queryNames(request), ["teamId"])
        guard case .object(let root) = value, case .object(let team)? = root["team"],
              case .object(let summary)? = root["summary"] else { return XCTFail("expected team object") }
        XCTAssertEqual(team["teamId"], .integer(88))
        XCTAssertEqual(team["ownerType"], .integer(2))
        XCTAssertEqual(summary["teamDoneCount"], .integer(1))
        XCTAssertEqual(summary["totalTasks"], .integer(3))
    }

    // MARK: api/orient/team/ranking

    func testTeamRankingIsGetWithOwnerTypeOwnerIDAndDecodesRows() async throws {
        let t = Recorder()
        t.replies["ranking"] = envelope(rankingJSON)
        let rows = try await access(t).loadRanking(ownerType: 2, ownerID: 21)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/team/ranking")
        XCTAssertEqual(queryNames(request), ["ownerType", "ownerId"])
        XCTAssertEqual(queryValue(request, "ownerType"), "2")
        XCTAssertEqual(queryValue(request, "ownerId"), "21")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].teamID, 88)
        XCTAssertEqual(rows[0].teamName, "晨跑小队")
        XCTAssertEqual(rows[0].reportedRank, 1)
        XCTAssertEqual(rows[0].rankText, "1")
        XCTAssertEqual(rows[0].teamDoneCount, 3)
        XCTAssertEqual(rows[0].reportedTotalTasks, 3)
        XCTAssertNil(rows[0].reportedCompletedCount)
        XCTAssertTrue(rows[0].isMyTeam(currentTeamID: 88))
        XCTAssertEqual(rows[1].teamName, "外滩探路者")
        XCTAssertEqual(rows[1].teamDoneCount, 1)
    }

    func testSessionRankingMapsActivityScopeToOwnerTypeTwoAndDecodesRanks() async throws {
        let t = Recorder()
        t.replies["ranking"] = envelope(rankingJSON)
        let scope = try OrientSessionScope(topicID: 12, activityID: 21, productType: 1)
        let ranks = try await service(t).ranking(scope: scope, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/team/ranking")
        XCTAssertEqual(queryNames(request), ["ownerType", "ownerId"])
        XCTAssertEqual(queryValue(request, "ownerType"), "2")
        XCTAssertEqual(queryValue(request, "ownerId"), "21")
        XCTAssertEqual(ranks.count, 2)
        XCTAssertEqual(ranks[0].rank, 1)
        XCTAssertEqual(ranks[0].teamID, 88)
        XCTAssertEqual(ranks[0].title, "晨跑小队")
        XCTAssertEqual(ranks[0].activeCount, 3)
        XCTAssertEqual(ranks[0].teamDoneCount, 3)
        XCTAssertEqual(ranks[0].totalTasks, 3)
        XCTAssertTrue(ranks[0].mine)
        XCTAssertFalse(ranks[1].mine)
    }

    // MARK: api/orient/team/lobby

    func testTeamLobbyIsGetWithOwnerTypeOwnerIDAndDecodesTeams() async throws {
        let t = Recorder()
        t.replies["lobby"] = envelope(#"[{"teamId":88,"title":"晨跑小队","maxMembers":6,"joinedCount":3,"leaderMemberId":101,"leaderName":"阿明"},{"teamId":91,"teamName":"外滩探路者","maxMembers":4,"joinedCount":2}]"#)
        let teams = try await service(t).lobby(ownerType: 2, ownerID: 21, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/team/lobby")
        XCTAssertEqual(queryNames(request), ["ownerType", "ownerId"])
        XCTAssertEqual(queryValue(request, "ownerType"), "2")
        XCTAssertEqual(queryValue(request, "ownerId"), "21")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(teams.count, 2)
        XCTAssertEqual(teams[0].teamID, 88)
        XCTAssertEqual(teams[0].title, "晨跑小队")
        XCTAssertEqual(teams[0].maxMembers, 6)
        XCTAssertEqual(teams[0].joinedCount, 3)
        XCTAssertEqual(teams[0].leaderMemberID, 101)
        XCTAssertEqual(teams[0].leaderName, "阿明")
        XCTAssertEqual(teams[1].teamID, 91)
        XCTAssertEqual(teams[1].name, "外滩探路者")
        XCTAssertNil(teams[1].leaderName)
    }

    func testTeamLobbyDecodesLeaderAvatarAndDropsBlank() async throws {
        let t = Recorder()
        t.replies["lobby"] = envelope(#"[{"teamId":88,"joinedCount":3,"leaderAvatar":" https://cdn.example.com/a.png "},{"teamId":91,"leaderAvatar":"  "},{"teamId":92}]"#)
        let teams = try await service(t).lobby(ownerType: 2, ownerID: 21, token: token)
        XCTAssertEqual(teams.count, 3)
        XCTAssertEqual(teams[0].leaderAvatar, "https://cdn.example.com/a.png")
        XCTAssertNil(teams[1].leaderAvatar)
        XCTAssertNil(teams[2].leaderAvatar)
    }

    func testTeamLobbyByTopicScopeSendsOwnerTypeOne() async throws {
        let t = Recorder()
        t.replies["lobby"] = envelope("[]")
        let teams = try await service(t).lobby(scope: try OrientSessionScope(topicID: 12, productType: 1), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/orient/team/lobby")
        XCTAssertEqual(queryValue(request, "ownerType"), "1")
        XCTAssertEqual(queryValue(request, "ownerId"), "12")
        XCTAssertTrue(teams.isEmpty)
    }
}
