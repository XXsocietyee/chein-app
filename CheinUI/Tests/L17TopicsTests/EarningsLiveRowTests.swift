import CheinDesign
import Foundation
import Testing
@testable import L17Topics

/// 账户收益 / 收益明细, a live ledger row's day: in the phone's zone, 今天 / 昨天 like the approved rows, nothing for an
/// unreadable value and no leftover dot.
@MainActor @Suite struct EarningsLiveRowTests {
    private let newYork: TimeZone = TimeZone(identifier: "America/New_York")!
    private let china: TimeZone = TimeZone(identifier: "Asia/Shanghai")!

    private func instant(_ text: String, _ zone: TimeZone) -> Date {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "yyyy-MM-dd HH:mm"
        return format.date(from: text)!
    }

    @Test func todayAndYesterdayAreThePhonesDays() {
        let now: Date = instant("2026-12-24 09:00", newYork)
        // 07:00 on the 24th in Shanghai is still the 23rd in New York.
        let row: Date = instant("2026-12-24 07:00", china)
        #expect(L17LiveDay.label(row, timed: true, now: now, zone: newYork).zh == "昨天")
        #expect(L17LiveDay.label(row, timed: true, now: now, zone: china).en == "Today")
        let older: Date = instant("2026-12-03 12:00", china)
        let label = L17LiveDay.label(older, timed: true, now: now, zone: china)
        #expect(label.zh == "12月3日")
        #expect(label.en == "Dec 3")
    }

    @Test func noDateGivesNoLabelAndNoDot() {
        #expect(L17LiveDay.label(nil, timed: true).zh.isEmpty)
        let row = L17Income(id: "1", event: 1, title: L17Copy("门票分润", "Ticket share"), date: L17Copy("", ""), income: true, amount: "23.40")
        #expect(L17EarnLedger.sub(row).zh == "创作收益")
        #expect(L17LiveJoin.line(["", "+23.40"]) == "+23.40")
        #expect(L17LiveJoin.line(["今天", " "]) == "今天")
    }
}
