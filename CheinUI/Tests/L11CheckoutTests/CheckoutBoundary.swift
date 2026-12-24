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

@MainActor @Test func unverifiedReceiptDoesNotClaimPaymentSucceeded() {
    let screen = L11UnavailableCheckout(pageID: "checkout-success")
    #expect(screen.heading.zh == "订单状态")
    #expect(screen.heading.en == "Order status")
}
