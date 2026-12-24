import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// `PlayDirectorGate` and `PlayDirectorCommandBody`: the request gate admits exactly the director commands in the
/// public list, with the exact body `PlayDirectorCommand.json` sends, and nothing else.
final class PlayDirectorCommandBodyTests: XCTestCase {
    private let token = "director-gate-token-12345678"

    /// A valid command for every action the code knows, built by the app's own request builder.
    static func sample(_ action: PlayDirectorAction) throws -> PlayDirectorCommand {
        let payload: [String: PlayWireValue]
        var node: Int?
        switch action {
        case .prepare, .start, .finish: payload = [:]
        case .resume: payload = [:]; node = 7
        case .assign: payload = ["teamId": .int(3), "assignments": .array([.object(["memberId": .int(11), "roleCode": .string("guide")])])]
        case .takeover: payload = ["teamId": .int(3), "sourceMemberId": .int(11), "targetMemberId": .int(12), "reason": .string("现场换人")]
        case .broadcast: payload = ["targetType": .string("ALL"), "content": .string("全体到钟楼集合")]
        case .unlock: payload = ["chapterId": .int(2)]
        case .visibility: payload = ["visible": .bool(true)]
        case .pause:
            node = 7
            payload = ["reasonCode": .string("ONSITE"), "reason": .string("临时排队"), "resumeEta": .string("2026-12-24 18:30:00")]
        case .reject: payload = ["submissionId": .int(9), "reasonCode": .string("ONSITE_REJECT"), "reason": .string("照片不符")]
        }
        return try PlayDirectorCommand(activityID: 41, nodeID: node, expectedRevision: 3, requestID: "dir-gate-\(action.rawValue.lowercased())",
                                       action: action, payload: payload)
    }

    /// The bytes `PlayExperienceService.makeRequest` sends for `json:` (sorted keys).
    static func body(_ command: PlayDirectorCommand) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(command.json)
    }

    private func object(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func data(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    // MARK: The public list

    func testPublicListIsTheReviewedSet() {
        XCTAssertTrue(PlayDirectorGate.admitsClubView)
        XCTAssertEqual(PlayDirectorGate.admittedActions,
                       [.prepare, .start, .finish, .unlock, .assign, .broadcast, .visibility, .pause, .resume, .reject, .takeover])
    }

    /// The body check accepts exactly the actions in the public list, each with the builder's own body.
    func testBodyCheckAcceptsExactlyTheListedActions() throws {
        for action in PlayDirectorAction.allCases {
            let body = try Self.body(Self.sample(action))
            XCTAssertEqual(PlayDirectorCommandBody.accepts(body), PlayDirectorGate.admittedActions.contains(action), action.rawValue)
        }
    }

    func testCapabilityFollowsTheList() {
        for action in PlayDirectorAction.allCases {
            XCTAssertEqual(PlayDirectorGate.capability(for: action, enabled: [.reads, .clubDirectorConsole]),
                           PlayDirectorGate.admittedActions.contains(action) ? PlayExperienceCapability.clubDirectorConsole : nil, action.rawValue)
            XCTAssertEqual(PlayDirectorGate.capability(for: action, enabled: [.reads, .directorCommands]), .directorCommands, action.rawValue)
            XCTAssertNil(PlayDirectorGate.capability(for: action, enabled: [.reads, .playerCommands, .leader]), action.rawValue)
        }
    }

    // MARK: One case per admitted action

    func testPrepareBody() throws { XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.prepare)))) }
    func testStartBody() throws { XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.start)))) }
    func testFinishBody() throws { XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.finish)))) }
    func testAssignRolesBody() throws { XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.assign)))) }
    func testSetLeaderboardVisibilityBody() throws {
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.visibility))))
        let hidden = try PlayDirectorCommand(activityID: 41, nodeID: nil, expectedRevision: 0, requestID: "dir-gate-hide-1",
                                             action: .visibility, payload: ["visible": .bool(false)])
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(hidden)))
    }
    func testTakeoverRoleBody() throws {
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.takeover))))
        var body = try object(try Self.body(Self.sample(.takeover)))
        for payload: [String: Any] in [
            ["teamId": 3, "sourceMemberId": 11, "targetMemberId": 11, "reason": "现场换人"],
            ["teamId": 0, "sourceMemberId": 11, "targetMemberId": 12, "reason": "现场换人"],
            ["teamId": 3, "sourceMemberId": 11, "targetMemberId": 12, "reason": "  "],
            ["teamId": 3, "sourceMemberId": 11, "targetMemberId": 12, "reason": String(repeating: "长", count: 201)],
            ["teamId": 3, "sourceMemberId": 11, "targetMemberId": 12, "reason": "现场换人", "roleCode": "guide"],
            ["teamId": 3, "sourceMemberId": 11, "targetMemberId": 12]
        ] {
            body["payload"] = payload
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(body)), "\(payload)")
        }
    }
    func testRejectSubmissionBody() throws { XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.reject)))) }

    func testBroadcastBodyForEachTarget() throws {
        for payload: [String: PlayWireValue] in [
            ["targetType": .string("ALL"), "content": .string("集合")],
            ["targetType": .string("TEAM"), "targetId": .int(4), "content": .string("集合")],
            ["targetType": .string("ROLE"), "roleCode": .string("guide"), "content": .string("集合")]
        ] {
            let command = try PlayDirectorCommand(activityID: 41, nodeID: nil, expectedRevision: 3, requestID: "dir-gate-bc-1", action: .broadcast, payload: payload)
            XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(command)), "\(payload)")
        }
        var bad = try object(try Self.body(Self.sample(.broadcast)))
        bad["payload"] = ["targetType": "CLUB", "content": "集合"]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
        bad["payload"] = ["targetType": "TEAM", "content": "集合"]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
        bad["payload"] = ["targetType": "ALL", "content": String(repeating: "长", count: 201)]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
        bad["payload"] = ["targetType": "ALL", "content": "   "]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
    }

    func testUnlockChapterBodyWithAndWithoutReason() throws {
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.unlock))))
        let reasoned = try PlayDirectorCommand(activityID: 41, nodeID: nil, expectedRevision: 3, requestID: "dir-gate-unlock-2",
                                               action: .unlock, payload: ["chapterId": .int(2), "reason": .string("提前开放")])
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(reasoned)))
        var bad = try object(try Self.body(reasoned))
        bad["payload"] = ["chapterId": 2, "reason": String(repeating: "长", count: 201)]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
        bad["payload"] = ["chapterId": 0]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
    }

    func testStationPauseBodyWithAndWithoutFallbackPlan() throws {
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(Self.sample(.pause))))
        let planned = try PlayDirectorCommand(activityID: 41, nodeID: 7, expectedRevision: 3, requestID: "dir-gate-pause-2", action: .pause,
            payload: ["reasonCode": .string("ONSITE"), "reason": .string("物料缺失"), "resumeEta": .string("2026-12-24 18:30:00"),
                      "fallbackPlanCode": .string("PLAN_B"), "fallbackPlanVersion": .int(2)])
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try Self.body(planned)))
        var bad = try object(try Self.body(planned))
        var payload = try XCTUnwrap(bad["payload"] as? [String: Any])
        payload["fallbackPlanVersion"] = 0
        bad["payload"] = payload
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)))
        payload.removeValue(forKey: "fallbackPlanVersion"); bad["payload"] = payload
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(bad)), "a plan code without its version")
        var short = try object(try Self.body(Self.sample(.pause)))
        short["payload"] = ["reasonCode": "ONSITE", "reason": "停", "resumeEta": "2026-12-24 18:30:00"]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(short)), "reason shorter than 2")
    }

    func testStationPauseNeedsAPositiveNodeAndOthersANullNode() throws {
        var pause = try object(try Self.body(Self.sample(.pause)))
        for node: Any in [NSNull(), 0, -7, "7", true] {
            pause["nodeId"] = node
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(pause)), "\(node)")
        }
        var start = try object(try Self.body(Self.sample(.start)))
        for node: Any in [7, 0, "7", false] {
            start["nodeId"] = node
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(start)), "\(node)")
        }
    }

    // MARK: Closed

    func testLeftOutAndUnknownActionsAreRefused() throws {
        var body = try object(try Self.body(Self.sample(.start)))
        let closed = ["club_station_resume", "takeover_role", "start", "Start", "", "PLAN_FALLBACK", "ITEM_USE", "ITEM_DISCARD", "ITEM_RECEIVE",
                      "ARRIVAL_ATTEST", "STATION_PAUSE", "STATION_ACCEPT", "VERIFY_SUBMISSION", "PLAYER_CHOICE", "REFUND", "SETTLE", "PAY"]
            + PlaySharedRunOps.actions
        for action in closed {
            body["action"] = action
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(body)), action)
        }
        body["action"] = 1
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(body)))
    }

    /// CLUB_STATION_RESUME names one stop and carries nothing else: no stop, stop 0 or a reason is refused.
    func testResumeBody() throws {
        let valid = try object(try Self.body(Self.sample(.resume)))
        XCTAssertTrue(PlayDirectorCommandBody.accepts(try data(valid)))
        for node in [NSNull(), 0, -7, "7"] as [Any] {
            var other = valid; other["nodeId"] = node
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(other)), "\(node)")
        }
        var reason = valid; reason["payload"] = ["reason": "恢复"]
        XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(reason)))
    }

    /// Each admitted action with one key too many, one key missing and one wrong type, in the payload and the envelope.
    func testEveryAdmittedActionRefusesExtraMissingAndWrongType() throws {
        for action in PlayDirectorGate.admittedActions {
            let valid = try object(try Self.body(Self.sample(action)))
            let payload = try XCTUnwrap(valid["payload"] as? [String: Any])

            var extra = valid; var extraPayload = payload; extraPayload["amount"] = 1; extra["payload"] = extraPayload
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(extra)), "\(action) payload extra")
            var extraEnvelope = valid; extraEnvelope["authorityEpoch"] = 1
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(extraEnvelope)), "\(action) envelope extra")

            for key in PlayDirectorCommandBody.envelopeKeys {
                var missing = valid; missing.removeValue(forKey: key)
                XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(missing)), "\(action) missing \(key)")
            }
            for key in payload.keys {
                var missing = valid; var trimmed = payload; trimmed.removeValue(forKey: key); missing["payload"] = trimmed
                XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(missing)), "\(action) payload missing \(key)")
                var wrong = valid; var retyped = payload; retyped[key] = Self.wrongType(payload[key]); wrong["payload"] = retyped
                XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(wrong)), "\(action) payload \(key) wrong type")
            }
            var notObject = valid; notObject["payload"] = [Any]()
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(notObject)), "\(action) payload array")
        }
    }

    func testEnvelopeTypesAsTheTeamItemCheck() throws {
        let valid = try object(try Self.body(Self.sample(.finish)))
        let cases: [(String, Any)] = [
            ("activityId", 0), ("activityId", -1), ("activityId", "41"), ("activityId", true), ("activityId", 41.5),
            ("expectedRevision", -1), ("expectedRevision", "3"), ("expectedRevision", false), ("expectedRevision", 2.5),
            ("requestId", "short"), ("requestId", "has space here"), ("requestId", 12345678), ("requestId", String(repeating: "a", count: 65))
        ]
        for (key, value) in cases {
            var body = valid; body[key] = value
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(body)), "\(key)=\(value)")
        }
        XCTAssertFalse(PlayDirectorCommandBody.accepts(Data("[]".utf8)))
        XCTAssertFalse(PlayDirectorCommandBody.accepts(Data()))
        XCTAssertFalse(PlayDirectorCommandBody.accepts(Data("not json".utf8)))
    }

    func testAssignRolesRowsAreExact() throws {
        var body = try object(try Self.body(Self.sample(.assign)))
        for rows: Any in [[Any](), [["memberId": 11]], [["memberId": 11, "roleCode": "guide", "x": 1]], [["memberId": 0, "roleCode": "guide"]],
                          [["memberId": 11, "roleCode": ""]], [["memberId": 11, "roleCode": String(repeating: "r", count: 65)]], ["guide"]] {
            body["payload"] = ["teamId": 3, "assignments": rows]
            XCTAssertFalse(PlayDirectorCommandBody.accepts(try data(body)), "\(rows)")
        }
    }

    func testTeamItemAndDirectorBodiesDoNotCross() throws {
        let item = #"{"action":"ITEM_USE","activityId":41,"expectedRevision":3,"nodeId":null,"payload":{"contentId":"tea"},"requestId":"pg-theme-abc12345"}"#
        XCTAssertFalse(PlayDirectorCommandBody.accepts(Data(item.utf8)))
        for action in PlayDirectorAction.allCases {
            XCTAssertFalse(PlayTeamItemCommandBody.accepts(try Self.body(Self.sample(action))), action.rawValue)
        }
    }

    // MARK: The service under `.clubDirectorConsole`

    func testConsoleCapabilitySendsListedActionsOnlyAndNoSharedRunOrFallback() async throws {
        for action in PlayDirectorAction.allCases {
            let transport = DirectorGateRecorder()
            let command = try Self.sample(action)
            transport.reply = #"{"code":200,"data":{"activityId":41,"requestId":"\#(command.requestID)","action":"\#(action.rawValue)","outcome":"APPLIED","receiptId":9,"revision":4}}"#
            let service = try consoleService(transport)
            do {
                _ = try await service.directorCommand(command, token: token)
                XCTAssertTrue(PlayDirectorGate.admittedActions.contains(action), action.rawValue)
                let sent = try XCTUnwrap(transport.requests.first)
                XCTAssertEqual(sent.httpMethod, "POST")
                XCTAssertNil(sent.url?.query)
                XCTAssertTrue(PlayDirectorCommandBody.accepts(try XCTUnwrap(sent.httpBody)), action.rawValue)
            } catch {
                XCTAssertFalse(PlayDirectorGate.admittedActions.contains(action), action.rawValue)
                XCTAssertEqual(error as? PlayExperienceError, .disabled, action.rawValue)
                XCTAssertTrue(transport.requests.isEmpty, action.rawValue)
            }
        }
        let transport = DirectorGateRecorder()
        let service = try consoleService(transport)
        do { _ = try await service.submitPlanFallback(activityID: 41, expectedRevision: 3, reason: "默认结局", token: token); XCTFail("PLAN_FALLBACK") }
        catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        do {
            _ = try await service.submitSharedRunAction(activityID: 41, expectedRevision: 3, action: "RUN_CANCEL", payload: [:], token: token)
            XCTFail("RUN_CANCEL")
        } catch { XCTAssertEqual(error as? PlayExperienceError, .disabled) }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    private func consoleService(_ transport: DirectorGateRecorder) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.com/")!), transport: transport,
                              enabled: [.reads, .clubDirectorConsole])
    }

    static func wrongType(_ value: Any?) -> Any {
        if let number = value as? NSNumber {
            return CFGetTypeID(number) == CFBooleanGetTypeID() ? "true" : String(describing: number)
        }
        if value is String { return 7 }
        return "x"
    }
}

private final class DirectorGateRecorder: HTTPTransport, @unchecked Sendable {
    var requests: [URLRequest] = []
    var reply = #"{"code":200,"data":{}}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(reply.utf8), 200)
    }
}
