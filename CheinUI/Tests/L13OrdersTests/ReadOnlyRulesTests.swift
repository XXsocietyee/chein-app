import CheinDesign
import Testing
@testable import L13Orders

@Test func ticketWalletMenuOnlyReads() {
    #expect(L13ReadOnlyRules.ticketMenu == [.viewOrder, .contactSupport])
    #expect(L13ReadOnlyRules.TicketMenuItem.allCases.allSatisfy { $0.mutates == false })
}

@Test func validityValueDropsTheRepeatedLabel() {
    let value = L13ReadOnlyRules.validityValue(CheinCopy(zh: "有效期至 12月31日", en: "Valid until Dec 31"))
    #expect(value.zh == "12月31日")
    #expect(value.en == "Dec 31")
    let other = CheinCopy(zh: "12月1日 – 12月31日", en: "Dec 1 – Dec 31")
    #expect(L13ReadOnlyRules.validityValue(other) == other)
    let bare = CheinCopy(zh: "有效期至", en: "Valid until")
    #expect(L13ReadOnlyRules.validityValue(bare) == bare)
}

@Test func alreadyCheckedInUsesThePrototypeWords() {
    #expect(L13ReadOnlyRules.alreadyCheckedIn.zh == "已签到")
    #expect(L13ReadOnlyRules.alreadyCheckedIn.en == "Checked in")
}
