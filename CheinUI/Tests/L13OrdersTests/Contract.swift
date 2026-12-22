import Testing
import CheinDesign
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

/// Support sheets (order page and ticket cover): the phone row shows the operator's published line, short copy only.
@Test func supportPhoneRowShowsThePublishedLine() {
    #expect(L13Copy.phoneSupport.zh == "电话客服")
    #expect(L13Copy.phoneNumber.zh == CheinSupportLine.display)
    #expect(L13Copy.phoneNumber.en == CheinSupportLine.display)
    #expect(L13Copy.callUnavailable.zh.contains("复制"))
    #expect(!L13Copy.callUnavailable.en.isEmpty)
}
