#if DEBUG
import Testing
@testable import L17Topics

// `@live` host states draw the live views with scripted answers (DEBUG only).

@Test func liveStatesExistOnlyForPagesWithALiveView() {
    #expect(L17LiveSampleScenario.states(for: "topic-detail") == ["live", "live-self-play", "live-no-sessions", "live-route", "live-error"])
    #expect(L17LiveSampleScenario.states(for: "topic-tickets") == ["live", "live-empty", "live-error"])
    #expect(L17LiveSampleScenario.states(for: "earnings").isEmpty)
    #expect(L17LiveSampleScenario(rawValue: "live-empty") == .empty)
}

@Test func liveTopicDetailOpensAServerTopic() {
    #expect(L17LiveSampleScenario.pushID("topic-detail", .filled) == "901")
    // live-no-sessions: the topic without sessions (暂无场次); live-self-play: the free topic whose self-play opens.
    #expect(L17LiveSampleScenario.pushID("topic-detail", .noSessions) == "904")
    #expect(L17LiveSampleScenario.pushID("topic-detail", .selfPlay) == "903")
    #expect(L17LiveSampleScenario.route.pageState == "route")
    #expect(L17LiveSampleScenario.filled.pageState == "normal")
    #expect(L17LiveSampleScenario.pushID("topic-tickets", .filled) == nil)
}

@MainActor @Test func liveSampleAnswersByScenario() async {
    guard case .loaded(let topics) = await L17LiveSample(.filled).l17Topics() else { Issue.record("filled"); return }
    #expect(topics.count == 4)
    #expect(Set(topics.map(\.title)).count == topics.count)
    if case .empty = await L17LiveSample(.empty).l17Topics() {} else { Issue.record("empty") }
    if case .failed = await L17LiveSample(.failed).l17Topic(id: 901) {} else { Issue.record("failed") }
    guard case .loaded(let noSessions) = await L17LiveSample(.noSessions).l17Topic(id: 904) else { Issue.record("904"); return }
    #expect(noSessions.tickets.isEmpty)
    guard case .loaded(let free) = await L17LiveSample(.selfPlay).l17Topic(id: 903) else { Issue.record("903"); return }
    #expect(free.selfPlayPrice == 0)
    #expect(L17LiveSample(.selfPlay).l17SelfPlayOpens(topicID: 903))
    #expect(!L17LiveSample(.filled).l17SelfPlayOpens(topicID: 903))
}

@MainActor @Test func screenInstallsAndClearsTheScenario() {
    _ = L17TopicsScreen(pageID: "topic-detail", state: "live")
    #expect(L17Live.sampleScenario == .filled)
    #expect(!L17Data.showsSamples)
    _ = L17TopicsScreen(pageID: "topic-detail", state: "normal")
    #expect(L17Live.sampleScenario == nil)
}
#endif
