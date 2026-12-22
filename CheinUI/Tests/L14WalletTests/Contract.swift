import Testing
import CheinDesign
@testable import L14Wallet

enum L14WalletContract {
    static let ids = [
        "invoice-list",
        "invoice-apply",
        "invoice-detail",
        "invoice-titles",
        "invoice-title-edit",
        "points-history",
        "withdraw-history",
        "withdraw-apply"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L14Wallet.pages.map(\.id) == L14WalletContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L14Wallet.pages.count == L14WalletContract.ids.count)
    for page in L14Wallet.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

/// Wallet support sheet: the phone row shows the operator's published line, short copy only.
@Test func supportPhoneRowShowsThePublishedLine() {
    #expect(L14Copy.phoneSupport.zh == "电话客服")
    #expect(L14Copy.phoneNumber.zh == CheinSupportLine.display)
    #expect(L14Copy.phoneNumber.en == CheinSupportLine.display)
    #expect(L14Copy.callUnavailable.zh.contains("复制"))
    #expect(!L14Copy.callUnavailable.en.isEmpty)
}
