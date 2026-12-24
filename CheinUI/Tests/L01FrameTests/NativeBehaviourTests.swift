import CheinDesign
import CheinRoute
import Testing
@testable import L01Frame

// Native behaviour, column D (batch 28): checks that need no view.

/// Check 4: the pull ring of 俱乐部 and 帖文 has a VoiceOver name in both languages.
@Test func pullRingSpeaksBothLanguages() {
    for copy in [L01ClubsPullCopy.refreshing, L01ClubsPullCopy.pull] {
        #expect(!copy.zh.isEmpty && !copy.en.isEmpty)
        #expect(copy.zh != copy.en)
    }
    #expect(L01ClubsPullCopy.refreshing.zh == "正在刷新")
    #expect(L01ClubsPullCopy.pull.zh == "下拉刷新")
}

/// Check 7: a failed pull to refresh on 帖文 keeps the feed that is shown; a refusal (signed out) replaces it.
@MainActor @Test func failedFeedRefreshKeepsTheShownFeed() {
    let post = L01LivePost(id: "4021", author: "城瘾玩家", topic: nil, createTime: "2026-12-18T22:48:00", body: "今天打卡",
                           likes: 3, comments: 1, reposts: nil, verified: false, photoURLs: [], avatarURL: nil,
                           authorID: 1217, mine: false, liked: false)
    let failed = CheinLoad<[L01LivePost]>.failed(message: "")
    #expect(PostFeedPage.keepsShown(.loaded([post]), after: failed))
    #expect(PostFeedPage.keepsShown(.empty, after: failed))
    #expect(!PostFeedPage.keepsShown(.loaded([post]), after: .failed(message: L01LiveFail.signedOut)))
    #expect(!PostFeedPage.keepsShown(.loaded([post]), after: .loaded([])))
    #expect(!PostFeedPage.keepsShown(.failed(message: ""), after: failed))
    #expect(!PostFeedPage.keepsShown(.loading, after: failed))
}
