import Foundation
import XCTest
@testable import QuestifyCore

/// K60-B contract row (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 27): `api/asset/withdraw` has no
/// native sender. Core only lists it as a fail-closed high-risk money write; this pins that it is never
/// queued or replayed offline and that the regional audit matches the exact route. No request is built.
@MainActor final class K60AssetWithdrawContractTests: XCTestCase {
    func testAssetWithdrawIsAFailClosedMoneyRouteWithNoOfflineReplay() {
        XCTAssertEqual(RegionalHighRiskWriteRoute.assetWithdraw.rawValue, "/api/asset/withdraw")
        XCTAssertEqual(RegionalHighRiskWriteRoute.match("/api/asset/withdraw"), .assetWithdraw)
        XCTAssertTrue(RegionalHighRiskWriteRoute.canonicalPaths.contains("/api/asset/withdraw"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("/api/asset/withdraw"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("api/asset/withdraw"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.moneyOrCashSensitiveMarkers.contains("/api/asset/withdraw"))
    }
}
