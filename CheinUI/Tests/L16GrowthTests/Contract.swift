import Testing
@testable import L16Growth

enum L16GrowthContract {
    static let ids = [
        "character",
        "orient-score",
        "badges",
        "badge-3d",
        "growth",
        "leaderboard",
        "video-bounty",
        "collection-book",
        "report",
        "report-list",
        "report-detail",
        "complaint",
        "appeal",
        "invite"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L16Growth.pages.map(\.id) == L16GrowthContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L16Growth.pages.count == L16GrowthContract.ids.count)
    for page in L16Growth.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func reportLabelsAndPreviewStatesNeverAuthorizeSubmission() {
    for state in ["form", "submitting", "success", "unknown"] {
        for param in [nil, "帖文", "123", "r9"] as [String?] {
            let dest = L16Dest(pageID: "report", state: state, param: param)
            #expect(L16ReportRoute(dest, hosted: true) == .missingTarget)
            #expect(L16ReportRoute(dest, hosted: false) == .preview)
        }
    }
}

@Test func reportHistoryReselectsTheViewersOwnRecord() {
    for page in ["report-list", "report-detail"] {
        let dest = L16Dest(pageID: page, state: "appealing", param: "r9")
        #expect(L16ReportRoute(dest, hosted: true) == .history)
        #expect(L16ReportRoute(dest, hosted: false) == .preview)
    }
}

@Test func growthWritesRequireTrustedHostRecords() {
    let cases = [
        ("video-bounty", "submitting", "video-bounty"),
        ("orient-score", "pending", "participation-list"),
        ("orient-score", "settled", "participation-list"),
        ("appeal", "normal", "appeal")
    ]
    for (id, state, entry) in cases {
        for param in [nil, "123", "s1", "campaignKey=sample&topicId=1"] as [String?] {
            let dest = L16Dest(pageID: id, state: state, param: param)
            #expect(dest.growthSessionID == entry)
        }
    }
    #expect(L16Dest(pageID: "character", state: "normal").growthSessionID == "participation-list")
}

@Test func albumSegmentsAndCharactersRequireRealCollections() {
    for (deck, entry) in [("seal", "p3-stamp-album"), ("badge", "badges"), ("post", "p3-object-cards"),
                          ("char", "participation-list"), ("unknown", "p3-stamp-album")] {
        #expect(L16Dest(pageID: "collection-book", state: "normal", param: deck).growthSessionID == entry)
    }
    #expect(L16Dest(pageID: "collection-book", state: "loading").growthSessionID == "p3-stamp-album")
    #expect(L16Dest(pageID: "badge-3d", state: "normal", param: "sample").growthSessionID == "badges")
    #expect(L16Dest(pageID: "character", state: "running", param: "42").growthSessionID == "participation-list")
    #expect(L16Dest(pageID: "report", state: "normal").growthSessionID == nil)
}

@Test func liveDataReplacesEveryBorrowedOldScreen() {
    #expect(L16Dest(pageID: "video-bounty", state: "normal").liveTargetID == "video-bounty")
    #expect(L16Dest(pageID: "appeal", state: "normal").liveTargetID == "appeal")
    #expect(L16Dest(pageID: "badge-3d", state: "normal", param: "夜行者").liveTargetID == "badge-3d")
    #expect(L16Dest(pageID: "orient-score", state: "normal").liveTargetID == "participation-list")
    #expect(L16Dest(pageID: "character", state: "normal").liveTargetID == "participation-list")
    for (deck, target) in [("seal", "p3-stamp-album"), ("badge", "badges"), ("post", "p3-object-cards"),
                           ("char", "participation-list")] {
        #expect(L16Dest(pageID: "collection-book", state: "normal", param: deck).liveTargetID == target)
    }
    #expect(L16Dest(pageID: "growth", state: "normal").liveTargetID == nil)
    #expect(L16Dest(pageID: "report", state: "normal").liveTargetID == nil)
}

@Test func liveReportHistoryIsNative() {
    for page in ["report-list", "report-detail"] {
        let dest = L16Dest(pageID: page, state: "normal", param: "12")
        #expect(L16ReportRoute(dest, hosted: true, live: true) == .preview)
    }
    // A new report still needs a real target, live or not.
    #expect(L16ReportRoute(L16Dest(pageID: "report", state: "normal"), hosted: true, live: true) == .missingTarget)
}

@Test func liveProfileReportSubmitsAgainstTheMemberOnly() {
    // QA-256: a live profile's 举报 carries its server member id; with a safety provider the page reports that member.
    let member = L16Dest(pageID: "report", state: "normal", param: "用户", memberID: 42)
    #expect(L16ReportRoute(member, hosted: true, live: true, safety: true) == .member(42))
    #expect(L16ReportRoute(member, hosted: false, safety: true) == .member(42))
    // No safety provider, or no positive member id: still never a submission.
    #expect(L16ReportRoute(member, hosted: true, live: true, safety: false) == .missingTarget)
    #expect(L16ReportRoute(L16Dest(pageID: "report", state: "normal", memberID: 0), hosted: true, safety: true) == .missingTarget)
    #expect(L16ReportRoute(L16Dest(pageID: "report", state: "normal", param: "42"), hosted: true, safety: true) == .missingTarget)
    // A member id never turns the history pages into a report.
    #expect(L16ReportRoute(L16Dest(pageID: "report-list", state: "normal", memberID: 42), hosted: true, safety: true) == .history)
}

@Test func bountyCampaignLinkNeedsKeyAndPositiveTopic() {
    let query = L16BountyCampaignLink(param: "campaignKey=dec_walk&topicId=42")
    #expect(query?.campaignKey == "dec_walk")
    #expect(query?.topicID == "42")
    #expect(L16BountyCampaignLink(param: "dec-walk:7")?.topicID == "7")
    #expect(L16BountyCampaignLink(param: nil) == nil)
    #expect(L16BountyCampaignLink(param: "123") == nil)
    #expect(L16BountyCampaignLink(param: "campaignKey=x&topicId=0") == nil)
    #expect(L16BountyCampaignLink(param: "campaignKey=a b&topicId=3") == nil)
    #expect(L16BountyCampaignLink(param: "campaignKey=sample") == nil)
}

@Test func liveInviteRowsUseTheApprovedTexts() {
    // trust.js `invite`: invStatus / invReward / invTime, and a month with nobody paid shows its head count.
    let pending = L16LiveMap.invitePerson(L16LiveInvitee(id: "7", name: nil, avatarURL: nil, joinedAt: nil, reward: .pendingFirstPurchase))
    #expect(pending.status.zh == "已加入 · 首购待完成")
    #expect(pending.reward.zh == "待解锁")
    #expect(pending.when.zh == "邀请时间暂未记录")
    let syncing = L16LiveMap.invitePerson(L16LiveInvitee(id: "8", name: "阿柚", avatarURL: nil, joinedAt: "2026-12-09 20:14:00", reward: .notSynced))
    #expect(syncing.status.zh == "已加入 · 奖励发放中")
    #expect(syncing.reward.zh == "发放中")
    #expect(syncing.when.zh == "2026-12-09 20:14")
    let paid = L16LiveMap.invitePerson(L16LiveInvitee(id: "9", name: "老周", avatarURL: nil, joinedAt: nil, reward: .earned(points: "120")))
    #expect(paid.status.zh == "首购奖励已到账")
    #expect(paid.reward.zh == "+120")
    let months = L16LiveMap.inviteMonths([
        L16LiveInvitee(id: "1", name: "a", avatarURL: nil, joinedAt: "2026-12-09 20:14:00", reward: .earned(points: "120")),
        L16LiveInvitee(id: "2", name: "b", avatarURL: nil, joinedAt: "2026-11-20 18:31:00", reward: .pendingFirstPurchase),
        L16LiveInvitee(id: "3", name: "c", avatarURL: nil, joinedAt: "2026-11-02 08:00:00", reward: .notSynced),
    ])
    #expect(months.map(\.reward.zh) == ["+120 积分", "2 人"])
}

@Test func liveInviteRowsOpenOnlyARealMember() {
    // A live row opens `member-profile` with the server member id; anything else opens nothing (never a demo profile).
    #expect(L16LiveMap.profileID("42") == "42")
    for key in [nil, "", "0", "-3", "u2", "042", "4 2"] as [String?] {
        #expect(L16LiveMap.profileID(key) == nil)
    }
}
