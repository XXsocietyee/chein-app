import Foundation
import Testing
@testable import L18Publish

// topic-merchant-info's date line in the project page's form; a missing or broken date leaves the line out.
@Test func merchantDatesWithBothDates() {
    let line = L18MerchantDates.range(start: "2026-12-13", end: "2026-12-31")
    #expect(line?.zh == "12月13日 – 12月31日")
    #expect(line?.en == "Dec 13 – Dec 31")
}

@Test func merchantDatesAcrossAYear() {
    let line = L18MerchantDates.range(start: "2026-12-13 09:00:00", end: "2027-01-31 18:00")
    #expect(line?.zh == "12月13日 – 1月31日")
    #expect(line?.en == "Dec 13 – Jan 31")
}

@Test func merchantDatesWithOneDateLeaveTheLineOut() {
    #expect(L18MerchantDates.range(start: "2026-12-13", end: "") == nil)
    #expect(L18MerchantDates.range(start: "", end: "2027-01-31") == nil)
}

@Test func merchantDatesWithNoneOrBrokenLeaveTheLineOut() {
    #expect(L18MerchantDates.range(start: "", end: "") == nil)
    #expect(L18MerchantDates.range(start: "2026-13-01", end: "2027-01-31") == nil)
    #expect(L18MerchantDates.range(start: "2026-02-30", end: "2027-01-31") == nil)
    #expect(L18MerchantDates.range(start: "soon", end: "2027-01-31") == nil)
    #expect(L18MerchantDates.range(start: "2026-12-13x", end: "2027-01-31") == nil)
}

// QA1226-D-09: today of the apply calendar is the Beijing day on every phone (17:00 UTC is already the next day there).
@Test func applyCalendarTodayIsTheBeijingDay() {
    let newYear = Date(timeIntervalSince1970: 1798736400)
    #expect(L18TpmMonth.todayKey(newYear) == 20270101)
    #expect(L18TpmMonth.current(newYear).year == 2027)
    #expect(L18TpmMonth.current(newYear).month == 1)
}
