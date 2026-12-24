import XCTest
import CheinRoute
@testable import Questify

/// QA-086 / QA-087: feed and post-detail likes and comments change only on the server's answer.
@MainActor final class CheinCommunityLiveResultTests: XCTestCase {
    func testOnlyAConfirmedWriteCountsAsDone() {
        XCTAssertEqual(CheinCommunityLive.result(.confirmed), .done)
        XCTAssertEqual(CheinCommunityLive.result(.signedOut), .signedOut)
        for outcome in [SquareInstantActionOutcome.notSent, .rejected, .unknown] {
            XCTAssertEqual(CheinCommunityLive.result(outcome), .failed(message: nil))
        }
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
}
