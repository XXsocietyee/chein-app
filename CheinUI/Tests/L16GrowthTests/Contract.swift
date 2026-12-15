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
