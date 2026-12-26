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

// MARK: - all-in 7 (feed): both lanes on the one cursor, and the four faults of #1430

private func laneRow(_ id: Int, at time: String, club: Int? = nil, repost: Int? = nil) -> L01FeedRow {
    let post = L01LivePost(id: String(id), author: "城瘾玩家", topic: nil, createTime: time, body: "", likes: nil,
                           comments: nil, reposts: nil, verified: false, photoURLs: [], avatarURL: nil)
    return L01FeedRow(post: post, clubID: club, repostID: repost)
}

private func entry(_ id: Int, at time: String, club: Int? = nil, shown: Bool = true) -> L01FeedLaneEntry {
    L01FeedLaneEntry(row: shown ? laneRow(id, at: time, club: club) : nil, paging: id, time: time)
}

@Suite struct FeedLanesTests {
    /// The lanes leave newest first; a page ends where a lane with more runs out, and the cursor keeps both places.
    @Test func aPageEndsWhereALaneWithMoreRunsOut() {
        let community = L01FeedLanePage(entries: [entry(10, at: "2026-12-20 10:00:00"), entry(8, at: "2026-12-18 10:00:00")], hasMore: true)
        let club = L01FeedLanePage(entries: [entry(9, at: "2026-12-19 10:00:00", club: 3), entry(7, at: "2026-12-17 10:00:00", club: 3)], hasMore: true)
        let page = L01FeedLanes.merge(community: community, club: club, after: nil)
        #expect(page.feedRows.map(\.id) == ["10", "club-9", "8"])
        #expect(page.next == L01PostsCursor(id: 8, club: 9, communityEnded: false, clubEnded: false))
    }

    /// Fault 3 of #1430: the lanes were sorted by the text of the time. A time as a number or with a zone sorts by the
    /// real time, an unreadable time goes last.
    @Test func lanesSortByTheRealTime() {
        // 1797840000000 ms is 2026-12-21: newer than the club row, although its text sorts lower.
        let community = L01FeedLanePage(entries: [entry(5, at: "1797840000000"), entry(4, at: "")], hasMore: false)
        let club = L01FeedLanePage(entries: [entry(6, at: "2026-12-19 10:00:00", club: 2)], hasMore: false)
        let page = L01FeedLanes.merge(community: community, club: club, after: nil)
        #expect(page.feedRows.map(\.id) == ["5", "club-6", "4"])
        #expect(page.next == nil)
        // 10:00 in +08:00 is 02:00Z: older than 03:00Z, although its text sorts higher.
        #expect(L01FeedLanes.newer("2026-12-20T03:00:00Z", than: "2026-12-20T10:00:00+08:00"))
        #expect(L01FeedLanes.newer("2026-12-20 10:00:00", than: "not a time"))
        #expect(!L01FeedLanes.newer("not a time", than: "2026-12-20 10:00:00"))
    }

    /// A guest reads the community lane alone; a lane that ended is not read again and the cursor says so.
    @Test func oneLaneAndAnEndedLane() {
        let community = L01FeedLanePage(entries: [entry(3, at: "2026-12-20 10:00:00")], hasMore: true)
        let first = L01FeedLanes.merge(community: community, club: nil, after: nil)
        #expect(first.feedRows.map(\.id) == ["3"])
        #expect(first.next == L01PostsCursor(id: 3))
        // The club lane ended on the page before: its place stays, it is not read.
        let before = L01PostsCursor(id: 3, club: 11, communityEnded: false, clubEnded: true)
        let last = L01FeedLanes.merge(community: L01FeedLanePage(entries: [entry(2, at: "2026-12-19 10:00:00")], hasMore: false),
                                      club: nil, after: before)
        #expect(last.feedRows.map(\.id) == ["2"])
        #expect(last.next == nil)
    }

    /// Fault 4 of #1430: a page without new rows is followed by the next one. Rows the feed leaves out still move the
    /// cursor, and an answer of rows already shown moves it too; only a cursor that does not move ends the feed.
    @Test func aPageWithoutNewRowsMovesOn() {
        let hidden = L01FeedLanePage(entries: [entry(9, at: "2026-12-20 10:00:00", shown: false)], hasMore: true)
        let page = L01FeedLanes.merge(community: hidden, club: nil, after: L01PostsCursor(id: 10))
        #expect(page.feedRows.isEmpty)
        #expect(page.next == L01PostsCursor(id: 9))
        let from = L01PostsCursor(id: 10)
        let again = L01LivePostsPage(feedRows: [laneRow(10, at: "2026-12-21 10:00:00")], next: L01PostsCursor(id: 9))
        let step = L01FeedPages.older(.loaded(again), from: from, current: from, shown: [laneRow(10, at: "2026-12-21 10:00:00")], cancelled: false)
        #expect(step?.added.isEmpty == true)
        #expect(step?.next == L01PostsCursor(id: 9))
        #expect(step?.failed == false)
        let stuck = L01FeedPages.older(.loaded(L01LivePostsPage(feedRows: [], next: from)), from: from, current: from, shown: [], cancelled: false)
        #expect(stuck?.next == nil)
    }

    /// Fault 1 of #1430: a pull that fails while a next page is on its way changes nothing, so that page is still taken
    /// and the end row goes on reading.
    @Test func aFailedPullLeavesTheNextPageReading() {
        let shown = [laneRow(10, at: "2026-12-21 10:00:00")]
        let from = L01PostsCursor(id: 10)
        #expect(PostFeedPage.keepsShown(.loaded(shown.map(\.post)), after: .failed(message: "")))
        let answer = L01LivePostsPage(feedRows: [laneRow(9, at: "2026-12-20 10:00:00")], next: L01PostsCursor(id: 9))
        let step = L01FeedPages.older(.loaded(answer), from: from, current: from, shown: shown, cancelled: false)
        #expect(step?.added.map(\.id) == ["9"])
        #expect(step?.next == L01PostsCursor(id: 9))
    }

    /// Fault 2 of #1430: a read cancelled because the end row scrolled away says nothing (no 加载失败) and leaves the
    /// cursor, so the row reads again when it is back. A failure that was not a cancel offers 重试 and keeps the cursor.
    @Test func aCancelledNextPageSaysNothing() {
        let from = L01PostsCursor(id: 10)
        #expect(L01FeedPages.older(.failed(message: ""), from: from, current: from, shown: [], cancelled: true) == nil)
        let failed = L01FeedPages.older(.failed(message: ""), from: from, current: from, shown: [], cancelled: false)
        #expect(failed?.failed == true)
        #expect(failed?.next == from)
        // An answer after a newer first page moved the feed is dropped.
        #expect(L01FeedPages.older(.empty, from: from, current: L01PostsCursor(id: 30), shown: [], cancelled: false) == nil)
    }

    /// ui-1's rule with both lanes: back from a page the rows below stay; a club row and a community post with one
    /// number are two rows.
    @Test func olderRowsOfBothLanesStayUnderANewFirstPage() {
        let shown = [laneRow(9, at: "2026-12-20 10:00:00"), laneRow(9, at: "2026-12-20 09:00:00", club: 2), laneRow(8, at: "2026-12-19 10:00:00")]
        let fresh = L01LivePostsPage(feedRows: [laneRow(10, at: "2026-12-21 10:00:00"), laneRow(9, at: "2026-12-20 10:00:00")], next: L01PostsCursor(id: 9))
        let below = L01FeedPages.below(fresh, shownRows: shown, next: L01PostsCursor(id: 8))
        #expect(below.older.map(\.id) == ["club-9", "8"])
        #expect(below.next == L01PostsCursor(id: 8))
    }
}

