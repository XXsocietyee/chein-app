import Foundation
import Testing
import CheinDesign
@testable import L08Clubs

// club-calendar (ui2-1222 round 5): the rules behind the date pictures (ClubDatesRules.swift).

private func date(_ text: String) -> Date {
    guard let value = L08MeetDate.parse(text) else { fatalError("bad date \(text)") }
    return value
}

private func item(_ id: String, start: String?, reply: L08MeetEvent.Reply? = nil, cancelled: Bool = false,
                  ended: Bool = false, day: String = "", attended: Bool? = nil, place: String = "外白渡桥北堍") -> ClubDatesItem {
    let when = start.map(date)
    let event = L08MeetEvent(
        id: id, title: CheinCopy(zh: "外滩夜行", en: "Bund night walk"), cover: "", month: "", day: day,
        dateLine: CheinCopy(zh: "", en: ""), timeLine: CheinCopy(zh: "", en: ""), rowLine: CheinCopy(zh: "", en: ""),
        place: CheinCopy(zh: place, en: place.isEmpty ? "" : "Garden Bridge"), address: CheinCopy(zh: "", en: ""),
        going: nil, cap: nil, ended: ended, reply: reply, start: when, end: nil, topicState: "club-session"
    )
    // Shown in Shanghai, as an event the server sends with "Asia/Shanghai": the checks do not move with the Mac's zone.
    return ClubDatesItem(event: event, cancelled: cancelled, attended: attended, timeZone: TimeZone(identifier: "Asia/Shanghai"))
}

private let now = date("2026-12-22 09:41")

@Test func clubDatesTwoDigitsAlways() {
    #expect(ClubDatesRules.twoDigits("9") == "09")
    #expect(ClubDatesRules.twoDigits("09") == "09")
    #expect(ClubDatesRules.twoDigits("25") == "25")
    #expect(ClubDatesRules.twoDigits("") == "")
    #expect(ClubDatesRules.twoDigits("32") == "")
    #expect(ClubDatesRules.day(item("a", start: "2027-01-09 08:30")) == "09")
    #expect(ClubDatesRules.day(item("b", start: nil, day: "3")) == "03")
}

@Test func clubDatesMonthHeadingsAcrossAYearChange() {
    let list = [
        item("jan", start: "2027-01-09 08:30"),
        item("dec25", start: "2026-12-25 19:30"),
        item("dec27", start: "2026-12-27 14:00"),
        item("nextDec", start: "2027-12-24 19:00"),
        item("undated", start: nil)
    ]
    let sections = ClubDatesRules.sections(list, now: now)
    #expect(sections.map(\.title.zh) == ["12月", "1月", "2027年12月", "时间待定"])
    #expect(sections[0].items.map(\.id) == ["dec25", "dec27"])
    #expect(sections[1].items.map(\.id) == ["jan"])
    #expect(sections[3].items.map(\.id) == ["undated"])
    #expect(sections[1].title.en == "January")
    #expect(sections[2].title.en == "December 2027")
}

@Test func clubDatesOrder() {
    let list = [item("c", start: "2027-01-23 19:00"), item("a", start: "2026-12-25 19:30"), item("b", start: "2026-12-27 14:00")]
    #expect(ClubDatesRules.sections(list, now: now).flatMap(\.items).map(\.id) == ["a", "b", "c"])
    let past = [item("p2", start: "2026-12-05 10:00", ended: true), item("p1", start: "2026-12-18 19:30", ended: true)]
    #expect(ClubDatesRules.pastOrder(past).map(\.id) == ["p1", "p2"])
}

@Test func clubDatesWhichEventsCanBeTicked() {
    let fixed = item("a", start: "2026-12-25 19:30")
    let noTime = item("b", start: nil)
    let cancelled = item("c", start: "2026-12-27 14:00", cancelled: true)
    let ended = item("d", start: "2026-12-18 19:30", ended: true)
    #expect(ClubDatesRules.canAdd(fixed))
    #expect(!ClubDatesRules.canAdd(noTime))
    #expect(!ClubDatesRules.canAdd(cancelled))
    #expect(!ClubDatesRules.canAdd(ended))
    #expect(ClubDatesRules.initialPicks([fixed, noTime, cancelled]) == ["a"])
    #expect(ClubDatesRules.addTitle(3).zh == "添加 3 场")
    #expect(ClubDatesRules.addTitle(0).zh == "选择活动")
    #expect(ClubDatesRules.when(noTime).zh == "时间待定")
}

@Test func clubDatesTextForEveryAnswer() {
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .going))?.zh == "我去")
    // club-event knows only 我去: interested says nothing and has no colour.
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .interested)) == nil)
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30")) == nil)
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .going, cancelled: true))?.zh == "已取消")
    // Only what is certain has colour.
    #expect(ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .going)))
    #expect(!ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .interested)))
    #expect(!ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .going, cancelled: true)))
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: true))?.zh == "已参加")
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: false)) == nil)
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: nil)) == nil)
}

@Test func clubDatesButtonReadsTheFullSentence() {
    let going = item("a", start: "2026-12-25 19:30", reply: .going)
    #expect(ClubDatesRules.label(going).zh == "外滩夜行，12月25日，周五 19:30，外白渡桥北堍，我去")
    let past = item("p", start: "2026-12-18 19:30", ended: true, attended: true)
    #expect(ClubDatesRules.pastLabel(past).zh == "外滩夜行，12月18日 周五，已参加")
}

@Test func clubDatesTwoEventsOnOneDayStaySeparate() {
    let early = item("a", start: "2026-12-27 14:00")
    let late = item("b", start: "2026-12-27 21:00", reply: .going)
    let sections = ClubDatesRules.sections([late, early], now: now)
    #expect(sections.count == 1)
    #expect(sections[0].items.map(\.id) == ["a", "b"])
    #expect(ClubDatesRules.day(early) == ClubDatesRules.day(late))
    #expect(ClubDatesRules.label(early).zh != ClubDatesRules.label(late).zh)
    #expect(ClubDatesRules.label(late).zh.hasPrefix("外滩夜行"))
}

@Test func clubDatesOpenTheOneEventPage() {
    #expect(ClubDatesRules.eventState(item("a", start: "2026-12-25 19:30", reply: .going)) == "going")
    #expect(ClubDatesRules.eventState(item("a", start: "2026-12-25 19:30")) == "normal")
    #expect(ClubDatesRules.eventState(item("a", start: "2026-12-25 19:30", reply: .interested)) == "normal")
    #expect(ClubDatesRules.eventState(item("a", start: "2026-12-25 19:30", reply: .going, cancelled: true)) == "cancelled")
    #expect(ClubDatesRules.eventState(item("p", start: "2026-12-18 19:30", ended: true)) == "ended")
}

@Test func clubDatesNoSubscriptionWordingLeft() throws {
    let here = URL(fileURLWithPath: #filePath)
    let sources = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L08Clubs")
    var texts: [String] = []
    for name in ["ClubDatesRules.swift", "ClubDatesViews.swift"] {
        texts.append(try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8))
    }
    let pages = try String(contentsOf: sources.appendingPathComponent("L08MeetupPages.swift"), encoding: .utf8)
    let start = try #require(pages.range(of: "struct ClubCalendarPage"))
    let end = try #require(pages.range(of: "extension L08MeetSource", range: start.upperBound..<pages.endIndex))
    texts.append(String(pages[start.lowerBound..<end.lowerBound]))
    // Every string literal the page can show.
    let literal = try NSRegularExpression(pattern: "\"([^\"\\\\]|\\\\.)*\"")
    for text in texts {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        for match in literal.matches(in: text, range: range) {
            let value = (text as NSString).substring(with: match.range)
            #expect(!value.contains("订阅"), "subscription wording: \(value)")
            #expect(!value.contains("Subscri"), "subscription wording: \(value)")
        }
    }
    #expect(!texts[2].contains("@AppStorage(\"l08.calendar.subscribed\")"))
}

// MARK: Mapping prepared for POST /api/club/calendar/sessions (review on #792 / #794)

private func row(_ id: Int, _ start: String, end: String? = nil, state: ClubDatesSession.State = .published, cover: String? = nil,
                 place: String? = nil, reply: String? = nil, attended: Bool? = nil, zone: String? = nil,
                 startAt: String? = nil) -> ClubDatesSession {
    ClubDatesSession(activityID: id, name: "外滩夜行", startDate: start, endDate: end, state: state, coverURL: cover,
                     placeName: place, myReply: reply, attended: attended, timeZone: zone, startAt: startAt)
}

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!

@Test func clubDatesSessionFieldsMapIntoTheItem() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    let coming = try #require(ClubDatesSessions.item(row(11, "2026-12-25 19:30:00", end: "2026-12-25 21:30:00",
                                                         cover: "https://img.example/a.jpg", place: "外白渡桥北堍",
                                                         reply: "GOING", zone: "Asia/Shanghai"), now: now))
    #expect(coming.event.cover == "https://img.example/a.jpg")
    #expect(!coming.event.ended && ClubDatesRules.inColour(coming))
    #expect(ClubDatesRules.label(coming).zh == "外滩夜行，12月25日，周五 19:30，外白渡桥北堍，我去")
    #expect(ClubDatesRules.eventState(coming) == "going")
    let past = try #require(ClubDatesSessions.item(row(12, "2026-12-18 19:30:00", attended: true), now: now))
    #expect(past.event.ended && ClubDatesRules.pastText(past)?.zh == "已参加")
}

@Test func clubDatesSessionMissingMeansNotShown() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    let bare = try #require(ClubDatesSessions.item(row(21, "2026-12-27 14:00:00", cover: "/profile/x.jpg", place: "  ",
                                                       reply: "MAYBE", zone: "Nowhere/City"), now: now, phone: losAngeles))
    #expect(bare.event.cover.isEmpty)                  // not a web address: plain digits, never a stock picture
    #expect(bare.event.place.zh.isEmpty)
    #expect(ClubDatesRules.answerText(bare) == nil && !ClubDatesRules.inColour(bare))
    #expect(bare.zone == losAngeles)                   // unknown zone: shown in the phone's zone
    let notThere = try #require(ClubDatesSessions.item(row(22, "2026-12-05 10:00:00", attended: false), now: now))
    #expect(ClubDatesRules.pastText(notThere) == nil)  // attended false: simply no stamp
    let notOver = try #require(ClubDatesSessions.item(row(24, "2026-12-30 10:00:00", attended: false), now: now))
    #expect(notOver.attended == nil)
    let cancelled = try #require(ClubDatesSessions.item(row(23, "2026-12-30 19:00:00", state: .cancelled, reply: "GOING"), now: now))
    #expect(cancelled.cancelled && !ClubDatesRules.inColour(cancelled))
    #expect(ClubDatesRules.eventState(cancelled) == "cancelled")
    #expect(ClubDatesSessions.item(row(25, "soon"), now: now) == nil)
}

// MARK: Times and zones (server answer on #898, 12-23)

/// The text is China time; with the phone in Los Angeles, 1 December 11:00 is 30 November 19:00 and stands under November.
@Test func clubDatesTextIsChinaTimeShownInThePhoneZone() throws {
    let now = try #require(ClubDatesSessions.parse("2026-11-20 09:00:00", zone: shanghai))
    let item = try #require(ClubDatesSessions.item(row(31, "2026-12-01 11:00:00"), now: now, phone: losAngeles))
    #expect(item.zone == losAngeles)
    #expect(ClubDatesRules.day(item) == "30")
    #expect(ClubDatesRules.when(item).zh == "周一 19:00")
    #expect(ClubDatesRules.sections([item], now: now).first?.title.zh == "11月")
    #expect(ClubDatesRules.label(item).zh.hasPrefix("外滩夜行，11月30日，周一 19:00"))
}

@Test func clubDatesEventZoneWinsOverThePhone() throws {
    let now = try #require(ClubDatesSessions.parse("2026-11-20 09:00:00", zone: shanghai))
    let item = try #require(ClubDatesSessions.item(row(32, "2026-12-01 11:00:00", zone: "America/New_York"), now: now, phone: losAngeles))
    #expect(ClubDatesRules.when(item).zh == "周一 22:00")
    #expect(ClubDatesRules.day(item) == "30")
    // A series the server set up keeps "Asia/Shanghai": shown as sent, whatever the phone.
    let series = try #require(ClubDatesSessions.item(row(33, "2026-12-01 11:00:00", zone: "Asia/Shanghai"), now: now, phone: losAngeles))
    #expect(ClubDatesRules.day(series) == "01" && ClubDatesRules.when(series).zh == "周二 11:00")
}

@Test func clubDatesNothingChangesOnAPhoneInShanghai() throws {
    let now = try #require(ClubDatesSessions.parse("2026-11-20 09:00:00", zone: shanghai))
    let item = try #require(ClubDatesSessions.item(row(34, "2026-12-01 11:00:00"), now: now, phone: shanghai))
    #expect(ClubDatesRules.day(item) == "01" && ClubDatesRules.when(item).zh == "周二 11:00")
    #expect(ClubDatesRules.sections([item], now: now).first?.title.zh == "12月")
}

/// The UTC moment wins over the text and is shown in the event's zone; the text is never read in the event's own zone.
@Test func clubDatesUTCMomentWinsOverTheText() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-01 09:00:00", zone: shanghai))
    let item = try #require(ClubDatesSessions.item(row(35, "2026-12-20 19:30:00", zone: "America/New_York",
                                                       startAt: "2026-12-19T22:30:00Z"), now: now, phone: shanghai))
    #expect(item.event.start == ISO8601DateFormatter().date(from: "2026-12-19T22:30:00Z"))
    #expect(ClubDatesRules.when(item).zh == "周六 17:30")
    let text = try #require(ClubDatesSessions.item(row(36, "2026-12-20 19:30:00", zone: "America/New_York"), now: now, phone: shanghai))
    #expect(text.event.start == ClubDatesSessions.parse("2026-12-20 19:30:00", zone: shanghai))
}

/// An event that came with two months is shown once; one outside the shown months is not shown.
@Test func clubDatesAnEventInTwoMonthsAppearsOnce() throws {
    let now = try #require(ClubDatesSessions.parse("2026-11-20 09:00:00", zone: shanghai))
    let item = try #require(ClubDatesSessions.item(row(37, "2026-12-01 11:00:00"), now: now, phone: losAngeles))
    let far = try #require(ClubDatesSessions.item(row(38, "2027-08-01 11:00:00"), now: now, phone: losAngeles))
    let read: [String: [ClubDatesItem]] = ["2026-11": [item], "2026-12": [item], "2027-08": [far]]
    let shown = ClubDatesSessions.shown(read, order: ["2026-11", "2026-12", "2027-08"], shownMonths: ["2026-11", "2026-12"])
    #expect(shown.map(\.id) == ["37"])
}

@Test func clubDatesReadsOneMonthMoreOnEachSide() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = losAngeles
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    #expect(ClubDatesSessions.readMonths(around: now, calendar: cal)
            == ["2026-09", "2026-10", "2026-11", "2026-12", "2027-01", "2027-02", "2027-03", "2027-04"])
}

@Test func clubDatesAcceptsTimezoneAndTimeZone() throws {
    let data = sessionsJSON("""
    {"activityId":11,"startDate":"2026-12-25 19:30:00","timezone":"America/New_York","startAt":"2026-12-25T11:30:00Z","endAt":null},
    {"activityId":12,"startDate":"2026-12-18 19:30:00","timeZone":"Asia/Shanghai"}
    """)
    let rows = try #require(ClubDatesSessions.decode(data, clubID: "7", month: "2026-12"))
    #expect(rows[0].timeZone == "America/New_York" && rows[0].startAt == "2026-12-25T11:30:00Z" && rows[0].endAt == nil)
    #expect(rows[1].timeZone == "Asia/Shanghai" && rows[1].startAt == nil)
}

// MARK: The month reader (review on #794, 15:46)

private func sessionsJSON(_ rows: String, clubID: String = "7", month: String = "2026-12") -> Data {
    Data("{\"clubId\":\(clubID),\"month\":\"\(month)\",\"scope\":\"PUBLIC\",\"truncated\":false,\"sessions\":[\(rows)]}".utf8)
}

@Test func clubDatesSessionsDecodeOptionalFields() throws {
    let data = sessionsJSON("""
    {"activityId":11,"topicId":3,"name":"外滩夜行","date":"2026-12-25","startDate":"2026-12-25 19:30:00","endDate":null,"state":"PUBLISHED",
     "coverUrl":"https://img.example/a.jpg","placeName":"外白渡桥北堍","myReply":"GOING","attended":null,"timeZone":"Asia/Shanghai"},
    {"activityId":12,"name":"霓虹拾光","startDate":"2026-12-18 19:30:00","state":"PUBLISHED","attended":"yes","coverUrl":7}
    """)
    let rows = try #require(ClubDatesSessions.decode(data, clubID: "7", month: "2026-12"))
    #expect(rows.count == 2)
    #expect(rows[0].coverURL == "https://img.example/a.jpg" && rows[0].placeName == "外白渡桥北堍")
    #expect(rows[0].myReply == "GOING" && rows[0].timeZone == "Asia/Shanghai" && rows[0].endDate == nil)
    #expect(rows[1].coverURL == nil && rows[1].attended == nil && rows[1].timeZone == nil)
}

@Test func clubDatesSessionsNoHalfList() {
    #expect(ClubDatesSessions.decode(sessionsJSON("", month: "2026-11"), clubID: "7", month: "2026-12") == nil)
    #expect(ClubDatesSessions.decode(sessionsJSON("", clubID: "8"), clubID: "7", month: "2026-12") == nil)
    #expect(ClubDatesSessions.decode(sessionsJSON("{\"activityId\":0,\"startDate\":\"2026-12-01 10:00:00\"}"), clubID: "7", month: "2026-12") == nil)
    #expect(ClubDatesSessions.decode(sessionsJSON(""), clubID: "7", month: "2026-12") == [])
    #expect(ClubDatesSessions.read(.loaded(sessionsJSON("", month: "2026-11")), clubID: "7", month: "2026-12") == .failed(nil))
    #expect(ClubDatesSessions.read(.empty, clubID: "7", month: "2026-12") == .empty)
    #expect(ClubDatesSessions.state(for: ClubDatesSessionsFail.signedOut) == "signed-out")
    #expect(ClubDatesSessions.state(for: ClubDatesSessionsFail.membersOnly) == "members-only")
    #expect(ClubDatesSessions.state(for: ClubDatesSessionsFail.gone) == "gone")
    #expect(ClubDatesSessions.state(for: "timeout") == "error")
}

@Test func clubDatesSessionsMonthsInOrder() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: cal.timeZone))
    #expect(ClubDatesSessions.months(around: now, calendar: cal) == ["2026-10", "2026-11", "2026-12", "2027-01", "2027-02", "2027-03"])
    #expect(ClubDatesSessions.monthKey(now, calendar: cal) == "2026-12")
}

@Test func clubDatesNotPublishedIsSaidAndCannotBeAdded() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    let draft = try #require(ClubDatesSessions.item(row(41, "2026-12-29 19:00:00", state: .unpublished, reply: "GOING"), now: now))
    #expect(draft.unpublished && ClubDatesRules.isGrey(draft))
    #expect(ClubDatesRules.answerText(draft)?.zh == "未发布")
    #expect(ClubDatesRules.answerText(draft)?.en == "Not published")
    #expect(!ClubDatesRules.inColour(draft))
    #expect(!ClubDatesRules.canAdd(draft))
    #expect(ClubDatesRules.initialPicks([draft]).isEmpty)
}

// MARK: Which month is read again (review on #794, 16:58)

@Test func clubDatesComingBackReadsTheMonthTheRowCameWith() throws {
    // 1 January 08:00 in Shanghai is still 31 December in New York; the row came with "2027-01".
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    let newYear = try #require(ClubDatesSessions.item(row(51, "2027-01-01 08:00:00", zone: "Asia/Shanghai"), now: now))
    let read: [String: [ClubDatesItem]] = ["2026-12": [], "2027-01": [newYear]]
    #expect(ClubDatesSessions.readMonth(of: newYear.id, in: read) == "2027-01")
    var us = Calendar(identifier: .gregorian)
    us.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    #expect(ClubDatesSessions.monthKey(try #require(newYear.event.start), calendar: us) == "2026-12")
    #expect(ClubDatesSessions.readMonth(of: "nope", in: read) == nil)
}

@Test func clubDatesMonthKeysAreGregorian() throws {
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = shanghai
    var japanese = Calendar(identifier: .japanese)
    japanese.timeZone = shanghai
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    #expect(ClubDatesSessions.monthKey(now, calendar: buddhist) == "2026-12")
    #expect(ClubDatesSessions.monthKey(now, calendar: japanese) == "2026-12")
    #expect(ClubDatesSessions.months(around: now, calendar: buddhist).first == "2026-10")
    #expect(ClubDatesSessions.months(around: now).allSatisfy { $0.hasPrefix("202") })
}

// MARK: One event, one time (review on #898, 12-23)

/// The same event gives the same day and time in the calendar and on the event page, with a zone and without.
@Test func clubDatesCalendarAndEventPageShowTheSameTime() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-01 09:00:00", zone: shanghai))
    for zone in ["America/New_York", nil] as [String?] {
        let calendar = try #require(ClubDatesSessions.item(row(61, "2026-12-21 08:30:00", zone: zone), now: now))
        let page = L08MeetLive.event(L08LiveEvent(id: "61", name: "外滩夜行", address: "", coverURL: "",
                                                  start: "2026-12-21 08:30:00", status: "recruiting", orienteering: true,
                                                  signups: nil, stations: nil, kilometres: nil, timeZone: zone))
        #expect(page.start == calendar.event.start)
        #expect(page.day == ClubDatesRules.day(calendar))
        let start = try #require(calendar.event.start)
        #expect(page.timeLine.zh == ClubDatesRules.string(start, "HH:mm", .zh, zone: calendar.zone))
        #expect(ClubDatesRules.when(ClubDatesItem(event: page, timeZone: page.zone)) == ClubDatesRules.when(calendar))
    }
    // With New York the event page reads 19:30 on the 20th, whatever the phone's zone.
    let ny = L08MeetLive.event(L08LiveEvent(id: "62", name: "外滩夜行", address: "", coverURL: "", start: "2026-12-21 08:30:00",
                                            status: "recruiting", orienteering: true, signups: nil, stations: nil,
                                            kilometres: nil, timeZone: "America/New_York"))
    #expect(ny.day == "20" && ny.timeLine.zh == "19:30")
    // The UTC start wins over the text on the event page too.
    let utc = L08MeetLive.event(L08LiveEvent(id: "63", name: "外滩夜行", address: "", coverURL: "", start: "2026-12-21 08:30:00",
                                             status: "recruiting", orienteering: true, signups: nil, stations: nil,
                                             kilometres: nil, timeZone: "Asia/Shanghai", startAt: "2026-12-20T11:30:00Z"))
    #expect(utc.day == "20" && utc.timeLine.zh == "19:30")
}

// MARK: An event without a zone of its own (batch 26)

private let newYork = TimeZone(identifier: "America/New_York")!

private func page(_ id: String, zone: String?, phone: TimeZone) -> L08MeetEvent {
    L08MeetLive.event(L08LiveEvent(id: id, name: "外滩夜行", address: "", coverURL: "", start: "2026-12-21 08:30:00",
                                   status: "recruiting", orienteering: true, signups: nil, stations: nil, kilometres: nil,
                                   timeZone: zone), phone: phone)
}

/// Phone in New York, no zone: the calendar and the event page both read 19:30 on the 20th.
@Test func clubDatesNoZoneOnAPhoneInNewYorkIsThePhonesTime() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-01 09:00:00", zone: shanghai))
    let calendar = try #require(ClubDatesSessions.item(row(71, "2026-12-21 08:30:00"), now: now, phone: newYork))
    let event = page("71", zone: nil, phone: newYork)
    #expect(ClubDatesRules.day(calendar) == "20" && ClubDatesRules.when(calendar).zh == "周日 19:30")
    #expect(event.day == "20" && event.timeLine.zh == "19:30")
    #expect(event.zone?.identifier == "America/New_York")
    #expect(L08MeetDate.shownZone(named: "Nowhere/City", phone: newYork).identifier == "America/New_York")
}

/// Phone in New York, zone Asia/Shanghai: both read China time, 08:30 on the 21st.
@Test func clubDatesShanghaiZoneOnAPhoneInNewYorkIsChinaTime() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-01 09:00:00", zone: shanghai))
    let calendar = try #require(ClubDatesSessions.item(row(72, "2026-12-21 08:30:00", zone: "Asia/Shanghai"), now: now, phone: newYork))
    let event = page("72", zone: "Asia/Shanghai", phone: newYork)
    #expect(ClubDatesRules.day(calendar) == "21" && ClubDatesRules.when(calendar).zh == "周一 08:30")
    #expect(event.day == "21" && event.timeLine.zh == "08:30")
}

/// Phone in Shanghai: as before, with a zone and without.
@Test func clubDatesEventPageUnchangedOnAPhoneInShanghai() {
    for zone in ["Asia/Shanghai", nil] as [String?] {
        let event = page("73", zone: zone, phone: shanghai)
        #expect(event.day == "21" && event.timeLine.zh == "08:30")
    }
}

/// The club calendar row keeps what the server sent; without a zone it is shown in the phone's.
@Test func clubCalendarRowZoneIsTheServersElseThePhones() {
    func calRow(_ zone: String?) -> L08CalendarRow {
        L08CalendarRow(id: 1, title: "", clubName: "", start: nil, end: nil, timeZoneID: zone, placeName: "",
                       mine: nil, cancelled: false, photoCount: nil)
    }
    #expect(calRow(nil).timeZoneID == nil)
    #expect(calRow(nil).zone(phone: newYork).identifier == "America/New_York")
    #expect(calRow("Asia/Shanghai").zone(phone: newYork).identifier == "Asia/Shanghai")
    #expect(calRow(nil).zone(phone: shanghai).identifier == "Asia/Shanghai")
}

// MARK: Sessions and themes in one calendar

private func theme(_ topicID: String, start: String?, cover: String = "", ended: Bool = false) -> ClubDatesItem {
    var value = item(topicID, start: start, ended: ended)
    value.event.topicID = topicID
    value.event.cover = cover
    return value
}

/// An event is in the calendar once: a theme with a session is the session, a theme without one stays.
@Test func clubDatesThemesWithoutASessionStay() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    var held = row(61, "2026-12-25 19:30:00")
    held.topicID = 7
    let session = try #require(ClubDatesSessions.item(held, now: now, phone: shanghai))
    let list = ClubDatesSessions.withThemes([session], themes: [
        theme("7", start: "2026-12-20 10:00", cover: "https://img.example/seven.jpg"),
        theme("61", start: "2026-12-28 19:00")
    ])
    // Theme 61 and session 61 are two events with two ids.
    #expect(list.map(\.id) == ["61", "topic-61"])
    #expect(list[0].event.activityID == "61" && list[0].event.topicID == "7")
    #expect(list[1].event.activityID == nil && list[1].event.topicID == "61")
    // The session has no picture of its own: its theme's.
    #expect(list[0].event.cover == "https://img.example/seven.jpg")
    // No session at all: the themes are the calendar.
    #expect(ClubDatesSessions.withThemes([], themes: [theme("7", start: nil)]).map(\.id) == ["topic-7"])
}

@Test func clubDatesASessionKeepsItsOwnPicture() throws {
    let now = try #require(ClubDatesSessions.parse("2026-12-22 09:41:00", zone: shanghai))
    var held = row(62, "2026-12-25 19:30:00", cover: "https://img.example/own.jpg")
    held.topicID = 7
    let session = try #require(ClubDatesSessions.item(held, now: now, phone: shanghai))
    let other = theme("7", start: nil, cover: "https://img.example/seven.jpg").event
    #expect(ClubDatesSessions.withCover(session.event, themes: [other]).cover == "https://img.example/own.jpg")
    // The place never comes from the theme.
    held.coverURL = nil
    let bare = try #require(ClubDatesSessions.item(held, now: now, phone: shanghai))
    #expect(ClubDatesSessions.withCover(bare.event, themes: [other]).place.zh.isEmpty)
}

@Test func clubDatesARefusalComesBeforeAPlainFailure() {
    #expect(ClubDatesSessions.failedState([.rows([]), .empty]) == nil)
    #expect(ClubDatesSessions.failedState([.empty, .failed(nil)]) == "error")
    #expect(ClubDatesSessions.failedState([.failed(""), .failed(ClubDatesSessionsFail.membersOnly)]) == "members-only")
}
