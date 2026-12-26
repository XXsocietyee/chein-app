import Foundation
import Testing
@testable import L04Passport

// Faults a real player met on 漫游护照, 漫游记录 and 本次漫游 (all-in 05, 12-26).

private func walk(_ id: String, _ ms: Int64, syncing: Bool = false) -> L04LiveRun {
    L04LiveRun(id: id, zone: nil, recordedAtMs: ms, kilometers: syncing ? nil : 1, shops: nil,
               duration: nil, seconds: syncing ? nil : 600, medals: [], stamps: 0, syncing: syncing)
}

/// The first walk ends on another page: 还没有漫游记录, 正在漫游 and 同步中 are read again on the way back, a settled list is not.
@Test func historyReadsAgainOnlyWhereAWalkMayHaveEnded() {
    #expect(L04HistoryLive.readsAgain(nil))
    #expect(L04HistoryLive.readsAgain([]))
    #expect(L04HistoryLive.readsAgain([walk("server:2", 2_000), walk("3000", 3_000, syncing: true)]))
    #expect(L04HistoryLive.readsAgain([walk("server:2", 2_000)]) == false)
}

/// A page read by 加载更多 joins the walks above it: nothing twice, one header per month across the page boundary.
@Test func olderWalksJoinTheListAcrossThePageBoundary() {
    let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    let december: Int64 = 1_796_140_000_000
    let first = L04LiveHistory(runs: [walk("server:9", december + 60_000), walk("server:8", december)], walkInProgress: false, nextBefore: "8")
    let older = L04LiveHistory(runs: [walk("server:8", december), walk("server:7", december - 3_600_000)], walkInProgress: false)
    #expect(first.nextBefore == "8")
    #expect(older.nextBefore == nil)
    let rows = L04HistoryLive.runs(L04HistoryLive.unique(first.runs + older.runs), zone: shanghai)
    #expect(rows.map(\.id) == ["server:9", "server:8", "server:7"])
    #expect(rows.map { $0.month != nil } == [true, false, false])
}
