import Foundation
import Testing
@testable import CheinRoute

private let beijing = TimeZone(identifier: "Asia/Shanghai")!

/// QA-088: the 帖文 feed showed the server's `12-18T22:48`.
@Test func feedTimeIsRelativeAndNeverTheRawServerText() throws {
    let now = try #require(CheinPostTime.date("2026-12-19 10:48:00"))
    let label = CheinPostTime.label("2026-12-18T22:48:00", now: now, timeZone: beijing)
    #expect(label.zh == "12小时前")
    #expect(label.en == "12 hours ago")
    #expect(!label.zh.contains("T"))
    #expect(CheinPostTime.label("2026-12-19 10:47:40", now: now, timeZone: beijing).zh == "刚刚")
    #expect(CheinPostTime.label("2026-12-19T10:40:00.000+08:00", now: now, timeZone: beijing).en == "8 minutes ago")
}

@Test func olderPostsShowTheDateAndAnotherYearAddsTheYear() throws {
    let now = try #require(CheinPostTime.date("2026-12-19 10:48:00"))
    let sameYear = CheinPostTime.label("2026-11-02 08:00:00", now: now, timeZone: beijing)
    #expect(sameYear.zh == "11月2日")
    #expect(sameYear.en == "Nov 2")
    let lastYear = CheinPostTime.label("2025-11-02 08:00:00", now: now, timeZone: beijing)
    #expect(lastYear.zh == "2025年11月2日")
    #expect(lastYear.en == "Nov 2, 2025")
}

@Test func unreadableTimeShowsNothing() {
    #expect(CheinPostTime.label("12-18T22:48").zh.isEmpty)
    #expect(CheinPostTime.label("").en.isEmpty)
}

/// QA-089: an author avatar opens that member's profile by member id, from any lane.
@Test func memberProfileTakesOnlyADigitMemberID() {
    #expect(CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "1217"]) == "member-profile/1217")
    #expect(CheinSessionPage.memberProfilePath(id: "member-profile", params: [:]) == nil)
    #expect(CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "u1217"]) == nil)
    #expect(CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "0"]) == nil)
    #expect(CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "+12"]) == nil)
    #expect(CheinSessionPage.memberProfilePath(id: "friend-profile", params: ["id": "1217"]) == nil)
    #expect(CheinRoute.canOpen("member-profile"))
}

/// links-1226c: the path carries the tab a link names, only a known one, and gives both back.
@Test func memberProfileCarriesAKnownTab() {
    func path(_ tab: String) -> String? {
        CheinSessionPage.memberProfilePath(id: "member-profile", params: ["id": "1217", "tab": tab])
    }
    #expect(path("about") == "member-profile/1217/about")
    #expect(path("achievements") == "member-profile/1217/achievements")
    for tab in ["", "posts", "projects", "About", "../x"] { #expect(path(tab) == "member-profile/1217") }

    #expect(CheinSessionPage.member(path: "member-profile/1217")?.id == 1217)
    #expect(CheinSessionPage.member(path: "member-profile/1217")?.tab == nil)
    #expect(CheinSessionPage.member(path: "member-profile/1217/about")?.id == 1217)
    #expect(CheinSessionPage.member(path: "member-profile/1217/about")?.tab == "about")
    for bad in ["member-profile", "member-profile/", "member-profile/0", "member-profile/07", "member-profile/x",
                "member-profile/7/x", "member-profile/7/about/x", "club-chat/7"] {
        #expect(CheinSessionPage.member(path: bad)?.id == nil)
    }
}
