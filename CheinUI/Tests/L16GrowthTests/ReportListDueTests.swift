import Testing
@testable import L16Growth

/// report-list: the row's short form of the expected decision (date only); a stamp that cannot be read leaves it away.
@Test func reportListDueIsTheDateOnly() {
    let due = L16ReportDate.due("2026-12-12 18:00")
    #expect(due?.text(.zh) == "12月12日 前出结论")
    #expect(due?.text(.en) == "Due Dec 12")
    #expect(L16ReportDate.due("2027-01-05")?.text(.zh) == "1月5日 前出结论")
    #expect(L16ReportDate.due("") == nil)
    #expect(L16ReportDate.due("12月12日 18:00") == nil)
    #expect(L16ReportDate.due("2026-13-01 10:00") == nil)
    #expect(L16ReportDate.due("2026-12-x 10:00") == nil)
}
