import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L08Clubs

// What the live club pages show for the server's raw values (L08LiveText.swift): dates as a player reads them, no
// dot left over from a missing part, no dash for a missing name.

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let newYork = TimeZone(identifier: "America/New_York")!

@MainActor @Test func liveDatesReadAsAPlayerReadsThem() throws {
    let time = try #require(L08LiveText.when("2026-12-13 19:30:00", shown: shanghai))
    #expect(time.zh == "12月13日 周日 19:30")
    #expect(time.en == "Sun, Dec 13 · 19:30")
    // A date alone: no invented time, on the day the server wrote, whatever the phone's zone.
    let day = try #require(L08LiveText.when("2026-12-13", shown: newYork))
    #expect(day.zh == "12月13日 周日")
    #expect(day.en == "Sun, Dec 13")
    #expect(L08LiveText.when("") == nil)
    #expect(L08LiveText.when("soon") == nil)
    #expect(L08LiveText.when(nil) == nil)
    // Join days keep their year.
    #expect(L08LiveText.day("2026-03-02 08:15:00")?.zh == "2026年3月2日")
    #expect(L08LiveText.day("2026-03-02")?.en == "Mar 2, 2026")
    #expect(L08LiveText.day("x") == nil)
    // A month and day without a year (role expiry, 截止).
    #expect(L08LiveText.monthDay("12-31")?.zh == "12月31日")
    #expect(L08LiveText.monthDay("12-31")?.en == "Dec 31")
    #expect(L08LiveText.monthDay("08-09 18:00")?.zh == "8月9日 18:00")
    #expect(L08LiveText.monthDay("13-40") == nil)
}

@MainActor @Test func liveTextLeavesNoDotOrDash() {
    let place = CheinCopy(zh: "外白渡桥", en: "Garden Bridge")
    let kind = CheinCopy(zh: "自由探索", en: "Free exploration")
    #expect(L08LiveText.joined([place, kind]).zh == "外白渡桥 · 自由探索")
    #expect(L08LiveText.joined([CheinCopy(zh: "", en: ""), kind]).zh == "自由探索")
    #expect(L08LiveText.joined([nil, kind, nil]).en == "Free exploration")
    #expect(L08LiveText.joined([]).zh.isEmpty)
    #expect(L08LiveText.person("—") == "城瘾玩家")
    #expect(L08LiveText.person("  ") == "城瘾玩家")
    #expect(L08LiveText.person(nil) == "城瘾玩家")
    #expect(L08LiveText.person("小满") == "小满")
    #expect(L08LiveMap.copy("—").zh.isEmpty)
    #expect(L08LiveMap.copy("外滩").zh == "外滩")
    // club-event's host line without a host: just the club.
    let club = L08MeetClub(id: "9001", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk"), logo: "",
                           host: CheinCopy(zh: "", en: ""), members: 8, cadence: nil)
    #expect(ClubEventLookup.hostLine(club).zh == "外滩夜行俱乐部")
}

@MainActor @Test func liveClubRowsShowReadableDates() {
    // club-members / 概览: 加入 2026年3月2日, and 本月新加入 reads the server's own month.
    let member = L08LiveMap.person(L08LiveMember(id: "7", name: "小满", avatarURL: "", role: "member", level: 3,
                                                 joinTime: "2026-03-02 08:15:00"))
    #expect(member.joined.zh == "加入 2026年3月2日")
    #expect(member.joinedMonth == "2026-03")
    let unknown = L08LiveMap.person(L08LiveMember(id: "8", name: "Kiki", avatarURL: "", role: "member", level: 1,
                                                  joinTime: "later"))
    #expect(unknown.joined.zh == "成员")
    // club-detail 活动 card: the start as a player reads it, then the status; no start → the status alone.
    let event = L08LiveMap.event(L08LiveEvent(id: "61", name: "—", address: "", coverURL: "", start: "2026-12-13", status: "live",
                                              orienteering: false, signups: nil, stations: nil, kilometres: nil))
    #expect(event.tag.zh == "12月13日 周日 · 进行中")
    #expect(event.whenLabel.zh == "12月13日 周日")
    #expect(event.name.zh == "自由探索")
    let open = L08LiveMap.event(L08LiveEvent(id: "62", name: "豫园寻宝", address: "", coverURL: "", start: "", status: "x",
                                             orienteering: true, signups: nil, stations: nil, kilometres: nil))
    #expect(open.tag.zh == "未开始")
    // A post time is never the server's raw text.
    let post = L08LiveMap.post(L08LivePost(id: "1", author: "阿柚", when: "not a time", text: "hi", imageURL: "", likes: 0,
                                           liked: false, pinned: false, edited: false, notice: false))
    #expect(post.when.zh.isEmpty)
}
