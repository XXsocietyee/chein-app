#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

@MainActor final class ChallengePOISubmissionTests: XCTestCase {
    private final class FakeWriter: ChallengePOIWriting {
        var requests: [ChallengePOICompleteRequest] = []
        var outcome: ChallengePOIWriteOutcome
        init(outcome: ChallengePOIWriteOutcome) { self.outcome = outcome }
        func complete(_ request: ChallengePOICompleteRequest) async -> ChallengePOIWriteOutcome {
            requests.append(request)
            return outcome
        }
    }

    private func coordinator(answerPicked: Bool = true) -> ChallengePOICoordinator {
        let c = ChallengePOICoordinator(nodeId: 7)
        c.applyLoadedNode(ChallengePOINode(id: 7, name: "Tower", question: "Which?", options: ["A", "B"]))
        if answerPicked { c.selectedOptionIndex = 1 }
        return c
    }

    func testGatedWriterNeverReportsDone() async {
        let c = coordinator()
        let model = ChallengePOISubmitModel(writer: GatedChallengePOIWriter())
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(model.state, .unavailable)
        XCTAssertNotEqual(c.state, .done)
    }

    func testInvalidAttemptSendsNothing() async {
        let c = coordinator(answerPicked: false)
        let writer = FakeWriter(outcome: .success(data: .object(["needRedeem": .bool(false)])))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        if case .invalid = model.state {} else { XCTFail("expected invalid") }
        XCTAssertTrue(writer.requests.isEmpty)
    }

    func testSuccessUsesMiniRequestShapeAndShowsDoneOnlyAfterServerAnswer() async {
        let c = coordinator()
        let writer = FakeWriter(outcome: .success(data: .object(["needRedeem": .bool(false), "alreadyClaimed": .bool(true)])))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: 31.2, userLon: 121.4)
        XCTAssertEqual(writer.requests.count, 1)
        XCTAssertEqual(writer.requests[0].path, "/api/city/nodes/7/complete")
        XCTAssertEqual(writer.requests[0].body["answer"], PlayWireValue.string("B"))
        XCTAssertEqual(writer.requests[0].body["photoUrl"], PlayWireValue.string(""))
        XCTAssertEqual(writer.requests[0].body["code"], PlayWireValue.string(""))
        XCTAssertEqual(writer.requests[0].body["lat"], PlayWireValue.number(31.2))
        XCTAssertEqual(writer.requests[0].body["lng"], PlayWireValue.number(121.4))
        XCTAssertEqual(model.state, .done)
        XCTAssertEqual(c.state, .done)
        XCTAssertTrue(c.alreadyClaimed)
    }

    func testAmbiguousAnswerLocksAgainstBlindResubmit() async {
        let c = coordinator()
        let writer = FakeWriter(outcome: .success(data: .object([:])))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(model.state, .unconfirmed("结果还没确认，请稍后重试"))
        XCTAssertTrue(c.unknownSubmission)
        XCTAssertEqual(c.state, .quiz)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(writer.requests.count, 2, "L02-002: a 200 without needRedeem may be posted again")
        XCTAssertEqual(writer.requests[1].path, "/api/city/nodes/7/complete")
        XCTAssertEqual(writer.requests[1].body["answer"], .string("B"))
        XCTAssertNotEqual(c.state, .done)
        XCTAssertTrue(c.unknownSubmission)
    }

    func testNetworkFailureAllowsAnotherComplete() async {
        let c = coordinator()
        let writer = FakeWriter(outcome: .unconfirmed(message: "网络异常，请重试"))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(model.state, .unconfirmed("网络异常，请重试"))
        XCTAssertEqual(c.state, .quiz)
        XCTAssertTrue(c.unknownSubmission)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(writer.requests.count, 2)
        XCTAssertNotEqual(c.state, .done)
    }

    func testLocationFailureSendsNothing() async {
        let c = ChallengePOICoordinator(nodeId: 7)
        c.applyLoadedNode(ChallengePOINode(
            id: 7, name: "Tower", latitude: 31.2, longitude: 121.4, question: "Which?", options: ["A", "B"]))
        c.selectedOptionIndex = 0
        let writer = FakeWriter(outcome: .success(data: .object(["needRedeem": .bool(true)])))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(model.state, .invalid("需要定位才能确认你到了这里"))
        XCTAssertTrue(writer.requests.isEmpty)
        XCTAssertFalse(c.unknownSubmission)
        XCTAssertEqual(c.state, .quiz)
    }

    func testPrewriteRejectionIsShownAndDoesNotLock() async {
        let c = coordinator()
        let writer = FakeWriter(outcome: .rejected(message: "答案不正确"))
        let model = ChallengePOISubmitModel(writer: writer)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(model.state, .rejected("答案不正确"))
        XCTAssertFalse(c.unknownSubmission)
        XCTAssertNotEqual(c.state, .done)
        await model.submit(coordinator: c, userLat: nil, userLon: nil)
        XCTAssertEqual(writer.requests.count, 2)
        XCTAssertFalse(c.unknownSubmission)

        let rejections = [
            "离据点太远，请到店后再完成", "答案不正确", "请上传拍照打卡照片", "照片地址不合法，请重新上传",
            "照片未上传成功或不属于当前账号，请重新拍摄上传", "照片校验暂不可用，请稍后重试",
            "据点未开放或已下线", "节点未上线", "缺少定位",
        ]
        for message in rejections {
            let onSuccess = ChallengePOIHTTPWriter.classifyHTTPResult(
                statusCode: 200,
                data: Data(#"{"code":500,"msg":"\#(message)"}"#.utf8)
            )
            XCTAssertEqual(onSuccess, .rejected(message: message))
            let abnormal = ChallengePOIHTTPWriter.classifyHTTPResult(
                statusCode: 500,
                data: Data(#"{"code":500,"msg":"\#(message)"}"#.utf8)
            )
            XCTAssertEqual(abnormal, .rejected(message: message))
        }
    }

    func testUnknownCompleteCopyFollowsTheLiveCallbacks() {
        let receipt = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 200,
            data: Data(#"{"code":200,"data":{"needRedeem":false}}"#.utf8)
        )
        if case .success(let data) = receipt {
            XCTAssertEqual(data["needRedeem"].bool, false)
        } else {
            XCTFail("a boolean needRedeem finishes")
        }

        let missingReceipt = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 200,
            data: Data(#"{"code":200,"data":{}}"#.utf8)
        )
        XCTAssertEqual(missingReceipt, .unconfirmed(message: "结果还没确认，请稍后重试"))

        let otherMessage = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 200,
            data: Data(#"{"code":500,"msg":"服务繁忙"}"#.utf8)
        )
        XCTAssertEqual(otherMessage, .unconfirmed(message: "结果还没确认，请稍后重试"))

        let abnormalMessage = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 500,
            data: Data(#"{"code":500,"msg":"服务繁忙"}"#.utf8)
        )
        XCTAssertEqual(abnormalMessage, .unconfirmed(message: "服务繁忙"))

        let abnormalEmpty = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 503,
            data: Data(#"{"code":503,"msg":""}"#.utf8)
        )
        XCTAssertEqual(abnormalEmpty, .unconfirmed(message: "结果还没确认，请稍后重试"))

        let notBoolean = ChallengePOIHTTPWriter.classifyHTTPResult(
            statusCode: 200,
            data: Data(#"{"code":200,"data":{"needRedeem":"yes"}}"#.utf8)
        )
        XCTAssertEqual(notBoolean, .unconfirmed(message: "结果还没确认，请稍后重试"))
    }

    func testNodeDecodesCoverUrlFallback() throws {
        let withCover = try ChallengePOINode.decode(from: .object([
            "id": .integer(7),
            "name": .string("Tower"),
            "coverImg": .string("https://cdn.example/cover.jpg")
        ]), fallbackNodeId: 7)
        XCTAssertEqual(withCover.coverUrl, "https://cdn.example/cover.jpg")
        let noCover = try ChallengePOINode.decode(from: .object(["id": .integer(8), "name": .string("Park")]), fallbackNodeId: 8)
        XCTAssertEqual(noCover.coverUrl, "")
    }
}
#endif
