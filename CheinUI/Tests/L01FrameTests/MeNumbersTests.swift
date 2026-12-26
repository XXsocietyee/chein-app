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
