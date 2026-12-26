import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L08Clubs

// What the live club pages show for the server's raw values (L08LiveText.swift): dates as a player reads them, no
// dot left over from a missing part, no dash for a missing name.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let newYork = TimeZone(identifier: "America/New_York")!

@MainActor @Test func liveDatesReadAsTheApprovedPagesWriteThem() throws {
    // club-members `加入 2026-03-02`, club-enroll `2026-08-09` (with the time when sent) and `截止 08-09 18:00`.
    #expect(L08LiveText.isoDay("2026-03-02 08:15:00")?.zh == "2026-03-02")
    #expect(L08LiveText.isoDay("2026-08-09", withTime: true)?.en == "2026-08-09")
    #expect(L08LiveText.isoDay("2026-08-09 19:30:00", withTime: true)?.zh == "2026-08-09 19:30")
    #expect(L08LiveText.isoDay("soon") == nil)
    #expect(L08LiveText.isoDay(nil) == nil)
    #expect(L08LiveText.deadline("2026-08-09 18:00")?.zh == "08-09 18:00")
    #expect(L08LiveText.deadline("2026-08-09")?.zh == "08-09")
    #expect(L08LiveText.deadline("") == nil)
    // club-detail tag `12月12日 19:30` / `Dec 12, 19:30`: no weekday; a date alone gets no time.
    let start = try #require(L08LiveText.eventStart("2026-12-12 19:30", startAt: nil, timeZone: "Asia/Shanghai"))
    #expect(start.zh == "12月12日 19:30")
    #expect(start.en == "Dec 12, 19:30")
    let utc = try #require(L08LiveText.eventStart("", startAt: "2026-12-12T11:30:00Z", timeZone: "Asia/Shanghai"))
    #expect(utc.zh == "12月12日 19:30")
    #expect(L08LiveText.eventStart("2026-12-12", startAt: nil, timeZone: nil, phone: newYork)?.zh == "12月12日")
    #expect(L08LiveText.eventStart("", startAt: nil, timeZone: nil) == nil)
    // club-join-requests: relative in the first week, then `12月8日 09:12`.
    let now = try #require(L08MeetDate.parse("2026-12-24 10:00:00"))
    #expect(L08LiveText.requestTime("2026-12-24 09:50:00", now: now, phone: shanghai)?.zh.isEmpty == false)
    let old = try #require(L08LiveText.requestTime("2026-12-08 09:12:00", now: now, phone: shanghai))
    #expect(old.zh == "12月8日 09:12")
    #expect(old.en == "Dec 8, 09:12")
    #expect(L08LiveText.requestTime("x", now: now) == nil)
    // A month and day without a year (role expiry).
    #expect(L08LiveText.monthDay("12-31")?.zh == "12月31日")
    #expect(L08LiveText.monthDay("12-31")?.en == "Dec 31")
    #expect(L08LiveText.monthDay("13-40") == nil)
}

@MainActor @Test func liveTextLeavesNoDotOrDash() {
    let place = CheinCopy(zh: "外白渡桥", en: "Garden Bridge")
    let kind = CheinCopy(zh: "自由探索", en: "Free exploration")
    #expect(L08LiveText.joined([place, kind]).zh == "外白渡桥 · 自由探索")
    #expect(L08LiveText.joined([CheinCopy(zh: "", en: ""), kind]).zh == "自由探索")
    #expect(L08LiveText.joined([nil, kind, nil]).en == "Free exploration")
    #expect(L08LiveText.joined([]).zh.isEmpty)
    #expect(L08LiveText.person("—").zh == "城瘾玩家")
    #expect(L08LiveText.person("—").en == "Chein player")
    #expect(L08LiveText.person("  ").en == "Chein player")
    #expect(L08LiveText.person(nil).zh == "城瘾玩家")
    #expect(L08LiveText.person("小满").en == "小满")
    #expect(L08LiveMap.copy("—").zh.isEmpty)
    #expect(L08LiveMap.copy("外滩").zh == "外滩")
    // club-event's host line without a host: just the club.
    let club = L08MeetClub(id: "9001", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk"), logo: "",
                           host: CheinCopy(zh: "", en: ""), members: 8, cadence: nil)
    #expect(ClubEventLookup.hostLine(club).zh == "外滩夜行俱乐部")
}

@MainActor @Test func liveClubRowsShowReadableDates() {
    // club-members / 概览: 加入 2026-03-02 as the HTML writes it, and 本月新加入 reads the server's own month.
    let member = L08LiveMap.person(L08LiveMember(id: "7", name: "小满", avatarURL: "", role: "member", level: 3,
                                                 joinTime: "2026-03-02 08:15:00"))
    #expect(member.joined.zh == "加入 2026-03-02")
    #expect(member.joined.en == "Joined 2026-03-02")
    let noName = L08LiveMap.person(L08LiveMember(id: "9", name: "—", avatarURL: "", role: "member", level: 1, joinTime: nil))
    #expect(noName.name.en == "Chein player")
    #expect(member.joinedMonth == "2026-03")
    let unknown = L08LiveMap.person(L08LiveMember(id: "8", name: "Kiki", avatarURL: "", role: "member", level: 1,
                                                  joinTime: "later"))
    #expect(unknown.joined.zh == "成员")
    // club-detail 活动 card: the start as a player reads it, then the status; no start → the status alone.
    let event = L08LiveMap.event(L08LiveEvent(id: "61", name: "—", address: "", coverURL: "", start: "2026-12-12 19:30",
                                              status: "live", orienteering: false, signups: nil, stations: nil, kilometres: nil,
                                              timeZone: "Asia/Shanghai"))
    #expect(event.tag.zh == "12月12日 19:30 · 进行中")
    #expect(event.tag.en == "Dec 12, 19:30 · In progress")
    #expect(event.whenLabel.zh == "12月12日 19:30")
    #expect(event.name.zh == "自由探索")
    let open = L08LiveMap.event(L08LiveEvent(id: "62", name: "豫园寻宝", address: "", coverURL: "", start: "", status: "x",
                                             orienteering: true, signups: nil, stations: nil, kilometres: nil))
    #expect(open.tag.zh == "未开始")
    // A post time is never the server's raw text.
    let post = L08LiveMap.post(L08LivePost(id: "1", author: "阿柚", when: "not a time", text: "hi", imageURL: "", likes: 0,
                                           liked: false, pinned: false, edited: false, notice: false))
    #expect(post.when.zh.isEmpty)
}

@MainActor @Test func groupCodeSessionLabelsAreFormattedInThePage() {
    // The server's fields: name and start, Chinese and English each in their own form.
    let named = L08CodeSession(id: "4812", label: "外滩夜行 · 12月13日 19:30", name: "外滩夜行", startDate: "2026-12-13",
                               startTime: "19:30")
    #expect(L08LiveText.codeSession(named).zh == "外滩夜行 · 12月13日 19:30")
    #expect(L08LiveText.codeSession(named).en == "外滩夜行 · Dec 13, 19:30")
    // No name: the start alone, never 场次 4812.
    let unnamed = L08CodeSession(id: "4812", label: "场次 4812 · 12月13日 19:30", name: nil, startDate: "2026-12-13 19:30:00",
                                 startTime: nil)
    #expect(L08LiveText.codeSession(unnamed).zh == "12月13日 19:30")
    // Nothing readable: 场次 / Session.
    let bare = L08CodeSession(id: "4812", label: "场次 4812", name: " ", startDate: "soon", startTime: nil)
    #expect(L08LiveText.codeSession(bare).zh == "场次")
    #expect(L08LiveText.codeSession(bare).en == "Session")
    // A sample with only its label keeps it.
    #expect(L08LiveText.codeSession(L08CodeSession(id: "s1", label: "08-09 外滩夜行 · 19:00 场")).zh == "08-09 外滩夜行 · 19:00 场")
}

@MainActor @Test func groupCodeSessionsShowTheRoutesPlaceTime() {
    func session(_ date: String, _ time: String?, _ zone: String?) -> L08CodeSession {
        L08CodeSession(id: "4812", label: "x", name: "Night walk", startDate: date, startTime: time, timezone: zone)
    }
    // No zone (an older server, or none declared), an offset, or an unknown name: exactly today's China text.
    for zone in [nil, "", "+08:00", "Etc/GMT-8", "Mars/Base"] as [String?] {
        #expect(L08LiveText.codeSession(session("2026-12-12", "08:40", zone)).zh == "Night walk · 12月12日 08:40")
        #expect(L08LiveText.codeSession(session("2026-12-12", "08:40", zone)).en == "Night walk · Dec 12, 08:40")
    }
    // Los Angeles: 08:40 China time is the evening before at the place.
    let la = session("2026-12-12", "08:40", "America/Los_Angeles")
    #expect(L08LiveText.codeSession(la).zh == "Night walk · 12月11日 16:40")
    #expect(L08LiveText.codeSession(la).en == "Night walk · Dec 11, 16:40")
    // A time inside startDate is read the same way.
    #expect(L08LiveText.codeSession(session("2026-12-12 08:40:00", nil, "America/Los_Angeles")).zh == "Night walk · 12月11日 16:40")
    // 2026-03-08, the night the clocks go forward in Los Angeles: 01:30 PST, then 03:30 PDT an hour later.
    #expect(L08LiveText.codeSession(session("2026-03-08", "17:30", "America/Los_Angeles")).zh == "Night walk · 3月8日 01:30")
    #expect(L08LiveText.codeSession(session("2026-03-08", "18:30", "America/Los_Angeles")).zh == "Night walk · 3月8日 03:30")
    // A China route: the same text as without a zone.
    #expect(L08LiveText.codeSession(session("2026-12-12", "08:40", "Asia/Shanghai")).zh == "Night walk · 12月12日 08:40")
}

@MainActor @Test func dateOnlyEventsShowNoMidnight() throws {
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let row = L08LiveEvent(id: "61", name: "外滩夜行", address: "外白渡桥", coverURL: "", start: "2026-12-13", status: "recruiting",
                           orienteering: false, signups: nil, stations: nil, kilometres: nil, timeZone: "America/New_York",
                           dateOnly: true)
    let event = L08MeetLive.event(row, phone: newYork)
    #expect(event.dateOnly)
    #expect(event.timeLine.zh.isEmpty)
    // The day the server wrote, not shifted into the event's zone.
    #expect(event.day == "13")
    #expect(event.dateLine.zh == "12月13日 周日")
    let item = ClubDatesItem(event: event, timeZone: event.zone)
    #expect(ClubDatesRules.when(item).zh == "周日")
    #expect(!ClubDatesRules.canAdd(item))
    #expect(!L08MeetDate.ics(name: "外滩夜行俱乐部", events: [event], lang: .zh).contains("BEGIN:VEVENT"))
    // Without the flag a date alone is read the same way; a time keeps its time.
    let plain = L08MeetLive.event(L08LiveEvent(id: "62", name: "x", address: "", coverURL: "", start: "2026-12-13", status: "recruiting",
                                               orienteering: false, signups: nil, stations: nil, kilometres: nil), phone: newYork)
    #expect(plain.dateOnly)
    let timed = L08MeetLive.event(L08LiveEvent(id: "63", name: "x", address: "", coverURL: "", start: "2026-12-13 19:30",
                                               status: "recruiting", orienteering: false, signups: nil, stations: nil,
                                               kilometres: nil, timeZone: "Asia/Shanghai"), phone: newYork)
    #expect(!timed.dateOnly)
    #expect(timed.timeLine.zh == "19:30")
}

@MainActor @Test func clubEditCityPickerKeepsASavedCity() {
    // The approved list: 12 cities with their short codes.
    let list = L08ClubCities.options(saved: "上海", lang: .zh)
    #expect(list.count == 12)
    #expect(list.first?.id == "上海")
    #expect(list.first?.code == "沪")
    #expect(L08ClubCities.label("上海", lang: .en) == "Shanghai")
    // A saved city outside the list stays, first and as saved.
    let own = L08ClubCities.options(saved: "Lisbon", lang: .en)
    #expect(own.count == 13)
    #expect(own.first?.id == "Lisbon")
    #expect(own.first?.title == "Lisbon")
    #expect(L08ClubCities.label("Lisbon", lang: .zh) == "Lisbon")
    // None saved: nothing shown, no extra option.
    #expect(L08ClubCities.label(" ", lang: .zh) == nil)
    #expect(L08ClubCities.options(saved: "", lang: .zh).count == 12)
}
