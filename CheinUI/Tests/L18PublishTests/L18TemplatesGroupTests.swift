import Foundation
import Testing
@testable import L18Publish

// Group templates (publish-template, template-editor, topic-merchant-info, topic-merchant-apply): rules a slip would
// break without a sound.

// topic-merchant-apply: back from a pushed page a loaded sign-up target is not read again, so a sent sign-up does
// not turn back into a filled form that can be sent twice, and a 修改报名 form keeps what was typed.
@Test func merchantApplyReadsItsTargetOnlyWhileNoneIsLoaded() {
    #expect(TopicMerchantApplyScreen.readsOnAppear(state: "normal", live: true, loaded: false))
    #expect(!TopicMerchantApplyScreen.readsOnAppear(state: "normal", live: true, loaded: true))
    #expect(!TopicMerchantApplyScreen.readsOnAppear(state: "normal", live: false, loaded: false))
    #expect(!TopicMerchantApplyScreen.readsOnAppear(state: "error", live: true, loaded: false))
}

// A session that ends on 提交: signing in again keeps the typed 修改报名 form, and reads a new sign-up's target.
@Test func merchantApplyKeepsAnEditedFormAfterSignIn() {
    #expect(!TopicMerchantApplyScreen.readsAfterSignIn(state: "normal", live: true, editing: true, loaded: true))
    #expect(TopicMerchantApplyScreen.readsAfterSignIn(state: "normal", live: true, editing: true, loaded: false))
    #expect(TopicMerchantApplyScreen.readsAfterSignIn(state: "normal", live: true, editing: false, loaded: true))
    #expect(!TopicMerchantApplyScreen.readsAfterSignIn(state: "normal", live: false, editing: false, loaded: false))
}

// topic-merchant-apply 可配合日期: a picked day goes out as the server's `yyyy-MM-dd` and reads back as the same day.
@Test func merchantApplyDayWireRoundTrips() {
    #expect(L18TpmMonth.wire(20270105) == "2027-01-05")
    #expect(L18TpmMonth.key(wire: "2027-01-05") == 20270105)
    #expect(L18TpmMonth.key(wire: "2026-12-31 18:00:00") == 20261231)
    #expect(L18TpmMonth.key(wire: "") == nil)
    #expect(L18TpmMonth.key(wire: "2026-13-01") == nil)
}

// The calendar pages across a year, and a range keyed `yyyymmdd` still orders across months.
@Test func merchantApplyCalendarPagesAcrossAYear() {
    let december: L18TpmMonth = L18TpmMonth.make(year: 2026, month: 12)
    let january: L18TpmMonth = december.shifted(1)
    #expect(january.year == 2027 && january.month == 1)
    #expect(january.shifted(-1) == december)
    #expect(december.distance(to: january) == 1)
    #expect(december.key(31) < january.key(1))
    // December 2026 starts on a Tuesday (two blank cells in a Sunday-first grid) and has 31 days.
    #expect(december.leading == 2)
    #expect(december.count == 31)
    #expect(L18TpmMonth.make(year: 2028, month: 2).count == 29)
}
