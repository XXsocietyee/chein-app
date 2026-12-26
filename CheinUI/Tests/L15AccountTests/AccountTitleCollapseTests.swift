import CoreGraphics
@testable import L15Account
import Testing

@Test func aTallTitleCollapsesOverItsOwnHeight() {
    #expect(AccountScrollModel.collapseDistance(titleHeight: 0) == 56)
    #expect(AccountScrollModel.collapseDistance(titleHeight: 41) == 56)
    #expect(AccountScrollModel.collapseDistance(titleHeight: 144) == 144)
}
