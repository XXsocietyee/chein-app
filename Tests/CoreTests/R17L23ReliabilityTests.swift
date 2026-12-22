#if canImport(QuestifyCore)
import XCTest
@testable import QuestifyCore

/// r17 L23 (city review c7 reliability) mirrors of the mini program fixes.
final class R17L23ReliabilityTests: XCTestCase {
    override func tearDown() { W8Text.languageOverride = nil; super.tearDown() }

    /// c7-P2-1: a transport failure is "confirming", never "retry" next to "do not resubmit".
    func testTransportUnknownCopyDoesNotAskForARetry() {
        W8Text.languageOverride = "zh-Hans"
        XCTAssertEqual(ChallengePOIWriteOutcome.transportUnknownMessage, "网络不稳，提交结果确认中，先别重复提交")
        XCTAssertFalse(ChallengePOIWriteOutcome.transportUnknownMessage.contains("请重试"))
    }

    /// c7-P2-3: a reading older than 60 s no longer drives distance or the station highlight.
    func testLocationFreshnessUsesSixtySeconds() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertFalse(PlayLocationFreshness.isStale(measuredAt: now.addingTimeInterval(-60), now: now))
        XCTAssertTrue(PlayLocationFreshness.isStale(measuredAt: now.addingTimeInterval(-61), now: now))
        XCTAssertFalse(PlayLocationFreshness.isStale(measuredAt: nil, now: now))
    }

    /// c7-P2-2: English infrastructure text never reaches the player; Chinese business sentences do.
    func testPlayerSafeMessageIsAnAllowlist() {
        for leak in ["Unable to connect to Redis", "No value present", "Cannot parse null string: null", "Required request body is missing", "ORDER_NOT_FOUND"] {
            XCTAssertNil(PlayerSafeMessage.display(leak), leak)
        }
        XCTAssertNil(PlayerSafeMessage.display("java.lang.IllegalStateException: 失败"))
        XCTAssertEqual(PlayerSafeMessage.display(" 活动已结束 "), "活动已结束")
        XCTAssertEqual(PlayerSafeMessage.display("请先完成本站 D20 检定"), "请先完成本站 D20 检定")
        XCTAssertNil(PlayerSafeMessage.display(nil))
    }
}
#endif