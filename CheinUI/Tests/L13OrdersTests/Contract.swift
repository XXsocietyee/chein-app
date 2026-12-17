import Testing
@testable import L13Orders

enum L13OrdersContract {
    static let ids = [
        "order-list",
        "order-detail",
        "refund",
        "ticket-wallet",
        "ticket-detail",
        "coupon-wallet",
        "coupon-detail",
        "published-coupons"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L13Orders.pages.map(\.id) == L13OrdersContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L13Orders.pages.count == L13OrdersContract.ids.count)
    for page in L13Orders.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}
