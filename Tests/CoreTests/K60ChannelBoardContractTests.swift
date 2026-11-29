import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the channel board family `api/channel/{id}/board[/{key}/top|detail|me/best|me/recent|version]`,
/// `api/channel/{id}/progress/overview` (both `NativeChannelProgressService`, behind `NativeChannelProgressFinalForward`)
/// and the CHANNEL-target aggregate privacy path `api/channel/{id}/progress/privacy` (`NativeProgressPrivacyService`).
/// All are GET reads except the privacy POST. Fixtures are realistic rows: snake_case keys decoded by the real Core models.
@MainActor final class K60ChannelBoardContractTests: XCTestCase {
    private final class K60ChannelBoardRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return replies.isEmpty ? (Data("{\"code\":200}".utf8), 200) : replies.removeFirst()
        }
    }

    private let k60ChannelBoardBase = URL(string: "https://board-k60.test/")!
    private let k60ChannelBoardToken = "k60-board-token"

    private func k60ChannelBoardService(_ recorder: K60ChannelBoardRecorder) throws -> NativeChannelProgressService {
        NativeChannelProgressService(configuration: try APIConfiguration(baseURL: k60ChannelBoardBase), transport: recorder)
    }

    private func k60ChannelBoardEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func k60ChannelBoardQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var fields: [String: String] = [:]
        for item in parts.queryItems ?? [] { fields[item.name] = item.value ?? "" }
        return fields
    }

    private func k60ChannelBoardQueryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    private func k60ChannelBoardAssertRead(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60ChannelBoardToken)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    private let k60ChannelBoardMemberRow = #"{"subject_type":"MEMBER","subject_id":101,"topic_id":17,"activity_id":23,"play_instance_id":"pi-8812","fact_source":"PLAY_RESULT","unit":"NODE","required":8,"done":6,"completed":false,"percent":75,"revision":"r9","as_of":"2026-11-20T08:00:00Z","display_name":"Lin Xiao","metric":"PERCENT","metric_value":75,"rank":2,"rank_known":true,"visible":true}"#
    private let k60ChannelBoardTeamRow = #"{"subject_type":"TEAM","subject_id":44,"topic_id":17,"activity_id":23,"play_instance_id":null,"fact_source":"PLAY_RESULT","unit":"NODE","required":8,"done":8,"completed":true,"percent":100,"revision":"r9","as_of":"2026-11-20T08:00:00Z","display_name":"Night Owls","metric":"PERCENT","metric_value":100,"rank":1,"rank_known":true,"visible":true}"#

    // MARK: api/channel/{id}/board (definitions)

    func testBoardDefinitionsIsBareGetAndDecodesBoardRows() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(#"{"visible":true,"list":[{"board_key":"completion","title":"Completion","metric":"PERCENT","period":"ALL","scope":"CHANNEL","subject_type":"MEMBER","team_rollup":null,"row_limit":30,"visible":true,"revision":2,"topic_id":17,"activity_id":23,"filter_schema_json":{"completed":"boolean","team_id":"int"}},{"board_key":"team_speed","title":"Team speed","metric":"DURATION","period":"WEEK","scope":"CHANNEL","subject_type":"TEAM","team_rollup":"ALL_MEMBERS","row_limit":10,"visible":true,"revision":1,"topic_id":17,"activity_id":0,"filter_schema_json":{}}]}"#), 200)]
        let result = try await k60ChannelBoardService(recorder).definitions(channelID: 5, token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(result.visible)
        let rows = try XCTUnwrap(result.list)
        XCTAssertEqual(rows.map(\.boardKey), ["completion", "team_speed"])
        XCTAssertEqual(rows[0].title, "Completion")
        XCTAssertEqual(rows[0].metric, "PERCENT")
        XCTAssertEqual(rows[0].period, "ALL")
        XCTAssertEqual(rows[0].scope, "CHANNEL")
        XCTAssertEqual(rows[0].subjectType, "MEMBER")
        XCTAssertNil(rows[0].teamRollup)
        XCTAssertEqual(rows[0].rowLimit, 30)
        XCTAssertEqual(rows[0].revision, 2)
        XCTAssertEqual(rows[0].topicId, 17)
        XCTAssertEqual(rows[0].activityId, 23)
        XCTAssertEqual(rows[0].filterSchemaJson, ["completed": "boolean", "team_id": "int"])
        XCTAssertEqual(rows[1].subjectType, "TEAM")
        XCTAssertEqual(rows[1].teamRollup, "ALL_MEMBERS")
        XCTAssertEqual(rows[1].activityId, 0)
        XCTAssertEqual(rows[1].filterSchemaJson, [:])
    }

    func testBoardDefinitionsHiddenListIsMalformed() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(#"{"visible":false}"#), 200)]
        do {
            _ = try await k60ChannelBoardService(recorder).definitions(channelID: 5, token: k60ChannelBoardToken)
            XCTFail("hidden board list must not decode as an empty board")
        } catch let error as NativeChannelProgressError {
            XCTAssertEqual(error, .malformed)
        }
        XCTAssertEqual(recorder.requests.count, 1)
    }

    // MARK: api/channel/{id}/progress/overview

    func testProgressOverviewIsBareGetAndDecodesMembersAndTeams() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(#"{"visible":true,"channel_id":5,"topic_id":17,"activity_id":23,"revision":"r9","as_of":"2026-11-20T08:00:00Z","members":{"total":12,"total_capped":false,"completed":4,"avg_percent":58},"teams":[{"team_id":44,"rollup":"ALL_MEMBERS","required":8,"done":8,"completed":true},{"team_id":45,"rollup":"ALL_MEMBERS","required":8,"done":3,"completed":false}]}"#), 200)]
        let value = try await k60ChannelBoardService(recorder).overview(channelID: 5, token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/progress/overview")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(value.visible)
        XCTAssertEqual(value.channelId, 5)
        XCTAssertEqual(value.topicId, 17)
        XCTAssertEqual(value.activityId, 23)
        XCTAssertEqual(value.revision, "r9")
        XCTAssertEqual(value.asOf, "2026-11-20T08:00:00Z")
        let members = try XCTUnwrap(value.members)
        XCTAssertEqual(members.total, 12)
        XCTAssertFalse(members.totalCapped)
        XCTAssertEqual(members.completed, 4)
        XCTAssertEqual(members.avgPercent, 58)
        let teams = try XCTUnwrap(value.teams)
        XCTAssertEqual(teams.map(\.teamId), [44, 45])
        XCTAssertEqual(teams[0].rollup, "ALL_MEMBERS")
        XCTAssertEqual(teams[0].required, 8)
        XCTAssertEqual(teams[0].done, 8)
        XCTAssertTrue(teams[0].completed)
        XCTAssertFalse(teams[1].completed)
    }

    func testProgressOverviewForAnotherChannelIsMalformed() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(#"{"visible":true,"channel_id":6,"topic_id":17,"activity_id":23,"revision":"r9","members":{"total":1,"total_capped":false,"completed":0,"avg_percent":0}}"#), 200)]
        do {
            _ = try await k60ChannelBoardService(recorder).overview(channelID: 5, token: k60ChannelBoardToken)
            XCTFail("an overview for another channel must be rejected")
        } catch let error as NativeChannelProgressError {
            XCTAssertEqual(error, .malformed)
        }
    }

    // MARK: api/channel/{id}/board/{key}/top and /detail

    func testBoardTopIsGetWithPeriodAndLimitOnlyAndDecodesRowsAndMe() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope("{\"visible\":true,\"revision\":\"r9\",\"as_of\":\"2026-11-20T08:00:00Z\",\"board_key\":\"completion\",\"period_key\":\"ALL\",\"list\":[" + k60ChannelBoardTeamRow + "," + k60ChannelBoardMemberRow + "],\"me\":" + k60ChannelBoardMemberRow + ",\"next_cursor\":\"c2\",\"has_more\":true}"), 200)]
        let board = try NativeChannelProgressFixtures.board()
        let query = try NativeChannelProgressQuery(board: board, period: "ALL", completed: true, teamID: 44, limit: 20)
        let page = try await k60ChannelBoardService(recorder).page(channelID: 5, query: query, detail: false, cursor: nil, token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board/completion/top")
        XCTAssertEqual(k60ChannelBoardQueryNames(request), ["limit", "period"])
        XCTAssertEqual(k60ChannelBoardQuery(request), ["limit": "20", "period": "ALL"])
        XCTAssertTrue(page.visible)
        XCTAssertEqual(page.revision, "r9")
        XCTAssertEqual(page.asOf, "2026-11-20T08:00:00Z")
        XCTAssertEqual(page.boardKey, "completion")
        XCTAssertEqual(page.periodKey, "ALL")
        XCTAssertEqual(page.nextCursor, "c2")
        XCTAssertEqual(page.hasMore, true)
        let rows = try XCTUnwrap(page.list)
        XCTAssertEqual(rows.map(\.rank), [1, 2])
        XCTAssertEqual(rows.map(\.displayName), ["Night Owls", "Lin Xiao"])
        XCTAssertEqual(rows[0].subjectType, "TEAM")
        XCTAssertEqual(rows[0].subjectId, 44)
        XCTAssertNil(rows[0].playInstanceId)
        XCTAssertEqual(rows[0].metricValue, 100)
        XCTAssertEqual(rows[0].completed, true)
        let me = try XCTUnwrap(page.me)
        XCTAssertEqual(me.subjectId, 101)
        XCTAssertEqual(me.playInstanceId, "pi-8812")
        XCTAssertEqual(me.factSource, "PLAY_RESULT")
        XCTAssertEqual(me.unit, "NODE")
        XCTAssertEqual(me.required, 8)
        XCTAssertEqual(me.done, 6)
        XCTAssertEqual(me.percent, 75)
        XCTAssertEqual(me.metric, "PERCENT")
        XCTAssertEqual(me.rankKnown, true)
        XCTAssertEqual(me.visible, true)
    }

    func testBoardDetailIsGetWithCursorAndFilterFieldsAndDecodesLastPage() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope("{\"visible\":true,\"revision\":\"r9\",\"as_of\":\"2026-11-20T08:00:00Z\",\"board_key\":\"completion\",\"period_key\":\"2026-W47\",\"list\":[" + k60ChannelBoardMemberRow + "],\"me\":{\"rank\":null,\"rank_known\":false,\"state\":\"NO_COMPLETED_EFFORT\"},\"next_cursor\":null,\"has_more\":false}"), 200)]
        let board = try NativeChannelProgressFixtures.board()
        let query = try NativeChannelProgressQuery(board: board, period: "WEEK", completed: false, teamID: 44, limit: 30)
        let page = try await k60ChannelBoardService(recorder).page(channelID: 5, query: query, detail: true, cursor: "c2", token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board/completion/detail")
        XCTAssertEqual(k60ChannelBoardQueryNames(request), ["cursor", "filter[completed]", "filter[team_id]", "limit", "period"])
        XCTAssertEqual(k60ChannelBoardQuery(request), ["cursor": "c2", "filter[completed]": "false", "filter[team_id]": "44", "limit": "30", "period": "WEEK"])
        XCTAssertEqual(page.periodKey, "2026-W47")
        XCTAssertEqual(page.hasMore, false)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.list?.count, 1)
        let me = try XCTUnwrap(page.me)
        XCTAssertNil(me.rank)
        XCTAssertEqual(me.rankKnown, false)
        XCTAssertEqual(me.state, "NO_COMPLETED_EFFORT")
        XCTAssertNil(me.percent)
        XCTAssertNil(me.done)
    }

    func testBoardPageWithInvalidKeyIsNotSent() async throws {
        let recorder = K60ChannelBoardRecorder()
        do {
            _ = try await k60ChannelBoardService(recorder).version(channelID: 5, boardKey: "Bad-Key", token: k60ChannelBoardToken)
            XCTFail("a board key outside ^[a-z][a-z0-9_]{0,31}$ must not be sent")
        } catch let error as NativeChannelProgressError {
            XCTAssertEqual(error, .invalid)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/channel/{id}/board/{key}/me/best and /me/recent

    func testBoardMeBestIsGetWithPeriodOnlyAndDecodesRow() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(k60ChannelBoardMemberRow), 200)]
        let board = try NativeChannelProgressFixtures.board()
        let query = try NativeChannelProgressQuery(board: board, period: "MONTH", completed: true, limit: 10)
        let row = try await k60ChannelBoardService(recorder).best(channelID: 5, query: query, token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board/completion/me/best")
        XCTAssertEqual(k60ChannelBoardQueryNames(request), ["period"])
        XCTAssertEqual(k60ChannelBoardQuery(request), ["period": "MONTH"])
        XCTAssertEqual(row.subjectType, "MEMBER")
        XCTAssertEqual(row.subjectId, 101)
        XCTAssertEqual(row.displayName, "Lin Xiao")
        XCTAssertEqual(row.rank, 2)
        XCTAssertEqual(row.metricValue, 75)
        XCTAssertEqual(row.revision, "r9")
        XCTAssertEqual(row.asOf, "2026-11-20T08:00:00Z")
    }

    func testBoardMeRecentIsGetWithPeriodLimitCursorAndDecodesPage() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope("{\"visible\":true,\"revision\":\"r9\",\"as_of\":\"2026-11-20T08:00:00Z\",\"board_key\":\"completion\",\"period_key\":\"ALL\",\"list\":[" + k60ChannelBoardMemberRow + "],\"next_cursor\":\"c3\",\"has_more\":true}"), 200)]
        let board = try NativeChannelProgressFixtures.board()
        let query = try NativeChannelProgressQuery(board: board, period: "ALL", completed: true, teamID: 44, limit: 5)
        let page = try await k60ChannelBoardService(recorder).recent(channelID: 5, query: query, cursor: "c2", token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board/completion/me/recent")
        XCTAssertEqual(k60ChannelBoardQueryNames(request), ["cursor", "limit", "period"])
        XCTAssertEqual(k60ChannelBoardQuery(request), ["cursor": "c2", "limit": "5", "period": "ALL"])
        XCTAssertEqual(page.list?.first?.playInstanceId, "pi-8812")
        XCTAssertEqual(page.nextCursor, "c3")
        XCTAssertEqual(page.hasMore, true)
        XCTAssertNil(page.me)
    }

    // MARK: api/channel/{id}/board/{key}/version

    func testBoardVersionIsBareGetAndDecodesRevision() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(#"{"visible":true,"revision":"r10","as_of":"2026-11-20T08:05:00Z"}"#), 200)]
        let value = try await k60ChannelBoardService(recorder).version(channelID: 5, boardKey: "completion", token: k60ChannelBoardToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ChannelBoardAssertRead(request, path: "/api/channel/5/board/completion/version")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(value.visible)
        XCTAssertEqual(value.revision, "r10")
        XCTAssertEqual(value.asOf, "2026-11-20T08:05:00Z")
    }

    // MARK: api/channel/{id}/progress/privacy (CHANNEL target of NativeProgressPrivacyService)

    private func k60ChannelBoardContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: k60ChannelBoardBase, role: "player",
              session: try .init(accountID: 101, epoch: 1, namespace: "k60-board-" + UUID().uuidString, token: k60ChannelBoardToken, role: "player"))
    }

    private func k60ChannelBoardPrivacyService(_ context: RuntimeDependencyContext, target: NativeProgressPrivacyTarget,
                                               recorder: K60ChannelBoardRecorder) throws -> NativeProgressPrivacyService {
        let endpoint = try OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
            accountID: context.session.accountID, paths: [target.path, NativeProgressPrivacyApproval.receiptPath])
        let approval = try NativeProgressPrivacyApproval(endpoint: endpoint, target: target, expiresAt: Date().addingTimeInterval(600), allowsWrite: true)
        return try NativeProgressPrivacyService(context: context, approval: approval, target: target, transport: recorder,
            current: { context }, currentApproval: { approval }, channelCurrent: { true }, onUnauthorized: { _ in })
    }

    private let k60ChannelBoardPrivacySnapshot = #"{"actor_id":101,"scope_type":"CHANNEL","scope_id":77,"aggregate_scope":"CHANNEL","detail_scope":"TEAM","photo_scope":null,"leaderboard_scope":null,"board_enabled":1,"revision":3,"updated_at":"2026-10-31 11:00:00.000001","verified_at":null,"is_default":false,"applies_to":"ALL","editable_fields":["aggregate_scope"],"can_write":true,"aggregate_verified":false}"#

    func testChannelProgressPrivacyReadIsBareGetAndDecodesChannelSnapshot() async throws {
        let recorder = K60ChannelBoardRecorder()
        recorder.replies = [(k60ChannelBoardEnvelope(k60ChannelBoardPrivacySnapshot), 200)]
        let target = try NativeProgressPrivacyTarget(kind: .channel, id: 77)
        XCTAssertEqual(target.path, "api/channel/77/progress/privacy")
        let service = try k60ChannelBoardPrivacyService(try k60ChannelBoardContext(), target: target, recorder: recorder)
        let snapshot = try await service.read()
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/channel/77/progress/privacy")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60ChannelBoardToken)
        XCTAssertEqual(snapshot.actorID, 101)
        XCTAssertEqual(snapshot.kind, .channel)
        XCTAssertEqual(snapshot.scopeID, 77)
        XCTAssertEqual(snapshot.aggregate, .channel)
        XCTAssertEqual(snapshot.detail, "TEAM")
        XCTAssertNil(snapshot.photo)
        XCTAssertNil(snapshot.leaderboard)
        XCTAssertEqual(snapshot.boardEnabled, 1)
        XCTAssertEqual(snapshot.revision, 3)
        XCTAssertEqual(snapshot.updatedAt, "2026-10-31 11:00:00.000001")
        XCTAssertNil(snapshot.verifiedAt)
        XCTAssertFalse(snapshot.isDefault)
        XCTAssertEqual(snapshot.appliesTo, "ALL")
        XCTAssertTrue(snapshot.canWrite)
        XCTAssertEqual(snapshot.aggregateReadState, .configuredConsumerUnconfirmed)
    }

    func testChannelProgressPrivacyWriteIsJSONPostWithExpectedRevisionAndDecodesReceipt() async throws {
        let recorder = K60ChannelBoardRecorder()
        let decoded = try JSONDecoder().decode(NativeProgressPrivacySnapshot.self, from: Data(k60ChannelBoardPrivacySnapshot.utf8))
        let requestID = UUID()
        let command = try NativeProgressPrivacyCommand(snapshot: decoded, aggregate: .team, requestID: requestID)
        let fingerprint = try command.fingerprint()
        recorder.replies = [(k60ChannelBoardEnvelope("{\"actor_id\":101,\"request_id\":\"\(requestID.uuidString)\",\"scope_type\":\"CHANNEL\",\"scope_id\":77,\"payload_hash\":\"\(fingerprint)\",\"outcome\":\"APPLIED\",\"reason\":\"AGGREGATE_PRIVACY_SAVED\",\"applied_updated_at\":\"2026-10-31 11:00:00.000002\",\"applied_revision\":4}"), 200)]
        let target = try NativeProgressPrivacyTarget(kind: .channel, id: 77)
        let service = try k60ChannelBoardPrivacyService(try k60ChannelBoardContext(), target: target, recorder: recorder)
        let receipt = try await service.write(command)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/channel/77/progress/privacy")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let data = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["request_id", "aggregate_scope", "expected_revision"])
        XCTAssertEqual(body["request_id"] as? String, requestID.uuidString)
        XCTAssertEqual(body["aggregate_scope"] as? String, "TEAM")
        XCTAssertEqual(body["expected_revision"] as? Int, 3)
        XCTAssertEqual(receipt.actorID, 101)
        XCTAssertEqual(receipt.requestID, requestID.uuidString)
        XCTAssertEqual(receipt.kind, .channel)
        XCTAssertEqual(receipt.scopeID, 77)
        XCTAssertEqual(receipt.payloadHash, fingerprint)
        XCTAssertEqual(receipt.outcome, "APPLIED")
        XCTAssertEqual(receipt.reason, "AGGREGATE_PRIVACY_SAVED")
        XCTAssertEqual(receipt.appliedRevision, 4)
    }
}
