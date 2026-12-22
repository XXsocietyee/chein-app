import Foundation
import Testing
@testable import L15Account

/// ui-1 st-privacy (WIP, not run: no Swift toolchain in the routine).
@MainActor struct ConsentRecordTests {
    private func item(_ id: String, _ y: Int, _ m: Int, available: Bool = true) -> ConsentRecordItem {
        let date = ConsentRecordMonths.calendar.date(from: DateComponents(year: y, month: m, day: 2, hour: 12))
        return ConsentRecordItem(id: id, titleZh: "隐私政策", titleEn: "Privacy policy", version: "3", date: date, revoked: false, sourceAvailable: available)
    }

    @Test func groupsByMonthInServerOrder() {
        let now = ConsentRecordMonths.calendar.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        let undated = ConsentRecordItem(id: "x", titleZh: "用户协议", titleEn: "Terms", version: "1", date: nil, revoked: false, sourceAvailable: false)
        let months = ConsentRecordMonths.group([item("a", 2026, 12), undated, item("b", 2026, 12), item("c", 2025, 8)], now: now,
                                               zone: ConsentRecordMonths.sampleZone)
        #expect(months.map(\.key) == ["2026-12", "2025-08", "none"])
        #expect(months[0].items.map(\.id) == ["a", "b"])
        #expect(months[0].title.zh == "12月")
        #expect(months[1].title.zh == "2025年8月")
        #expect(months[2].title.zh == "日期未知")
    }

    @Test func usageSwitchStopsAtTwentyChangesAMinute() {
        var window = PrivacyUsageWindow()
        let start = Date(timeIntervalSince1970: 0)
        for i in 0..<20 { #expect(window.admit(start.addingTimeInterval(Double(i))) == true) }
        #expect(window.admit(start.addingTimeInterval(30)) == false)
        #expect(window.admit(start.addingTimeInterval(61)) == true)
    }
}
