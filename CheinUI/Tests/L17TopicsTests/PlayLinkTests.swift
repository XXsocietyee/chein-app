import Testing
@testable import L17Topics

// play-session reads a real play only with `topicId` / `activityId`; without one a live play shows 链接已失效.

@Test func livePlayCarriesTheTopicID() {
    #expect(L17PlayLink.params(topicLaneID: "live-42", live: true) == ["topicId": "42"])
    #expect(L17PlayLink.params(topicLaneID: "42", live: true) == ["topicId": "42"])
}

@Test func livePlayWithoutAServerTopicOffersNoButton() {
    #expect(L17PlayLink.params(topicLaneID: nil, live: true) == nil)
    #expect(L17PlayLink.params(topicLaneID: "t1", live: true) == nil)
}

@Test func previewPlayKeepsTheSamplePush() {
    #expect(L17PlayLink.params(topicLaneID: nil, live: false) == [:])
}
