import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L08Clubs

// Open points on the live club pages (12-26): refusals up to 80 characters, the server's sentence only on the
// Chinese page, and a play's own zone and UTC start on club-group-code and the club calendar.

private let ownLine = CheinCopy(zh: "欢迎语没有更新", en: "The welcome note wasn't updated")

@Test func aRefusalUpToEightyCharactersIsShownOnTheChinesePage() {
    let eighty: String = String(repeating: "图", count: 80)
    let shown: CheinCopy = L08LiveMap.refusal(eighty, fallback: ownLine)
    #expect(shown.zh == eighty)
    #expect(shown.en == ownLine.en)
    #expect(L08LiveMap.refusal(eighty + "图", fallback: ownLine) == ownLine)
}

@Test func aRefusalWithoutAShortChineseSentenceShowsOurOwnLine() {
    for message in [nil, "", "   ", "403", "club.media.forbidden", "upload_refused", "Forbidden"] as [String?] {
        #expect(L08LiveMap.refusal(message, fallback: ownLine) == ownLine)
    }
    #expect(L08LiveMap.refusal("  请重新上传图片  ", fallback: ownLine).zh == "请重新上传图片")
}

@Test func postRefusalsUseTheSameEightyCharacterRule() {
    let long: String = String(repeating: "帖", count: 60)
    #expect(L08PostManageRules.refusal(long).zh == long)
    #expect(L08PostManageRules.refusal(long).en == L08PostActCopy.refused.en)
    #expect(L08PostManageRules.refusal(String(repeating: "帖", count: 81)) == L08PostActCopy.refused)
}

@MainActor @Test func aPlaysUtcStartIsShownAtItsPlace() {
    // The China text says 08:40 (16:40 the day before in Los Angeles); the UTC start says 02:00Z, 18:00 there.
    let play = L08CodeSession(id: "4812", label: "x", name: "Night walk", startDate: "2026-12-12", startTime: "08:40",
                              timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T02:00:00Z")
    #expect(L08LiveText.codeSession(play).zh == "Night walk · 12月11日 18:00")
    #expect(L08LiveText.codeSession(play).en == "Night walk · Dec 11, 18:00")
}

@MainActor @Test func withoutAZoneAPlayKeepsTodaysText() {
    let play = L08CodeSession(id: "4812", label: "x", name: "Night walk", startDate: "2026-12-12", startTime: "08:40",
                              timezone: nil, startAtUtc: "2026-12-12T02:00:00Z")
    #expect(L08LiveText.codeSession(play).zh == "Night walk · 12月12日 08:40")
}

@Test func theClubCalendarReadsStartAtUtcAndEndAtUtc() throws {
    let rows: String = """
    {"activityId":11,"startDate":"2026-12-25 19:30:00","timezone":"America/New_York","startAtUtc":"2026-12-25T11:30:00Z","endAtUtc":"2026-12-25T13:30:00Z"},
    {"activityId":12,"startDate":"2026-12-18 19:30:00","startAt":"2026-12-18T11:30:00Z"}
    """
    let data = Data("{\"clubId\":7,\"month\":\"2026-12\",\"scope\":\"PUBLIC\",\"truncated\":false,\"sessions\":[\(rows)]}".utf8)
    let read: [ClubDatesSession] = try #require(ClubDatesSessions.decode(data, clubID: "7", month: "2026-12"))
    #expect(read[0].startAt == "2026-12-25T11:30:00Z" && read[0].endAt == "2026-12-25T13:30:00Z")
    #expect(read[1].startAt == "2026-12-18T11:30:00Z" && read[1].endAt == nil)
}
