import Testing
import CheinDesign
@testable import L11Checkout

/// ui-3 standard (12-23, A): the live sign-up button words it as HTML zzz-r2-1219f.js :127 does, from server prices only.
private func ticket(_ price: Double?, closed: Bool = false, left: Int? = nil) -> L11LiveTicket {
    L11LiveTicket(id: "t", name: "n", price: price, left: left, when: nil, closed: closed)
}

@Test func liveSignUpTitleFollowsTheHTML() {
    #expect(L11LiveSignUpTitle.text([ticket(68)]).zh == "报名 · ¥68")
    #expect(L11LiveSignUpTitle.text([ticket(0), ticket(0)]).zh == "免费报名")
    #expect(L11LiveSignUpTitle.text([ticket(68), ticket(98)]).zh == "报名")
    #expect(L11LiveSignUpTitle.text([ticket(nil)]).zh == "报名")
    #expect(L11LiveSignUpTitle.text([ticket(68), ticket(0, closed: true), ticket(98, left: 0)]).zh == "报名 · ¥68")
    #expect(L11LiveSignUpTitle.text([]).zh == "报名")
}

/// The meeting-point sheet (ui-3, #1030) searches the map apps for the place's own text; no text, no map row.
@Test func placeLinkSearchesTheAddressText() {
    let url = CheinMapApp.apple.url(name: " 外滩源 1 号 ", address: " 外滩源 1 号 ")
    #expect(url?.host == "maps.apple.com")
    #expect(url?.query?.contains("q=") == true)
    #expect(L11LiveAddressSheet.usable(address: " 外滩源 1 号 ") == "外滩源 1 号")
    #expect(L11LiveAddressSheet.usable(address: "  ") == nil)
}
