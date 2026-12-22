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
