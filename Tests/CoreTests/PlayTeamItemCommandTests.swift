import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class PlayTeamItemCommandTests: XCTestCase {
    func testOnlyTeamItemActionsMatchTheCommandBody() throws {
        let use = #"{"action":"ITEM_USE","activityId":41,"expectedRevision":3,"nodeId":null,"payload":{"contentId":"tea"},"requestId":"pg-theme-abc12345"}"#
        XCTAssertTrue(PlayTeamItemCommandBody.accepts(Data(use.utf8)))
        let choice = use.replacingOccurrences(of: "ITEM_USE", with: "PLAYER_CHOICE")
        XCTAssertFalse(PlayTeamItemCommandBody.accepts(Data(choice.utf8)))
        XCTAssertFalse(PlayTeamItemCommandBody.accepts(Data(#"{"action":"ITEM_USE","activityId":41,"amount":1,"expectedRevision":3,"nodeId":null,"payload":{"contentId":"tea"},"requestId":"pg-theme-abc12345"}"#.utf8)))
    }

    func testAppliedReceiptIsSuccessAndUnknownIsNot() throws {
        let applied = try wire(#"{"activityId":41,"requestId":"pg-theme-abc12345","action":"ITEM_USE","outcome":"APPLIED","receiptId":9,"revision":4}"#)
        guard case .applied(let receipt) = PlayTeamCommandInterpretation.interpret(payload: applied, activityID: 41, requestID: "pg-theme-abc12345", action: "ITEM_USE") else {
            return XCTFail("expected applied")
        }
        XCTAssertEqual(receipt.receiptID, 9)
        let pending = try wire(#"{"activityId":41,"requestId":"pg-theme-abc12345","action":"ITEM_USE","outcome":"PENDING","receiptId":9,"revision":4}"#)
        XCTAssertEqual(PlayTeamCommandInterpretation.interpret(payload: pending, activityID: 41, requestID: "pg-theme-abc12345", action: "ITEM_USE"), .unknown(requestID: "pg-theme-abc12345"))
        let mismatch = try wire(#"{"activityId":41,"requestId":"other-request","action":"ITEM_USE","outcome":"APPLIED","receiptId":9,"revision":4}"#)
        XCTAssertEqual(PlayTeamCommandInterpretation.interpret(payload: mismatch, activityID: 41, requestID: "pg-theme-abc12345", action: "ITEM_USE"), .unknown(requestID: "pg-theme-abc12345"))
        let failed = try wire(#"{"activityId":41,"requestId":"pg-theme-abc12345","action":"ITEM_DISCARD","outcome":"FAILED","receiptId":8,"revision":4,"reason":"Empty"}"#)
        guard case .failed(let failedReceipt, let reason) = PlayTeamCommandInterpretation.interpret(payload: failed, activityID: 41, requestID: "pg-theme-abc12345", action: "ITEM_DISCARD") else {
            return XCTFail("expected failed")
        }
        XCTAssertEqual(failedReceipt.outcome, "FAILED")
        XCTAssertEqual(reason, "Empty")
        XCTAssertFalse(PlayTeamCommandInterpretation.dash.isEmpty)
    }

    func testClosedCommandCapabilityDoesNotSend() async throws {
        let transport = CommandWire()
        let config = try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/")))
        let service = PlayExperienceService(configuration: config, transport: transport, enabled: [.reads])
        let client = PlayTeamItemCommandClient(service: service)
        let answer = await client.submit(activityID: 41, action: "ITEM_USE", contentID: "tea", revision: 3, authorityEpoch: 2,
                                         requestID: "pg-theme-abc12345", token: "player-token")
        XCTAssertEqual(answer, .refused)
        let other = await client.submit(activityID: 41, action: "PLAYER_CHOICE", contentID: "tea", revision: 3, authorityEpoch: nil,
                                        requestID: "pg-theme-abc12345", token: "player-token")
        XCTAssertEqual(other, .refused)
        XCTAssertTrue(transport.paths.isEmpty)
    }

    func testCommandClientKeepsUnknownOffTheSuccessPath() async throws {
        let transport = CommandWire()
        transport.body = #"{"code":200,"data":{"activityId":41,"requestId":"pg-theme-abc12345","action":"ITEM_USE","outcome":"PENDING","receiptId":9,"revision":4}}"#
        let config = try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/")))
        let service = PlayExperienceService(configuration: config, transport: transport, enabled: [.playerCommands])
        let client = PlayTeamItemCommandClient(service: service)
        let unknown = await client.submit(activityID: 41, action: "ITEM_USE", contentID: "tea", revision: 3, authorityEpoch: nil,
                                          requestID: "pg-theme-abc12345", token: "player-token")
        XCTAssertEqual(unknown, .unknown(requestID: "pg-theme-abc12345"))
        XCTAssertEqual(transport.paths, ["api/game/session/command"])
        transport.body = #"{"code":409,"msg":"Busy"}"#
        let business = await client.submit(activityID: 41, action: "ITEM_USE", contentID: "tea", revision: 3, authorityEpoch: nil,
                                           requestID: "pg-theme-abc12345", token: "player-token")
        XCTAssertEqual(business, .businessError(requestID: "pg-theme-abc12345", message: "Busy"))
    }

    private func wire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }
}

/// `PlayPlayerCommandBody`: the player's own five commands with the exact body `PlayPlayerCommand.json` sends.
final class PlayPlayerCommandBodyTests: XCTestCase {
    private let origins: Set<String> = ["https://media.example.com"]

    static func sample(_ action: PlayPlayerCommand.Action) throws -> PlayPlayerCommand {
        let payload: [String: PlayWireValue]
        switch action {
        case .confirmRole, .reveal: payload = [:]
        case .choice: payload = ["choiceId": .string("choice-a")]
        case .hint: payload = ["level": .int(1)]
        case .submit: payload = ["taskCode": .string("task-a"), "evidenceUrls": .array([.string(try PlayPlayerCommand.textEvidence("钟楼 / 1"))])]
        }
        return try PlayPlayerCommand(activityID: 41, nodeID: action == .confirmRole ? nil : 7, requestID: "player-gate-1",
                                     expectedRevision: 3, action: action, payload: payload)
    }

    static func body(_ command: PlayPlayerCommand) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(command.json)
    }

    private func accepts(_ data: Data) -> Bool { PlayPlayerCommandBody.accepts(data, evidenceOrigins: origins) }
    private func object(_ action: PlayPlayerCommand.Action) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Self.body(Self.sample(action))) as? [String: Any])
    }
    private func data(_ object: [String: Any]) throws -> Data { try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) }

    func testEveryPlayerCommandBodyIsAccepted() throws {
        for action in PlayPlayerCommand.Action.allCases {
            XCTAssertTrue(accepts(try Self.body(Self.sample(action))), action.rawValue)
            // The mutations below start from this form, so it has to pass as well.
            XCTAssertTrue(accepts(try data(object(action))), action.rawValue)
            var epoch = try object(action); epoch["authorityEpoch"] = 2
            XCTAssertTrue(accepts(try data(epoch)), "\(action) with an epoch")
        }
        var second = try object(.hint); second["payload"] = ["level": 2]
        XCTAssertTrue(accepts(try data(second)))
        var first = try object(.confirmRole); first["expectedRevision"] = 0
        XCTAssertTrue(accepts(try data(first)))
    }

    func testEveryPlayerCommandRefusesABadEnvelope() throws {
        for action in PlayPlayerCommand.Action.allCases {
            let valid = try object(action)
            for key in PlayPlayerCommandBody.envelopeKeys {
                var missing = valid; missing.removeValue(forKey: key)
                XCTAssertFalse(accepts(try data(missing)), "\(action) missing \(key)")
            }
            for key in ["perspective", "teamId", "amount", "clubId"] {
                var extra = valid; extra[key] = "PLAYER"
                XCTAssertFalse(accepts(try data(extra)), "\(action) extra \(key)")
            }
            let wrong: [(String, Any)] = [
                ("activityId", 0), ("activityId", -1), ("activityId", "41"), ("activityId", true), ("activityId", 41.5), ("activityId", NSNull()),
                ("expectedRevision", -1), ("expectedRevision", "3"), ("expectedRevision", false), ("expectedRevision", 2.5),
                ("requestId", ""), ("requestId", 12345678), ("requestId", "has space here"), ("requestId", "player-gate-1\n"),
                ("requestId", String(repeating: "a", count: 65)),
                ("nodeId", 0), ("nodeId", -7), ("nodeId", "7"), ("nodeId", true), ("nodeId", action == .confirmRole ? 7 as Any : NSNull() as Any),
                ("authorityEpoch", 0), ("authorityEpoch", "2"), ("authorityEpoch", true), ("authorityEpoch", NSNull()),
                ("payload", [Any]()), ("payload", "x"), ("payload", NSNull()), ("action", 1)
            ]
            for (key, value) in wrong {
                var body = valid; body[key] = value
                XCTAssertFalse(accepts(try data(body)), "\(action) \(key)=\(value)")
            }
            for name in ["", action.rawValue.lowercased(), "UNKNOWN_ACTION", "ITEM_USE", "START", "FINISH", "PLAN_FALLBACK", "STATION_ACCEPT", "PAY", "REFUND"] {
                var body = valid; body["action"] = name
                XCTAssertFalse(accepts(try data(body)), "\(action) as \(name)")
            }
        }
    }

    func testEveryPlayerCommandRefusesABadPayload() throws {
        for action in PlayPlayerCommand.Action.allCases {
            let valid = try object(action)
            let payload = try XCTUnwrap(valid["payload"] as? [String: Any])
            var extra = valid; var more = payload; more["amount"] = 1; extra["payload"] = more
            XCTAssertFalse(accepts(try data(extra)), "\(action) payload extra")
            for key in payload.keys {
                var missing = valid; var less = payload; less.removeValue(forKey: key); missing["payload"] = less
                XCTAssertFalse(accepts(try data(missing)), "\(action) payload missing \(key)")
                var wrong = valid; var retyped = payload; retyped[key] = payload[key] is String ? 7 as Any : "1" as Any; wrong["payload"] = retyped
                XCTAssertFalse(accepts(try data(wrong)), "\(action) payload \(key) wrong type")
            }
        }
        let cases: [(PlayPlayerCommand.Action, [String: Any])] = [
            (.choice, ["choiceId": ""]), (.choice, ["choiceId": String(repeating: "c", count: 65)]), (.choice, ["choiceId": "a\nb"]),
            (.hint, ["level": 0]), (.hint, ["level": 3]), (.hint, ["level": true]), (.hint, ["level": 1.5]),
            (.submit, ["taskCode": "", "evidenceUrls": ["text:a"]]),
            (.submit, ["taskCode": String(repeating: "t", count: 65), "evidenceUrls": ["text:a"]])
        ]
        for (action, payload) in cases {
            var body = try object(action); body["payload"] = payload
            XCTAssertFalse(accepts(try data(body)), "\(action) \(payload)")
        }
    }

    func testSubmitEvidenceIsAnAnswerOrAnApprovedUploadAddress() throws {
        func submit(_ evidence: [Any]) throws -> Bool {
            var body = try object(.submit); body["payload"] = ["taskCode": "task-a", "evidenceUrls": evidence]
            return accepts(try data(body))
        }
        XCTAssertTrue(try submit(["text:ok"])); XCTAssertTrue(try submit(["scan:ok"]))
        XCTAssertTrue(try submit(["https://media.example.com/play/a.jpg"]))
        let refused: [[Any]] = [
            [], [7], [NSNull()], Array(repeating: "text:a", count: 7), ["text:"], ["text:not encoded"], ["other:a"],
            ["https://other.example.org/a.jpg"], ["https://media.example.com.other.example.org/a.jpg"], ["http://media.example.com/a.jpg"],
            ["https://user@media.example.com/a.jpg"], ["https://media.example.com:8443/a.jpg"], ["https://media.example.com/"],
            ["https://media.example.com/a.jpg#b"], ["file:///a.jpg"], ["text:ok", "https://other.example.org/a.jpg"]
        ]
        for evidence in refused { XCTAssertFalse(try submit(evidence), "\(evidence)") }
        XCTAssertFalse(PlayPlayerCommandBody.accepts(try data(["action": "PLAYER_SUBMIT", "activityId": 41, "expectedRevision": 3, "nodeId": 7,
            "payload": ["taskCode": "task-a", "evidenceUrls": ["https://media.example.com/a.jpg"]], "requestId": "player-gate-1"]), evidenceOrigins: []))
    }

    func testDuplicateKeysOtherFormsAndOversizeAreRefused() throws {
        for action in PlayPlayerCommand.Action.allCases {
            let text = String(decoding: try Self.body(Self.sample(action)), as: UTF8.self)
            XCTAssertTrue(accepts(Data(text.utf8)), action.rawValue)
            let repeated = text.replacingOccurrences(of: #""activityId":41"#, with: #""activityId":41,"activityId":41"#)
            XCTAssertNotEqual(repeated, text)
            XCTAssertFalse(accepts(Data(repeated.utf8)), "\(action) duplicate key")
            let escaped = text.replacingOccurrences(of: #""activityId":41"#, with: #""activityI\u0064":41"#)
            XCTAssertNotEqual(escaped, text)
            XCTAssertFalse(accepts(Data(escaped.utf8)), "\(action) escaped key")
            let decimal = text.replacingOccurrences(of: #""activityId":41"#, with: #""activityId":41.0"#)
            XCTAssertFalse(accepts(Data(decimal.utf8)), "\(action) other number form")
            XCTAssertFalse(accepts(Data((text + String(repeating: " ", count: PlayPlayerCommandBody.maxBytes)).utf8)), "\(action) oversized")
            var big = try object(action); big["padding"] = String(repeating: "a", count: PlayPlayerCommandBody.maxBytes)
            XCTAssertFalse(accepts(try data(big)), "\(action) oversized key")
        }
        for text in ["", "[]", "null", "not json"] { XCTAssertFalse(accepts(Data(text.utf8)), text) }
    }

    func testPlayerTeamAndDirectorBodiesDoNotCross() throws {
        for action in PlayPlayerCommand.Action.allCases {
            let body = try Self.body(Self.sample(action))
            XCTAssertFalse(PlayTeamItemCommandBody.accepts(body), action.rawValue)
            XCTAssertFalse(PlayDirectorCommandBody.accepts(body), action.rawValue)
        }
        for action in PlayDirectorAction.allCases {
            XCTAssertFalse(accepts(try PlayDirectorCommandBodyTests.body(PlayDirectorCommandBodyTests.sample(action))), action.rawValue)
        }
        let item = #"{"action":"ITEM_USE","activityId":41,"expectedRevision":3,"nodeId":null,"payload":{"contentId":"tea"},"requestId":"pg-theme-abc12345"}"#
        XCTAssertFalse(accepts(Data(item.utf8)))
    }
}

@MainActor final class PlayTeamBackpackStateTests: XCTestCase {
    func testReadyAndUnknownReceipt() async throws {
        let raw = PlayWireValue.object([
            "scope": .string("TEAM"), "activityId": .int(41), "revision": .int(3),
            "availableActions": .array([.string("ITEM_USE")]),
            "contents": .array([.object(["kind": .string("ITEM"), "id": .string("tea"), "name": .string("Tea"), "stat": .string("hp"), "quantity": .int(1)])])
        ])
        let snapshot = try PlayTeamBackpackCommandSnapshot(raw: raw, activityID: 41)
        let model = PlayTeamBackpackCoordinator(activityID: 41, reader: FixedTeamBackpack(snapshot), client: nil, token: { nil })
        await model.reload()
        XCTAssertEqual(model.phase, .ready)
        XCTAssertEqual(model.items.map(\.id), ["tea"])
        model.present(.unknown(requestID: "pg-theme-unknown"))
        XCTAssertEqual(model.receipt.kind, .unknown)
        XCTAssertFalse(model.receipt.succeeded)
        XCTAssertEqual(model.receipt.receiptID, PlayTeamCommandInterpretation.dash)
        XCTAssertEqual(model.receipt.outcome, PlayTeamCommandInterpretation.dash)
    }

    func testEmptyAndPersonalScope() async throws {
        let empty = PlayWireValue.object(["scope": .string("TEAM"), "activityId": .int(41), "revision": .int(0), "contents": .array([])])
        let model = PlayTeamBackpackCoordinator(activityID: 41, reader: FixedTeamBackpack(try PlayTeamBackpackCommandSnapshot(raw: empty, activityID: 41)), client: nil, token: { nil })
        await model.reload()
        XCTAssertEqual(model.phase, .empty)
        let personal = PlayWireValue.object(["scope": .string("PERSONAL"), "activityId": .int(41), "revision": .int(1)])
        XCTAssertThrowsError(try PlayTeamBackpackCommandSnapshot(raw: personal, activityID: 41))
    }
}

private final class CommandWire: HTTPTransport {
    var paths: [String] = []
    var body = #"{"code":200,"data":{}}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        paths.append(request.url?.path.split(separator: "/").drop(while: { $0 != "api" }).joined(separator: "/") ?? "")
        return (Data(body.utf8), 200)
    }
}

@MainActor private final class FixedTeamBackpack: PlayTeamBackpackReading {
    let snapshot: PlayTeamBackpackCommandSnapshot
    init(_ snapshot: PlayTeamBackpackCommandSnapshot) { self.snapshot = snapshot }
    func projection(activityID: Int) async throws -> PlayTeamBackpackCommandSnapshot { snapshot }
}
