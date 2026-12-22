import Testing
@testable import L04Passport

// ui-1 walk-share: the sheet's audience rules and copy (design B1). Trim / revoke rules are tested in Core
// (Tests/CoreTests/RoamWalkShareTests.swift).
@Test func recordShareOnlyMeNeverMakesALink() {
    #expect(RecordShareAudience.withLink.makesLink)
    #expect(RecordShareAudience.onlyMe.makesLink == false)
    #expect(RecordShareAudience.allCases == [.withLink, .onlyMe])
    #expect(RecordShareText.label(.withLink).zh == "有链接的人")
    #expect(RecordShareText.label(.withLink).en == "Anyone with the link")
}

@Test func recordShareButtonAndNoteFollowTheAudience() {
    #expect(RecordShareText.button(.withLink).zh == "分享链接")
    #expect(RecordShareText.button(.onlyMe).zh == "存成图片")
    #expect(RecordShareText.note(.onlyMe).zh == "不生成链接，只能把图片存到手机。")
    for audience in RecordShareAudience.allCases {
        #expect(RecordShareText.button(audience).en.isEmpty == false)
        #expect(RecordShareText.note(audience).en.isEmpty == false)
    }
}

@Test func recordShareImageOnlyHasOneShortReason() {
    #expect(RecordShareText.reason(.signedOut).zh == "登录后才能分享链接。")
    #expect(RecordShareText.reason(.noSession).zh.contains("存成图片"))
    #expect(RecordShareText.reason(.trackExpired).zh.contains("存成图片"))
}

@MainActor @Test func recordShareSampleKeepsTheMiddleAndDropsEndPlaces() {
    let kept = RecordShareSample.shared.recordShareKept("s1", percent: 40)
    #expect(kept.route.count >= 2)
    #expect(kept.placeIndices.contains(0) == false)
    #expect(kept.placeIndices.contains(2) == false)
}
