import Foundation
import Testing
@testable import L02Discover

// U3 (12-24, batch 28): 我的收藏 reads the next page near the end of each list (L02SavedPaging).

struct L02SavedPagingTests {
    private static func ids(_ range: Range<Int>) -> [String] { range.map { "p\($0)" } }

    private static func full(total: Int? = nil) -> L02SavedPaging {
        L02SavedPaging(size: 20, scope: "a", first: ids(0..<20), total: total)
    }

    @Test func aFullFirstPageAsksForPageTwo() {
        var paging = Self.full()
        #expect(paging.hasMore)
        let read = paging.begin()
        #expect(read?.page == 2)
    }

    @Test func oneReadAtATime() {
        var paging = Self.full()
        #expect(paging.begin() != nil)
        #expect(paging.begin() == nil)
        #expect(paging.reading == 2)
    }

    @Test func aShortFirstPageEnds() {
        var paging = L02SavedPaging(size: 20, scope: "a", first: Self.ids(0..<7))
        #expect(paging.ended)
        #expect(paging.begin() == nil)
        let empty = L02SavedPaging(size: 20, scope: "a", first: [])
        #expect(empty.ended)
    }

    @Test func theServerTotalEnds() {
        let exact = Self.full(total: 20)
        #expect(exact.ended)
        var paging = Self.full(total: 30)
        guard let read = paging.begin() else { Issue.record("no read"); return }
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<30) + Self.ids(30..<40), total: 30) == .added(Self.ids(20..<40)))
        #expect(paging.ended)
    }

    @Test func theServerSaysNoMore() {
        let paging = L02SavedPaging(size: 20, scope: "a", first: Self.ids(0..<20), more: false)
        #expect(paging.ended)
    }

    @Test func aShortNextPageEnds() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<25)) == .added(Self.ids(20..<25)))
        #expect(paging.ended)
        #expect(paging.ids.count == 25)
    }

    @Test func duplicatesAreDroppedByID() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        let rows = Self.ids(18..<38)
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: rows) == .added(Self.ids(20..<38)))
        #expect(Set(paging.ids).count == paging.ids.count)
        #expect(paging.hasMore)
    }

    @Test func aFullPageWithNothingNewEnds() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(0..<20)) == .added([]))
        #expect(paging.ended)
    }

    @Test func aFailedPageKeepsTheRowsAndWaitsForRetry() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        paging.fail(ticket: read.ticket)
        #expect(paging.failed)
        #expect(paging.ids == Self.ids(0..<20))
        #expect(paging.begin() == nil)
        paging.retry()
        #expect(!paging.failed)
        #expect(paging.begin()?.page == 2)
    }

    @Test func aRemovalReadsThePageThatHoldsTheNextRow() {
        // 40 loaded, then one removed: the server's row 40 is now its row 39, on page 2 (rows 20…39).
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        _ = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<40))
        #expect(paging.nextPage == 3)
        paging.removed("p5")
        #expect(paging.ids.count == 39)
        #expect(paging.begin()?.page == 2)
    }

    @Test func noRowIsSkippedAfterARemoval() {
        // The server's list, page by page, with p5 removed after page 2 was read.
        var server = Self.ids(0..<50)
        func page(_ number: Int) -> [String] { Array(server.dropFirst((number - 1) * 20).prefix(20)) }
        var paging = L02SavedPaging(size: 20, scope: "a", first: page(1))
        var read = paging.begin()!
        _ = paging.receive(ticket: read.ticket, scope: "a", rows: page(read.page))
        server.removeAll { $0 == "p5" }
        paging.removed("p5")
        while let next = paging.begin() {
            read = next
            _ = paging.receive(ticket: read.ticket, scope: "a", rows: page(read.page))
        }
        #expect(paging.ids == server)
        #expect(paging.ended)
    }

    @Test func aRemovalWhileReadingMakesThatAnswerStale() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        #expect(paging.removed("p3") == true)
        #expect(paging.reading == nil)
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<40)) == .stale)
        #expect(paging.ids.count == 19)
        #expect(paging.begin()?.page == 1)
    }

    @Test func removingAnUnknownRowChangesNothing() {
        var paging = Self.full()
        #expect(paging.removed("x") == false)
        #expect(paging.ids.count == 20)
    }

    @Test func anotherAccountIsNeverMerged() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        #expect(paging.receive(ticket: read.ticket, scope: "b", rows: ["q1"]) == .accountChanged)
        #expect(!paging.ids.contains("q1"))
    }

    @Test func anOldAnswerIsStale() {
        var old = Self.full()
        guard let first = old.begin() else { Issue.record("no read"); return }
        // A refresh made a new paging; the old read's ticket means nothing to it.
        var fresh = Self.full()
        _ = fresh.begin()
        #expect(fresh.receive(ticket: first.ticket, scope: "a", rows: Self.ids(20..<40)) == .stale)
        #expect(old.receive(ticket: UUID(), scope: "a", rows: []) == .stale)
    }

    @Test func theTotalFollowsARemoval() {
        var paging = L02SavedPaging(size: 20, scope: "a", first: Self.ids(0..<20), total: 21)
        #expect(paging.hasMore)
        paging.removed("p0")
        // The server now has 20 rows, 19 shown: one is still to read, on page 1.
        #expect(paging.hasMore)
        #expect(paging.begin()?.page == 1)
    }

    @Test func bothListsLoadToTheEndWhenThemesOpenDuringAPostRead() {
        // Review point 4: 主题 opens while posts are being read; each list has its own read.
        let postsServer = (0..<45).map { "p\($0)" }
        let themesServer = (0..<27).map { "t\($0)" }
        func page(_ all: [String], _ number: Int) -> [String] { Array(all.dropFirst((number - 1) * 20).prefix(20)) }
        var posts = L02SavedPaging(size: 20, scope: "a", first: page(postsServer, 1))
        var themes = L02SavedPaging(size: 20, scope: "a", first: page(themesServer, 1), total: 27)
        guard let postRead = posts.begin() else { Issue.record("no post read"); return }
        // The posts' answer has not come; the themes still get their read.
        guard let themeRead = themes.begin() else { Issue.record("theme read blocked"); return }
        _ = themes.receive(ticket: themeRead.ticket, scope: "a", rows: page(themesServer, themeRead.page), total: 27)
        _ = posts.receive(ticket: postRead.ticket, scope: "a", rows: page(postsServer, postRead.page))
        while let next = posts.begin() { _ = posts.receive(ticket: next.ticket, scope: "a", rows: page(postsServer, next.page)) }
        while let next = themes.begin() { _ = themes.receive(ticket: next.ticket, scope: "a", rows: page(themesServer, next.page)) }
        #expect(posts.ids == postsServer)
        #expect(themes.ids == themesServer)
        #expect(posts.ended && themes.ended)
    }

    @Test func noEmptyStateBeforeTheListEnds() {
        // ui-3 (12-24): the last row on screen was removed while a read failed; the page reads on, no 暂无收藏.
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        paging.fail(ticket: read.ticket)
        for index in 0..<20 { paging.removed("p\(index)") }
        #expect(!paging.showsEmpty)
        #expect(paging.begin() == nil)
        paging.resumeWhenNothingShows()
        #expect(!paging.failed)
        let next = paging.begin()
        #expect(next?.page == 1)
        guard let next else { return }
        _ = paging.receive(ticket: next.ticket, scope: "a", rows: [])
        #expect(paging.showsEmpty)
        // An ended list stays as it is.
        paging.resumeWhenNothingShows()
        #expect(paging.begin() == nil)
    }

    // ui-3 (12-24, batch 28): a page whose new rows all are filtered out (blocked people, just removed) reads on by
    // itself, at most five times in a row; then 加载更多 waits for a tap.

    @Test func aPageWithAVisibleRowWaits() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        let answer = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<40))
        #expect(L02SavedPaging.follow(answer, visible: 3, ended: false, readsInARow: 0) == .wait)
        #expect(paging.note(answer, visible: 3) == .wait)
        #expect(paging.readsInARow == 0)
        #expect(!paging.waitsForTap)
    }

    @Test func oneEmptyPageReadsOn() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        let answer = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<40))
        #expect(paging.hasMore)
        #expect(paging.note(answer, visible: 0) == .readOn)
        #expect(paging.readsInARow == 1)
        #expect(paging.begin()?.page == 3)
    }

    @Test func fiveEmptyPagesOfferLoadMore() {
        var paging = Self.full()
        var follows: [L02SavedPaging.Follow] = []
        for page in 1...6 {
            guard let read = paging.begin() else { Issue.record("no read \(page)"); return }
            let answer = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(page * 20..<(page + 1) * 20))
            follows.append(paging.note(answer, visible: 0))
        }
        // The first read came from a card; five more by themselves, then the button.
        let expected: [L02SavedPaging.Follow] = [L02SavedPaging.Follow](repeating: .readOn, count: 5) + [.offerMore]
        #expect(follows == expected)
        #expect(paging.waitsForTap)
        #expect(paging.begin() == nil)
        paging.tapMore()
        #expect(paging.readsInARow == 0)
        guard let read = paging.begin() else { Issue.record("no read after tap"); return }
        #expect(read.page == 8)
        let answer = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(140..<160))
        #expect(paging.note(answer, visible: 0) == .readOn)
        // A page with a visible row starts the count again.
        guard let next = paging.begin() else { Issue.record("no read"); return }
        let shown = paging.receive(ticket: next.ticket, scope: "a", rows: Self.ids(160..<180))
        #expect(paging.note(shown, visible: 1) == .wait)
        #expect(paging.readsInARow == 0)
    }

    @Test func theEndOfTheListWaits() {
        var paging = Self.full()
        guard let read = paging.begin() else { Issue.record("no read"); return }
        let answer = paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<25))
        #expect(paging.ended)
        #expect(L02SavedPaging.follow(answer, visible: 0, ended: true, readsInARow: 2) == .wait)
        #expect(paging.note(answer, visible: 0) == .wait)
        #expect(paging.showsEmpty)
        #expect(!paging.waitsForTap)
    }

    @Test func aStaleTicketChangesNothing() {
        var paging = Self.full()
        guard let first = paging.begin() else { Issue.record("no read"); return }
        let answer = paging.receive(ticket: first.ticket, scope: "a", rows: Self.ids(20..<40))
        _ = paging.note(answer, visible: 0)
        #expect(paging.readsInARow == 1)
        guard paging.begin() != nil else { Issue.record("no read"); return }
        let stale = paging.receive(ticket: UUID(), scope: "a", rows: Self.ids(40..<60))
        #expect(stale == .stale)
        #expect(L02SavedPaging.follow(stale, visible: 0, ended: false, readsInARow: 0) == .wait)
        #expect(paging.note(stale, visible: 0) == .wait)
        #expect(paging.readsInARow == 1)
        #expect(L02SavedPaging.follow(.accountChanged, visible: 0, ended: false, readsInARow: 0) == .wait)
    }
}
