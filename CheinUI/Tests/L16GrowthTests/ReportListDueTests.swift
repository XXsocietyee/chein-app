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

@Test func stampsAreWrittenInTheReadersLanguage() {
    #expect(L16ReportDate.full("2026-12-02 21:14").zh == "2026-12-02 21:14")
    #expect(L16ReportDate.full("2026-12-02 21:14").en == "Dec 2, 2026, 9:14 PM")
    #expect(L16ReportDate.full("刚刚").en == "刚刚")
    #expect(L16ReportDate.moment("2026-12-09 00:05:00")?.zh == "12月9日 00:05")
    #expect(L16ReportDate.moment("2026-12-09 00:05:00")?.en == "Dec 9, 12:05 AM")
    #expect(L16ReportDate.moment("2026-12-09T12:30:00")?.en == "Dec 9, 12:30 PM")
    #expect(L16ReportDate.moment("2026-12-09")?.en == "Dec 9")
    #expect(L16ReportDate.moment("soon") == nil)
}
