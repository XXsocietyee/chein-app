import XCTest
import CheinRoute
@testable import Questify

/// QA-086 / QA-087: feed and post-detail likes and comments change only on the server's answer.
@MainActor final class CheinCommunityLiveResultTests: XCTestCase {
    func testOnlyAConfirmedWriteCountsAsDone() {
        XCTAssertEqual(CheinCommunityLive.result(.confirmed), .done)
        XCTAssertEqual(CheinCommunityLive.result(.signedOut), .signedOut)
        for outcome in [SquareInstantActionOutcome.notSent, .rejected] {
            XCTAssertEqual(CheinCommunityLive.result(outcome), .failed(message: nil))
        }
        // community-1226: no answer may have been applied by the server, so it is not confirmed, never failed.
        XCTAssertEqual(CheinCommunityLive.result(.unknown), .unconfirmed)
    }

    /// community-1226: a refusal carries the sentence the coordinator kept; only a refusal does.
    func testARefusalKeepsTheServersSentence() {
        XCTAssertEqual(CheinCommunityLive.result(.rejected, refusal: "该帖文已关闭互动"), .failed(message: "该帖文已关闭互动"))
        XCTAssertEqual(CheinCommunityLive.result(.notSent, refusal: "该帖文已关闭互动"), .failed(message: nil))
        XCTAssertEqual(CheinCommunityLive.result(.unknown, refusal: "该帖文已关闭互动"), .unconfirmed)
    }

    func testBadPostIDsAndEmptyCommentsSendNothing() async {
        let session = AppCompositionRoot(deployment: .unconfigured).makeSession()
        let live = CheinCommunityLive(session: session)
        let like = await live.setLike(postID: 0, liked: true)
        XCTAssertEqual(like, .failed(message: nil))
        let comment = await live.comment(postID: 4021, text: "  \n ")
        XCTAssertEqual(comment, .failed(message: nil))
        let delete = await live.delete(postID: -1)
        XCTAssertEqual(delete, .failed(message: nil))
    }
}

/// U10 lane (12-24): a safety write whose answer was lost after it went out is unconfirmed, never a failure; a refused
/// write stays a failure. Kept in this file because the test target lists its files in the project.
@MainActor final class CheinSafetyLiveResultTests: XCTestCase {
    func testLostAnswerIsUnconfirmed() {
        XCTAssertEqual(CheinSafetyLive.result(URLError(.timedOut)), .unconfirmed)
        XCTAssertEqual(CheinSafetyLive.result(URLError(.networkConnectionLost)), .unconfirmed)
    }

    func testNotSentOrRefusedStaysAFailure() {
        XCTAssertEqual(CheinSafetyLive.result(URLError(.notConnectedToInternet)), .failed(message: nil))
        XCTAssertEqual(CheinSafetyLive.result(URLError(.cannotConnectToHost)), .failed(message: nil))
        XCTAssertEqual(CheinSafetyLive.result(UGCContentSafetyError.serverRejected("已举报过")), .failed(message: "已举报过"))
        XCTAssertEqual(CheinSafetyLive.result(UGCContentSafetyError.invalidResponse), .failed(message: nil))
        XCTAssertEqual(CheinSafetyLive.result(UGCContentSafetyError.signedOut), .signedOut)
    }

    func testAWriteWithoutAReadableAnswerIsNotConfirmed() {
        XCTAssertEqual(CheinSafetyLive.result(UGCContentSafetyError.notConfirmed), .unconfirmed)
    }

    func testAClubReportIsDoneOnlyWithTheServersCode() {
        func answer(_ body: String, _ status: Int) -> CheinSafetyResult {
            CheinSafetyLive.clubReportResult(data: Data(body.utf8), status: status)
        }
        XCTAssertEqual(answer(#"{"code":200,"msg":"举报成功"}"#, 200), .done)
        XCTAssertEqual(answer(#"{"code":500,"msg":"您已举报过该帖子"}"#, 200), .failed(message: "您已举报过该帖子"))
        XCTAssertEqual(answer(#"{"code":401,"msg":"请登录"}"#, 200), .signedOut)
        XCTAssertEqual(answer("", 401), .signedOut)
        XCTAssertEqual(answer(#"{"code":500,"msg":"busy"}"#, 502), .unconfirmed)
        XCTAssertEqual(answer("<html></html>", 200), .unconfirmed)
        XCTAssertEqual(answer(#"{"msg":"ok"}"#, 200), .unconfirmed)
        XCTAssertEqual(answer(#"{"code":404}"#, 404), .failed(message: nil))
    }

    func testOnlyCommunityReportsReadThePolicyVersion() {
        let policy: [CheinReportTarget] = [.post(id: 1), .comment(id: 1), .member(id: 1), .club(id: 1), .activity(id: 1)]
        let plain: [CheinReportTarget] = [.clubPost(clubID: 1, postID: 1), .clubPostComment(id: 1), .topic(id: 1), .review(id: 1)]
        for target in policy { XCTAssertTrue(CheinSafetyLive.usesReportPolicy(target)) }
        for target in plain { XCTAssertFalse(CheinSafetyLive.usesReportPolicy(target)) }
    }
}
