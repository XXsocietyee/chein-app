#if DEBUG
import XCTest
@testable import Questify

final class StudioJourneyObservationTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let id = UUID()

    private func report(_ kind: StudioJourneyObservation.Kind, consent: Bool = true,
                        revision: Int = 3, scene: Int = 2) -> StudioJourneyObservation {
        .init(teamId: 41, roomId: id, revision: revision, scene: scene, kind: kind, consent: consent)
    }

    func testCanonicalRequestIncludesOnlyOptedInScopeAndAction() throws {
        for kind in [StudioJourneyObservation.Kind.first, .second, .exit] {
            let event = report(kind)
            let call = try event.request(baseURL: base, token: "unit")
            XCTAssertEqual(call.httpMethod, "POST")
            XCTAssertTrue(call.url?.path.hasSuffix("/api/studio/releases/observation") == true)
            XCTAssertFalse(call.httpShouldHandleCookies)
            XCTAssertTrue(StudioRemoteRoute.accepts(call, baseURL: base))
            let body = try XCTUnwrap(call.httpBody)
            XCTAssertEqual(body, try event.request(baseURL: base, token: "unit").httpBody)
            var wire = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(Set(wire.keys), ["teamId", "roomId", "revision", "scene", "kind", "consent"])
            XCTAssertEqual(wire["consent"] as? Bool, true)
            var changed = call
            changed.httpMethod = "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: base))
            changed = call
            changed.url = call.url?.appendingPathComponent("extra")
            XCTAssertFalse(StudioJourneyObservation.accepts(changed, baseURL: base))
            changed = call
            wire["answer"] = "unwanted"
            changed.httpBody = try JSONSerialization.data(withJSONObject: wire, options: .sortedKeys)
            XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: base))
        }
    }

    func testNoConsentInvalidSceneAndMismatchedReceiptsFailClosed() {
        for value in [report(.first, consent: false), report(.exit, scene: 0),
                      report(.second, scene: 129), report(.exit, revision: -1)] {
            XCTAssertThrowsError(try value.request(baseURL: base, token: "unit"))
        }
        let receipt = StudioJourneyObservation.Receipt(roomId: id, revision: 3, scene: 2, kind: .exit)
        XCTAssertTrue(receipt.matches(report(.exit)))
        XCTAssertFalse(receipt.matches(report(.first)))
        XCTAssertFalse(receipt.matches(report(.exit, consent: false)))
        XCTAssertFalse(receipt.matches(report(.exit, revision: 4)))
        XCTAssertFalse(receipt.matches(report(.exit, scene: 3)))
        XCTAssertFalse(receipt.matches(.init(teamId: 41, roomId: UUID(), revision: 3, scene: 2, kind: .exit, consent: true)))
    }

    func testLegacyWeeksAndProtectedDetailDoNotExposeSmallOrPartialBreakdowns() throws {
        let old = StudioJourney.Week.Scene(scene: 1, pass: .pending)
        XCTAssertTrue(old.valid(in: .pending))
        var active = old
        active.wrong = .medium
        XCTAssertFalse(active.valid(in: .ten))
        active.slow = .pending
        active.reportedExit = .pending
        active.reportedDeepHint = .zero
        XCTAssertTrue(active.valid(in: .ten))
        XCTAssertFalse(active.valid(in: .pending))
        XCTAssertFalse(active.valid(in: .five))
        let (first, second) = StudioJourneyHelp.lines(.field, field: "site")
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(second.contains("查档"))
    }
}
#endif
