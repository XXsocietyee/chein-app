import CheinDesign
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
