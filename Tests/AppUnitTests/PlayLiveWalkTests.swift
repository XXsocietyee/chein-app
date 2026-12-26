import CoreLocation
import XCTest
@testable import Questify

/// 到点提醒: when the live play page may follow the position, and that following ends with the visit. No real location is read.
@MainActor final class PlayLiveWalkTests: XCTestCase {
    private func plan(stops: Int = 1) -> PlayLiveWalkPlan {
        PlayLiveWalkPlan(run: "7#1", stops: (0..<stops).map { .init(id: $0 + 1, name: "S", latitude: 31.2, longitude: 121.4) })
    }

    func testFollowsOnlyInFrontSignedInSwitchedOnWithAnOpenStop() {
        XCTAssertTrue(PlayLiveWalkPlan.follows(active: true, member: "7", plan: plan(), reminds: true))
        XCTAssertFalse(PlayLiveWalkPlan.follows(active: true, member: "7", plan: plan(), reminds: false), "switch off")
        XCTAssertFalse(PlayLiveWalkPlan.follows(active: false, member: "7", plan: plan(), reminds: true), "app not in front")
        XCTAssertFalse(PlayLiveWalkPlan.follows(active: true, member: nil, plan: plan(), reminds: true), "signed out")
        XCTAssertFalse(PlayLiveWalkPlan.follows(active: true, member: "7", plan: plan(stops: 0), reminds: true), "nothing left to reach")
        XCTAssertFalse(PlayLiveWalkPlan.follows(active: true, member: "7", plan: nil, reminds: true))
    }

    /// The page cancels its task when the switch goes off, the page is left or the app goes to the background.
    func testACancelledVisitGivesThePositionBack() async {
        let follower = PlayLiveWalkFollower()
        let (stream, feed) = AsyncStream<CLLocation>.makeStream()
        let opened = expectation(description: "opened"), stopped = expectation(description: "stopped")
        let task = Task { await follower.follow { _ in opened.fulfill(); return (stream, { stopped.fulfill() }) } }
        await fulfillment(of: [opened], timeout: 2)
        task.cancel()
        await fulfillment(of: [stopped], timeout: 2)
        feed.finish()
    }

    /// Another member or a sign-out ends the stream; 撤回 on the privacy page also keeps this visit from starting again.
    func testARevokedVisitDoesNotTakeThePositionAgain() async {
        let follower = PlayLiveWalkFollower()
        var opens = 0, stops = 0
        await follower.follow { revoked in
            opens += 1
            let (stream, feed) = AsyncStream<CLLocation>.makeStream()
            revoked()
            feed.finish()
            return (stream, { stops += 1 })
        }
        await follower.follow { _ in opens += 1; return nil }
        XCTAssertEqual(opens, 1); XCTAssertEqual(stops, 1)
    }

    func testWithoutThePermissionNothingIsHeld() async {
        let follower = PlayLiveWalkFollower()
        var asked = 0
        await follower.follow { _ in asked += 1; return nil }
        XCTAssertEqual(asked, 1)
        XCTAssertNil(PlayLiveWalkPosition(authorized: false).start(isCurrent: { true }, revoked: {}))
    }
}
