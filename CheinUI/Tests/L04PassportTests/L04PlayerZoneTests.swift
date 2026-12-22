import Foundation
import Testing
@testable import L04Passport

// 漫游记录 and the stamp slip show a walk in the phone's zone (CheinZone rule 1). Every case names its zone, so the
// machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-11-30 19:40 in New York = 2026-12-01 08:40 in Shanghai.
private let eveningWalkMs: Int64 = 1_796_085_600_000

private func walk(_ id: String, _ ms: Int64) -> L04LiveRun {
    L04LiveRun(id: id, zone: nil, recordedAtMs: ms, kilometers: 1, shops: nil,
               duration: nil, seconds: 600, medals: [], stamps: 0, syncing: false)
}

@Test func eveningWalkInNewYorkStaysInNovember() throws {
    #expect(L04HistoryLive.monthKey(atMilliseconds: eveningWalkMs, zone: newYork) == "2026-11")
    let run = try #require(L04HistoryLive.runs([walk("w", eveningWalkMs)], zone: newYork).first)
    #expect(run.start == "19:40")
    #expect(run.dateFull.zh == "2026年11月30日")
    #expect(run.month?.zh == "2026年11月")
}

@Test func eveningWalkInShanghaiIsUnchanged() throws {
    #expect(L04HistoryLive.monthKey(atMilliseconds: eveningWalkMs, zone: shanghai) == "2026-12")
    let run = try #require(L04HistoryLive.runs([walk("w", eveningWalkMs)], zone: shanghai).first)
    #expect(run.start == "08:40")
    #expect(run.dateFull.zh == "2026年12月1日")
}

@Test func stampSlipTimeFollowsThePhone() {
    let date = Date(timeIntervalSince1970: Double(eveningWalkMs) / 1000)
    #expect(CityStampPage.format(date, "HH:mm", zone: newYork) == "19:40")
    #expect(CityStampPage.format(date, "M.dd", zone: newYork) == "11.30")
    #expect(CityStampPage.format(date, "HH:mm", zone: shanghai) == "08:40")
    #expect(CityStampPage.format(date, "M.dd", zone: shanghai) == "12.01")
}
