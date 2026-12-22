import Testing
@testable import CheinRoute

@MainActor private final class Sink: CheinUsageData {
    var topics: [Int] = []
    func topicOpened(id: Int) { topics.append(id) }
    func searchSubmitted(results: Int?, categoryID: Int?) {}
    func topicPosterSaved(id: Int, saved: Bool) {}
    func postLinkCopied(id: Int) {}
    func cityGameStarted(game: String, resumed: Bool) {}
    func cityGameFinished(game: String) {}
    func cityGameFailed(game: String, reason: String) {}
}

@MainActor @Suite(.serialized) struct CheinUsageTests {
    @Test func usageReachesTheRegisteredSinkOnly() {
        CheinData.reset()
        defer { CheinData.reset() }
        #expect(CheinUsage.data == nil)
        let sink = Sink()
        CheinData.register((any CheinUsageData).self, sink)
        CheinUsage.data?.topicOpened(id: 12)
        #expect(sink.topics == [12])
    }
}
