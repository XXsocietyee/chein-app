import Foundation
import XCTest
#if canImport(QuestifyCore)
@testable import QuestifyCore

/// Proves the POI challenge submit state machine never shows success before a server 200.
/// There is no transport here on purpose: the challenge write has no approved path (see
/// PlayWriteAvailability.challengeSubmit), so this only covers local validation and result handling.
final class ChallengePOICoordinatorSubmitTests: XCTestCase {
    @MainActor
    func testPhotoRequiredBlocksPayloadAndAmbiguousFailureNeverShowsSuccess() throws {
        let node = ChallengePOINode(id: 55, name: "Clock Tower", photoRequired: true)
        let coordinator = ChallengePOICoordinator(nodeId: 55)
        coordinator.applyLoadedNode(node)
        XCTAssertEqual(coordinator.state, .photo)

        // Validation: no photo means no payload.
        XCTAssertThrowsError(try coordinator.buildCompletionPayload(userLat: nil, userLon: nil)) { error in
            XCTAssertEqual((error as NSError).code, 2)
        }

        coordinator.confirmPhotoUploaded("  https://example.test/photo.jpg  ")
        let payload = try coordinator.buildCompletionPayload(userLat: nil, userLon: nil)
        XCTAssertEqual(payload["nodeId"], .int(55))
        XCTAssertEqual(payload["photoUrl"], .string("https://example.test/photo.jpg"))
        XCTAssertNil(payload["answer"])

        // L02-002: an unknown complete stays on this step and can be built again. It does not finish.
        coordinator.applyCompletionResult(code: 500, data: .object([:]), message: nil)
        XCTAssertEqual(coordinator.state, .photo)
        XCTAssertTrue(coordinator.unknownSubmission)
        XCTAssertEqual(coordinator.errorMessage, "结果还没确认，请稍后重试")
        let again = try coordinator.buildCompletionPayload(userLat: nil, userLon: nil)
        XCTAssertEqual(again["photoUrl"], .string("https://example.test/photo.jpg"))

        // Only an explicit server 200 reaches .done.
        coordinator.applyLoadedNode(node)
        XCTAssertFalse(coordinator.unknownSubmission)
        XCTAssertNotEqual(coordinator.state, .done)
        coordinator.applyCompletionResult(code: 200, data: .object([:]), message: nil)
        XCTAssertEqual(coordinator.state, .done)
        XCTAssertFalse(coordinator.unknownSubmission)
    }

    @MainActor
    func testPhotoOnlyUnconfirmedLeavesTheSkeletonForARetryableError() {
        let coordinator = ChallengePOICoordinator(nodeId: 7)
        coordinator.applyLoadedNode(ChallengePOINode(id: 7, name: "Tower", photoRequired: true))
        coordinator.confirmPhotoUploaded("https://example.test/photo.jpg")
        XCTAssertEqual(coordinator.state, .photo)
        coordinator.holdForPhotoOnlySubmit()
        XCTAssertEqual(coordinator.state, .loading)
        coordinator.presentPhotoOnlySubmitFailure("网络异常，请重试")
        XCTAssertEqual(coordinator.state, .error)
        XCTAssertEqual(coordinator.errorMessage, "网络异常，请重试")
        XCTAssertTrue(coordinator.retryable)
        XCTAssertFalse(coordinator.unknownSubmission)
        XCTAssertNotEqual(coordinator.state, .loading)
    }
}
#endif
