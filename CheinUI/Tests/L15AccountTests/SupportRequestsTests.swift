import Foundation
import Testing
@testable import L15Account

// st-support (客服记录): the pure rules behind phones C1 / C2. Not run in the cloud session (no Swift toolchain).

@Test func supportNumbersAcceptCSAndCKOnly() {
    #expect(SupportRequestsRules.validNumber("CK20261222001"))
    #expect(SupportRequestsRules.validNumber("CS20261021-000123"))
    for bad in ["", "CK", "CS", "ck1", "XK1", "CK 1", "CK1/2", "CK12345678901234567890123"] {
        #expect(!SupportRequestsRules.validNumber(bad))
    }
}

@Test func openStatesHaveWhiteLabelsFinishedOnesGrey() {
    let finished = SupportRequestStatus.allCases.filter(\.isFinished)
    #expect(Set(finished) == [.resolved, .closed])
    #expect(SupportRequestStatus(rawValue: "PENDING_MEMBER")?.label.zh == "等你补充")
    #expect(SupportRequestStatus(rawValue: "REOPENED")?.label.zh == "重新打开")
    #expect(SupportRequestStatus(rawValue: "WAITING") == nil)
}

@Test func onlyAppliedMemberVisibleEventsBecomeSteps() {
    #expect(SupportRequestStepKind.from(actor: "MEMBER", event: "CREATED", result: "APPLIED") == .submitted)
    #expect(SupportRequestStepKind.from(actor: "SUPPORT", event: "ASSIGN", result: "APPLIED") == .inProgress)
    #expect(SupportRequestStepKind.from(actor: "SUPPORT", event: "RESOLVE", result: "APPLIED") == .resolved)
    #expect(SupportRequestStepKind.from(actor: "SYSTEM", event: "CLOSED", result: "APPLIED") == .closed)
    #expect(SupportRequestStepKind.from(actor: "MEMBER", event: "CREATED", result: "REJECTED") == nil)
    // No staff text, no answer times.
    #expect(SupportRequestStepKind.from(actor: "SUPPORT", event: "REPLY", result: "APPLIED") == nil)
    #expect(SupportRequestStepKind.from(actor: "SYSTEM", event: "SLA_BREACHED", result: "APPLIED") == nil)
}

@Test func detailFallsBackToSubjectAndOneSubmittedStep() {
    let row = SupportRequestSummary(number: "CK1", subject: "主题", status: .open, category: nil, createdAt: nil)
    let detail = SupportRequestDetail(summary: row, texts: ["  "], steps: [])
    #expect(detail.shownTexts == ["主题"])
    #expect(detail.shownSteps.map(\.kind) == [.submitted])
}

@Test func mergingAPageKeepsOneRowPerNumber() {
    let a = SupportRequestSummary(number: "CK1", subject: "a", status: .open, category: nil, createdAt: nil)
    let b = SupportRequestSummary(number: "CK2", subject: "b", status: .open, category: nil, createdAt: nil)
    #expect(SupportRequestsRules.merge([a], [a, b]).map(\.number) == ["CK1", "CK2"])
}

@Test func serverTimesAreReadAndShownLikeThePhone() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let now = try #require(SupportRequestsRules.date("2026-12-22T09:00:00Z"))
    let today = try #require(SupportRequestsRules.date("2026-12-22 14:20:00"))
    let earlier = try #require(SupportRequestsRules.date("2026-12-18T02:00:00.000Z"))
    let lastYear = try #require(SupportRequestsRules.date("2025-11-21 10:00:00"))
    #expect(SupportRequestsRules.rowTime(today, now: now, calendar: calendar, lang: .zh) == "今天 14:20")
    #expect(SupportRequestsRules.rowTime(earlier, now: now, calendar: calendar, lang: .zh) == "12月18日")
    #expect(SupportRequestsRules.rowTime(lastYear, now: now, calendar: calendar, lang: .zh) == "2025年11月21日")
    #expect(SupportRequestsRules.rowTime(earlier, now: now, calendar: calendar, lang: .en) == "Dec 18")
    #expect(SupportRequestsRules.stepTime(today, now: now, calendar: calendar, lang: .zh) == "12月22日 14:20")
    #expect(SupportRequestsRules.date("yesterday") == nil)
    #expect(SupportRequestsRules.date(nil) == nil)
}

@Test func unknownCategoriesHideTheTypeRow() {
    #expect(SupportRequestsRules.category("REFUND")?.zh == "退款")
    #expect(SupportRequestsRules.category("NEW_KIND") == nil)
    #expect(SupportRequestsRules.category(nil) == nil)
}
