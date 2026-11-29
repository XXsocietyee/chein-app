import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/rank/list`, `api/role/info`, `api/search/unified` and `api/stats/club`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// - `api/rank/list`: the App's journey rank board (`PlayerJourneyReadBindings`) sends `JourneyLoopSource.rank`
///   and decodes with `PostGameRankBoard.decodeScoped`. Other Core senders: `PWaveReader` quest board and
///   `PlayRoamRound2Service`.
/// - `api/role/info`: `MemberHomeService.roleInfo` (the App reaches it through `MemberHomeSession`).
/// - `api/search/unified`: the App (`MapSearchPlayerViews`, `SocialRoamMounts`) sends
///   `MapSearchPlayerService.unifiedSearch` (GET). `PlayerContentRound2Service.searchUnified` is a second, form POST sender.
/// - `api/stats/club`: `ClubGovernanceService.read(.stats)` after `api/club/access/me`, projected by `ClubStatsOverview`.
@MainActor final class K60RankRoleSearchContractTests: XCTestCase {
    private final class K60RankRoleSearchRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    private let k60RRSBase = URL(string: "https://rank-role-k60.test/")!

    private func k60RRSQuery(_ request: URLRequest) -> [URLQueryItem] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return parts.queryItems ?? []
    }

    private func k60RRSJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    // MARK: api/rank/list

    func testRankListIsGetWithScopeScopeIdPeriodAndDecodesScopedBoard() async throws {
        let recorder = K60RankRoleSearchRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"msg":"ok","data":{"scope":"quest","scopeId":12,"period":"week","periodStart":"2026-11-02 00:00:00","periodEnd":"2026-11-09 00:00:00",
         "scoreBasis":"COMPLETED_NODES",
         "entries":[{"rank":1,"memberId":5,"nickname":"甲","avatar":"https://cdn.rank-role-k60.test/5.png","score":7},{"rank":2,"memberId":6,"nickname":"乙","score":5}],
         "me":{"rank":2,"memberId":6,"score":5},
         "coverage":{"rankedMembers":40,"unverifiedRuns":2,"unattributedRuns":0}}}
        """#.utf8)]
        let source = try JourneyLoopSource(configuration: try APIConfiguration(baseURL: k60RRSBase), transport: recorder)
        let envelope = try await source.rank(scope: "quest", scopeID: "12", period: "week", token: "k60-rank-token")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/rank/list")
        let query = k60RRSQuery(request)
        XCTAssertEqual(query.map(\.name), ["scope", "scopeId", "period"])
        XCTAssertEqual(query.map(\.value), ["quest", "12", "week"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-rank-token")
        XCTAssertTrue(envelope.ok)
        guard case .board(let board) = PostGameRankBoard.decodeScoped(envelope.dataJSON, scope: "quest", scopeID: "12", period: "week") else {
            return XCTFail("Expected a scoped board")
        }
        XCTAssertEqual(board.entries.map(\.rank), [1, 2])
        XCTAssertEqual(board.entries.map(\.name), ["甲", "乙"])
        XCTAssertEqual(board.entries.map(\.score), [7, 5])
        XCTAssertEqual(board.entries.map(\.mine), [false, true])
        XCTAssertEqual(board.entries.first?.avatarURL?.absoluteString, "https://cdn.rank-role-k60.test/5.png")
        XCTAssertNil(board.entries.last?.avatarURL)
        XCTAssertEqual(board.basis, .completedNodes)
        XCTAssertEqual(board.myRank, 2)
        XCTAssertEqual(board.rankedMembers, 40)
        XCTAssertEqual(board.topPercent, 5)
        XCTAssertEqual(board.unverifiedRuns, 2)
        XCTAssertNil(board.unattributedRuns)
        XCTAssertEqual(board.windowText, "2026.11.02 – 2026.11.08")
    }

    func testWorldRankListDropsEmptyScopeIdAndRejectsEchoMismatch() async throws {
        let recorder = K60RankRoleSearchRecorder()
        recorder.replies = [Data(#"{"code":200,"msg":"ok","data":{"scope":"world","scopeId":null,"period":"all","entries":[{"rank":1,"memberId":9,"nickname":"丙","score":11}],"me":null}}"#.utf8)]
        let source = try JourneyLoopSource(configuration: try APIConfiguration(baseURL: k60RRSBase), transport: recorder)
        let envelope = try await source.rank(scope: "world", scopeID: nil, period: "all", token: "k60-rank-token")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/rank/list")
        let query = k60RRSQuery(request)
        XCTAssertEqual(query.map(\.name), ["scope", "period"])
        XCTAssertEqual(query.map(\.value), ["world", "all"])
        guard case .board(let board) = PostGameRankBoard.decodeScoped(envelope.dataJSON, scope: "world", scopeID: nil, period: "all") else {
            return XCTFail("Expected a world board")
        }
        XCTAssertEqual(board.entries.map(\.name), ["丙"])
        XCTAssertNil(board.myRank)
        XCTAssertNil(board.windowText)
        XCTAssertEqual(PostGameRankBoard.decodeScoped(envelope.dataJSON, scope: "world", scopeID: nil, period: "week"), .mismatch)
    }

    // MARK: api/role/info

    func testRoleInfoIsBodylessPostAndDecodesRoleClubsAndPermission() async throws {
        let recorder = K60RankRoleSearchRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"msg":"ok","data":{"role":"merchant","isClubLeader":false,"ownedClubs":[{"id":1},{"id":2}],
         "permission":{"maxThemes":5,"canPublishCoupon":true,"canRedeemCoupon":true,"canBranch":false,"canGameMechanic":true,
                       "canOpenAsNode":true,"canDesignMedal":false,"canCreateGroup":true,"withdrawable":true}}}
        """#.utf8)]
        let service = MemberHomeService(configuration: try APIConfiguration(baseURL: k60RRSBase), transport: recorder)
        let info = try await service.roleInfo(token: "k60-role-token")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/role/info")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-role-token")
        XCTAssertTrue(MemberRoleInfoReadRoute.accepts(request, baseURL: k60RRSBase))
        XCTAssertEqual(info.role, "merchant")
        XCTAssertFalse(info.isClubLeader)
        XCTAssertEqual(info.ownedClubCount, 2)
        XCTAssertEqual(info.ownedClubCountFact, .value(2))
        XCTAssertEqual(info.permission.maxThemes, 5)
        XCTAssertEqual(info.permission.canPublishCoupon, true)
        XCTAssertEqual(info.permission.canRedeemCoupon, true)
        XCTAssertEqual(info.permission.canBranch, false)
        XCTAssertEqual(info.permission.canGameMechanic, true)
        XCTAssertEqual(info.permission.canOpenAsNode, true)
        XCTAssertEqual(info.permission.canDesignMedal, false)
        XCTAssertEqual(info.permission.canCreateGroup, true)
        XCTAssertEqual(info.permission.withdrawable, true)
        let routes = try XCTUnwrap(info.benefits.first)
        XCTAssertEqual(routes.kind, .publishRoutes)
        XCTAssertEqual(routes.routeLimit, .limited(5))
        XCTAssertTrue(routes.unlocked)
    }

    // MARK: api/search/unified

    func testUnifiedSearchIsGetWithMPQueryAndDecodesTypedRows() async throws {
        let recorder = K60RankRoleSearchRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"msg":"ok","data":{"total":30,"rows":[
          {"type":"topic","id":"4","name":"外滩寻踪","addressName":"黄浦"},
          {"type":"activity","id":5,"title":"夜跑","topicId":9},
          {"type":"post","id":"6","name":"城墙打卡"}
        ]}}
        """#.utf8)]
        let client = PlayerCapabilityClient(baseURL: k60RRSBase, token: "k60-search-token", transport: recorder)
        let page = try await MapSearchPlayerService(client: client).unifiedSearch(
            keyword: " 外滩 ", types: ["topic", "activity", "post"], cityCode: "310100", page: 1)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/search/unified")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-search-token")
        let query = k60RRSQuery(request)
        XCTAssertEqual(query.map(\.name), ["keyword", "types", "city_code", "pageNum", "pageSize"])
        XCTAssertEqual(query.map(\.value), ["外滩", "topic,activity,post", "310100", "1", "12"])
        XCTAssertEqual(page.total, 30)
        XCTAssertEqual(page.count, 3)
        XCTAssertEqual(page.items.map(\.type), ["topic", "activity", "post"])
        XCTAssertEqual(page.items.map(\.itemID), [4, 5, 6])
        XCTAssertEqual(page.items.map(\.title), ["外滩寻踪", "夜跑", "城墙打卡"])
        XCTAssertEqual(page.items.map(\.detail), ["黄浦", "关联主题节点", "公开帖文"])
        XCTAssertEqual(page.items.first?.id, "topic:4")
        XCTAssertNil(page.items.first?.fallbackKey)
        XCTAssertTrue(MapSearchPlayerService.hasMore(page, pageNumber: 1))
    }

    // MARK: api/stats/club

    func testClubStatsIsJSONPostWithClubIdAfterAccessAndDecodesOverview() async throws {
        let recorder = K60RankRoleSearchRecorder()
        recorder.replies = [
            Data(#"{"code":200,"msg":"ok","data":{"active":true,"club":{"id":81},"roleCodes":["CLUB_OWNER"],"permissions":[],"canManageRoles":true}}"#.utf8),
            Data(#"""
            {"code":200,"msg":"ok","data":{"clubId":81,"topicCount":2,"participants":12,"completed":9,"overallRate":75,
             "topics":[{"topicId":91,"name":"西湖夜跑","participants":8,"completed":6,"completionRate":75},
                       {"topicId":92,"name":"城墙环线","participants":4,"completed":3,"completionRate":62.5}]}}
            """#.utf8)
        ]
        let service = ClubGovernanceService(configuration: try APIConfiguration(baseURL: k60RRSBase), transport: recorder)
        let session = try ClubGovernanceSession(accountID: 701, epoch: 1, token: "k60-stats-token", storageNamespace: "k60-stats")
        let scope = ClubGovernanceScope(clubID: 81)
        let snapshot = try await service.read(.stats, scope: scope, session: session, check: {})
        XCTAssertEqual(recorder.requests.count, 2)
        let access = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(access.url?.path, "/api/club/access/me")
        let request = try XCTUnwrap(recorder.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/stats/club")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-stats-token")
        let body = try k60RRSJSONBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        XCTAssertEqual(body["clubId"] as? Int, 81)
        XCTAssertEqual(snapshot.operation, .stats)
        let context = ClubGovernanceReadContext(operation: .stats, scope: scope, identity: ClubReadIdentity(accountID: 701, epoch: 1),
                                                viewerRevision: 1, authorizationGeneration: nil)
        let overview = try ClubStatsOverview(snapshot: snapshot, context: context)
        XCTAssertEqual(overview.clubID, 81)
        XCTAssertEqual(overview.topicCount, 2)
        XCTAssertEqual(overview.participants, 12)
        XCTAssertEqual(overview.completed, 9)
        XCTAssertEqual(overview.completion, .percentage(75))
        XCTAssertEqual(overview.projects.map(\.id), [91, 92])
        XCTAssertEqual(overview.projects.map(\.name), ["西湖夜跑", "城墙环线"])
        XCTAssertEqual(overview.projects.map(\.participants), [8, 4])
        XCTAssertEqual(overview.projects.map(\.completed), [6, 3])
        XCTAssertEqual(overview.projects.last?.completion, .percentage(62.5))
        XCTAssertFalse(overview.hasMoreProjects)
    }
}
