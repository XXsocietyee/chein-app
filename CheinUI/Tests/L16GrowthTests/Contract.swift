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

/// r17 L08: badges a route's story granted are their own group, after the event medals.
@Test func storyBadgesAreTheirOwnGroup() {
    func live(_ name: String, _ group: String) -> L16LiveBadge {
        L16LiveBadge(code: name, name: name, nameEn: nil, iconURL: nil, earnedAt: "2026.12.22", about: nil, condition: nil, group: group)
    }
    let groups = L16LiveMap.badgeGroups([live("a", "medal"), live("b", "story"), live("c", "story")])
    #expect(groups.map(\.title.zh) == ["活动勋章", "剧情徽章"])
    #expect(groups.map(\.items.count) == [1, 2])
}
