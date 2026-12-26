import Testing
import CheinRoute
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
    // The role card needs its theme's id (digits); without one the participation list stays the way in.
    #expect(L16Dest(pageID: "character", state: "normal").liveTargetID == "participation-list")
    #expect(L16Dest(pageID: "character", state: "normal", param: "71").liveTargetID == "character")
    for bad in ["", "0", "-3", "071", "t1", "夜行侦探"] {
        #expect(L16Dest(pageID: "character", state: "normal", param: bad).liveTargetID == "participation-list")
    }
    for (deck, target) in [("seal", "p3-stamp-album"), ("badge", "badges"), ("post", "p3-object-cards"),
                           ("char", "participation-list")] {
        #expect(L16Dest(pageID: "collection-book", state: "normal", param: deck).liveTargetID == target)
    }
    #expect(L16Dest(pageID: "growth", state: "normal").liveTargetID == nil)
    #expect(L16Dest(pageID: "report", state: "normal").liveTargetID == nil)
}

@Test func everyWayToTheBadgesShowsTheOneWall() {
    #expect(L16Dest(pageID: "badges", state: "normal").showsBadgeWall)
    #expect(L16Dest(pageID: "collection-book", state: "normal", param: "badge").showsBadgeWall)
    #expect(!L16Dest(pageID: "collection-book", state: "normal", param: "seal").showsBadgeWall)
    #expect(!L16Dest(pageID: "badge-3d", state: "normal").showsBadgeWall)
}

@Test func badgeGroupsWithTheSameWordsAreOne() {
    func live(_ code: String, _ group: String) -> L16LiveBadge {
        L16LiveBadge(code: code, name: code, nameEn: nil, iconURL: nil, earnedAt: nil, about: nil, condition: nil, group: group)
    }
    let groups = L16LiveMap.badgeGroups([live("a", "EXPLORE"), live("b", ""), live("c", "NEW_CODE"), live("d", "CO_CREATE"), live("e", "COCREATE")])
    #expect(groups.map(\.title.zh) == ["探索", "徽章", "共创"])
    #expect(groups.map(\.items.count) == [1, 2, 2])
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

@Test func liveInviteRowsCarryNoInventedDate() {
    // 12-24: an unknown join time is no date and no month heading; the row words come from InvitePage (trust.js).
    let pending = L16LiveMap.invitePerson(L16LiveInvitee(id: "7", name: nil, avatarURL: nil, joinedAt: nil, reward: .pendingFirstPurchase))
    #expect(pending.when.zh.isEmpty)
    #expect(pending.muted && !pending.syncing)
    #expect(pending.key == "7")
    let syncing = L16LiveMap.invitePerson(L16LiveInvitee(id: "8", name: "阿柚", avatarURL: "", joinedAt: "2026-12-09 20:14:00", reward: .notSynced))
    #expect(syncing.syncing)
    #expect(syncing.avatarURL == nil)
    #expect(syncing.when.zh == "12月9日 20:14")
    #expect(syncing.when.en == "Dec 9, 8:14 PM")
    let paid = L16LiveMap.invitePerson(L16LiveInvitee(id: "9", name: "老周", avatarURL: nil, joinedAt: nil, reward: .earned(points: "120")))
    #expect(paid.reward.zh == "+120")
    #expect(!paid.muted)
    let months = L16LiveMap.inviteMonths([
        L16LiveInvitee(id: "1", name: "a", avatarURL: nil, joinedAt: "2026-12-09 20:14:00", reward: .earned(points: "120")),
        L16LiveInvitee(id: "2", name: "b", avatarURL: nil, joinedAt: nil, reward: .pendingFirstPurchase),
    ])
    #expect(months.map(\.label.zh) == ["2026年12月", ""])
}

@Test func liveBoardRowsKeepTheServersMemberID() {
    // 12-24: a board row opens a profile only with the member id the server sent.
    let board = L16LiveBoard(rows: [
        L16LiveBoardRow(rank: 1, name: "城", avatarURL: nil, points: 10, memberID: "42"),
        L16LiveBoardRow(rank: 2, name: "街", avatarURL: nil, points: 8),
    ], myRank: nil, myPoints: nil)
    #expect(L16LiveMap.boardRows(board).map(\.memberID) == ["42", nil])
}

@Test func liveBoardRowsKeepThePictureTheRankAndTheOwnRow() {
    let board = L16LiveBoard(rows: [
        L16LiveBoardRow(rank: 1, name: "城", avatarURL: "https://example.invalid/a.png", points: 10, memberID: "42"),
        L16LiveBoardRow(rank: 1, name: "街", avatarURL: "", points: 10, memberID: "43"),
    ], myRank: 1, myPoints: 10, myMemberID: "43")
    let rows = L16LiveMap.boardRows(board)
    #expect(rows.map(\.avatarURL) == ["https://example.invalid/a.png", nil])
    // Two equal scores share the server's place.
    #expect(rows.map(\.rank) == [1, 1])
    #expect(rows.map(\.mine) == [false, true])
}

@Test func liveBadgesKeepTheirPicture() {
    let badge = L16LiveMap.badge(L16LiveBadge(code: "b", name: "夜行者", nameEn: nil, iconURL: "https://example.invalid/b.png",
                                              earnedAt: "2026.12.01", about: nil, condition: nil, group: ""), index: 0)
    #expect(badge.iconURL == "https://example.invalid/b.png")
    let bare = L16LiveMap.badge(L16LiveBadge(code: "c", name: "城", nameEn: nil, iconURL: "", earnedAt: nil, about: nil,
                                             condition: nil, group: ""), index: 1)
    #expect(bare.iconURL == nil)
}

@Test @MainActor func liveStatesUseTheScriptedProviderInTheReviewHostOnly() {
    // `<page>@live`: CheinHost and previews (samples allowed) read the scripted provider; the app never installs it.
    guard CheinData.samplesAllowed else { return }
    L16LiveSample.install()
    #expect(L16Live.data != nil)
    #expect(L16Live.safety != nil)
    #expect(L16Live.data?.isSignedIn == true)
    L16Live.scripted = nil
    L16Live.scriptedSafety = nil
    #expect(L16Growth.pages.filter { $0.states.contains("live") }.map(\.id)
        == ["character", "badges", "growth", "leaderboard", "report", "report-list", "report-detail", "complaint", "invite"])
}
