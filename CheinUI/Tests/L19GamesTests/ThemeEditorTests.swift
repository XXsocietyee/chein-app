import Testing
@testable import L19Games

// 圣诞配色只给「星尘」外观: the note shows only while the look is 星尘.
@Test func xmasNoteShowsOnlyForStardust() {
    #expect(L19EditorRules.showsXmasNote(family: "stardust"))
    #expect(!L19EditorRules.showsXmasNote(family: "paper"))
    #expect(!L19EditorRules.showsXmasNote(family: "survival"))
    #expect(!L19EditorRules.showsXmasNote(family: "cyber"))
}

@Test func xmasNoteMatchesTheSwatches() {
    for family in ["stardust", "paper", "survival", "cyber"] {
        let hasXmas = L19LookTable.palettes(for: family).contains { $0.0 == "xmas" }
        #expect(L19EditorRules.showsXmasNote(family: family) == hasXmas)
    }
}
