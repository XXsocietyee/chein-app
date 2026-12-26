import CheinDesign
import Testing
@testable import L04Passport

/// 月度回顾, 探索目标 and 导出: the counting rules that no other test calls.
@Suite struct RecapAndCountsWave7Tests {
    private func row(_ id: String, _ day: String) -> L04LiveRecapRow {
        L04LiveRecapRow(id: id, title: "外滩夜行", day: day)
    }

    private func recap(_ rows: [L04LiveRecapRow], weeks: [Int] = [], next: String?) -> L04LiveRecap {
        L04LiveRecap(month: "2026-12", counts: [rows.count, 0, 0], rows: rows, weeks: weeks, nextBeforeID: next)
    }

    // MARK: the week columns

    @Test func theColumnsChangeAfterEverySeventhDay() {
        let edges = ["2026-12-01", "2026-12-07", "2026-12-08", "2026-12-14", "2026-12-15", "2026-12-21",
                     "2026-12-22", "2026-12-28", "2026-12-29", "2026-12-31"]
        let rows = edges.map { row($0, $0) }
        #expect(L04LiveRecap.weekCounts(rows) == [2, 2, 2, 2, 2])
    }

    @Test func aMonthWithoutRecordsHasNoColumns() {
        #expect(L04LiveRecap.weekCounts([]).isEmpty)
    }

    /// One day that cannot be read takes the whole chart away: a column would be short without a word.
    @Test func oneUnreadableDayLeavesTheColumnsOut() {
        for day in ["", "2026-12", "2026-12-32", "2026-12-00", "12月6日", "2026-12-06 14:00"] {
            #expect(L04LiveRecap.weekCounts([row("1", "2026-12-01"), row("2", day)]).isEmpty, "\(day)")
        }
    }

    /// 读取更多: no chart while older records are unread, and the server's own columns are not counted again.
    @Test func theColumnsWaitForTheLastPage() {
        let first = recap([row("3", "2026-12-20")], next: "3")
        let second = first.appending(recap([row("2", "2026-12-09")], next: "2"))
        #expect(second.weeks.isEmpty)
        #expect(second.nextBeforeID == "2")
        let whole = second.appending(recap([row("2", "2026-12-09"), row("1", "2026-12-01")], next: nil))
        #expect(whole.rows.map(\.id) == ["3", "2", "1"])
        #expect(whole.weeks == [1, 1, 1, 0, 0])
        let sent = recap([row("3", "2026-12-20")], weeks: [0, 0, 4, 0, 0], next: "3")
        #expect(sent.appending(recap([], next: nil)).weeks == [0, 0, 4, 0, 0])
    }

    // MARK: one and many

    @Test func aFigureOfOneHasItsWordInTheSingular() {
        let one = L04Copy.unit(L04Copy.routesDone, one: "route completed", 1)
        #expect(one.en == "route completed")
        #expect(one.zh == L04Copy.routesDone.zh)
        for count in [0, 2, nil] {
            #expect(L04Copy.unit(L04Copy.routesDone, one: "route completed", count) == L04Copy.routesDone)
        }
    }

    @Test func aGoalOfOneCountsOneRouteOrDay() {
        #expect(L04Copy.goalLine(0, 1, L04Copy.differentRoutes, .en) == "0 / 1 different route")
        #expect(L04Copy.goalLine(1, 1, L04Copy.exploreDays, .en) == "1 / 1 exploration day")
        #expect(L04Copy.goalLine(1, 1, L04Copy.routeUnit, .en) == "1 / 1 route")
        #expect(L04Copy.goalLine(1, 5, L04Copy.differentRoutes, .en) == "1 / 5 different routes")
        #expect(L04Copy.goalLine(1, 1, L04Copy.exploreDays, .zh) == "1 / 1 个探索日")
    }

    @Test func theExportCountsItsItems() {
        #expect(L04Copy.readCount(1, 1).en == "Read 1 / 1 item")
        #expect(L04Copy.readCount(1, 20).en == "Read 1 / 20 items")
        #expect(L04Copy.readCount(0, 0).zh == "已读取 0 / 0 条")
        #expect(L04Copy.jsonlCount(1).en == "1 item · JSONL")
        #expect(L04Copy.jsonlCount(0).en == "0 items · JSONL")
        #expect(L04Copy.jsonlCount(1).zh == "1 条 · JSONL")
    }

    // MARK: 今日城市签 without a ticket

    /// The server's reason when it sent one, else the page's own line; its Chinese stays off the English page.
    @Test func aSwapWithoutATicketSaysWhy() {
        let silent = L04ServerLine.copy("", or: L04Copy.noTicket)
        #expect(silent == L04Copy.noTicket)
        let told = L04ServerLine.copy(" 这一站今天已经换过了 ", or: L04Copy.noTicket)
        #expect(told.zh == "这一站今天已经换过了")
        #expect(told.en == L04Copy.noTicket.en)
        #expect(L04ServerLine.copy("Already swapped today", or: L04Copy.swapFailed).zh == "Already swapped today")
    }
}
