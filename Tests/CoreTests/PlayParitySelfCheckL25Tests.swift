import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// r17 L25 self-check: backend fields other r17 lanes added after the first L25 pass that the app still lacked.
/// Expected values follow the mini-program on those lanes' branches (play-look.js `_introBrief`, play-fly.js
/// `_routeKm`, finish-route-recommendation.js `isEnabled`, playkit-qa `keepGoingSeq`).
final class PlayParitySelfCheckL25Tests: XCTestCase {
    private func result(_ json: String) throws -> PlayNodesResult {
        try JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8))
    }
    private func look() throws -> PlayThemeLookTokens? {
        let doc = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"style":"PAPER","times":["NIGHT"],"story":{"year":1937}}"#.utf8))
        return PlayThemeLookTokens(document: doc)
    }

    // MARK: L31 totalTime / totalMileage on /api/play/nodes

    func testPlayNodesReadsRoutePacing() throws {
        let r = try result(#"{"topicId":9,"nodes":[],"totalTime":5400,"totalMileage":3.2}"#)
        XCTAssertEqual(r.totalTimeSeconds, 5400)
        XCTAssertEqual(r.totalMileageKm, 3.2)
        let text = try result(#"{"topicId":9,"nodes":[],"totalTime":"5400","totalMileage":"3.20"}"#)
        XCTAssertEqual(text.totalTimeSeconds, 5400)
        XCTAssertEqual(text.totalMileageKm, 3.2)
        for bad in [#""totalTime":0,"totalMileage":-1"#, #""totalTime":"x","totalMileage":{}"#, #""totalTime":null"#] {
            let r = try result(#"{"topicId":9,"nodes":[],"# + bad + "}")
            XCTAssertNil(r.totalTimeSeconds, bad)
            XCTAssertNil(r.totalMileageKm, bad)
        }
        let old = try result(#"{"topicId":9,"nodes":[]}"#)
        XCTAssertNil(old.totalTimeSeconds, "old server: field absent, route still decodes")
    }

    func testDepartureBriefShowsServerMinutesAndKilometres() throws {
        let r = try result(#"""
        {"topicId":9,"totalTime":5400,"totalMileage":3.2,"nodes":[{"nodeId":1,"name":"1 · 外滩源"},{"nodeId":2,"name":"乍浦路桥"}]}
        """#)
        let brief = try XCTUnwrap(PlayDepartureBrief.make(look: look(), result: r))
        // Mini-program: [90 分钟, 3.2 公里, 2 站, (章 dropped), 1937 年].
        XCTAssertEqual(brief.stats.map(\.unit), [.minutes, .kilometres, .stops, .year])
        XCTAssertEqual(brief.stats.map(\.value), ["90", "3.2", "2", "1937"])
        let old = try result(#"{"topicId":9,"nodes":[{"nodeId":1,"name":"a"}]}"#)
        XCTAssertEqual(try XCTUnwrap(PlayDepartureBrief.make(look: look(), result: old)).stats.map(\.unit), [.stops, .year])
    }

    func testRouteCardPrefersServerKilometres() throws {
        let layout = PlayRouteFlyLayout.layout([(121.4737, 31.2304), (121.4800, 31.2350), (121.4900, 31.2320)])
        XCTAssertEqual(PlayRouteFlyLayout.routeKilometres(server: 3.2, layout: layout), 3.2)
        XCTAssertEqual(try XCTUnwrap(PlayRouteFlyLayout.routeKilometres(server: nil, layout: layout)), 1.79, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(PlayRouteFlyLayout.routeKilometres(server: 0, layout: layout)), 1.79, accuracy: 0.0001)
        XCTAssertNil(PlayRouteFlyLayout.routeKilometres(server: nil, layout: nil))
        XCTAssertEqual(PlayRouteFlyLayout.routeMinutes(totalTimeSeconds: 5400), 90)
        XCTAssertEqual(PlayRouteFlyLayout.routeMinutes(totalTimeSeconds: 89), 1)
        XCTAssertNil(PlayRouteFlyLayout.routeMinutes(totalTimeSeconds: 20))
        XCTAssertNil(PlayRouteFlyLayout.routeMinutes(totalTimeSeconds: nil))
    }

    // MARK: L12 feature.flag.finishNextRoute (default on)

    func testFinishNextRouteIsDefaultOnAndOnlyExactFalseSwitchesItOff() throws {
        func flags(_ data: String) throws -> LaunchFeatureFlags {
            try LaunchFeatureFlags.decode(Data((#"{"code":200,"data":"# + data + "}").utf8))
        }
        XCTAssertTrue(PlayFinishNextRouteGate.allows(nil), "flag read never ran")
        XCTAssertTrue(PlayFinishNextRouteGate.allows(.unavailable), "failed read keeps the card, like the mini-program")
        XCTAssertTrue(PlayFinishNextRouteGate.allows(.loaded(try flags("{}"))))
        XCTAssertTrue(PlayFinishNextRouteGate.allows(.loaded(try flags(#"{"finishNextRoute":true}"#))))
        XCTAssertTrue(PlayFinishNextRouteGate.allows(.loaded(try flags(#"{"finishNextRoute":0}"#))), "only a JSON false")
        XCTAssertTrue(PlayFinishNextRouteGate.allows(.loaded(try flags(#"{"finishNextRoute":"false"}"#))))
        XCTAssertFalse(PlayFinishNextRouteGate.allows(.loaded(try flags(#"{"finishNextRoute":false}"#))))
    }

    func testExplicitFalseDoesNotChangeDefaultOffFlags() throws {
        let f = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"drops":false,"finishNearbyRoute":true,"bogus":false}}"#.utf8))
        XCTAssertFalse(f.isOn("drops"))
        XCTAssertTrue(f.isOn("finishNearbyRoute"))
        XCTAssertEqual(f.explicitlyOff, ["drops"], "unknown keys are dropped")
        XCTAssertEqual(LaunchFeatureFlags(enabled: ["drops"]), LaunchFeatureFlags(enabled: ["drops"], explicitlyOff: []))
    }

    // MARK: L18 keepGoingSeq

    func testKeepGoingSeq() throws {
        func wire(_ s: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(s.utf8)) }
        XCTAssertEqual(PlayKitKeepGoingPulse.seq(segment: try wire(#"{"lastKeepGoing":true,"keepGoingSeq":2}"#)), 2)
        XCTAssertEqual(PlayKitKeepGoingPulse.seq(segment: try wire(#"{"lastKeepGoing":true}"#)), 0, "old server")
        XCTAssertEqual(PlayKitKeepGoingPulse.seq(segment: try wire(#"{"keepGoingSeq":-3}"#)), 0)
        XCTAssertTrue(PlayKitKeepGoingPulse.isNewHit(previous: 1, segment: try wire(#"{"keepGoingSeq":2}"#)))
        XCTAssertFalse(PlayKitKeepGoingPulse.isNewHit(previous: 2, segment: try wire(#"{"keepGoingSeq":2}"#)), "re-read")
    }
}
