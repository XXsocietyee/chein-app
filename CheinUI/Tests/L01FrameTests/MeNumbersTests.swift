import CheinRoute
import Testing
@testable import L01Frame

/// allin-02 (12-26): 我的 claims 未上榜 and 还没有填写简介 only when the server said so.
@Suite struct MeNumbersTests {
    private func profile(rank: Int? = nil, rankRead: Bool, intro: String = "", aboutRead: Bool) -> L01LiveProfile {
        L01LiveProfile(level: nil, city: nil, following: nil, followers: nil, intro: intro, joinDate: nil, streakDays: nil,
                       experience: nil, points: nil, pointsRank: rank, badgeCount: nil, orders: nil,
                       rankRead: rankRead, aboutRead: aboutRead)
    }

    @Test func aRankThatWasNotReadIsNotUnranked() {
        #expect(L01MeFormat.rank(nil) == nil)
        #expect(L01MeFormat.rank(profile(rankRead: false, aboutRead: true)) == nil)
        #expect(L01MeFormat.spokenRank(nil).zh == "排行榜")
        #expect(L01MeFormat.rank(profile(rankRead: true, aboutRead: true))?.zh == "未上榜")
        #expect(L01MeFormat.rank(profile(rank: 18, rankRead: true, aboutRead: true))?.zh == "第 18 名")
    }

    @Test func aBioThatWasNotReadIsNotMissing() {
        #expect(L01MeFormat.intro(nil) == nil)
        #expect(L01MeFormat.intro(profile(rankRead: true, aboutRead: false)) == nil)
        #expect(L01MeFormat.intro(profile(rankRead: true, aboutRead: true))?.zh == "还没有填写简介")
        #expect(L01MeFormat.intro(profile(rankRead: true, intro: "慢慢走", aboutRead: true))?.zh == "慢慢走")
    }
}

/// allin5-02: the join date in words, as the approved page writes it; a month outside the year is no date.
@Test func theJoinDateIsInWords() {
    #expect(L01MeFormat.joined("2026-08-01", lang: .zh) == "2026 年 8 月")
    #expect(L01MeFormat.joined("2026-08-01", lang: .en) == "Aug 2026")
    #expect(L01MeFormat.joined("2026-13-01", lang: .en) == nil)
}

/// allin5-02: no link without a member id.
@Test func aProfileLinkNeedsAMember() {
    #expect(L01MeFormat.profileLink(0) == nil)
    #expect(L01MeFormat.profileLink(-1) == nil)
}

/// allin5-02: the daily bars claim a number of days, so they need the whole month.
@MainActor @Test func theDailyBarsNeedTheWholeMonth() {
    func month(partial: Bool) -> L01LiveMonth {
        L01LiveMonth(year: 2026, month: 12, today: 26, daysInMonth: 31, routes: 40, places: 60, stamps: 12,
                     items: [], partial: partial)
    }
    #expect(L01ImpactMonthLiveBody.showsDays(month(partial: false)))
    #expect(!L01ImpactMonthLiveBody.showsDays(month(partial: true)))
}

/// allin2-08: the player code is the server's picture or nothing, never the sample.
@MainActor @Test func thePlayerCodeIsOnlyTheServersPicture() {
    let real = L01LivePlayerCode(pictureURL: "https://example.com/code.png", inviteLink: nil)
    #expect(L01MePlayerCode.picture(.loaded(real))?.absoluteString == "https://example.com/code.png")
    #expect(L01MePlayerCode.picture(.loaded(L01LivePlayerCode(pictureURL: "http://example.com/code.png", inviteLink: nil))) == nil)
    #expect(L01MePlayerCode.picture(.failed(message: "")) == nil)
    #expect(L01MePlayerCode.picture(.loading) == nil)
}
