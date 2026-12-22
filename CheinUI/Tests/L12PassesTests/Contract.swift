import Testing
import CheinDesign
@testable import L12Passes

enum L12PassesContract {
    static let ids = [
        "market",
        "market-pass",
        "market-pass-order",
        "market-membership",
        "market-library",
        "market-gift",
        "pass-reveal",
        "participation-list",
        "participation-detail"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L12Passes.pages.map(\.id) == L12PassesContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L12Passes.pages.count == L12PassesContract.ids.count)
    for page in L12Passes.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

/// Participation support sheet: the phone row shows and copies the operator's published line.
@Test func supportPhoneRowShowsThePublishedLine() {
    #expect(L12Copy.supportPhone.zh == "客服电话")
    #expect(L12Copy.supportNumber.zh == CheinSupportLine.display)
    #expect(L12Copy.supportNumber.en == CheinSupportLine.display)
    #expect(L12Data.supportDial == CheinSupportLine.digits)
    #expect(!L12Copy.callUnavailable.en.isEmpty)
}
