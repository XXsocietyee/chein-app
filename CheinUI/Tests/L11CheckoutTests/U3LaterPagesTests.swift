import Testing
@testable import L11Checkout

// U3 (12-22): checkout-success never draws a code picture that cannot be scanned. The order number is not an
// entry code, so only a sample build draws one; otherwise the stub says 入场码在票夹里.

@Test func successStubHasNoCodePictureWithoutSamples() {
    #expect(CheckoutSuccessView.stub(samples: false) == .inWallet)
}

@Test func successStubDrawsTheSampleCodeOnlyWithSamples() {
    #expect(CheckoutSuccessView.stub(samples: true) == .picture)
}
