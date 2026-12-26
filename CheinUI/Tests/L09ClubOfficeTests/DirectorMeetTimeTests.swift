import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

// club-director 集合时间: when the row shows and locks, the time sent in China wall time from a time picked at the
// place, and what the page says for each answer (never a code, never a server sentence in English).

private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? L09EventOpsZone.china
private let losAngeles: TimeZone = TimeZone(identifier: "America/Los_Angeles") ?? L09EventOpsZone.china

private func meet(registrations: Int?) -> L09DirMeetTime {
    L09DirMeetTime(instant: Date(timeIntervalSince1970: 1_800_000_000), zone: shanghai, registrations: registrations)
}

@Test func rowShowsOnlyBeforeTheSessionEndedAndWithATime() {
    #expect(L09DirMeetPlan.shows(.notStarted, meet: meet(registrations: 0)))
    #expect(L09DirMeetPlan.shows(.preparing, meet: meet(registrations: 0)))
    #expect(L09DirMeetPlan.shows(.running, meet: meet(registrations: 0)))
    #expect(!L09DirMeetPlan.shows(.ended, meet: meet(registrations: 0)))
    #expect(!L09DirMeetPlan.shows(.running, meet: nil))
    #expect(!L09DirMeetPlan.shows(nil, meet: meet(registrations: 0)))
}

@Test func signUpsOrASoldAnswerLockTheRow() {
    #expect(L09DirMeetPlan.locked(meet(registrations: 1), soldSaid: false))
    #expect(L09DirMeetPlan.locked(meet(registrations: 0), soldSaid: true))
    #expect(L09DirMeetPlan.locked(meet(registrations: nil), soldSaid: true))
    #expect(!L09DirMeetPlan.locked(meet(registrations: 0), soldSaid: false))
    #expect(!L09DirMeetPlan.locked(meet(registrations: nil), soldSaid: false))
}

@Test func aTimePickedAtThePlaceIsSentAsChinaWallTime() throws {
    let picked: Date = try #require(L09DirMeetPlan.instant(date: "2027-01-05", time: "10:00", zone: losAngeles))
    #expect(L09DirMeetPlan.wire(picked) == "2027-01-06 02:00:00")
    let home: Date = try #require(L09DirMeetPlan.instant(date: "2027-01-05", time: "10:00", zone: shanghai))
    #expect(L09DirMeetPlan.wire(home) == "2027-01-05 10:00:00")
}

@Test func theWireTimeHasNoSecondsAndAClockTheZoneSkipsIsNoTime() throws {
    let picked: Date = try #require(L09DirMeetPlan.instant(date: "2027-07-01", time: "09:30", zone: shanghai))
    #expect(L09DirMeetPlan.wire(picked.addingTimeInterval(42)) == "2027-07-01 09:30:00")
    #expect(L09DirMeetPlan.instant(date: "2027-03-14", time: "02:30", zone: losAngeles) == nil)
}

@Test func theRowShowsThePlacesClockNotThePhones() throws {
    let picked: Date = try #require(L09DirMeetPlan.instant(date: "2027-01-05", time: "10:00", zone: losAngeles))
    let shown: CheinCopy = L09DirMeetPlan.shown(L09DirMeetTime(instant: picked, zone: losAngeles, registrations: 0), phone: shanghai)
    #expect(shown.zh.hasPrefix("1月5日"))
    #expect(shown.zh.contains("10:00"))
    #expect(shown.en.contains("Jan 5 10:00"))
}

@Test func aSavedReceiptSaysWhetherTheOrganizerWasNotified() {
    #expect(L09DirMeetPlan.outcome(status: 200, code: 200, errorCode: nil, message: nil,
                                   organizerNotified: false, noticeReceipt: "LOGGED_ONLY") == .saved(.loggedOnly))
    #expect(L09DirMeetPlan.outcome(status: 200, code: 200, errorCode: nil, message: nil,
                                   organizerNotified: nil, noticeReceipt: nil) == .saved(.unconfirmed))
    #expect(L09DirMeetPlan.outcome(status: 200, code: 200, errorCode: nil, message: nil,
                                   organizerNotified: true, noticeReceipt: "LOGGED_ONLY") == .saved(.unconfirmed))
}

@Test func aSoldRefusalLocksAndAnyOtherRefusalKeepsTheSentence() {
    let sold: L09DirMeetOutcome = L09DirMeetPlan.outcome(status: 200, code: 500, errorCode: "CLUB_OPS_SOLD_LOCKED",
                                                        message: "该场次已售出", organizerNotified: nil, noticeReceipt: nil)
    #expect(sold == .sold(message: "该场次已售出"))
    #expect(L09DirMeetPlan.readsAgain(sold))
    let refused: L09DirMeetOutcome = L09DirMeetPlan.outcome(status: 403, code: nil, errorCode: nil, message: "只有承接方领队可改",
                                                           organizerNotified: nil, noticeReceipt: nil)
    #expect(refused == .refused(message: "只有承接方领队可改"))
    #expect(!L09DirMeetPlan.readsAgain(refused))
}

@Test func aLostAnswerIsNotConfirmedAndReadsAgain() {
    #expect(L09DirMeetPlan.outcome(status: 200, code: nil, errorCode: nil, message: nil, organizerNotified: nil, noticeReceipt: nil) == .unclear)
    #expect(L09DirMeetPlan.outcome(status: 502, code: nil, errorCode: nil, message: "x", organizerNotified: nil, noticeReceipt: nil) == .unclear)
    #expect(L09DirMeetPlan.outcome(status: 408, code: nil, errorCode: nil, message: nil, organizerNotified: nil, noticeReceipt: nil) == .unclear)
    #expect(L09DirMeetPlan.outcome(status: 401, code: nil, errorCode: nil, message: nil, organizerNotified: nil, noticeReceipt: nil) == .unavailable)
    #expect(L09DirMeetPlan.readsAgain(.unclear))
}

@Test func aServerSentenceWithCodesOrNoChineseIsNotShown() {
    #expect(L09DirMeetPlan.refusalLine("CLUB_OPS_SOLD_LOCKED") == nil)
    #expect(L09DirMeetPlan.refusalLine("Internal error") == nil)
    #expect(L09DirMeetPlan.refusalLine("失败 /api/x") == nil)
    #expect(L09DirMeetPlan.refusalLine("  请稍后再试  ") == "请稍后再试")
}

@Test func theEnglishPageNeverShowsTheServerSentence() {
    let said: (title: CheinCopy, line: CheinCopy?, haptic: CheinHaptic) = L09DirMeetPlan.report(.refused(message: "只有承接方领队可改"))
    #expect(said.title.zh == "集合时间没改成")
    #expect(said.line?.zh == "只有承接方领队可改")
    #expect(said.line?.en == "The change wasn't accepted")
    let saved: (title: CheinCopy, line: CheinCopy?, haptic: CheinHaptic) = L09DirMeetPlan.report(.saved(.loggedOnly))
    #expect(saved.title.zh == "集合时间已更新")
    #expect(saved.line?.zh == "已保存并留痕，未通知发起人")
}
