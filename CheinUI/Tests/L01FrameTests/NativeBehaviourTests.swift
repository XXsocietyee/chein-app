import Foundation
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

/// Check 7: a pull to refresh on 首页 keeps a section or count that did not come back, and shows what did.
@Test func homeRefreshKeepsWhatDidNotComeBack() {
    let old = L01LiveHomeCard(id: "1", isActivity: false, title: "老城")
    let new = L01LiveHomeCard(id: "2", isActivity: true, title: "夜行")
    var shown = L01HomeContent.empty
    shown.reco = [old]
    shown.nearby = [old]
    shown.unread = 3
    shown.tickets = 1
    var next = L01HomeContent.empty
    next.reco = [new]
    next.unread = nil
    next.tickets = 2
    let result = L01HomeContent.refreshed(shown, with: next, reco: .loaded([new]), nearby: .failed(message: ""), passFailed: true)
    #expect(result.reco == [new])
    #expect(result.nearby == [old])
    #expect(result.unread == 3)
    #expect(result.tickets == 2)
    #expect(result.pass == shown.pass)
    let emptied = L01HomeContent.refreshed(shown, with: L01HomeContent.empty, reco: .empty, nearby: .empty, passFailed: false)
    #expect(emptied.reco.isEmpty && emptied.nearby.isEmpty)
}

/// Check 7: on 主页 only a profile that came back replaces the shown one; a failed or empty read keeps it.
@Test func profileRefreshReplacesOnlyWithAProfile() {
    #expect(!L01MeReload.replaces(.failed(message: "")))
    #expect(!L01MeReload.replaces(.loading))
    #expect(!L01MeReload.replaces(.empty))
}

/// Source guard, check 7: every root page of the frame whose list or numbers come from the server keeps a pull to
/// refresh (system `.refreshable`, or the approved seal pull `L01ClubsPullScroll` on 俱乐部 and 帖文).
@Test func serverRootPagesKeepPullToRefresh() throws {
    let here = URL(fileURLWithPath: #filePath)
    let sources = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L01Frame")
    let pages: [(file: String, page: String)] = [
        ("L01HomeA1.swift", "struct HomePage"),
        ("L01Roam.swift", "struct RoamPage"),
        ("L01Clubs.swift", "struct ClubsPage"),
        ("L01PostFeed.swift", "struct PostFeedPage"),
        ("L01Template.swift", "struct TemplateRoot"),
        ("L01Me.swift", "struct MeRoot")
    ]
    for (file, page) in pages {
        let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
        let start = try #require(text.range(of: page), "\(page) is not in \(file)")
        let body = text[start.lowerBound...]
        let pulls = body.contains(".refreshable") || body.contains("L01ClubsPullScroll(")
        #expect(pulls, "\(page) has no pull to refresh")
    }
}

/// Check 7: 俱乐部 and 模板 keep the shown page after a failed pull, and take a refusal or a first answer.
@Test func failedPullKeepsTheShownPage() {
    let failed = CheinLoad<Int>.failed(message: "")
    #expect(L01PullKeep.keepsShown(.loaded(1), after: failed))
    #expect(L01PullKeep.keepsShown(CheinLoad<Int>.empty, after: failed))
    #expect(!L01PullKeep.keepsShown(.loaded(1), after: .failed(message: L01LiveFail.signedOut)))
    #expect(!L01PullKeep.keepsShown(.loaded(1), after: .loaded(2)))
    #expect(!L01PullKeep.keepsShown(nil, after: failed))
    #expect(!L01PullKeep.keepsShown(CheinLoad<Int>.loading, after: failed))
}

/// What a failed pull says on the frame's pages: the line of the club, team, project and publishing pages.
@Test func failedPullSaysTryAgain() {
    #expect(L01PullKeep.refreshFailed.zh == "刷新失败，请重试")
    #expect(L01PullKeep.refreshFailed.en == "Couldn't refresh. Try again.")
    #expect(L01HomeRefreshCopy.failed == L01PullKeep.refreshFailed)
}
