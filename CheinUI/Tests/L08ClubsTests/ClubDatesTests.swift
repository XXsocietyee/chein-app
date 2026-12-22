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
    return ClubDatesItem(event: event, cancelled: cancelled, attended: attended)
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
    #expect(sections.map(\.title.zh) == ["12月", "1月", "2027年12月", "时间还没定"])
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
    #expect(ClubDatesRules.addTitle(3).zh == "加 3 场")
    #expect(ClubDatesRules.addTitle(0).zh == "选一场")
    #expect(ClubDatesRules.when(noTime).zh == "时间还没定")
}

@Test func clubDatesTextForEveryAnswer() {
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .going))?.zh == "我去")
    // club-event knows only 我去: interested says nothing and has no colour.
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .interested)) == nil)
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30")) == nil)
    #expect(ClubDatesRules.answerText(item("a", start: "2026-12-25 19:30", reply: .going, cancelled: true))?.zh == "取消了")
    // Only what is certain has colour.
    #expect(ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .going)))
    #expect(!ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .interested)))
    #expect(!ClubDatesRules.inColour(item("a", start: "2026-12-25 19:30", reply: .going, cancelled: true)))
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: true))?.zh == "去过")
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: false)) == nil)
    #expect(ClubDatesRules.pastText(item("p", start: "2026-12-18 19:30", ended: true, attended: nil)) == nil)
}

@Test func clubDatesButtonReadsTheFullSentence() {
    let going = item("a", start: "2026-12-25 19:30", reply: .going)
    #expect(ClubDatesRules.label(going).zh == "外滩夜行，12月25日，周五 19:30，外白渡桥北堍，我去")
    let past = item("p", start: "2026-12-18 19:30", ended: true, attended: true)
    #expect(ClubDatesRules.pastLabel(past).zh == "外滩夜行，12月18日 周五，去过")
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
