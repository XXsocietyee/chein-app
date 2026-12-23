import CheinRoute
import Foundation
import Testing
@testable import L09ClubOffice

// club-event-ops: the time zone rule, the series body, and the state of a write.

private func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }

private func moment(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

private func once(date: String, time: String, phone: String, input: L09EventOpsZone.Input = .phone,
                  zoneSwitch: Bool = false) -> L09EventSeriesBody? {
    L09EventOpsBody.series(topicID: 11, recurrence: "ONCE", startDate: date, time: time, count: "1", customDates: [date],
                           capacity: "", leadMemberID: nil, waitlist: true, offer: "30", input: input,
                           phone: zone(phone), zoneSwitch: zoneSwitch)
}

// MARK: time zone

@Test func eventOpsZoneMovesLosAngelesWinterToChinaTime() {
    let wire = L09EventOpsZone.wire(date: "2026-11-30", time: "19:00", zone: zone("America/Los_Angeles"), zoneSwitch: false)
    #expect(wire == L09EventOpsZone.Wire(date: "2026-12-01", time: "11:00", timeZoneID: nil))
}

@Test func eventOpsZoneMovesLosAngelesSummerToChinaTime() {
    // July: Pacific daylight time, one hour less between the two.
    let wire = L09EventOpsZone.wire(date: "2026-07-15", time: "19:00", zone: zone("America/Los_Angeles"), zoneSwitch: false)
    #expect(wire == L09EventOpsZone.Wire(date: "2026-07-16", time: "10:00", timeZoneID: nil))
}

@Test func eventOpsZoneMovesNewYorkToChinaTime() {
    let wire = L09EventOpsZone.wire(date: "2026-12-05", time: "09:30", zone: zone("America/New_York"), zoneSwitch: false)
    #expect(wire == L09EventOpsZone.Wire(date: "2026-12-05", time: "22:30", timeZoneID: nil))
}

@Test func eventOpsZoneKeepsShanghaiAsPicked() {
    let wire = L09EventOpsZone.wire(date: "2026-12-13", time: "19:30", zone: zone("Asia/Shanghai"), zoneSwitch: false)
    #expect(wire == L09EventOpsZone.Wire(date: "2026-12-13", time: "19:30", timeZoneID: nil))
}

@Test func eventOpsZoneWithTheSwitchSendsAsPickedWithTheZone() {
    let wire = L09EventOpsZone.wire(date: "2026-11-30", time: "19:00", zone: zone("America/Los_Angeles"), zoneSwitch: true)
    #expect(wire == L09EventOpsZone.Wire(date: "2026-11-30", time: "19:00", timeZoneID: "America/Los_Angeles"))
}

@Test func eventOpsZoneRefusesATimeSkippedByTheClockChange() {
    #expect(L09EventOpsZone.wire(date: "2027-03-14", time: "02:30", zone: zone("America/New_York"), zoneSwitch: false) == nil)
    #expect(L09EventOpsZone.wire(date: "2026-02-30", time: "10:00", zone: zone("Asia/Shanghai"), zoneSwitch: false) == nil)
    #expect(L09EventOpsZone.wire(date: "2026-12-01", time: "24:00", zone: zone("Asia/Shanghai"), zoneSwitch: false) == nil)
}

@Test func eventOpsZoneChinaTimeIsTheOffsetOnThatDay() {
    let now = moment("2026-12-23T00:06:20Z")
    #expect(L09EventOpsZone.isChinaTime(zone("Asia/Shanghai"), at: now))
    #expect(L09EventOpsZone.isChinaTime(zone("Asia/Singapore"), at: now))
    #expect(!L09EventOpsZone.isChinaTime(zone("America/Los_Angeles"), at: now))
    #expect(!L09EventOpsZone.showsZoneRow(phone: zone("Asia/Shanghai"), now: now))
    #expect(L09EventOpsZone.showsZoneRow(phone: zone("America/New_York"), now: now))
}

@Test func eventOpsZoneOffersEveryPatternOnlyInChinaTimeOrWithTheSwitch() {
    let now = moment("2026-12-23T00:06:20Z")
    #expect(L09EventOpsZone.offersAllPatterns(phone: zone("Asia/Shanghai"), zoneSwitch: false, now: now))
    #expect(!L09EventOpsZone.offersAllPatterns(phone: zone("America/Los_Angeles"), zoneSwitch: false, now: now))
    #expect(L09EventOpsZone.offersAllPatterns(phone: zone("America/Los_Angeles"), zoneSwitch: true, now: now))
}

@Test func eventOpsZoneTodayIsInTheGivenZone() {
    let now = moment("2026-12-23T00:06:20Z")
    #expect(L09EventOpsZone.today(in: zone("America/Los_Angeles"), now: now) == "2026-12-22")
    #expect(L09EventOpsZone.today(in: zone("Asia/Shanghai"), now: now) == "2026-12-23")
    #expect(L09EventOpsZone.days(from: "2026-12-30", count: 3) == ["2026-12-30", "2026-12-31", "2027-01-01"])
    #expect(L09EventOpsZone.days(from: "bad", count: 3).isEmpty)
}

@Test func eventOpsZoneListsASessionInItsOwnZoneOnlyWhenItIsNotChinaTime() {
    let phone = zone("America/Los_Angeles")
    #expect(L09EventOpsZone.displayZone(sessionZone: nil, phone: phone).identifier == phone.identifier)
    #expect(L09EventOpsZone.displayZone(sessionZone: "Asia/Shanghai", phone: phone).identifier == phone.identifier)
    #expect(L09EventOpsZone.displayZone(sessionZone: "Europe/Paris", phone: phone).identifier == "Europe/Paris")
    #expect(L09EventOpsZone.displayZone(sessionZone: "Nowhere/Zone", phone: phone).identifier == phone.identifier)
    // 2026-12-13 19:30 China time.
    let text = L09EventOpsZone.sessionText(moment("2026-12-13T11:30:00Z"), zone: zone("Asia/Shanghai"), phone: zone("Asia/Shanghai"))
    #expect(text.zh == "12月13日 周日 19:30")
    #expect(text.en == "Sun, Dec 13 19:30")
}

// MARK: series body (单次)

@Test func eventOpsBodyOnceFromLosAngelesInWinter() {
    let body = once(date: "2026-11-30", time: "19:00", phone: "America/Los_Angeles")
    #expect(body?.startDate == "2026-12-01")
    #expect(body?.startTime == "11:00")
    #expect(body?.recurrence == "ONCE")
    #expect(body?.occurrenceCount == 1)
    #expect(body?.customDates == nil)
    #expect(body?.capacity == nil)
    #expect(body?.leadMemberID == nil)
    #expect(body?.timeZoneID == nil)
}

@Test func eventOpsBodyOnceFromLosAngelesInJuly() {
    let body = once(date: "2026-07-15", time: "19:00", phone: "America/Los_Angeles")
    #expect(body?.startDate == "2026-07-16")
    #expect(body?.startTime == "10:00")
    #expect(body?.timeZoneID == nil)
}

@Test func eventOpsBodyOnceFromNewYork() {
    let body = once(date: "2026-12-05", time: "09:30", phone: "America/New_York")
    #expect(body?.startDate == "2026-12-05")
    #expect(body?.startTime == "22:30")
}

@Test func eventOpsBodyOnceFromShanghai() {
    let body = once(date: "2026-12-13", time: "19:30", phone: "Asia/Shanghai")
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.startTime == "19:30")
    #expect(body?.timeZoneID == nil)
}

@Test func eventOpsBodyChinaTimeChosenOnAnAmericanPhoneIsSentAsPicked() {
    let body = once(date: "2026-12-13", time: "19:30", phone: "America/Los_Angeles", input: .china)
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.startTime == "19:30")
    #expect(body?.timeZoneID == nil)
}

@Test func eventOpsBodySwitchOnAndOff() {
    let on = once(date: "2026-11-30", time: "19:00", phone: "America/Los_Angeles", zoneSwitch: true)
    #expect(on?.startDate == "2026-11-30")
    #expect(on?.startTime == "19:00")
    #expect(on?.timeZoneID == "America/Los_Angeles")
    let chinaOn = once(date: "2026-12-13", time: "19:30", phone: "America/Los_Angeles", input: .china, zoneSwitch: true)
    #expect(chinaOn?.timeZoneID == "Asia/Shanghai")
    let off = once(date: "2026-11-30", time: "19:00", phone: "America/Los_Angeles", zoneSwitch: false)
    #expect(off?.timeZoneID == nil)
}

@Test func eventOpsBodyCustomDatesAreUniqueAndCounted() {
    let body = L09EventOpsBody.series(topicID: 11, recurrence: "CUSTOM_DATES", startDate: "2026-12-13", time: "19:30", count: "4",
                                      customDates: ["2026-12-20", "2026-12-13", "2026-12-20"], capacity: "12", leadMemberID: 5,
                                      waitlist: false, offer: "", input: .phone, phone: zone("Asia/Shanghai"), zoneSwitch: false)
    #expect(body?.startDate == "2026-12-13")
    #expect(body?.customDates == ["2026-12-20", "2026-12-13"])
    #expect(body?.occurrenceCount == 2)
    #expect(body?.capacity == 12)
    #expect(body?.leadMemberID == 5)
    #expect(body?.offerMinutes == 30)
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
    let seed = L09EventOpsSeed.live(now: now, zone: zone("America/Los_Angeles"), allPatterns: false)
    #expect(seed.startDate == "2027-03-01")
    #expect(seed.customDates == ["2027-03-01"])
    #expect(seed.recurrence == "ONCE")
    #expect(seed.count == "1")
    #expect(seed != L09EventOpsSeed.prototype)
    #expect(!seed.customDates.contains("2026-12-13"))
    let china = L09EventOpsSeed.live(now: now, zone: zone("Asia/Shanghai"), allPatterns: true)
    #expect(china.startDate == "2027-03-02")
    #expect(china.recurrence == "WEEKLY")
}

@MainActor @Test func eventOpsDataWithoutWritesSendsNothing() async {
    let data = EventOpsNoWrites()
    let result = await data.l09EventOpsSend(.cancel(activityID: 1, reason: "讲解员临时生病"), clubID: 1, requestID: "r")
    #expect(result == .unavailable)
    let check = await data.l09EventOpsCheck(clubID: 1, topicID: 1)
    #expect(check == .readList)
}

@MainActor private final class EventOpsNoWrites: L09EventOpsData {
    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub> { .empty }
}
