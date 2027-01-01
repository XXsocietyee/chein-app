import SRCore
import XCTest
@testable import SRQuestions

private actor NodeService: NodeCheckService {
    var replies: [NodeReply]
    private(set) var log: [String] = []
    init(_ replies: [NodeReply]) { self.replies = replies }
    func judged(node: String) async -> NodeReply { log.append("state"); return replies.removeFirst() }
    func check(node: String, seq: Int, payload: JSONValue) async -> NodeReply { log.append("check \(seq)"); return replies.removeFirst() }
}
private actor Whole {
    private(set) var asked: [QZSession.Request] = []
    func take(_ r: QZSession.Request) -> QZSubmitResult { asked.append(r); return .verdict(QZVerdict(.right, reply: "好。")) }
}

/// 主机的 `NodeCheckService` 接到 `QZStepDesk`。
final class StepNodeTests: XCTestCase {
    private let question = QZQuestion(id: "9004", title: "谁的", body: .order(["a", "b", "c"].map { QZItem(id: $0, text: $0) }, word: nil))
    private func judged(_ json: String, word: String? = nil) throws -> NodeReply {
        var one = try JSONDecoder().decode(NodeJudge.self, from: Data(json.utf8))
        one.word = word
        return .judged(one)
    }

    func testEveryAnswerKeepsItsMeaning() throws {
        XCTAssertEqual(QZStepReply(.fresh, node: "9004"), .data(.object([:])))
        XCTAssertEqual(QZStepReply(.whole, node: "9004"), .missing)
        XCTAssertEqual(QZStepReply(.wait(seconds: 5), node: "9004"), .refused(code: "DR_WAIT", wait: 5))
        XCTAssertEqual(QZStepReply(.over("用完了"), node: "9004"), .refused(code: "DR_ENDED"))
        XCTAssertEqual(QZStepReply(.refused(code: "DR_ORDER", message: ""), node: "9004"), .refused(code: "DR_ORDER"))
        XCTAssertEqual(QZStepReply(.refused(code: "HTTP_429", message: ""), node: "9004"), .limited())
        XCTAssertEqual(QZStepReply(.offline, node: "9004"), .offline)
        guard case let .data(data) = QZStepReply(try judged(#"{"kind":"order","seq":2,"result":"wrong","bad":["c"],"done":{},"left":1,"peek":{"text":"末班船","at":{"a":0}}}"#, word: "末班船"), node: "9004") else { return XCTFail() }
        let judge = try XCTUnwrap(QZJudge(json: data["judges"]["9004"]))
        XCTAssertEqual(judge.seq, 2); XCTAssertEqual(judge.left, 1); XCTAssertEqual(judge.bad, [.string("c")]); XCTAssertEqual(judge.peek?["text"].text, "末班船")
        XCTAssertEqual(data["words"].list.first?["text"].text, "末班船")
    }

    func testItIsStartedFirstAndEachStepIsSentOnce() async throws {
        let service = NodeService([.fresh, .refused(code: "DR_ORDER", message: ""), try judged(#"{"kind":"order","seq":1,"result":"solved","done":{"order":["a","b","c"]}}"#)])
        let begun = expectation(description: "开题"); begun.expectedFulfillmentCount = 2
        let whole = Whole()
        let desk = QZStepDesk(kit: QZKit(question), nodeId: "9004", wire: QZStepNode(service, begin: { begun.fulfill(); return true }, submit: { await whole.take($0) }))
        _ = await desk.open()
        let result = await desk.submit(.init(id: "1", questionID: "9004", payload: .order(["a", "b", "c"]), seq: 0))
        guard case let .verdict(v) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(v.outcome, .right); XCTAssertEqual(v.seq, 1)
        await fulfillment(of: [begun], timeout: 1)
        let log = await service.log, asked = await whole.asked
        XCTAssertEqual(log, ["state", "check 0", "check 0"]); XCTAssertTrue(asked.isEmpty, "整份由外壳再要一次")
    }

    func testAnOldServerGetsTheWhole() async throws {
        let service = NodeService([.whole]), whole = Whole()
        let desk = QZStepDesk(kit: QZKit(question), nodeId: "9004", wire: QZStepNode(service, begin: { true }, submit: { await whole.take($0) }))
        _ = await desk.open()
        let result = await desk.submit(.init(id: "1", questionID: "9004", payload: .order(["a", "b", "c"]), seq: 0))
        guard case let .verdict(v) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(v.outcome, .right); XCTAssertEqual(v.reply, "好。"); XCTAssertEqual(v.confirmed, .order(["a", "b", "c"]))
        let asked = await whole.asked, isDone = await desk.run.isDone
        XCTAssertEqual(asked.map(\.id), ["1"]); XCTAssertNil(asked.first?.seq); XCTAssertTrue(isDone)
    }

    /// 掷骰的局做到第 5 次急停：服务器按 nodeId 只数到 1，画面照旧数 5、6。
    func testJoiningHalfwayCountsLikeTheServer() async throws {
        let service = NodeService([.offline, try judged(#"{"kind":"order","seq":1,"result":"wrong","bad":["c"],"done":{}}"#), try judged(#"{"kind":"order","seq":2,"result":"wrong","bad":["b"],"done":{}}"#)])
        let desk = QZStepDesk(kit: QZKit(question), nodeId: "9004", wire: QZStepNode(service, begin: { true }, submit: { _ in .offline }))
        let lost = await desk.join(at: 5), joined = await desk.join(at: 5)
        XCTAssertFalse(lost); XCTAssertTrue(joined)
        guard case let .verdict(v) = await desk.submit(.init(id: "1", questionID: "9004", payload: .order(["b", "a", "c"]), seq: 5)) else { return XCTFail() }
        XCTAssertEqual(v.outcome, .wrong); XCTAssertEqual(v.seq, 6)
        let log = await service.log
        XCTAssertEqual(log, ["state", "state", "check 1"])
    }
}
