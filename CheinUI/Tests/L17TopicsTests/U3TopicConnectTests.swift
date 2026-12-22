import Foundation
import Testing
import CheinRoute
@testable import L17Topics

// u3 · 12-22 connect: 本局战报 params and the 发给朋友 request of the theme pages.

@Test func reportParamsFinishedRun() {
    #expect(U3TopicConnect.reportParams(topicID: 9915101, runID: 1042, unfinished: false) == ["topicId": "9915101", "runId": "1042"])
}

@Test func reportParamsWithActivityAboveZeroOnly() {
    #expect(U3TopicConnect.reportParams(topicID: 7, runID: 8, activityID: 3, unfinished: false) == ["topicId": "7", "runId": "8", "activityId": "3"])
    #expect(U3TopicConnect.reportParams(topicID: 7, runID: 8, activityID: 0, unfinished: false) == ["topicId": "7", "runId": "8"])
}

@Test func reportParamsHiddenForUnfinishedOrMissingIDs() {
    #expect(U3TopicConnect.reportParams(topicID: 7, runID: 8, unfinished: true) == nil)
    #expect(U3TopicConnect.reportParams(topicID: 0, runID: 8, unfinished: false) == nil)
    #expect(U3TopicConnect.reportParams(topicID: 7, runID: 0, unfinished: false) == nil)
}

@Test func themeRequestKindIDTitleLink() throws {
    let request = try #require(U3TopicConnect.themeRequest(serverID: 512, title: "夜行档案", picture: "https://example.invalid/c.jpg"))
    #expect(request.kind == .theme)
    #expect(request.id == "512")
    #expect(request.title == "夜行档案")
    #expect(request.picture == "https://example.invalid/c.jpg")
    // The theme's own link (nil in the test bundle, which has no share base).
    #expect(request.link == U3TopicConnect.themeLink(serverID: 512))
}

@Test func themeRequestNilWithoutServerID() {
    #expect(U3TopicConnect.themeRequest(serverID: 0, title: "夜行档案", picture: nil) == nil)
    #expect(U3TopicConnect.themeRequest(serverID: 512, title: "", picture: nil) == nil)
}
