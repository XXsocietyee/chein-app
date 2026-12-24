import SwiftUI
import Testing
@testable import L11Checkout

@MainActor @Test func checkoutStartsWithoutDemoOrOrderAuthority() {
    var environment = EnvironmentValues()
    #expect(!environment.l11CheckoutPreviewEnabled)
    #expect(environment.l11Orders == nil)
    environment.l11Orders = { AnyView(EmptyView()) }
    #expect(!environment.l11CheckoutPreviewEnabled)
}

/// PR #1104: `L11UnavailableCheckout` is gone. A routed `checkout-success` with no live route never claims a payment;
/// it opens the activity list.
@MainActor @Test func unverifiedReceiptDoesNotClaimPaymentSucceeded() {
    #expect(L11CheckoutRoot.fallbackPage == "activity-list")
}
