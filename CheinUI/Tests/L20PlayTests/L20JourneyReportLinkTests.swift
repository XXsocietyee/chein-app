import Testing
@testable import L20Play

// ui-1 live-report: the 旅程手记 row opens 本局战报 with the play's id, and is hidden in live mode without one.

@Test func journeyReportRowPassesThePlayScope() {
    #expect(L20JourneyReportLink.params(["activityId": "9", "topicId": "4"], live: true) == ["activityId": "9"])
    #expect(L20JourneyReportLink.params(["topicId": "4"], live: true) == ["topicId": "4"])
}

@Test func journeyReportRowIsHiddenLiveWithoutIds() {
    #expect(L20JourneyReportLink.params([:], live: true) == nil)
    #expect(L20JourneyReportLink.params(["activityId": "0", "topicId": "x"], live: true) == nil)
    // Previews / CheinHost keep the plain link.
    #expect(L20JourneyReportLink.params([:], live: false) == [:])
}

// 出示核销码 / 入场码: live only when citynode-code is open and the node id is a real one; samples as before.
@Test func codeEntryShowsOnlyWhereACodeCanCome() {
    #expect(L20CodeEntry.shows(live: true, codeOpen: true, poiID: "12"))
    #expect(!L20CodeEntry.shows(live: true, codeOpen: false, poiID: "12"))
    #expect(!L20CodeEntry.shows(live: true, codeOpen: true, poiID: "n1"))
    #expect(!L20CodeEntry.shows(live: true, codeOpen: true, poiID: "0"))
    #expect(!L20CodeEntry.shows(live: true, codeOpen: true, poiID: nil))
    #expect(L20CodeEntry.shows(live: false, codeOpen: false, poiID: nil))
}
