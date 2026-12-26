import Testing
@testable import L04Passport

// ui-1 walk-share: the sheet's audience rules and copy (design B1). Trim / revoke rules are tested in Core
// (Tests/CoreTests/RoamWalkShareTests.swift).
@Test func recordShareOnlyMeNeverMakesALink() {
    #expect(RecordShareAudience.withLink.makesLink)
    #expect(RecordShareAudience.onlyMe.makesLink == false)
    #expect(RecordShareAudience.allCases == [.withLink, .onlyMe])
    #expect(RecordShareText.label(.withLink).zh == "获得链接的人")
    #expect(RecordShareText.label(.withLink).en == "Anyone with the link")
}

@Test func recordShareButtonAndNoteFollowTheAudience() {
    #expect(RecordShareText.button(.withLink).zh == "分享链接")
    #expect(RecordShareText.button(.onlyMe).zh == "存成图片")
    #expect(RecordShareText.note(.onlyMe).zh == "不生成链接，仅可存成图片。")
    for audience in RecordShareAudience.allCases {
        #expect(RecordShareText.button(audience).en.isEmpty == false)
        #expect(RecordShareText.note(audience).en.isEmpty == false)
    }
}

@Test func recordShareImageOnlyHasOneShortReason() {
    #expect(RecordShareText.reason(.signedOut).zh == "登录后可分享链接。")
    #expect(RecordShareText.reason(.noSession).zh.contains("存成图片"))
    #expect(RecordShareText.reason(.trackExpired).zh.contains("存成图片"))
}

/// Review on #700: the walk is read once when the sheet opens and each trim step is computed once; moving the slider
/// through every step twice only picks cached values.
@MainActor final class RecordShareCountingData: RecordShareData {
    var walkReads = 0
    var keptReads: [Int: Int] = [:]
    func recordShareWalk(_ runID: String) async -> RecordShareWalk? {
        walkReads += 1
        return RecordShareWalk(route: [.init(lat: 31.21, lng: 121.45), .init(lat: 31.20, lng: 121.44)], places: [], imageOnly: nil)
    }
    func recordShareKept(_ runID: String, percent: Int) -> RecordShareKept {
        keptReads[percent, default: 0] += 1
        return RecordShareKept(route: [], placeIndices: [])
    }
    func recordShareLink(_ runID: String, percent: Int, audience: RecordShareAudience) async -> RecordShareOutcome { .failed }
    func recordShareStopAll() async -> Bool { false }
}

@MainActor @Test func recordShareSliderSweepsReadTheWalkOnce() async {
    let data = RecordShareCountingData()
    let model = RecordShareModel()
    await model.load(data, runID: "1700000000000")
    for _ in 0..<2 {
        for percent in 10...40 { _ = model.kept(percent) }
        for percent in (10...40).reversed() { _ = model.kept(percent) }
    }
    #expect(data.walkReads == 1)
    #expect(data.keptReads.count == 31)
    #expect(data.keptReads.values.allSatisfy { $0 == 1 })
}

@MainActor @Test func recordShareSampleKeepsTheMiddleAndDropsEndPlaces() {
    let kept = RecordShareSample.shared.recordShareKept("s1", percent: 40)
    #expect(kept.route.count >= 2)
    #expect(kept.placeIndices.contains(0) == false)
    #expect(kept.placeIndices.contains(2) == false)
}

/// With a publisher the walk's own reason counts; without one the link is closed whatever the walk is, and the sheet's
/// line speaks of the picture only.
@Test func recordShareOffersALinkOnlyWithAPublisher() {
    #expect(RecordShareImageOnly.offered(linkOpen: true, reason: nil) == nil)
    #expect(RecordShareImageOnly.offered(linkOpen: true, reason: .trackExpired) == .trackExpired)
    let reasons: [RecordShareImageOnly?] = [nil, .signedOut, .noSession, .trackExpired]
    for reason in reasons {
        #expect(RecordShareImageOnly.offered(linkOpen: false, reason: reason) == .linkClosed)
    }
    #expect(RecordShareText.reason(.linkClosed).zh == "仅可存成图片。")
    #expect(RecordShareText.reason(.linkClosed).zh.contains("链接") == false)
    #expect(RecordShareText.reason(.linkClosed).en.lowercased().contains("link") == false)
}
