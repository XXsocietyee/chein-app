import Testing
@testable import L15Account

// QA-387: 设置 in English at AX-XXXL broke titles inside words (Participa/nts, Marketin/g). At accessibility sizes a
// Latin title breaks only between words, one word shrinks instead, Chinese keeps the system's breaking.

@Test func latinTitlesBreakOnlyBetweenWords() {
    #expect(AccountRowTitle.breaking("Post moderation") == .words(["Post", "moderation"]))
    #expect(AccountRowTitle.breaking("Event  reminders") == .words(["Event", "reminders"]))
    #expect(AccountRowTitle.breaking("Participants") == .word)
    #expect(AccountRowTitle.breaking("Marketing") == .word)
}

@Test func chineseTitlesKeepTheSystemBreaking() {
    #expect(AccountRowTitle.breaking("参与人信息") == .system)
    #expect(AccountRowTitle.breaking("AI 对话记录") == .system)
    #expect(AccountRowTitle.breaking("") == .system)
}
