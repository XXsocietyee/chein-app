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
        #expect(paging.removed("p3"))
        #expect(paging.reading == nil)
        #expect(paging.receive(ticket: read.ticket, scope: "a", rows: Self.ids(20..<40)) == .stale)
        #expect(paging.ids.count == 19)
        #expect(paging.begin()?.page == 1)
    }

    @Test func removingAnUnknownRowChangesNothing() {
        var paging = Self.full()
        #expect(!paging.removed("x"))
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
}
