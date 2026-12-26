import CheinRoute
import Testing
@testable import L01Frame

/// allin-02 (12-26): 帖文 page by page. A first page that is read again keeps the older pages under it.
@Suite struct FeedPagesTests {
    private func post(_ id: Int) -> L01LivePost {
        L01LivePost(id: String(id), author: "城瘾玩家", topic: nil, createTime: "", body: "", likes: nil, comments: nil,
                    reposts: nil, verified: false, photoURLs: [], avatarURL: nil)
    }

    private func page(_ ids: [Int], next: Int?) -> L01LivePostsPage {
        L01LivePostsPage(rows: ids.map(post), next: next.map { L01PostsCursor(id: $0) })
    }

    @Test func theFirstReadStartsAtItsOwnCursor() {
        let below = L01FeedPages.below(page([9, 8], next: 8), shown: [], next: nil)
        #expect(below.older.isEmpty)
        #expect(below.next == L01PostsCursor(id: 8))
    }

    @Test func olderPagesStayUnderANewFirstPage() {
        // 10 is new, so 8 fell off the first page: it stays, as do 7 and 6, and the feed goes on after 6.
        let below = L01FeedPages.below(page([10, 9], next: 9), shown: [9, 8, 7, 6].map(post), next: L01PostsCursor(id: 6))
        #expect(below.older.map(\.id) == ["8", "7", "6"])
        #expect(below.next == L01PostsCursor(id: 6))
    }

    @Test func aFeedReadToItsEndStaysAtItsEnd() {
        let below = L01FeedPages.below(page([9, 8], next: 8), shown: [9, 8, 7].map(post), next: nil)
        #expect(below.older.map(\.id) == ["7"])
        #expect(below.next == nil)
    }

    @Test func manyNewPostsBeginTheFeedAgain() {
        // No shared row: keeping 9 and 8 would hide the posts between 20 and 9.
        let below = L01FeedPages.below(page([21, 20], next: 20), shown: [9, 8].map(post), next: L01PostsCursor(id: 8))
        #expect(below.older.isEmpty)
        #expect(below.next == L01PostsCursor(id: 20))
    }

    @Test func aPageAnswersAsTheFeedState() {
        if case .loaded(let rows) = L01FeedPages.first(.loaded(page([1], next: nil))) { #expect(rows.map(\.id) == ["1"]) } else { Issue.record("not loaded") }
        if case .failed(let message) = L01FeedPages.first(.failed(message: "x")) { #expect(message == "x") } else { Issue.record("not failed") }
    }
}
