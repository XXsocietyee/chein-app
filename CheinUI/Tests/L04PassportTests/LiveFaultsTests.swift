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
