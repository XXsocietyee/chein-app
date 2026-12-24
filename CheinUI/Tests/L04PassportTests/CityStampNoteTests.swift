import Testing
@testable import L04Passport

/// Native behaviour 6: the 城市签 note is one line; a typed return closes the keyboard and leaves no line break.
@Test func cityStampNoteStaysOneLine() {
    #expect(L04NoteLine.oneLine("老城的风") == nil)
    #expect(L04NoteLine.oneLine("老城的风\n") == "老城的风")
    #expect(L04NoteLine.oneLine("老城\n的风") == "老城的风")
    #expect(L04NoteLine.oneLine("\n") == "")
}
