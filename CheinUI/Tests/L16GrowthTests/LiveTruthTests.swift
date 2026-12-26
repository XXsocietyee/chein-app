import Testing
import CheinDesign
@testable import L16Growth

// What the live pages say when the server answered only in part (ui-1, 12-26).

private func growth(badges: Int?, themes: Int?, points: Int? = 0, distance: Double? = 0) -> L16LiveGrowth {
    L16LiveGrowth(nickname: nil, avatarURL: nil, level: nil, experience: 0, points: points, badgeCount: badges,
                  completedTopics: themes, mileageKm: distance, streakDays: nil, pointsRank: nil, badges: [])
}

@Test func onlyAReadEmptyRecordIsANewPlayer() {
    #expect(L16LiveMap.isNewPlayer(growth(badges: 0, themes: 0)))
    #expect(L16LiveMap.isNewPlayer(growth(badges: 0, themes: 0, points: nil, distance: nil)))
    // The points record, or the finished themes, could not be read.
    #expect(!L16LiveMap.isNewPlayer(growth(badges: nil, themes: 0)))
    #expect(!L16LiveMap.isNewPlayer(growth(badges: 0, themes: nil)))
    // Points or a walked distance are progress.
    #expect(!L16LiveMap.isNewPlayer(growth(badges: 0, themes: 0, points: 20)))
    #expect(!L16LiveMap.isNewPlayer(growth(badges: 0, themes: 0, distance: 3.2)))
}

@Test @MainActor func invitePaidCountIsTheWholeLedger() {
    // One loaded person of a ledger with three paid ones: the page counts the ledger.
    let row = L16LiveInvitee(id: "1", name: "a", avatarURL: nil, joinedAt: nil, reward: .earned(points: "120"))
    let page = L16LiveInvitePage(invitees: [row], total: 40, hasMore: true, rewardsReady: true, paidCount: 3, paidPoints: "360")
    #expect(InvitePage.paid(page)?.people == 3)
    #expect(InvitePage.paid(page)?.points == "360")
    // While the ledger is not ready there is no total to show.
    let waiting = L16LiveInvitePage(invitees: [row], total: 40, hasMore: true, rewardsReady: false)
    #expect(InvitePage.paid(waiting) == nil)
}

@Test func aReportWithoutAReasonNamesNone() {
    func live(_ reason: String?) -> L16Report {
        L16LiveMap.report(L16LiveReport(id: "1", targetKey: "CONTENT", reason: reason, stageKey: "SUBMITTED", created: nil, eta: nil,
                                        decided: false, decision: nil, description: nil, timeline: []))
    }
    #expect(live(nil).heading(.zh) == "帖文举报")
    #expect(live("骚扰或人身攻击").heading(.zh) == "帖文举报 · 骚扰或人身攻击")
}

@Test @MainActor func onlyAReadInviteHistoryOffersTheShare() {
    for phase in ["normal", "pending-sync", "empty"] { #expect(InvitePage.sharesLink(phase)) }
    for phase in ["loading", "error", "signed-out", "no-permission"] { #expect(!InvitePage.sharesLink(phase)) }
}
