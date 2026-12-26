import Testing
import CheinDesign
import CheinRoute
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

@Test @MainActor func aRoleCardShowsTheStateTheServerNamed() {
    let row = L16LiveCharacterAttribute(key: "a", label: "a", value: 0, min: 0, max: 5, kind: "stars", kept: true)
    func card(created: Bool, running: Bool = false, rows: [L16LiveCharacterAttribute] = []) -> L16LiveCharacter {
        L16LiveCharacter(topicName: nil, created: created, running: running, attributes: rows, momentum: nil, clocks: [], traits: [])
    }
    #expect(CharacterPage.phase(for: card(created: true)) == "normal")
    #expect(CharacterPage.phase(for: card(created: true, running: true)) == "running")
    #expect(CharacterPage.phase(for: card(created: false, rows: [row])) == "template")
    #expect(CharacterPage.phase(for: card(created: false)) == "empty")
    #expect(CharacterPage.traitLine(L16LiveCharacterTrait(label: "a", about: nil, run: true)).zh == "本局特质")
    #expect(CharacterPage.traitLine(L16LiveCharacterTrait(label: "a", about: "b", run: false)).en == "Trait · b")
}

@Test @MainActor func aDecisionIsAppealableOnlyWhenTheServerSaysSo() {
    func live(_ stage: String, appealable: Bool) -> L16LiveReport {
        L16LiveReport(id: "1", targetKey: "CONTENT", reason: nil, stageKey: stage, created: nil, eta: nil,
                      decided: stage == "RESOLVED", decision: nil, description: nil, timeline: [], appealable: appealable)
    }
    #expect(L16LiveMap.report(live("RESOLVED", appealable: true)).appealable)
    #expect(!L16LiveMap.report(live("RESOLVED", appealable: false)).appealable)
    #expect(ReportDetailPage.phase(for: live("RESOLVED", appealable: true)) == "normal")
    #expect(ReportDetailPage.phase(for: live("APPEALED", appealable: false)) == "appealing")
    #expect(L16LiveMap.report(live("APPEALED", appealable: false)).stage.zh == "申诉中")
    // The server sends no case number: the live answer names none.
    #expect(!ReportDetailPage.accepted(live: true).zh.contains("AP-"))
}

@Test @MainActor func aPageNobodyOwnsSaysItCannotOpen() {
    let bus = L16Bus()
    bus.push("l16-no-such-page", lang: .zh)
    #expect(bus.pending == nil)
    #expect(bus.pushToken == 0)
    #expect(bus.toast == "暂时无法打开")
    bus.push("l16-no-such-page", lang: .en)
    #expect(bus.toast == "Can't open this yet")
}

@Test @MainActor func aReportsLineNamesTheDueDayOnlyWhileItIsOpen() {
    func live(_ stage: String, eta: String?) -> L16Report {
        L16LiveMap.report(L16LiveReport(id: "1", targetKey: "MEMBER", reason: nil, stageKey: stage, created: nil, eta: eta,
                                        decided: stage == "RESOLVED", decision: nil, description: nil, timeline: []))
    }
    let open = live("INVESTIGATING", eta: "2026-12-12 18:00")
    #expect(ReportDetailPage.statusLine(open, appealing: false).zh == "平台正在调查相关事实 · 2026-12-12 18:00 前给出结论")
    #expect(ReportDetailPage.statusLine(open, appealing: true).zh == "申诉已受理，平台会重新调查")
    #expect(ReportDetailPage.statusLine(live("INVESTIGATING", eta: nil), appealing: false).zh == "平台正在调查相关事实")
    #expect(ReportDetailPage.statusLine(live("RESOLVED", eta: "2026-12-12 18:00"), appealing: false).zh == "平台已给出处理结论")
}

@Test @MainActor func everyEventOfAReportShowsWithThePlatformsNote() {
    let events = [
        L16LiveReportEvent(stageKey: "SUBMITTED", note: nil, time: "2026-12-02 21:14"),
        L16LiveReportEvent(stageKey: nil, note: "已联系活动方", time: "2026-12-03 09:00"),
        L16LiveReportEvent(stageKey: "RESOLVED", note: "帖文已删除", time: nil),
    ]
    let nodes = ReportDetailPage.liveNodes(events, created: "2026-12-02 21:14", lang: .zh)
    #expect(nodes.map(\.title) == ["举报已提交", "进度更新", "进入「已处理」"])
    #expect(nodes.map(\.note) == ["", "已联系活动方", "帖文已删除"])
    #expect(nodes[2].time.isEmpty)
}

@Test func theServersChineseSentenceStaysOffTheEnglishPage() {
    let own = CheinCopy(zh: "投诉没有提交", en: "Complaint not submitted")
    let refused = L16LiveMap.message(" 你对该主题已有处理中的投诉 ", fallback: own)
    #expect(refused.zh == "你对该主题已有处理中的投诉")
    #expect(refused.en == "Complaint not submitted")
    #expect(L16LiveMap.message("Too short", fallback: own).en == "Too short")
    #expect(L16LiveMap.message("", fallback: own) == own)
}

@Test func theServersKnownWordsHaveTheirEnglish() {
    #expect(L16LiveMap.reason("自伤或自杀风险").en == "Risk of self-harm or suicide")
    #expect(L16LiveMap.reason("新的原因").en == "新的原因")
    #expect(L16LiveMap.complaintStatus("已先行垫付").en == "Paid in advance")
    #expect(L16LiveMap.complaintStatus(nil).zh == "状态待确认")
    #expect(L16LiveMap.event("").zh == "未命名活动")
}

@Test @MainActor func onlyABadgeTheReadBeforeDidNotHaveIsNew() {
    func record(_ codes: [String]) -> L16LiveGrowth {
        let badges = codes.map { code in
            L16LiveBadge(code: code, name: "n-" + code, nameEn: nil, iconURL: nil, earnedAt: "", about: nil, condition: nil, group: "")
        }
        return L16LiveGrowth(nickname: nil, avatarURL: nil, level: nil, experience: 0, points: 0, badgeCount: codes.count,
                             completedTopics: 0, mileageKm: 0, streakDays: nil, pointsRank: nil, badges: badges)
    }
    #expect(GrowthCenterPage.newlyEarned(record(["a"]), since: nil).isEmpty)
    #expect(GrowthCenterPage.newlyEarned(record(["a", "b"]), since: record(["a"])) == ["n-b"])
    #expect(GrowthCenterPage.newlyEarned(record(["a"]), since: record(["a", "b"])).isEmpty)
}

@Test func aFailedReadSaysTheServersReasonInChineseOnly() {
    let own = CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable")
    let told = L16LiveMap.readFailure("举报记录不存在", own: own)
    #expect(told.zh == "举报记录不存在" && told.en == own.en)
    // Never a code, a state of the page or a technical line.
    for message in ["", "500", "not-open", "Internal Server Error", "系统 Exception"] {
        #expect(L16LiveMap.readFailure(message, own: own).zh == own.zh)
    }
}

@Test @MainActor func anUnknownReportStaysUnknownUntilTheServerAnswers() {
    #expect(ReportPage.phase(after: .done, open: true) == "success")
    #expect(ReportPage.phase(after: .unconfirmed, open: false) == "unknown")
    // No connection: the first try was not sent; a later try leaves the earlier one open.
    #expect(ReportPage.phase(after: .failed(message: nil), open: false) == "failed")
    #expect(ReportPage.phase(after: .failed(message: nil), open: true) == "unknown")
    #expect(ReportPage.phase(after: .failed(message: "不能举报自己"), open: true) == "failed")
    // Opened again for the same member and account only.
    let draft = L16OpenReport.Draft(reason: "骚扰", note: "a")
    L16OpenReport.keep(draft, viewer: 1, member: 990_001)
    #expect(L16OpenReport.draft(viewer: 1, member: 990_001) == draft)
    #expect(L16OpenReport.draft(viewer: 2, member: 990_001) == nil)
    L16OpenReport.keep(nil, viewer: 1, member: 990_001)
    #expect(L16OpenReport.draft(viewer: 1, member: 990_001) == nil)
}
