import XCTest
@testable import QuestifyCore

/// MP wave2 27c8c9bf (merchant/customer/index.js:864-960) export status polling cap and backoff.
final class MerchantExportPollPolicyTests: XCTestCase {
    func testTwentyPollsThenStillRunning() {
        var policy = MerchantExportPollPolicy()
        for _ in 0..<20 { XCTAssertEqual(policy.nextDelay(), 1.5); policy.record(failed: false) }
        XCTAssertNil(policy.nextDelay())
        XCTAssertTrue(policy.showsStillRunning)
    }

    func testFailuresBackOffAndStopAfterSixInARow() {
        var policy = MerchantExportPollPolicy()
        policy.record(failed: true); XCTAssertEqual(policy.nextDelay(), 3)
        policy.record(failed: true); XCTAssertEqual(policy.nextDelay(), 6)
        policy.record(failed: true); policy.record(failed: true); XCTAssertEqual(policy.nextDelay(), 24)
        policy.record(failed: true); XCTAssertEqual(policy.nextDelay(), 30)
        policy.record(failed: true); XCTAssertEqual(policy.nextDelay(), 30)
        policy.record(failed: true); XCTAssertNil(policy.nextDelay())
        XCTAssertFalse(policy.showsStillRunning)
    }

    func testASuccessResetsTheFailureStreak() {
        var policy = MerchantExportPollPolicy()
        policy.record(failed: true); policy.record(failed: false)
        XCTAssertEqual(policy.nextDelay(), 1.5)
    }
}
