import XCTest
@testable import SRCore

final class NodeCheckTests: XCTestCase {
    private struct Fixed: RunTransport { var body: String?; func call(_ r: RunRequest) async throws -> Data { guard let body else { throw URLError(.timedOut) }; return Data(body.utf8) } }
    private func reply(_ body: String?) async -> NodeReply { await RemoteRunService(scope: .init(topicId: "7"), transport: Fixed(body: body)).check(node: "9004", seq: 1, payload: .null) }

    func testRequestUsesNodeNotStop() {
        let scope = RunScope(topicId: "7", activityId: "3")
        XCTAssertEqual(RunRequest.check(node: "9004", seq: 1, payload: .object(["pair": .array([.string("b"), .string("3")])]), scope),
                       RunRequest(method: .post, path: "/api/play/check/run/check", form: ["topicId": "7", "activityId": "3", "nodeId": "9004", "seq": "1", "payload": #"{"pair":["b","3"]}"#]))
        XCTAssertEqual(RunRequest.state(node: "9004", scope).form, ["topicId": "7", "activityId": "3", "nodeId": "9004"])
    }

    func testJudgedWhileDiceIsOff() async throws {
        let body = #"{"code":200,"data":{"v":1,"enabled":false,"words":[{"nodeId":"9004","text":"末班船"}],"judges":{"9004":{"nodeId":"9004","kind":"match","seq":2,"result":"wrong","bad":["b","3"],"done":{"pairs":[["a","1"]]},"left":2}}}}"#
        guard case .judged(let one) = await reply(body) else { return XCTFail() }
        XCTAssertEqual(one.judge.seq, 2); XCTAssertEqual(one.judge.result, .wrong); XCTAssertEqual(one.judge.badIds, ["b", "3"]); XCTAssertEqual(one.left, 2); XCTAssertEqual(one.word, "末班船")
        let fresh = await reply(#"{"code":200,"data":{"v":1,"enabled":false}}"#)
        XCTAssertEqual(fresh, .fresh)
    }

    /// 重新来过以后：结果是空的、错的那几项是空的，序号还在。解不出来就会当成断网，题卡住。
    func testClearedAfterStartingOver() async throws {
        guard case .judged(let one) = await reply(#"{"code":200,"data":{"v":1,"enabled":false,"judges":{"9004":{"nodeId":"9004","kind":"match","seq":5,"result":"","bad":[],"done":{"pairs":[]}}}}}"#) else { return XCTFail() }
        XCTAssertEqual(one.judge.result, .cleared); XCTAssertEqual(one.judge.seq, 5); XCTAssertTrue(one.judge.bad.isEmpty)
    }

    /// 掷骰那排要的物件：和做成的事一样长，没配的只有站号。
    func testMadeThings() throws {
        let made = try JSONDecoder().decode([RunMade].self, from: Data(#"[{"stop":2,"thing":"rail","part":"rope"},{"stop":3,"word":"旧车票"},{"stop":4}]"#.utf8))
        XCTAssertEqual(made, [RunMade(stop: 2, thing: "rail", part: "rope"), RunMade(stop: 3, word: "旧车票"), RunMade(stop: 4)])
    }

    /// 只有这三种退回整份交，别的照提示走。
    func testWhenToFallBack() async {
        let want: [(String?, NodeReply)] = [
            (#"{"code":404,"msg":"没有"}"#, .whole), (#"{"timestamp":"x","status":404,"error":"Not Found"}"#, .whole),
            (#"{"code":409,"msg":"x","errorCode":"DR_OFF"}"#, .whole), (#"{"code":400,"msg":"x","errorCode":"DR_BAD_REQUEST"}"#, .whole),
            (#"{"code":409,"msg":"等等","errorCode":"DR_WAIT","data":{"wait":5}}"#, .wait(seconds: 5)), (#"{"code":409,"msg":"没了","errorCode":"DR_ENDED"}"#, .over("没了")),
            (#"{"code":409,"msg":"没到","errorCode":"DR_ORDER"}"#, .refused(code: "DR_ORDER", message: "没到")), (#"{"code":401,"msg":"登录"}"#, .refused(code: "DR_LOGIN", message: "登录")),
            (nil, .offline), ("<html>502</html>", .offline),
        ]
        for (body, expected) in want { let got = await reply(body); XCTAssertEqual(got, expected, body ?? "nil") }
    }
}
