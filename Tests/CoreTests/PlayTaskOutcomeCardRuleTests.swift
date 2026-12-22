import XCTest
@testable import QuestifyCore

/// QA-095: the stop page shows the result card only when there is something to report.
final class PlayTaskOutcomeCardRuleTests: XCTestCase {
    private typealias State = PlayTaskOutcomePresentation.State
    private let quiet: [State] = [.awaitingRead, .loading, .reviewing, .pending, .locked, .unavailable]
    private let reported: [State] = [.submitting, .needsReadback, .unknown, .failed, .completed]

    private func snapshot(_ nodes: String) throws -> PlaySnapshot {
        let raw = "{\"mode\":1,\"playable\":true,\"registered\":true,\"nodes\":[\(nodes)]}"
        let result = try JSONDecoder().decode(PlayNodesResult.self, from: Data(raw.utf8))
        return try PlaySnapshot(scope: .activity(41), result: result)
    }
    private func state(_ snapshot: PlaySnapshot) -> State {
        PlayTaskOutcomePresentation(snapshot: snapshot, nodeID: 1, phase: "ready", isCurrentRead: true, unresolved: false).state
    }
    private func shows(_ state: State, unresolved: Bool = false, issue: Bool = false,
                       recovery: Bool = false, done: Bool = false, hasNode: Bool = true) -> Bool {
        PlayTaskOutcomePresentation.showsCard(state: state, unresolved: unresolved, hasIssue: issue,
                                              hasRecovery: recovery, recordedDone: done, hasNode: hasNode)
    }

    func testOpenReadableUntouchedStopHidesTheResultCard() throws {
        let open = state(try snapshot(#"{"nodeId":1,"done":false}"#))
        XCTAssertEqual(open, .pending)
        XCTAssertFalse(shows(open))
        for value in quiet { XCTAssertFalse(shows(value), "\(value)") }
    }

    func testRunningUnknownFailedAndDoneOutcomesShowTheCard() throws {
        for value in reported { XCTAssertTrue(shows(value), "\(value)") }
        let done = state(try snapshot(#"{"nodeId":1,"done":true}"#))
        XCTAssertEqual(done, .completed)
        XCTAssertTrue(shows(done))
    }

    func testUnresolvedIssueRecoveryOrRecordedDoneNeverHideTheCard() {
        for value in quiet {
            XCTAssertTrue(shows(value, unresolved: true), "\(value)")
            XCTAssertTrue(shows(value, issue: true), "\(value)")
            XCTAssertTrue(shows(value, recovery: true), "\(value)")
            XCTAssertTrue(shows(value, done: true), "\(value)")
        }
    }

    func testUnreadableStopKeepsTheCardInEveryState() {
        // A reload clears the snapshot: the card (正在核对当前进度, 刷新) stays instead of an empty page.
        for value in quiet + reported { XCTAssertTrue(shows(value, hasNode: false), "\(value)") }
    }

    func testNodeUnavailableOnlyAfterAFinishedRead() {
        XCTAssertFalse(PlayTaskOutcomePresentation.showsNodeUnavailable(state: .awaitingRead, hasNode: false))
        XCTAssertFalse(PlayTaskOutcomePresentation.showsNodeUnavailable(state: .loading, hasNode: false))
        XCTAssertTrue(PlayTaskOutcomePresentation.showsNodeUnavailable(state: .unavailable, hasNode: false))
        for value: State in [.failed, .unknown, .needsReadback, .submitting, .reviewing, .pending, .locked, .completed] {
            XCTAssertFalse(PlayTaskOutcomePresentation.showsNodeUnavailable(state: value, hasNode: false), "\(value)")
        }
        for value in quiet + reported {
            XCTAssertFalse(PlayTaskOutcomePresentation.showsNodeUnavailable(state: value, hasNode: true), "\(value)")
        }
    }
}
