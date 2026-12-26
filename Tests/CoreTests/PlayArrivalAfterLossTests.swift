import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// An arrival whose reply was lost holds the arrival service of the whole run, not only its stop: a host that settles the
/// run with another read must call `reread()` before the next arrival, or that one is never sent.
@available(macOS 14.0, *)
@MainActor final class PlayArrivalAfterLossTests: XCTestCase {
    private func nodes(done: Set<Int>) -> PlayRecoveryRecordingTransport.Response {
        let rows = [700, 701, 702].map { (id: Int) -> String in "{\"nodeId\":\(id),\"done\":\(done.contains(id)),\"validationMethod\":0}" }
        let run = "{\"mode\":1,\"registered\":true,\"playable\":true,\"total\":3,\"doneCount\":\(done.count),\"nodes\":[\(rows.joined(separator: ","))]}"
        return .reply(PlayExperienceSyntheticFixtures.envelope(run), 200)
    }

    func testTheNextStopIsSentOnlyAfterTheLostArrivalWasReadAgain() async throws {
        let session = try PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-cn", token: "synthetic-token")
        let wire = PlayRecoveryRecordingTransport()
        wire.responses["/api/play/nodes"] = nodes(done: [700])
        wire.responses["/api/play/action-context"] = .reply(Data(#"{"code":200,"data":{"routeSessionId":"501","expectedRouteVersion":2}}"#.utf8), 200)
        wire.responses["/api/play/arrive"] = .failure(.unknownResult)
        wire.responses["/api/play/action-receipt"] = .reply(Data(#"{"code":520,"data":null}"#.utf8), 200)
        let configuration = try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/")))
        let service = PlayExperienceService(configuration: configuration, transport: wire, enabled: [.reads, .classicCompletion, .actionContextBinding])
        let model = PlayExperienceCoordinator(scope: .activity(41), service: service, recovery: PlayMemoryCompletionRecovery(),
                                              pausedStorage: PlayMemoryPausedStorage(), currentSession: { session })
        func arrivals() -> Int { wire.requests.filter { $0.url?.path == "/api/play/arrive" }.count }

        await model.load()
        let arrival = PlayArrivalService(runtime: model, location: nil)
        await arrival.arrive(nodeID: 701, context: model.interactionContext)
        XCTAssertEqual(arrival.phase, .unknown)
        XCTAssertEqual(arrivals(), 1)

        // The player refreshes the page: the server has the arrival after all.
        wire.responses["/api/play/action-receipt"] = .reply(Data(#"{"code":200,"data":{"nodeId":701}}"#.utf8), 200)
        wire.responses["/api/play/nodes"] = nodes(done: [700, 701])
        await model.load()
        XCTAssertFalse(model.unresolved)
        XCTAssertEqual(arrival.offer(for: 702), .stationTap)

        await arrival.arrive(nodeID: 702, context: model.interactionContext)
        XCTAssertEqual(arrival.phase, .unknown, "still about the stop before")
        XCTAssertEqual(arrivals(), 1)

        await arrival.reread()
        XCTAssertEqual(arrival.phase, .succeeded)
        await arrival.arrive(nodeID: 702, context: model.interactionContext)
        XCTAssertEqual(arrivals(), 2)
    }
}
