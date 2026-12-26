import Testing
@testable import L04Passport

/// Native behaviour 6: the 城市签 note is one line; a typed return closes the keyboard and leaves no line break.
@Test func cityStampNoteStaysOneLine() {
    #expect(L04NoteLine.oneLine("老城的风") == nil)
    #expect(L04NoteLine.oneLine("老城的风\n") == "老城的风")
    #expect(L04NoteLine.oneLine("老城\n的风") == "老城的风")
    #expect(L04NoteLine.oneLine("\n") == "")
}

/// The server counts 30 UTF-16 units, so the page stops there and never cuts an emoji in half.
@Test func cityStampNoteStopsAtTheServerLimit() {
    #expect(L04NoteLine.serverLimit == 30)
    let thirty = String(repeating: "城", count: 30)
    #expect(L04NoteLine.fit(thirty, limit: 30) == thirty)
    #expect(L04NoteLine.fit(thirty + "瘾", limit: 30) == thirty)
    let emoji = String(repeating: "🌧", count: 16)
    #expect(L04NoteLine.fit(emoji, limit: 30) == String(repeating: "🌧", count: 15))
    #expect(L04NoteLine.fit("", limit: 30) == "")
}
