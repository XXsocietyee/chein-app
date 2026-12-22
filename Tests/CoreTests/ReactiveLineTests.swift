import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class ReactiveFakeHTTP: HTTPTransport {
    var requests: [URLRequest] = []
    var responses: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        return (Data(responses.removeFirst().utf8), 200)
    }
}

/// L13: the iOS renderer reads the same `reactiveLine` shape as the mini program and keeps old servers working.
@MainActor final class ReactiveLineTests: XCTestCase {
    private func api(_ http: ReactiveFakeHTTP) throws -> JourneyContentService {
        JourneyContentService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: http,
                              readsEnabled: true)
    }

    func testParsesReactivePayloadAndBubbleText() throws {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"text":" 又见面啦。 ","speaker":"老张","channel":"companion","concept":"NAV_PROGRESS","ruleId":"nav_returning","lineId":"nav_returning/a","remembered":true}"#.utf8))
        let line = try XCTUnwrap(ReactiveLine(wire: raw))
        XCTAssertEqual(line.text, "又见面啦。"); XCTAssertEqual(line.speaker, "老张")
        XCTAssertEqual(line.lineID, "nav_returning/a"); XCTAssertNil(line.voice)
        XCTAssertEqual(line.bubbleText, "老张：又见面啦。")
        XCTAssertNil(ReactiveLine(wire: .object(["text": .string("  ")])))
        XCTAssertNil(ReactiveLine(wire: .null))
    }

    func testCompanionKeepsLegacyLineAndPrefersReactive() async throws {
        let http = ReactiveFakeHTTP()
        http.responses = [#"{"code":200,"data":{"slot":"explore_first","line":"慢慢逛"}}"#,
                          #"{"code":200,"data":{"line":"又见面啦。","reactiveLine":{"text":"又见面啦。","speaker":"老张","channel":"companion","concept":"NAV_PROGRESS","ruleId":"r","lineId":"r/a"}}}"#]
        let service = try api(http)
        let legacy = try await service.companionReactiveLine(scope: .topic(3), token: "fixture-token")
        XCTAssertEqual(legacy?.text, "慢慢逛"); XCTAssertNil(legacy?.speaker)
        let text = try await service.companion(scope: .topic(3), token: "fixture-token")
        XCTAssertEqual(text, "老张：又见面啦。")
    }

    func testReactiveLineEndpointIsMultipartAndRejectsJudgementConcepts() async throws {
        let http = ReactiveFakeHTTP()
        http.responses = [#"{"code":200,"data":{"reactiveLine":{"text":"收摊了,明天见。","speaker":"摊主","channel":"finale","concept":"RUN_END","ruleId":"end","lineId":"end/a"}}}"#,
                          #"{"code":200,"data":{"reactiveLine":null}}"#]
        let service = try api(http)
        let line = try await service.reactiveLine(scope: .activity(70), concept: "RUN_END", channel: "finale", token: "fixture-token")
        XCTAssertEqual(line?.speaker, "摊主")
        let request = try XCTUnwrap(http.requests.first)
        XCTAssertEqual(request.httpMethod, "POST"); XCTAssertEqual(request.url?.path, "/api/play/reactive/line")
        let body = String(data: try XCTUnwrap(request.httpBody), encoding: .utf8)!
        XCTAssertTrue(body.contains("name=\"activityId\"")); XCTAssertFalse(body.contains("name=\"topicId\""))
        XCTAssertTrue(body.contains("name=\"concept\"")); XCTAssertFalse(body.contains("name=\"nodeId\""))
        let none = try await service.reactiveLine(scope: .topic(3), concept: "SHARE", channel: "share", token: "fixture-token")
        XCTAssertNil(none)
        for concept in ["KIT_FAIL", "KIT_PASS", "HINT_REQUEST"] {
            do { _ = try await service.reactiveLine(scope: .topic(3), concept: concept, channel: "wrongReply", token: "fixture-token"); XCTFail(concept) }
            catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        }
        XCTAssertEqual(http.requests.count, 2)
    }

    func testAWrongAnswerMayCarryACharactersLine() throws {
        let raw = #"{"code":500,"msg":"答案不正确","errorCode":"ANSWER_WRONG","intentNotExecuted":true,"data":{"answerWrong":true,"reactiveLine":{"text":"再看一眼。","speaker":"老张"}}}"#
        let refusal = try XCTUnwrap(PlayCommandRefusal(envelope: JSONDecoder().decode(PlayWireValue.self, from: Data(raw.utf8))))
        XCTAssertEqual(refusal.reactiveLine?.bubbleText, "老张：再看一眼。")
        let old = try XCTUnwrap(PlayCommandRefusal(envelope: JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"code":500,"msg":"x"}"#.utf8))))
        XCTAssertNil(old.reactiveLine)
    }
}
