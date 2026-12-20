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
