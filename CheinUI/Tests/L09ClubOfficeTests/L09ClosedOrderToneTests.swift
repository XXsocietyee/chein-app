import CheinDesign
import Testing
@testable import L09ClubOffice

/// Refunded and cancelled orders are closed, not errors: never red.
@MainActor @Suite struct L09ClosedOrderToneTests {
    @Test func closedOrdersAreNotRed() {
        for code in ["REFUNDED", "CANCELLED"] {
            #expect(L09CheckinLiveMap.tone(code) == CheinColor.textTertiary)
            #expect(L09CustomersLive.status(code).1 == CheinColor.textTertiary)
        }
    }
}
