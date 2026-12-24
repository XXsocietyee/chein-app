import Testing
@testable import L06Messages

/// 12-24 dead ends: a live post shares its text, and its link only when a share base is set.
@Test func aLivePostSharesItsTextAndItsLinkOnlyWithABase() {
    let none = L06PostShare.make(id: 42, text: "  老城墙下的早餐摊  ", author: "阿柚", link: { _ in nil })
    #expect(none == L06PostShare(name: "老城墙下的早餐摊", text: "老城墙下的早餐摊", link: nil))
    let linked = L06PostShare.make(id: 42, text: "", author: "阿柚", link: { "https://share.example/" + $0 })
    #expect(linked == L06PostShare(name: "阿柚", text: "", link: "https://share.example/pages/square/detail/index?id=42"))
}

@Test func aPostWithNothingToShareHasNoShare() {
    #expect(L06PostShare.make(id: 42, text: " \n", author: "阿柚", link: { _ in nil }) == nil)
    #expect(L06PostShare.make(id: 0, text: "早餐", author: "阿柚", link: { "https://share.example/" + $0 }) == nil)
}
