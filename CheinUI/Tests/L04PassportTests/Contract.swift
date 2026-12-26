import Foundation
import Testing
import SwiftUI
@testable import L04Passport

enum L04PassportContract {
    static let ids = [
        "roam-passport",
        "roam-history",
        "roam-record",
        "city-stamp",
        "citynode-code",
        "tools-monthly-recap",
        "tools-goals",
        "tools-anniversary",
        "tools-export",
        "passport-sets",
        "stamp-set",
        "stamp-earn",
        "set-reward"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L04Passport.pages.map(\.id) == L04PassportContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L04Passport.pages.count == L04PassportContract.ids.count)
    for page in L04Passport.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@MainActor @Test func hostedCityCodeRejectsRouteParametersAsVoucherAuthority() {
    for state in ["normal", "loading", "error", "missing-param", "signed-out"] {
        for params in [[:], ["poiId": "p1"], ["poiId": "123"], ["poiId": "0"]] {
            let hosted = CityCodePage(state: state, params: params, hosted: true)
            #expect(hosted.state == "missing-param")
            #expect(hosted.params.isEmpty)
            let preview = CityCodePage(state: state, params: params, hosted: false)
            #expect(preview.state == state)
            #expect(preview.params == params)
        }
    }
}

@Test func l04Host() {
    for id in ["roam-passport", "roam-history"] {
        #expect(L04Entry.resolve(id, hosted: true) == .local)
    }
    #expect(L04Entry.resolve("roam-record", hosted: true) == .missingRecord)
    // std-roam-1223: with the record read registered, a 漫游记录 row opens the native record page of the HTML.
    #expect(L04Entry.resolve("roam-record", hosted: true, record: true) == .local)
    #expect(L04Entry.resolve("official-detail", hosted: true, record: true) == .officialEvent)
    // QA-259: the 官方活动 tile is the live official event, not the checkout lane's unavailable page.
    #expect(L04Entry.resolve("official-detail", hosted: true) == .officialEvent)
    #expect(L04Entry.recordPath("server:9001") == "roam-record/server:9001")
    #expect(L04Entry.recordPath("1700000000000") == "roam-record/1700000000000")
    for id in L04PassportContract.ids {
        #expect(L04Entry.resolve(id, hosted: false) == .local)
    }
}

/// roam-record names a walk by `server:<sessionId>` or a device timestamp; anything else is never read.
@Test func recordIDsAreServerSessionsOrTimestamps() {
    #expect(L04RecordWire.isRecordID("server:9001"))
    #expect(L04RecordWire.isRecordID("1700000000000"))
    #expect(L04RecordWire.isRecordID("server:") == false)
    #expect(L04RecordWire.isRecordID("server:9a") == false)
    #expect(L04RecordWire.isRecordID("s1") == false)
    #expect(L04RecordWire.isRecordID("0") == false)
    #expect(L04RecordWire.isRecordID("-5") == false)
}

/// A figure the read did not send shows 「—」, never a made-up value.
@Test func recordFiguresWithoutAValueShowADash() {
    #expect(L04RecordWire.clock(nil) == "—")
    #expect(L04RecordWire.clock(3_900) == "1:05")
    #expect(L04RecordWire.kilometers(nil) == "—")
    #expect(L04RecordWire.kilometers(3.24) == "3.2")
    #expect(L04RecordWire.count(nil) == "—")
    #expect(L04RecordWire.count(4) == "4")
}

@MainActor @Test func recordLiveReadsOnlyRealIDs() async {
    var asked: [String] = []
    let live = L04RecordLive(read: { id in
        asked.append(id)
        return .notFound
    })
    #expect(await live.l04Record(id: "s1") == .notFound)
    #expect(asked.isEmpty)
    _ = await live.l04Record(id: "server:12")
    #expect(asked == ["server:12"])
}

/// 分享这次漫游 shows only when 存成图片 can save the real card: no picture sheet, or no device walk, no share.
@MainActor @Test func recordShareNeedsTheRealPicture() {
    let none = L04RecordLive(read: { _ in .notFound })
    #expect(none.l04RecordPicture(runID: "1734567890000") == nil)
    let app = L04RecordLive(read: { _ in .notFound }, picture: { _ in AnyView(EmptyView()) })
    #expect(app.l04RecordPicture(runID: "1734567890000") != nil)
    #expect(app.l04RecordPicture(runID: "") == nil)
    #expect(app.l04RecordPicture(runID: "server:12") == nil)
}

// MARK: O3 · my runs after playing — dedupe and month boundaries (漫游记录, 月度回顾)

private func o3Run(_ id: String, _ ms: Int64, km: Double? = 1, syncing: Bool = false) -> L04LiveRun {
    L04LiveRun(id: id, zone: nil, recordedAtMs: ms, kilometers: syncing ? nil : km, shops: nil,
               duration: nil, seconds: syncing ? nil : 600, medals: [], stamps: 0, syncing: syncing)
}

@Test func historyListsEachWalkOnceNewestFirst() {
    let input = [o3Run("server:1", 1_000), o3Run("server:2", 3_000), o3Run("server:1", 1_000, km: 9), o3Run("syncing", 2_000, syncing: true)]
    let unique = L04HistoryLive.unique(input)
    #expect(unique.map(\.id) == ["server:2", "syncing", "server:1"])
    // The first record of a walk wins, so the duplicate's distance is not added to the totals.
    #expect(unique.last?.kilometers == 1)
    #expect(L04HistoryLive.totalKilometers(unique) == "2.0")
    #expect(L04HistoryLive.runs(input).count == 3)
}

@Test func historyKeepsReadOrderForEqualTimes() {
    let unique = L04HistoryLive.unique([o3Run("a", 5_000), o3Run("b", 5_000), o3Run("c", 5_000)])
    #expect(unique.map(\.id) == ["a", "b", "c"])
}

@Test func historyMonthBoundaryInShanghaiIsUnchanged() {
    // 2026-11-30 15:59 UTC = 23:59 on Nov 30 in Shanghai; 2026-11-30 16:10 UTC = 00:10 on Dec 1 in Shanghai.
    let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    let lastMinuteOfNovember: Int64 = 1_796_054_340_000
    let firstMinutesOfDecember: Int64 = 1_796_055_000_000
    #expect(L04HistoryLive.monthKey(atMilliseconds: lastMinuteOfNovember, zone: shanghai) == "2026-11")
    #expect(L04HistoryLive.monthKey(atMilliseconds: firstMinutesOfDecember, zone: shanghai) == "2026-12")
    // Two walks either side of midnight get two month headers, and an out-of-order read does not split a month.
    let runs = L04HistoryLive.runs([o3Run("nov", lastMinuteOfNovember), o3Run("dec", firstMinutesOfDecember),
                                    o3Run("dec2", firstMinutesOfDecember + 60_000)], zone: shanghai)
    #expect(runs.map(\.id) == ["dec2", "dec", "nov"])
    #expect(runs.map { $0.month != nil } == [true, false, true])
}

@Test func historyOfNoWalksIsEmpty() {
    #expect(L04HistoryLive.unique([]).isEmpty)
    #expect(L04HistoryLive.runs([]).isEmpty)
    #expect(L04HistoryLive.totalKilometers([]) == nil)
}

@Test func monthlyRecapReadMoreNeverRepeatsARecord() {
    let first = L04LiveRecap(month: "2026-12", counts: [3, 0, 0],
                             rows: [L04LiveRecapRow(id: "9", title: "外滩", day: "2026-12-18"),
                                    L04LiveRecapRow(id: "8", title: "豫园", day: "2026-12-12")],
                             weeks: [], nextBeforeID: "8")
    let next = L04LiveRecap(month: "2026-12", counts: [3, 0, 0],
                            rows: [L04LiveRecapRow(id: "8", title: "豫园", day: "2026-12-12"),
                                   L04LiveRecapRow(id: "5", title: "武康路", day: "2026-12-01"),
                                   L04LiveRecapRow(id: "5", title: "武康路", day: "2026-12-01")],
                            weeks: [], nextBeforeID: nil)
    let merged = first.appending(next)
    #expect(merged.rows.map(\.id) == ["9", "8", "5"])
    #expect(merged.nextBeforeID == nil)
    #expect(merged.counts == [3, 0, 0])
    #expect(merged.month == "2026-12")
    #expect(first.weeks.isEmpty)
    #expect(merged.weeks == [1, 1, 1, 0, 0])
}

/// std-poi-detail-1223: the live citynode-code issues a code only for a real node id; a sample id keeps the box.
@Test func cityCodeNeedsARealNode() {
    #expect(L04CityCodeWire.poiID("42") == 42)
    #expect(L04CityCodeWire.poiID(" 42 ") == 42)
    #expect(L04CityCodeWire.poiID("p1") == nil)
    #expect(L04CityCodeWire.poiID("0") == nil)
    #expect(L04CityCodeWire.poiID(nil) == nil)
}
