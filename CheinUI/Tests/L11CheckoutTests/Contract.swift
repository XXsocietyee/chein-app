import Testing
@testable import L11Checkout

enum L11CheckoutContract {
    static let ids = [
        "activity-detail",
        "official-detail",
        "checkout",
        "checkout-success",
        "participant-pick",
        "official-inbox",
        "official-mine",
        "official-organizer"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L11Checkout.pages.map(\.id) == L11CheckoutContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L11Checkout.pages.count == L11CheckoutContract.ids.count)
    for page in L11Checkout.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
