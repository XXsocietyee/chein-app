import XCTest
import SwiftUI
@testable import Questify

/// QA-218 OWNER RULE: iOS v1 sells no passes. Both pass pages show 通行证暂未开放 and never read plans or prices.
@MainActor final class QA218PassesNotSoldTests: XCTestCase {
    func testPassesAreNeverSoldOnIOS() {
        XCTAssertFalse(MPCommerceGate.passesSoldOnIOS)
        XCTAssertFalse(MPCommerceGate.purchasesEnabled)
        let membership = QA218MembershipBinding()
        let membershipBody = String(describing: PassMembershipHost(binding: membership).body)
        XCTAssertTrue(membershipBody.contains("falseContent") && membershipBody.contains("PassesNotOpenView"), membershipBody)
        let market = QA218MarketBinding()
        let marketBody = String(describing: PassMarketHost(binding: market).body)
        XCTAssertTrue(marketBody.contains("falseContent") && marketBody.contains("PassesNotOpenView"), marketBody)
        // Nothing asked the server for plans or products.
        XCTAssertEqual(membership.loads, 0)
        XCTAssertEqual(market.loads, 0)
    }
}

@MainActor @Observable private final class QA218MembershipBinding: PassMembershipBinding {
    /// What TEST answers today would not matter: the host never renders it.
    var phase: PassMembershipPhase = .loading
    var loads = 0
    func load() { loads += 1 }
    func selectPlan(_ code: String) { XCTFail("No plan can be selected on iOS") }
}

@MainActor @Observable private final class QA218MarketBinding: PassMarketBinding {
    var state = PassMarketState()
    var loads = 0
    func load(quiet: Bool) { loads += 1 }
}
