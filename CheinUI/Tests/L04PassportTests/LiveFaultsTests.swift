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

private func record(share: String?, places: [L04LiveRecordPlace] = [], medals: [String] = [],
                    newPlaces: Int? = nil, newTiles: Int? = nil) -> L04LiveRecord {
    L04LiveRecord(id: "server:9", shareRunID: share, zone: nil, startedAtMs: 1_796_140_000_000, kilometers: 0.04, seconds: 40,
                  explorePct: nil, shops: 0, arrived: nil, stamps: nil, places: places, medals: medals, track: [],
                  newPlaces: newPlaces, newTiles: newTiles)
}

/// A walk of another phone: places and rewards are not known, so the page does not say there were none.
@Test func recordSaysNothingAboutPlacesItDoesNotKnow() {
    #expect(record(share: nil).knowsPlaces == false)
    #expect(record(share: nil).knowsRewards == false)
    #expect(record(share: "1796140000000").knowsPlaces)
    #expect(record(share: "1796140000000").knowsRewards)
    #expect(record(share: nil, places: [L04LiveRecordPlace(name: "外白渡桥", poiID: nil)]).knowsPlaces)
    #expect(record(share: nil, medals: ["初次漫游"]).knowsRewards)
}

/// The record says what the finish recap said, never 没有点亮新地点 beside it.
@Test func recordRepeatsTheSettledCounts() {
    #expect(L04RecordWire.litLine(places: 2, tiles: 1).zh == "这次点亮了 2 个新地点、1 个新地块")
    #expect(L04RecordWire.litLine(places: 2, tiles: 1).en == "Lit 2 new places and 1 new tile this time")
    #expect(L04RecordWire.litLine(places: 0, tiles: 6).zh == "这次点亮了 6 个新地块")
    #expect(L04RecordWire.litLine(places: 0, tiles: 0) == L04Copy.noNewPlaces)
    #expect(L04RecordWire.litLine(places: nil, tiles: nil) == L04Copy.noNewPlaces)
}

/// 出发 names the start on the phone's clock, across midnight and in another zone; a finish time is never called 出发.
@Test func recordSetOutLineIsTheStartOrOnlyTheDay() {
    let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    let newYork = TimeZone(identifier: "America/New_York")!
    let ms: Int64 = 1_796_055_000_000 // 2026-11-30 16:10 UTC
    #expect(L04RecordWire.setOut(ms, zone: shanghai)?.zh == "2026年12月1日 · 00:10 出发")
    #expect(L04RecordWire.setOut(ms, zone: newYork)?.zh == "2026年11月30日 · 11:10 出发")
    #expect(L04RecordWire.setOut(ms, startKnown: false, zone: shanghai)?.zh == "2026年12月1日")
    #expect(L04RecordWire.setOut(0, zone: shanghai) == nil)
}

/// The growth read failed: no unlit week and no empty streak card. A streak of 0 is known and shows.
@MainActor @Test func passportShowsNoWeekItDoesNotKnow() {
    let totals = L04LiveSummary(trips: 3, shops: 1, days: 2, kilometers: 4)
    #expect(PassportPage.knowsWeek(totals) == false)
    #expect(PassportPage.knowsGrowth(totals) == false)
    let level = L04LiveSummary(trips: 3, shops: 1, days: 2, kilometers: 4, level: 2)
    #expect(PassportPage.knowsWeek(level) == false)
    #expect(PassportPage.knowsGrowth(level))
    let newcomer = L04LiveSummary(trips: 0, shops: 0, days: 0, kilometers: 0, streakDays: 0)
    #expect(PassportPage.knowsWeek(newcomer))
    #expect(PassportPage.knowsGrowth(newcomer))
    #expect(PassportPage.knowsWeek(nil))
}

/// The server list with this phone's records unread shows 本机补充记录暂时无法读取 over the rows.
@Test func historySaysWhenThisPhonesRecordsAreUnread() {
    let runs = [walk("server:2", 2_000)]
    #expect(L04LiveHistory(runs: runs, walkInProgress: false).listState == "normal")
    #expect(L04LiveHistory(runs: runs, walkInProgress: false, localUnread: true).listState == "local")
}
