import CheinDesign
import SwiftUI
import Testing
@testable import L01Frame

@Test func chinaPhoneFormIsUnchanged() {
    let china = L01PhoneRegion.mainlandChina
    #expect(china.id == "CN")
    #expect(china.dialCode == "+86")
    #expect(china.name == CheinCopy(zh: "中国大陆", en: "Mainland China"))
    #expect(china.full("13800138000") == "+86 138 0013 8000")
    #expect(china.typing("138 0013") == "138 0013")
    #expect(china.rule.isValid("13800138000"))
    #expect(!china.rule.isValid("4155550132"))
    #expect(china.rule.error(for: "138") == china.invalid)
}

@Test func usPhoneFormValidatesTheGroupedNumber() {
    let us = L01PhoneRegion.unitedStates(typing: { $0 })
    #expect(us.id == "US")
    #expect(us.full("(415) 555-0132") == "+1 (415) 555-0132")
    #expect(us.rule.isValid("(415) 555-0132"))
    for raw in ["(415) 555-013", "(115) 555-0132", "(415) 155-0132", "13800138000", ""] {
        #expect(!us.rule.isValid(raw))
    }
    #expect(us.rule.error(for: "(415) 555")?.en == "Enter a 10-digit US phone number")
}

@MainActor private func form(_ region: L01PhoneRegion?, _ regions: [L01PhoneRegion]) -> L01SignInForm {
    L01SignInForm(
        phone: .constant(""), code: .constant(""), sending: false, signingIn: false, sent: false, authenticated: false,
        error: nil, cooldown: 0, region: region, regions: regions, send: {}, submit: {}, apple: nil, legal: { _ in }
    )
}

@MainActor @Test func aPageThatOpensOnAppleStillOffersTheMainlandNumber() {
    let page = form(nil, [.mainlandChina])
    #expect(page.otherRegion?.id == "CN")
    #expect(page.choices.map(\.id) == ["CN"])
}

@MainActor @Test func theCountrySheetListsEveryChoice() {
    let us = L01PhoneRegion.unitedStates(typing: { $0 })
    #expect(form(us, [us, .mainlandChina]).choices.map(\.id) == ["US", "CN"])
    #expect(form(us, [us, .mainlandChina]).otherRegion == nil)
    // A host that names only the shown country keeps the one-row sheet.
    #expect(form(.mainlandChina, []).choices.map(\.id) == ["CN"])
    #expect(form(nil, []).choices.isEmpty)
    #expect(form(nil, []).otherRegion == nil)
}
