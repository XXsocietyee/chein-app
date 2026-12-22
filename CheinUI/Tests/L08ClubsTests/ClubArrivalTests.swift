import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L08Clubs

// Round 4 · invitation and arrival: which form at which time, each server answer to its words, no stamp without a
// yes, the six-character rule, and the count never moving before the answer.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

/// A wall-clock time in Shanghai as an instant.
private func sh(_ text: String) -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = shanghai
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.date(from: text)!
}

// MARK: form of the page

@Test func formFollowsTheClock() {
    let start = sh("2026-12-25 19:30")
    let end = sh("2026-12-25 21:30")
    #expect(ClubArrivalClock.form(now: sh("2026-12-25 18:59"), start: start, end: end, switchOn: true) == .invitation)
    #expect(ClubArrivalClock.form(now: sh("2026-12-25 19:00"), start: start, end: end, switchOn: true) == .arrival)
    #expect(ClubArrivalClock.form(now: sh("2026-12-25 21:29"), start: start, end: end, switchOn: true) == .arrival)
    #expect(ClubArrivalClock.form(now: sh("2026-12-25 21:30"), start: start, end: end, switchOn: true) == .over)
}

@Test func switchOffNeverShowsTheStamp() {
    let start = sh("2026-12-25 19:30")
    #expect(ClubArrivalClock.form(now: sh("2026-12-25 19:40"), start: start, end: nil, switchOn: false) == .invitation)
    #expect(ClubArrivalClock.form(now: sh("2026-12-26 00:00"), start: start, end: nil, switchOn: false) == .over)
}

@Test func endedOrCancelledIsOver() {
    let start = sh("2026-12-25 19:30")
    #expect(ClubArrivalClock.form(now: sh("2026-12-20 10:00"), start: start, end: nil, cancelled: true, switchOn: true) == .over)
    #expect(ClubArrivalClock.form(now: sh("2026-12-20 10:00"), start: start, end: nil, ended: true, switchOn: true) == .over)
    #expect(ClubArrivalClock.form(now: sh("2026-12-20 10:00"), start: nil, end: nil, switchOn: true) == .invitation)
}

@Test func acrossMidnight() {
    // Starts 23:50 on new year's eve, no end time: the server closes 4 hours later, on the next day.
    let start = sh("2026-12-31 23:50")
    #expect(ClubArrivalClock.form(now: sh("2026-12-31 23:19"), start: start, end: nil, switchOn: true) == .invitation)
    #expect(ClubArrivalClock.form(now: sh("2026-12-31 23:20"), start: start, end: nil, switchOn: true) == .arrival)
    #expect(ClubArrivalClock.form(now: sh("2027-01-01 03:49"), start: start, end: nil, switchOn: true) == .arrival)
    #expect(ClubArrivalClock.form(now: sh("2027-01-01 03:50"), start: start, end: nil, switchOn: true) == .over)
    // An end before the start is ignored (the 4-hour rule applies).
    #expect(ClubArrivalClock.closes(start: start, end: sh("2026-12-31 22:00")) == sh("2027-01-01 03:50"))
    #expect(ClubArrivalClock.nextChange(now: sh("2026-12-31 22:00"), start: start, end: nil) == sh("2026-12-31 23:20"))
    #expect(ClubArrivalClock.nextChange(now: sh("2027-01-01 01:00"), start: start, end: nil) == sh("2027-01-01 03:50"))
    #expect(ClubArrivalClock.nextChange(now: sh("2027-01-01 05:00"), start: start, end: nil) == nil)
}

@Test func anotherTimeZoneOnThePhone() {
    // The form compares instants only; the time shown uses the event's zone, else the phone's.
    #expect(ClubArrivalClock.zone(event: shanghai) == shanghai)
    #expect(ClubArrivalClock.zone(event: nil) == TimeZone.current)
    let start = sh("2026-12-25 19:30")
    // 03:05 in Los Angeles is 19:05 in Shanghai: the same instant, the same form.
    #expect(ClubArrivalClock.time(sh("2026-12-25 19:05"), zone: TimeZone(identifier: "America/Los_Angeles")!) == "03:05")
    let now = sh("2026-12-25 19:05")
    #expect(ClubArrivalClock.form(now: now, start: start, end: nil, switchOn: true) == .arrival)
    // The time on the stamp is the event's clock, not the phone's.
    #expect(ClubArrivalClock.time(sh("2026-12-25 19:12"), zone: shanghai) == "19:12")
    #expect(ClubArrivalClock.day(sh("2026-12-25 19:12"), zone: shanghai) == "12.25")
    #expect(ClubArrivalClock.time(sh("2026-12-25 19:12"), zone: TimeZone(identifier: "UTC")!) == "11:12")
}

// MARK: server answers → words

@Test func errorCodesMapToAnswers() {
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_TOO_FAR", distanceM: 1400, radiusM: 200) == .tooFar(metres: 1200))
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_TOO_EARLY", opensAt: sh("2026-12-25 19:00")) == .tooEarly(opensAt: sh("2026-12-25 19:00")))
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_CLOSED") == .ended)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_NOT_ELIGIBLE") == .notSignedUp)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_LOCATION_INACCURATE") == .positionUnclear)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_LOCATION_INVALID") == .positionUnclear)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_MEETING_POINT_MISSING") == .positionUnclear)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_CODE_INVALID") == .wrongCode)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_EVENT_UNAVAILABLE") == .notOpen)
    #expect(ClubArrivalAnswer.from(errorCode: nil, httpCode: 404) == .notOpen)
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_NOT_RECORDED") == .failed)
    #expect(ClubArrivalAnswer.from(errorCode: "SOMETHING_NEW") == .failed)
}

@Test func onlyTheYesIsAYes() {
    let answers: [ClubArrivalAnswer] = [.tooFar(metres: 10), .tooEarly(opensAt: nil), .positionUnclear, .noPermission, .ended,
                                        .notSignedUp, .wrongCode, .offline, .signedOut, .notOpen, .failed, .noAnswer, .tooFar(metres: nil)]
    for answer in answers { #expect(!answer.isYes) }
    #expect(ClubArrivalAnswer.stamped(ClubArrivalStamp(at: Date(), visits: 1)).isYes)
}

@Test func eachAnswerHasItsWords() {
    let place = CheinCopy(zh: "外白渡桥北堍", en: "Garden Bridge")
    let start = CheinCopy(zh: "周五 19:30", en: "Fri 19:30")
    func words(_ answer: ClubArrivalAnswer?) -> ClubArrivalWords { ClubArrivalWords.of(answer, place: place, startLine: start, zone: shanghai) }

    #expect(words(nil).title.zh == "按住盖章")
    #expect(words(nil).action == nil)
    let yes = words(.stamped(ClubArrivalStamp(at: sh("2026-12-25 19:12"), visits: 7)))
    #expect(yes.title.zh == "你到了")
    #expect(yes.detail.zh == "19:12 · 第 7 次亲临现场")
    #expect(words(.tooFar(metres: 1200)).detail.zh == "还差 1.2 公里")
    #expect(words(.tooFar(metres: 1200)).title.zh == "未到集合点")
    #expect(words(.tooFar(metres: 1200)).action == .meetingPoint)
    #expect(words(.tooFar(metres: 80)).detail.zh == "还差 80 米")
    #expect(words(.tooEarly(opensAt: sh("2026-12-25 19:00"))).title.zh == "19:00 开放")
    #expect(words(.tooEarly(opensAt: nil)).title.zh == "未开始")
    #expect(words(.positionUnclear).action == .code)
    #expect(words(.noPermission).action == .code)
    #expect(words(.ended).action == .nextEvent)
    #expect(words(.notSignedUp).action == .invitation)
    #expect(words(.offline).title.zh == "网络异常")
    #expect(words(.offline).action == .retry)
    #expect(words(.wrongCode).title.zh == "签到码错误")
    #expect(words(.signedOut).action == .login)
    #expect(words(.failed).action == .retry)
}

@MainActor
@Test func noRegisteredSourceMeansOffAndNoStamp() async {
    let source = ClubArrivalSources.current(hosted: true)
    #expect(await source.isOpen() == false)
    #expect(await ClubArrivalCheck.run(source: source, eventID: "1") == .notOpen)
    #expect(await source.checkIn(eventID: "1", code: "K7Q3MZ") == .notOpen)
}

// MARK: six characters

@Test func sixCharacterRule() {
    #expect(ClubArrivalCode.clean("k7q-3mz") == "K7Q3MZ")
    #expect(ClubArrivalCode.clean(" K7 Q3 MZ ") == "K7Q3MZ")
    #expect(ClubArrivalCode.clean("K7Q3MZXX") == "K7Q3MZ")
    #expect(ClubArrivalCode.clean("K7！Q3·MZ") == "K7Q3MZ")
    #expect(ClubArrivalCode.clean("ｋ７") == "")
    #expect(ClubArrivalCode.isComplete("K7Q3M") == false)
    #expect(ClubArrivalCode.isComplete("k7q3-mz") == true)
}

@Test func onlySignedUpPeopleGetTheCode() {
    #expect(ClubArrivalCode.offered(signedUp: false, answer: nil) == false)
    #expect(ClubArrivalCode.offered(signedUp: true, answer: nil) == true)
    #expect(ClubArrivalCode.offered(signedUp: true, answer: .offline) == true)
    #expect(ClubArrivalCode.offered(signedUp: true, answer: .notSignedUp) == false)
    #expect(ClubArrivalCode.offered(signedUp: true, answer: .stamped(ClubArrivalStamp(at: Date(), visits: 1))) == false)
}

// MARK: 我去

@Test func countNeverChangesBeforeTheAnswer() {
    var rsvp = ClubArrivalRSVP(going: 12, mine: false)
    #expect(rsvp.ask() == true)
    #expect(rsvp.going == 12)
    #expect(rsvp.mine == false)
    #expect(rsvp.waiting)
    #expect(rsvp.ask() == false) // a second tap while waiting sends nothing
    rsvp.apply(.refused)
    #expect(rsvp.going == 12)
    #expect(rsvp.mine == false)
    #expect(rsvp.waiting == false)
    #expect(rsvp.ask() == true)
    rsvp.apply(.accepted(going: 13, mine: true, queued: false))
    #expect(rsvp.going == 13)
    #expect(rsvp.mine)
    #expect(rsvp.free(cap: 20) == 7)
}

@Test func theServerNumberWinsOverCounting() {
    var rsvp = ClubArrivalRSVP(going: 12, mine: false)
    _ = rsvp.ask()
    // Someone else signed up meanwhile: the page shows the server's 14, not 12 + 1.
    rsvp.apply(.accepted(going: 14, mine: true, queued: false))
    #expect(rsvp.going == 14)
    #expect(ClubArrivalRSVP(going: 25, mine: false).free(cap: 20) == 0)
    #expect(ClubArrivalRSVP(going: nil, mine: false).free(cap: 20) == nil)
}

// MARK: review on #770

@Test func notGoingAsksFirstWhenItCantBeTakenBack() {
    let free = ClubArrivalRSVP(going: 13, mine: true)
    #expect(free.undoNeedsAsking(paid: false) == false)
    #expect(free.undoNeedsAsking(paid: true))
    // Free event, full, people waiting: the place goes to the first of them for good.
    let waiting = ClubArrivalRSVP(going: 20, mine: true, queue: 2)
    #expect(waiting.undoNeedsAsking(paid: false))
    // Not going yourself: nothing to give away.
    #expect(ClubArrivalRSVP(going: 20, mine: false, queue: 2).undoNeedsAsking(paid: true) == false)
}

@Test func waitlistComesFromTheAnswer() {
    var rsvp = ClubArrivalRSVP(going: 20, mine: true, queue: 2)
    _ = rsvp.ask()
    #expect(rsvp.queue == 2)
    rsvp.apply(.accepted(going: 20, mine: false, queued: false, waiting: 1))
    #expect(rsvp.going == 20)
    #expect(rsvp.queue == 1)
    #expect(rsvp.mine == false)
}

#if DEBUG
@MainActor
@Test func sampleGivesThePlaceToTheFirstWaiting() async {
    let reply = await ClubArrivalSampleRSVP.answer(.undo, to: ClubArrivalRSVP(going: 20, mine: true, queue: 2))
    #expect(reply == .accepted(going: 20, mine: false, queued: false, waiting: 1))
    let free = await ClubArrivalSampleRSVP.answer(.undo, to: ClubArrivalRSVP(going: 13, mine: true))
    #expect(free == .accepted(going: 12, mine: false, queued: false, waiting: 0))
}
#endif

// MARK: review on #777

@Test func liveRepliesGoToTheTopicPage() {
    #expect(ClubArrivalReplyPlace.of(live: true) == .topicPage)
    #expect(ClubArrivalReplyPlace.of(live: false) == .here)
    #expect(ClubArrivalReplyPlace.of(live: true, rsvpWrite: true) == .here)
    // The terms line only where the reply is really sent.
    #expect(ClubArrivalReplyPlace.topicPage.showsTerms == false)
    #expect(ClubArrivalReplyPlace.here.showsTerms)
}

@Test func aRefusedReplyIsSaidOnce() {
    var rsvp = ClubArrivalRSVP(going: 12, mine: false)
    #expect(rsvp.refused == false)
    _ = rsvp.ask()
    rsvp.apply(.refused)
    #expect(rsvp.refused)
    #expect(rsvp.going == 12)
    // The next tap clears the line; an accepted answer never shows it.
    _ = rsvp.ask()
    #expect(rsvp.refused == false)
    rsvp.apply(.accepted(going: 13, mine: true, queued: false))
    #expect(rsvp.refused == false)
}

@Test func aNewYorkClubReadsItsOwnHour() {
    let newYork = TimeZone(identifier: "America/New_York")!
    // 19:00 in New York is 08:00 the next morning in Shanghai.
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = newYork
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    let opens = formatter.date(from: "2026-12-25 19:00")!
    let words = ClubArrivalWords.of(.tooEarly(opensAt: opens), place: CheinCopy(zh: "", en: ""), startLine: CheinCopy(zh: "", en: ""),
                                    zone: ClubArrivalClock.zone(event: newYork))
    #expect(words.title.zh == "19:00 开放")
    #expect(ClubArrivalClock.time(opens, zone: shanghai) == "08:00")
    let stamp = ClubArrivalWords.of(.stamped(ClubArrivalStamp(at: opens, visits: 2)), place: CheinCopy(zh: "", en: ""),
                                    startLine: CheinCopy(zh: "", en: ""), zone: newYork)
    #expect(stamp.detail.zh == "19:00 · 第 2 次亲临现场")
}

@Test func releaseAlwaysEmptiesTheRing() {
    #expect(ClubArrivalHold.target(pressing: true, canHold: true) == 1)
    // A press while the request runs (or after a yes) does not fill the ring…
    #expect(ClubArrivalHold.target(pressing: true, canHold: false) == nil)
    // …but a release always empties it, so the next hold fills from 0.
    #expect(ClubArrivalHold.target(pressing: false, canHold: false) == 0)
    #expect(ClubArrivalHold.target(pressing: false, canHold: true) == 0)
}

// MARK: the club-loop layer of batch 10

@MainActor
@Test func loopOutcomesMapToAnswers() {
    let at = Date(timeIntervalSince1970: 1_798_197_120)
    func stamp(at: Date?, count: Int?) -> L08CheckinStamp {
        L08CheckinStamp(activityID: 1, eventName: "", clubName: "", city: "", method: "SELF_GPS", distanceM: 37, accuracyM: 18,
                        alreadyCheckedIn: false, checkedInAt: at, inPersonCount: count, remainingToNext: 3, newlyUnlocked: [])
    }
    let copy = CheinCopy(zh: "", en: "")
    #expect(ClubArrivalLoop.answer(.checkedIn(stamp(at: at, count: 7))) == .stamped(ClubArrivalStamp(at: at, visits: 7, remainingToNext: 3)))
    // The server stamped: a yes, with only what came.
    #expect(ClubArrivalLoop.answer(.checkedIn(stamp(at: nil, count: 7))) == .stamped(ClubArrivalStamp(at: nil, visits: 7, remainingToNext: 3)))
    #expect(ClubArrivalLoop.answer(.checkedIn(stamp(at: at, count: nil))) == .stamped(ClubArrivalStamp(at: at, visits: nil, remainingToNext: 3)))
    #expect(ClubArrivalLoop.answer(.tooFar(distanceM: 1400, message: copy)) == .tooFar(metres: 1200))
    #expect(ClubArrivalLoop.answer(.tooEarly(opensAt: at, message: copy)) == .tooEarly(opensAt: at))
    #expect(ClubArrivalLoop.answer(.noLocation) == .positionUnclear)
    #expect(ClubArrivalLoop.answer(.inaccurate(accuracyM: 350)) == .positionUnclear)
    #expect(ClubArrivalLoop.answer(.off) == .notOpen)
    #expect(ClubArrivalLoop.answer(.signedOut) == .signedOut)
    #expect(ClubArrivalLoop.answer(.rejected(code: "CHECKIN_CODE_INVALID", message: copy)) == .wrongCode)
    #expect(ClubArrivalLoop.answer(.rejected(code: "CHECKIN_NOT_ELIGIBLE", message: copy)) == .notSignedUp)
    #expect(ClubArrivalLoop.answer(.rejected(code: "CHECKIN_CLOSED", message: copy)) == .ended)
    #expect(ClubArrivalLoop.answer(.unknown(message: copy)) == .noAnswer)
}

// MARK: review on #777: never say more than the server did

private let shanghaiZone = TimeZone(identifier: "Asia/Shanghai")!
private func say(_ answer: ClubArrivalAnswer) -> ClubArrivalWords {
    ClubArrivalWords.of(answer, place: CheinCopy(zh: "外白渡桥北堍", en: "Garden Bridge"), startLine: CheinCopy(zh: "", en: ""), zone: shanghaiZone)
}

@MainActor
@Test func tooFarWithoutADistanceInventsNone() {
    let copy = CheinCopy(zh: "", en: "")
    #expect(ClubArrivalLoop.answer(.tooFar(distanceM: nil, message: copy)) == .tooFar(metres: nil))
    #expect(ClubArrivalAnswer.from(errorCode: "CHECKIN_TOO_FAR") == .tooFar(metres: nil))
    let words = say(.tooFar(metres: nil))
    #expect(words.title.zh == "未到集合点")
    #expect(words.title.en == "Not at the meeting point")
    // No distance, no line: nothing is invented.
    #expect(words.detail.zh == "")
    #expect(words.action == .meetingPoint)
}

@Test func checkedInWithoutACountIsStillAYes() {
    let at = Date(timeIntervalSince1970: 1_798_197_120) // 19:12 in Shanghai
    let words = say(.stamped(ClubArrivalStamp(at: at, visits: nil)))
    #expect(ClubArrivalAnswer.stamped(ClubArrivalStamp(at: at, visits: nil)).isYes)
    #expect(words.title.zh == "你到了")
    #expect(words.detail.zh == "19:12")
}

@Test func checkedInWithoutATimeIsStillAYes() {
    #expect(say(.stamped(ClubArrivalStamp(at: nil, visits: 7))).title.zh == "你到了")
    #expect(say(.stamped(ClubArrivalStamp(at: nil, visits: 7))).detail.zh == "第 7 次亲临现场")
    #expect(say(.stamped(ClubArrivalStamp(at: nil, visits: nil))).detail.zh == "")
    #expect(say(.stamped(ClubArrivalStamp(at: Date(timeIntervalSince1970: 1_798_197_120), visits: 7))).detail.zh == "19:12 · 第 7 次亲临现场")
}

@Test func noAnswerIsNotARefusal() {
    #expect(say(.noAnswer).title.zh == "未确认")
    #expect(say(.noAnswer).title.en == "Not confirmed")
    #expect(say(.noAnswer).action == .retry)
    #expect(say(.failed).title.zh == "未成功，请重试")
    #expect(ClubArrivalCode.offered(signedUp: true, answer: .noAnswer))
}

/// The club-loop layer answering "sent, nothing came back" to both check-ins.
@MainActor
private final class SilentLoop: L08ClubLoopData {
    func isOn(_ feature: L08ClubLoopFeature) async -> Bool { true }
    func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp> { .loading }
    func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp> { .off }
    func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]> { .loading }
    func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription> { .loading }
    func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { .off }
    func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { .off }
    func checkIn(activityID: Int) async -> L08CheckinOutcome { .unknown(message: CheinCopy(zh: "", en: "")) }
    func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome { .unknown(message: CheinCopy(zh: "", en: "")) }
    func medals() async -> CheinLoad<L08MedalBoard> { .loading }
}

@MainActor
@Test func unknownAfterAHoldAndAfterACode() async {
    let loop = ClubArrivalLoop(SilentLoop())
    #expect(await ClubArrivalCheck.run(source: loop, eventID: "100") == .noAnswer)
    #expect(await loop.checkIn(eventID: "100", code: "K7Q3MZ") == .noAnswer)
}
