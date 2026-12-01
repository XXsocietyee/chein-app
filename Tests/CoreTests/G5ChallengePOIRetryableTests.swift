import Foundation
import XCTest
#if canImport(QuestifyCore)
@testable import QuestifyCore

/// G5-journey S8 (MP fix/1130-ui-b 8a9e0242 poi-challenge `retryable`).
final class G5ChallengePOIRetryableTests: XCTestCase {
    func testOnlyNetworkAndOtherBusinessFailuresAreRetryable() {
        XCTAssertTrue(ChallengePOIRules.loadRetryable(URLError(.notConnectedToInternet)))
        XCTAssertTrue(ChallengePOIRules.loadRetryable(APIError.httpStatus(500)))
        XCTAssertTrue(ChallengePOIRules.loadRetryable(APIError.businessCode(500)))
        XCTAssertFalse(ChallengePOIRules.loadRetryable(APIError.unauthorized))
        for code in [401, 403, 404] {
            XCTAssertFalse(ChallengePOIRules.loadRetryable(APIError.httpStatus(code)))
            XCTAssertFalse(ChallengePOIRules.loadRetryable(APIError.businessCode(code)))
        }
    }

    @MainActor
    func testFlagFollowsTheLastLoad() {
        let model = ChallengePOICoordinator(nodeId: 55)
        model.applyLoadError("这个地点的挑战暂未开放", retryable: false)
        XCTAssertEqual(model.state, .error)
        XCTAssertFalse(model.retryable)
        model.applyLoadedNode(ChallengePOINode(id: 55, name: "Clock Tower", photoRequired: true))
        XCTAssertTrue(model.retryable)
        model.applyLoadError("")
        XCTAssertTrue(model.retryable, "the default load error (network) is retryable")
    }
}
#endif
