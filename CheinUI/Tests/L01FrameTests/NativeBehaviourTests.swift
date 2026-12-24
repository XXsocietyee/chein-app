import CheinDesign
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
