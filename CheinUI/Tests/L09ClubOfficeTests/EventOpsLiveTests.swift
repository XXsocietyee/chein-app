import CheinRoute
import Foundation
import Testing
@testable import L09ClubOffice

// club-event-ops: the time zone rule, the series body, and the state of a write.

private func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }

private func moment(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

private let winter = moment("2026-12-23T00:06:20Z")
private let july = moment("2026-07-15T12:00:00Z")

/// What the page sends for a 单次 picked at `date` `time`, as `EventOpsScreen.seriesBody` builds it.
private func once(date: String, time: String, phone: String, input: L09EventOpsZone.Input = .phone, zoneSwitch: Bool,
                  editing: Bool = false, seriesZone: String? = nil) -> L09EventSeriesBody? {
    let zoneName = L09EventOpsZone.sentZone(zoneSwitch: zoneSwitch, input: input, phone: zone(phone),
                                            editing: editing, seriesZone: seriesZone)
    return L09EventOpsBody.series(topicID: 11, recurrence: "ONCE", startDate: date, time: time, count: "1", customDates: [date],
                                  capacity: "", leadMemberID: nil, waitlist: true, offer: "30", zoneName: zoneName)
}

// MARK: the four cells (phone zone × server switch)

@Test func eventOpsZoneChinaPhoneSwitchOffAsToday() {
    #expect(L09EventOpsZone.seriesWritesOpen(phone: zone("Asia/Shanghai"), zoneSwitch: false, now: winter))
    #expect(!L09EventOpsZone.showsZoneRow(zoneSwitch: false))
    let body = once(date: "2026-12-13", time: "19:30", phone: "Asia/Shanghai", zoneSwitch: false)
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.startTime == "19:30")
    #expect(body?.timeZoneID == nil)
}

@Test func eventOpsZoneOtherPhoneSwitchOffIsNotOffered() {
    for id in ["America/Los_Angeles", "America/New_York", "Europe/London"] {
        #expect(!L09EventOpsZone.seriesWritesOpen(phone: zone(id), zoneSwitch: false, now: winter))
        #expect(!L09EventOpsZone.seriesWritesOpen(phone: zone(id), zoneSwitch: false, now: july))
    }
}

@Test func eventOpsZoneChinaPhoneSwitchOnSendsTheZone() {
    #expect(L09EventOpsZone.seriesWritesOpen(phone: zone("Asia/Shanghai"), zoneSwitch: true, now: winter))
    #expect(L09EventOpsZone.showsZoneRow(zoneSwitch: true))
    #expect(L09EventOpsZone.choices(phone: zone("Asia/Shanghai"), now: winter) == [.phone])
    let body = once(date: "2026-12-13", time: "19:30", phone: "Asia/Shanghai", zoneSwitch: true)
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.startTime == "19:30")
    #expect(body?.timeZoneID == "Asia/Shanghai")
}

@Test func eventOpsZoneOtherPhoneSwitchOnSendsAsPickedWithTheZone() {
    #expect(L09EventOpsZone.seriesWritesOpen(phone: zone("America/Los_Angeles"), zoneSwitch: true, now: winter))
    #expect(L09EventOpsZone.choices(phone: zone("America/Los_Angeles"), now: winter) == [.phone, .china])
    // Nothing is converted: 19:00 on 30 November stays 19:00 on 30 November.
    let body = once(date: "2026-11-30", time: "19:00", phone: "America/Los_Angeles", zoneSwitch: true)
    #expect(body?.startDate == "2026-11-30")
    #expect(body?.startTime == "19:00")
    #expect(body?.timeZoneID == "America/Los_Angeles")
    let china = once(date: "2026-12-13", time: "19:30", phone: "America/Los_Angeles", input: .china, zoneSwitch: true)
    #expect(china?.startTime == "19:30")
    #expect(china?.timeZoneID == "Asia/Shanghai")
}

@Test func eventOpsZoneChinaTimeIsTheOffsetOnThatDay() {
    #expect(L09EventOpsZone.isChinaTime(zone("Asia/Shanghai"), at: winter))
    #expect(L09EventOpsZone.isChinaTime(zone("Asia/Singapore"), at: winter))
    #expect(!L09EventOpsZone.isChinaTime(zone("America/Los_Angeles"), at: winter))
}

// MARK: the sent body

@Test func eventOpsBodyWithoutTheSwitchHasNoZone() {
    let body = once(date: "2026-12-13", time: "19:30", phone: "Asia/Shanghai", zoneSwitch: false)
    #expect(body == L09EventSeriesBody(topicID: 11, recurrence: "ONCE", startDate: "2026-12-13", startTime: "19:30",
                                       occurrenceCount: 1, customDates: nil, capacity: nil, leadMemberID: nil,
                                       waitlistEnabled: true, offerMinutes: 30, timeZoneID: nil))
}

@Test func eventOpsBodyWithTheSwitchCarriesThePickedZone() {
    let body = once(date: "2026-07-20", time: "18:00", phone: "America/New_York", zoneSwitch: true)
    #expect(body == L09EventSeriesBody(topicID: 11, recurrence: "ONCE", startDate: "2026-07-20", startTime: "18:00",
                                       occurrenceCount: 1, customDates: nil, capacity: nil, leadMemberID: nil,
                                       waitlistEnabled: true, offerMinutes: 30, timeZoneID: "America/New_York"))
}

@Test func eventOpsBodyEditingANewYorkSeriesFromLosAngelesSendsNewYork() {
    let body = once(date: "2026-12-28", time: "19:00", phone: "America/Los_Angeles", zoneSwitch: true,
                    editing: true, seriesZone: "America/New_York")
    #expect(body?.timeZoneID == "America/New_York")
    #expect(body?.startDate == "2026-12-28")
    #expect(body?.startTime == "19:00")
    // The dates are picked in the series' zone, not the phone's.
    let pick = L09EventOpsZone.pickZone(input: .phone, phone: zone("America/Los_Angeles"), editing: true, seriesZone: "America/New_York")
    #expect(pick.identifier == "America/New_York")
    // A series without a zone sends none; the server answers TIMEZONE_REQUIRED and the series is read again.
    let bare = once(date: "2026-12-28", time: "19:00", phone: "America/Los_Angeles", zoneSwitch: true, editing: true, seriesZone: nil)
    #expect(bare?.timeZoneID == nil)
    // Without the switch an edit carries no zone.
    let off = once(date: "2026-12-28", time: "19:00", phone: "Asia/Shanghai", zoneSwitch: false, editing: true, seriesZone: "Asia/Shanghai")
    #expect(off?.timeZoneID == nil)
}

@Test func eventOpsBodyRefusesBadValues() {
    #expect(once(date: "2026-02-30", time: "10:00", phone: "Asia/Shanghai", zoneSwitch: false) == nil)
    #expect(once(date: "2026-12-01", time: "24:00", phone: "Asia/Shanghai", zoneSwitch: false) == nil)
}

@Test func eventOpsBodyCustomDatesAreUniqueAndCounted() {
    let body = L09EventOpsBody.series(topicID: 11, recurrence: "CUSTOM_DATES", startDate: "2026-12-13", time: "19:30", count: "4",
                                      customDates: ["2026-12-20", "2026-12-13", "2026-12-20"], capacity: "12", leadMemberID: 5,
                                      waitlist: false, offer: "", zoneName: nil)
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.customDates == ["2026-12-20", "2026-12-13"])
    #expect(body?.occurrenceCount == 2)
    #expect(body?.capacity == 12)
    #expect(body?.leadMemberID == 5)
    #expect(body?.offerMinutes == 30)
}

// MARK: dates

@Test func eventOpsZoneTodayIsInTheGivenZone() {
    #expect(L09EventOpsZone.today(in: zone("America/Los_Angeles"), now: winter) == "2026-12-22")
    #expect(L09EventOpsZone.today(in: zone("Asia/Shanghai"), now: winter) == "2026-12-23")
    #expect(L09EventOpsZone.days(from: "2026-12-30", count: 3) == ["2026-12-30", "2026-12-31", "2027-01-01"])
    #expect(L09EventOpsZone.days(from: "bad", count: 3).isEmpty)
    #expect(L09EventOpsZone.instant(date: "2027-03-14", time: "02:30", zone: zone("America/New_York")) == nil)
}

@Test func eventOpsZoneListsASessionInItsOwnZone() {
    let phone = zone("America/Los_Angeles")
    #expect(L09EventOpsZone.displayZone(sessionZone: nil, phone: phone).identifier == phone.identifier)
    #expect(L09EventOpsZone.displayZone(sessionZone: "Asia/Shanghai", phone: phone).identifier == "Asia/Shanghai")
    #expect(L09EventOpsZone.displayZone(sessionZone: "Europe/Paris", phone: phone).identifier == "Europe/Paris")
    #expect(L09EventOpsZone.displayZone(sessionZone: "Nowhere/Zone", phone: phone).identifier == phone.identifier)
    // QA-437: a session without a zone is Beijing time in the China market, wherever the phone is.
    #expect(L09EventOpsZone.displayZone(sessionZone: nil, phone: phone, market: "CN").identifier == "Asia/Shanghai")
    #expect(L09EventOpsZone.displayZone(sessionZone: nil, phone: phone, market: "US").identifier == phone.identifier)
    #expect(L09EventOpsZone.displayZone(sessionZone: "Europe/Paris", phone: phone, market: "CN").identifier == "Europe/Paris")
    // 2026-12-13 19:30 China time.
    let text = L09EventOpsZone.sessionText(moment("2026-12-13T11:30:00Z"), zone: zone("Asia/Shanghai"), phone: zone("Asia/Shanghai"))
    #expect(text.zh == "12月13日 周日 19:30")
    #expect(text.en == "Sun, Dec 13 19:30")
}

// MARK: the state of a write

private final class Counter: @unchecked Sendable {
    var n = 0
}

private func flow() -> L09EventOpsSubmit {
    let counter = Counter()
    return L09EventOpsSubmit(makeID: { counter.n += 1; return "req-\(counter.n)" })
}

@Test func eventOpsSubmitNoSecondSendWhileBusy() {
    var state = flow()
    let first = state.begin()
    #expect(first == "req-1")
    #expect(state.busy)
    let second = state.begin()
    #expect(second == nil)
}

@Test func eventOpsSubmitMapsEachResult() {
    let cases: [(L09EventOpsWriteResult, L09EventOpsSubmit.Phase)] = [
        (.done(id: 42), .done(id: 42)),
        (.refused(message: "该主题已结束"), .refused(message: "该主题已结束")),
        (.conflict, .conflict),
        (.notConfirmed, .notConfirmed),
        (.network, .network),
        (.signedOut, .signedOut),
        (.unavailable, .unavailable)
    ]
    for (result, phase) in cases {
        var state = flow()
        _ = state.begin()
        state.finish(result)
        #expect(state.phase == phase)
        #expect(!state.busy)
    }
}

@Test func eventOpsSubmitKeepsTheRequestAfterALostAnswer() {
    var state = flow()
    let first = state.begin()
    state.finish(.notConfirmed)
    #expect(state.requestID == first)
    // Nothing is sent again; only 查看结果.
    let again = state.begin()
    #expect(again == nil)
    let checking = state.beginCheck()
    #expect(checking == true)
    #expect(state.busy)
    state.finishCheck(created: false, id: nil)
    #expect(state.phase == .notConfirmed)
    #expect(state.requestID == first)
    state.reset()
    #expect(state.requestID == first)
    let checkingAgain = state.beginCheck()
    #expect(checkingAgain == true)
    state.finishCheck(created: true, id: 7)
    #expect(state.phase == .done(id: 7))
    #expect(state.requestID != first)
}

@Test func eventOpsSubmitSendsAgainWithTheSameRequestWhenTheCheckFindsNothing() {
    var state = flow()
    let first = state.begin()
    state.finish(.notConfirmed)
    let checking = state.beginCheck()
    #expect(checking == true)
    state.checkFoundNothing()
    #expect(state.phase == .idle)
    let again = state.begin()
    #expect(again == first)
}

@Test func eventOpsCancelIsOfferedOnlyBeforeACancelWasSent() {
    var fresh = flow()
    #expect(fresh.offersCancel)
    let results: [L09EventOpsWriteResult] = [.refused(message: "本场已有退款处理中"), .conflict, .notConfirmed, .network, .signedOut]
    for result in results {
        var state = flow()
        _ = state.begin()
        #expect(!state.offersCancel)
        state.finish(result)
        // A refused or unclear cancel offers no second one.
        #expect(!state.offersCancel)
    }
    // Nothing was sent: the row may stay.
    _ = fresh.begin()
    fresh.finish(.unavailable)
    #expect(fresh.offersCancel)
}

@Test func eventOpsReopenedPageWithAHeldCancelShowsPendingConfirmation() {
    // The lock is held from an earlier visit; this page sent nothing yet.
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: true, sentHere: false))
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: false, sentHere: true))
    #expect(!L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: false, sentHere: false))
    // Once the session reads cancelled, 本场已取消 wins.
    #expect(!L09EventOpsSubmit.cancelPendingShown(cancelled: true, lockHeld: true, sentHere: true))
}

@Test func eventOpsCancelThatNeverLeftKeepsTheRow() {
    // prepare failed (no connection, signed out, refused before sending): no lock, 取消本场 stays.
    for result: L09EventOpsWriteResult in [.network, .signedOut, .refused(message: "网络异常"), .unavailable] {
        #expect(L09EventOpsSubmit.cancelStillOffered(after: result))
    }
    // Sent and held, with or without the server's text: 结果待确认.
    for result: L09EventOpsWriteResult in [.pending(message: "本场已有退款处理中"), .pending(message: ""), .notConfirmed, .done(id: nil)] {
        #expect(!L09EventOpsSubmit.cancelStillOffered(after: result))
    }
    var state = flow()
    _ = state.begin()
    state.finish(.pending(message: "本场已有退款处理中"))
    #expect(state.phase == .notConfirmed)
    #expect(!state.offersCancel)
}

@Test func eventOpsServerSentencesInEnglishOnlyWithoutChinese() {
    #expect(L09EventOpsText.hasChinese("这个时间已有一场，请换个时间或直接修改那一场"))
    #expect(L09EventOpsText.hasChinese("requestId 已用于不同系列配置"))
    #expect(!L09EventOpsText.hasChinese("Capacity must be 1-10000"))
    #expect(!L09EventOpsText.hasChinese(""))
}

@Test func eventOpsAnEarlierEventKeepsTheFormWithANewRequest() {
    // 查看结果 found an older stored request created (or released it after 24 hours): the form goes out anew.
    var state = flow()
    let first = state.begin()
    state.finish(.notConfirmed)
    let checking = state.beginCheck()
    #expect(checking == true)
    state.checkFoundNothing()
    state.reset()
    let next = state.begin()
    #expect(next != nil)
    #expect(next != first)
}

@Test func eventOpsSubmitKeepsTheRequestAfterANetworkFailure() {
    var state = flow()
    let first = state.begin()
    state.finish(.network)
    let retry = state.begin()
    #expect(retry == first)
}

@Test func eventOpsSubmitChangesTheRequestAfterARefusal() {
    var state = flow()
    let first = state.begin()
    state.finish(.refused(message: ""))
    let second = state.begin()
    #expect(second != nil)
    #expect(second != first)
    state.finish(.done(id: nil))
    #expect(state.requestID != second)
}

@Test func eventOpsSubmitCheckOnlyAfterNotConfirmed() {
    var state = flow()
    let early = state.beginCheck()
    #expect(early == false)
    _ = state.begin()
    state.finish(.done(id: nil))
    let late = state.beginCheck()
    #expect(late == false)
}

// MARK: first values

@Test func eventOpsLiveSeedHasNoSampleValues() {
    let now = moment("2027-03-02T02:00:00Z")
    let seed = L09EventOpsSeed.live(now: now, zone: zone("America/Los_Angeles"))
    #expect(seed.startDate == "2027-03-01")
    #expect(seed.customDates == ["2027-03-01"])
    #expect(seed != L09EventOpsSeed.prototype)
    #expect(!seed.customDates.contains("2026-12-13"))
    let china = L09EventOpsSeed.live(now: now, zone: zone("Asia/Shanghai"))
    #expect(china.startDate == "2027-03-02")
}

@MainActor @Test func eventOpsDataWithoutWritesSendsNothing() async {
    let data = EventOpsNoWrites()
    let result = await data.l09EventOpsSend(.cancel(activityID: 1, reason: "讲解员临时生病"), clubID: 1, requestID: "r")
    #expect(result == .unavailable)
    let check = await data.l09EventOpsCheck(.cancel(activityID: 1, reason: "讲解员临时生病"), clubID: 1, requestID: "r")
    #expect(check == .unknown)
}

@MainActor private final class EventOpsNoWrites: L09EventOpsData {
    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub> { .empty }
}

// MARK: a date opens its session

@Test func eventOpsDateOpensItsSession() {
    #expect(L09EventOpsSession.target(activityID: 8001, open: nil) == 8001)
    #expect(L09EventOpsSession.target(activityID: 8001, open: 8002) == 8001)
    // The session already open, and a date without an activity, open nothing.
    #expect(L09EventOpsSession.target(activityID: 8001, open: 8001) == nil)
    #expect(L09EventOpsSession.target(activityID: nil, open: nil) == nil)
    #expect(L09EventOpsSession.target(activityID: 0, open: nil) == nil)

    let page = "club-event-ops" + L09EventOpsSession.query(clubID: 12, activityID: 8001, when: "12月13日 周六 19:30 & 1=1")
    let params = OfficeRoutes.params(page)
    #expect(OfficeRoutes.parse(page).id == "club-event-ops")
    #expect(L09Params.clubID(params) == 12)
    #expect(L09Params.int(params, "activityId") == 8001)
    #expect(params["when"] == "12月13日 周六 19:30   1 1")
    // One session is a pushed page; the hub stays a modal task.
    #expect(!OfficeRoutes.opensModally(page))
    #expect(OfficeRoutes.opensModally("club-event-ops"))
    #expect(OfficeRoutes.opensModally("club-event-ops?clubId=12"))
    #expect(!OfficeRoutes.opensModally("club-customers?clubId=12"))
}
