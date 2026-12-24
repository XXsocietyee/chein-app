#if DEBUG
import Testing
@testable import L17Topics

// `@live` host states draw the live views with scripted answers (DEBUG only).

@Test func liveStatesExistOnlyForPagesWithALiveView() {
    #expect(L17LiveSampleScenario.states(for: "topic-detail") == ["live", "live-empty", "live-error"])
    #expect(L17LiveSampleScenario.states(for: "earnings").isEmpty)
    #expect(L17LiveSampleScenario(rawValue: "live-empty") == .empty)
}

@Test func liveTopicDetailOpensAServerTopic() {
    #expect(L17LiveSampleScenario.pushID("topic-detail", .filled) == "901")
    // live-empty: the topic without sessions (暂无场次).
    #expect(L17LiveSampleScenario.pushID("topic-detail", .empty) == "904")
    #expect(L17LiveSampleScenario.pushID("topic-tickets", .filled) == nil)
}

@MainActor @Test func liveSampleAnswersByScenario() async {
    guard case .loaded(let topics) = await L17LiveSample(.filled).l17Topics() else { Issue.record("filled"); return }
    #expect(topics.count == 4)
    #expect(Set(topics.map(\.title)).count == topics.count)
    if case .empty = await L17LiveSample(.empty).l17Topics() {} else { Issue.record("empty") }
    if case .failed = await L17LiveSample(.failed).l17Topic(id: 901) {} else { Issue.record("failed") }
    guard case .loaded(let noSessions) = await L17LiveSample(.empty).l17Topic(id: 904) else { Issue.record("904"); return }
    #expect(noSessions.tickets.isEmpty)
}

@MainActor @Test func screenInstallsAndClearsTheScenario() {
    _ = L17TopicsScreen(pageID: "topic-detail", state: "live")
    #expect(L17Live.sampleScenario == .filled)
    #expect(!L17Data.showsSamples)
    _ = L17TopicsScreen(pageID: "topic-detail", state: "normal")
    #expect(L17Live.sampleScenario == nil)
}
#endif
