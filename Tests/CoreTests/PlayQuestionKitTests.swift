import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let kits: [String: String] = [
    "qa": #"{"mode":"PICK","title":"最里头那一件是什么？","options":[{"id":"a","label":"伞"},{"id":"b","label":"信"}],"attempts":1,"passed":false,"mistakeCooldownSec":5}"#,
    "hangman": #"{"inputMode":"pool","pool":["等","她","来","去"],"slots":[{"i":0,"kind":"PREFILLED","ch":"等"},{"i":1,"kind":"BLANK"},{"i":2,"kind":"BLANK"}],"attempts":0,"solved":false}"#,
    "sort": #"{"items":[{"id":"a","label":"伞"},{"id":"b","label":"信"},{"id":"c","label":"票"}],"attempts":0}"#,
    "match": #"{"left":[{"id":"a","label":"伞"},{"id":"b","label":"信"}],"right":[{"id":"1","label":"雨"},{"id":"2","label":"人"},{"id":"3","label":"船"}],"attempts":0}"#,
    "classify": #"{"bins":[{"id":"x","label":"带走"},{"id":"y","label":"留下"}],"items":[{"id":"a","label":"伞"},{"id":"b","label":"信"}],"attempts":0}"#,
    "branch": #"{"currentStep":{"id":"s1","title":"伞","body":"雨停了","options":[{"id":"left","label":"还伞"},{"id":"right","label":"留着"}]}}"#
]
private let answers: [String: String] = [
    "qa": #"{"optionId":"b"}"#, "hangman": #"{"slots":{"1":"她","2":"来"}}"#, "sort": #"{"order":["b","a","c"]}"#,
    "match": #"{"pairs":[["a","3"],["b","1"]]}"#, "classify": #"{"placement":{"a":"x","b":"y"}}"#, "branch": #"{"optionId":"left"}"#
]
private func wire(_ text: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)) }

final class PlayQuestionKitTests: XCTestCase {
    private func name(_ text: String) throws -> String? {
        PlayQuestionKit.name(config: try JSONDecoder().decode(PlayJSONValue.self, from: Data(text.utf8)))
    }
    private func on(_ body: String) -> String { #"{"enabled":true,"# + body.dropFirst() }
    private func state(_ playKit: String, extra: String = "") throws -> PlayAdvancedState {
        try PlayAdvancedState(wire(#"{"sessionId":601,"activityId":0,"topicId":71,"nodeId":701,"version":2,"status":"RUNNING","config":{},"playKit":{"# + playKit + "}" + extra + "}"))
    }

    func testEveryKitIsReadFromTheStationConfig() throws {
        for (kit, body) in kits {
            XCTAssertEqual(try name("{\"\(kit)\":\(on(body))}"), kit)
            XCTAssertNil(try name("{\"\(kit)\":\(body)}"), "没开：\(kit)")
        }
        // 整段配置也可能是一串文字。
        let text = String(decoding: try JSONEncoder().encode("{\"sort\":\(on(kits["sort"]!))}"), as: UTF8.self)
        XCTAssertEqual(try name(text), "sort")
        XCTAssertEqual(try name(#"{"qa":{"enabled":true,"mode":"TYPE","letterPool":{"extra":"去"}}}"#), "qa")
    }

    func testWhatThePageCannotDrawIsNotNamed() throws {
        XCTAssertNil(PlayQuestionKit.name(config: nil))
        for body in [#""mode":"SHOT""#, #""mode":"TYPE""#, #""mode":"PICK","multi":true"#, #""mode":"PICK","imageUrl":"https://example.com/a.png""#,
                     #""mode":"PICK","audioUrl":"https://example.com/a.mp3""#, #""mode":"PICK","table":{"rows":[1]}"#] {
            XCTAssertNil(try name("{\"qa\":{\"enabled\":true,\(body)}}"), body)
        }
        let sort = on(kits["sort"]!)
        XCTAssertNil(try name("{\"sort\":\(sort),\"timer\":{\"enabled\":true}}"), "限时")
        XCTAssertNil(try name("{\"sort\":\(sort),\"multiplayer\":{\"enabled\":true}}"), "组队")
        XCTAssertNil(try name("{\"sort\":\(sort),\"somethingNew\":{\"enabled\":true}}"), "不认得的一段")
        XCTAssertNil(try name("{\"sort\":\(sort),\"predict\":{\"enabled\":true}}"), "前面还有竞猜")
        XCTAssertEqual(try name("{\"sort\":\(sort),\"note\":{\"enabled\":true},\"leaderboard\":{\"enabled\":true}}"), "sort")
        XCTAssertNil(try name(#"{"hangman":{"enabled":true}}"#), "键盘输入的猜词")
    }

    func testCurrentGivesTheSegmentUnchangedAndInOrder() throws {
        for (kit, body) in kits {
            let found = try XCTUnwrap(PlayQuestionKit.current(state("\"\(kit)\":\(body)")), kit)
            XCTAssertEqual(found.kit, kit); XCTAssertEqual(found.segment, try wire(body))
        }
        let both = "\"qa\":\(kits["qa"]!),\"sort\":\(kits["sort"]!)"
        XCTAssertEqual(PlayQuestionKit.current(try state(both))?.kit, "qa")
        let done = both.replacingOccurrences(of: "\"attempts\":1", with: "\"attempts\":1,\"finished\":true")
        XCTAssertEqual(PlayQuestionKit.current(try state(done))?.kit, "sort", "前一种做完了轮到下一种")
        let sort = "\"sort\":\(kits["sort"]!)"
        XCTAssertNil(PlayQuestionKit.current(try state(sort, extra: #","deadlineAt":99"#)))
        XCTAssertNil(PlayQuestionKit.current(try state(sort, extra: #","ownerType":2"#)))
        XCTAssertNil(PlayQuestionKit.current(try state(sort, extra: #","challenge":{"nodeId":1}"#)))
        XCTAssertNil(PlayQuestionKit.current(try state(sort + #","predict":{"options":[]}"#)))
    }

    func testStepReplies() {
        func read(_ text: String, _ status: Int = 200) -> PlayQuestionCheck { .read(Data(text.utf8), status: status, nodeID: 9004) }
        func error(_ name: String, _ code: Int, _ more: String = "") -> String { "{\"code\":\(code),\"msg\":\"话\",\"errorCode\":\"\(name)\"\(more)}" }
        XCTAssertEqual(read(#"{"code":200,"data":{"v":1,"enabled":false,"judges":{"9004":{"kind":"match","seq":2,"result":"wrong","bad":["b","3"],"left":2}}}}"#),
                       .judge(.object(["kind": .string("match"), "seq": .int(2), "result": .string("wrong"), "bad": .array([.string("b"), .string("3")]), "left": .int(2)])))
        XCTAssertEqual(read(error("DR_WAIT", 409, #","data":{"wait":4}"#)), .wait(seconds: 4))
        XCTAssertEqual(read(error("DR_WAIT", 409, #","data":{"wait":4}"#), 409), .wait(seconds: 4), "HTTP 状态也写成 409")
        XCTAssertEqual(read(error("DR_ENDED", 409)), .over("话"))
        for (name, code) in [("DR_OFF", 409), ("DR_BAD_REQUEST", 400), ("DR_LOGIN", 401)] { XCTAssertEqual(read(error(name, code)), .unavailable, name) }
        for (name, code) in [("DR_ORDER", 409), ("DR_NOT_YOURS", 404), ("DR_CONFLICT", 409), ("DR_SETTLED", 409)] { XCTAssertEqual(read(error(name, code)), .refused("话"), name) }
        XCTAssertEqual(read("<html>", 404), .unavailable); XCTAssertEqual(read(#"{"code":404,"msg":"没有"}"#), .unavailable)
        XCTAssertEqual(read(#"{"code":429,"msg":"太快"}"#), .wait(seconds: 10))
        XCTAssertEqual(read(#"{"code":500}"#), .unknown); XCTAssertEqual(read("", 502), .unknown)
        XCTAssertEqual(read(#"{"code":200,"data":{"judges":{}}}"#), .unknown)
    }

    func testStateSaysWhetherStepsWork() {
        func read(_ text: String, _ status: Int = 200) -> PlayQuestionCheckState { .read(Data(text.utf8), status: status, nodeID: 9004) }
        XCTAssertEqual(read(#"{"code":200,"data":{"v":1,"enabled":false}}"#), .init(available: true, judge: nil))
        XCTAssertEqual(read(#"{"code":200,"data":{"v":1,"enabled":false,"judges":{"9004":{"seq":1}}}}"#), .init(available: true, judge: .object(["seq": .int(1)])))
        for (text, status) in [("", 404), (#"{"code":404}"#, 200), (#"{"code":409,"errorCode":"DR_OFF"}"#, 200), (#"{"code":200,"data":{"enabled":true}}"#, 200), (#"{"code":200}"#, 200)] {
            XCTAssertEqual(read(text, status), .off, text)
        }
    }

    func testOnlyHintsThatTakeNothing() throws {
        func row(_ layers: String, _ more: String = "") throws -> Int? {
            PlayQuestionHint.freeRow(.project(try wire("{\"enabled\":true,\"layers\":[\(layers)]\(more)}")))?.level
        }
        let free = #"{"level":1,"type":"TEXT","usable":true,"free":true}"#
        XCTAssertEqual(try row(free), 1)
        XCTAssertNil(try row(free, #","remainingFreeUses":2"#), "会用掉免费次数")
        XCTAssertNil(try row(#"{"level":1,"type":"TEXT","usable":true,"costPoints":3}"#), "扣分")
        XCTAssertNil(try row(#"{"level":1,"type":"ANSWER","usable":true,"free":true}"#), "看答案这一站是零分")
        XCTAssertEqual(try row(#"{"level":1,"type":"TEXT","usable":true,"unlocked":true}"#, #","remainingFreeUses":0"#), 1)
    }
}

@available(macOS 14.0, *)
@MainActor final class PlayQuestionSubmitTests: XCTestCase {
    private let start = "/api/play/advanced/start", action = "/api/play/advanced/action", read = "/api/play/advanced/state", receipt = "/api/play/advanced/receipt"
    private let check = "/api/play/check/run/check", checkState = "/api/play/check/run/state"
    private let notExecuted = #"{"code":404,"msg":"没有","data":{"intentNotExecuted":true}}"#

    private func view(_ kit: String, version: Int = 2, segment: String? = nil) -> String {
        "{\"sessionId\":601,\"activityId\":41,\"topicId\":71,\"nodeId\":701,\"version\":\(version),\"status\":\"RUNNING\",\"config\":{},\"playKit\":{\"\(kit)\":\(segment ?? kits[kit]!)}}"
    }
    private func ok(_ data: String) -> PlayRecoveryRecordingTransport.Response { .reply(Data("{\"code\":200,\"data\":\(data)}".utf8), 200) }
    private func raw(_ text: String, _ status: Int = 200) -> PlayRecoveryRecordingTransport.Response { .reply(Data(text.utf8), status) }
    private func model(_ wire: PlayRecoveryRecordingTransport, recovery: (any PlayAdvancedRecovery)? = nil) throws -> PlayAdvancedCoordinator {
        let owner = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic-token")
        return PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701,
            service: .init(configuration: try .init(baseURL: URL(string: "https://example.test")!), transport: wire, enabled: [.reads, .advanced]),
            recovery: recovery, currentSession: { owner })
    }
    private func opened(_ kit: String, recovery: (any PlayAdvancedRecovery)? = nil) async throws -> (PlayAdvancedCoordinator, PlayRecoveryRecordingTransport) {
        let wire = PlayRecoveryRecordingTransport()
        wire.responses[start] = ok(view(kit)); wire.responses[read] = ok(view(kit))
        let player = try model(wire, recovery: recovery)
        let settled = await player.openQuestion()
        XCTAssertNil(settled); XCTAssertEqual(player.phase, "ready")
        return (player, wire)
    }
    private func sent(_ wire: PlayRecoveryRecordingTransport, _ path: String) -> [URLRequest] { wire.requests.filter { $0.url?.path == path } }
    private func fields(_ kit: String) throws -> [String: PlayWireValue] { try XCTUnwrap(try JSONDecoder().decode(PlayWireValue.self, from: Data(answers[kit]!.utf8)).object) }

    func testWholeKeepsActionFieldsAndKeyForEveryKit() async throws {
        for (kit, name) in PlayQuestionKit.actions {
            let (player, wire) = try await opened(kit)
            wire.responses[action] = ok(view(kit, version: 3))
            let payload = try fields(kit)
            let outcome = await player.submitQuestion(kind: kit, action: name, payload: payload, key: "K-\(kit)")
            guard case .settled = outcome else { XCTFail("\(kit) \(outcome)"); continue }
            let body = try JSONDecoder().decode(PlayWireValue.self, from: try XCTUnwrap(sent(wire, action).first?.httpBody))
            XCTAssertEqual(body, .object(["sessionId": .int(601), "version": .int(2), "idempotencyKey": .string("K-\(kit)"), "action": .string(name), "payload": .object(payload)]))
        }
    }

    func testWrongShapeIsNeverSent() async throws {
        let (player, wire) = try await opened("match")
        for pairs in [[["a", "1"]], [["a", "1"], ["b", "1"]], [["a", "1"], ["b", "9"]]] {
            let rows = PlayWireValue.array(pairs.map { .array($0.map(PlayWireValue.string)) })
            let outcome = await player.submitQuestion(kind: "match", action: "SUBMIT_MATCH", payload: ["pairs": rows], key: "K")
            XCTAssertEqual(outcome, .unavailable)
        }
        let other = await player.submitQuestion(kind: "match", action: "SUBMIT_SORT", payload: [:], key: "K")
        XCTAssertEqual(other, .unavailable); XCTAssertTrue(sent(wire, action).isEmpty)
    }

    func testResendReplaysTheSameBytesAndBlocksOthers() async throws {
        let (player, wire) = try await opened("sort", recovery: PlayMemoryAdvancedRecovery())
        wire.responses[action] = .failure(.unknownResult); wire.responses[receipt] = raw(notExecuted)
        let first = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K")
        XCTAssertEqual(first, .unknown)
        let other = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "另一份")
        XCTAssertEqual(other, .unavailable); XCTAssertEqual(sent(wire, action).count, 1)
        wire.responses[action] = ok(view("sort", version: 3))
        let changed: [String: PlayWireValue] = ["order": .array([.string("c"), .string("b"), .string("a")])]
        let again = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: changed, key: "K")
        guard case .settled = again else { return XCTFail("\(again)") }
        XCTAssertEqual(sent(wire, action).count, 2)
        XCTAssertEqual(sent(wire, action)[0].httpBody, sent(wire, action)[1].httpBody)
    }

    func testRefusedAnswerIsReleasedOnlyWithProof() async throws {
        let cases: [(String, PlayQuestionWhole)] = [(notExecuted, .refused("等一下")), (#"{"code":404,"msg":"没有"}"#, .unknown), (#"{"code":500}"#, .unknown)]
        for (proof, expected) in cases {
            let (player, wire) = try await opened("sort", recovery: PlayMemoryAdvancedRecovery())
            wire.responses[action] = raw(#"{"code":400,"msg":"等一下"}"#); wire.responses[receipt] = raw(proof)
            let outcome = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K")
            XCTAssertEqual(outcome, expected, proof)
            XCTAssertEqual(player.pending == nil, expected != .unknown, proof)
            guard expected != .unknown else { continue }
            wire.responses[action] = ok(view("sort", version: 3))
            let next = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K2")
            guard case .settled = next else { return XCTFail("\(next)") }
        }
    }

    func testAnOldKeyIsLookedUpBeforeAnythingIsSent() async throws {
        let (player, wire) = try await opened("sort")
        wire.responses[receipt] = ok("{\"sessionId\":601,\"idempotencyKey\":\"K\",\"view\":\(view("sort", version: 3))}")
        let found = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K", mayBeSent: true)
        guard case .settled(let state) = found else { return XCTFail("\(found)") }
        XCTAssertEqual(state.version, 3)
        wire.responses[receipt] = .failure(.unknownResult)
        let offline = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K", mayBeSent: true)
        XCTAssertEqual(offline, .unknown); XCTAssertTrue(sent(wire, action).isEmpty)
    }

    func testAKilledSubmitSettlesUnderItsOwnKey() async throws {
        let store = PlayMemoryAdvancedRecovery()
        let (player, wire) = try await opened("sort", recovery: store)
        wire.responses[action] = .failure(.unknownResult)
        _ = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K")
        wire.responses[receipt] = ok("{\"sessionId\":601,\"idempotencyKey\":\"K\",\"view\":\(view("sort", version: 3))}")
        let reopened = try model(wire, recovery: store)
        let settled = await reopened.openQuestion()
        XCTAssertEqual(settled, "K"); XCTAssertEqual(sent(wire, action).count, 1)
    }

    func testStepsCarryNodeAndNoStop() async throws {
        let (player, wire) = try await opened("match")
        wire.responses[checkState] = ok(#"{"v":1,"enabled":false}"#)
        wire.responses[check] = ok(#"{"v":1,"enabled":false,"judges":{"701":{"kind":"match","seq":1,"result":"step"}}}"#)
        let state = await player.questionCheckState()
        XCTAssertTrue(state.available)
        let query = try XCTUnwrap(URLComponents(url: try XCTUnwrap(sent(wire, checkState).first?.url), resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: query.map { ($0.name, $0.value) }), ["topicId": "71", "activityId": "41", "nodeId": "701"])
        for _ in 0..<2 {
            let reply = await player.checkQuestion(seq: 0, payload: Data(#"{"pair":["a","1"]}"#.utf8))
            guard case .judge = reply else { return XCTFail("\(reply)") }
        }
        let body = String(decoding: try XCTUnwrap(sent(wire, check).first?.httpBody), as: UTF8.self)
        for part in ["name=\"nodeId\"\r\n\r\n701\r\n", "name=\"seq\"\r\n\r\n0\r\n", "name=\"payload\"\r\n\r\n{\"pair\":[\"a\",\"1\"]}\r\n"] { XCTAssertTrue(body.contains(part), part) }
        XCTAssertFalse(body.contains("name=\"stop\""))
        wire.responses[check] = .failure(.unknownResult)
        let lost = await player.checkQuestion(seq: 1, payload: Data("{}".utf8))
        XCTAssertEqual(lost, .unknown)
    }

    func testWithoutStepsTheWholeAnswerStillWorks() async throws {
        let (player, wire) = try await opened("sort")
        wire.responses[checkState] = raw("", 404)
        let state = await player.questionCheckState()
        XCTAssertEqual(state, .off); XCTAssertTrue(sent(wire, check).isEmpty, "不拿答案去试")
        wire.responses[action] = ok(view("sort", version: 3))
        let outcome = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K")
        guard case .settled = outcome else { return XCTFail("\(outcome)") }
    }

    func testAfterStepsTheLatestVersionIsUsed() async throws {
        let (player, wire) = try await opened("sort")
        wire.responses[read] = ok(view("sort", version: 5)); wire.responses[action] = ok(view("sort", version: 6))
        _ = await player.submitQuestion(kind: "sort", action: "SUBMIT_SORT", payload: try fields("sort"), key: "K", stepped: true)
        let body = try JSONDecoder().decode(PlayWireValue.self, from: try XCTUnwrap(sent(wire, action).first?.httpBody))
        XCTAssertEqual(body["version"], .int(5))
    }
}
