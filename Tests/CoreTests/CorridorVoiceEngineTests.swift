import Foundation
import XCTest
@testable import QuestifyCore

/// r17-L10 #11: same cases as the mini program `tests/unit/r17-l10-walking-sync-hardening.test.js`.
final class CorridorVoiceEngineTests: XCTestCase {
    private let lat = 31.2304, lng = 121.4737
    private func beat(_ id: String, _ extra: [String: PlayWireValue] = [:]) -> CorridorBeat {
        var row: [String: PlayWireValue] = ["id": .string(id), "triggerType": .string("LANDMARK"), "lat": .number(lat), "lng": .number(lng),
                                            "radiusM": .integer(35), "text": .string(id + " 台词")]
        for (k, v) in extra { row[k] = v }
        return CorridorBeat(.object(row), index: 0)!
    }
    private func at(_ now: TimeInterval, dLat: Double = 0, accuracy: Double? = nil, target: String = "", done: Set<String> = [], busy: Bool = false, progress: Double? = nil) -> CorridorFix {
        CorridorFix(latitude: lat + dLat, longitude: lng, accuracy: accuracy, progress: progress, now: now, targetNodeID: target, doneNodeIDs: done, busy: busy)
    }

    func testParsesOptionalFieldsWithDefaults() {
        let a = beat("a", ["nodeId": .integer(12), "phase": .string("ENROUTE"), "cooldownSec": .integer(30), "minAccuracyM": .integer(40),
                           "castId": .string("c_abc123"), "once": .bool(false), "dwellSec": .integer(8)])
        XCTAssertEqual(a.nodeID, "12"); XCTAssertEqual(a.phase, .enroute); XCTAssertEqual(a.cooldownSeconds, 30)
        XCTAssertEqual(a.minAccuracyMeters, 40); XCTAssertEqual(a.castID, "c_abc123"); XCTAssertFalse(a.once); XCTAssertEqual(a.landmarkDwellSeconds, 8)
        let b = beat("b", ["phase": .string("nowhere"), "castId": .string("Bad Id"), "cooldownSec": .integer(-1)])
        XCTAssertNil(b.phase); XCTAssertEqual(b.castID, ""); XCTAssertEqual(b.cooldownSeconds, CorridorBeat.defaultCooldownSeconds)
        XCTAssertNil(CorridorBeat(.object(["id": .string("empty")]), index: 0))
    }

    func testAccuracyGateDoesNotConsume() {
        var e = CorridorVoiceEngine(beats: [beat("a")])
        XCTAssertNil(e.update(at(1, accuracy: 120)))
        XCTAssertEqual(e.update(at(2, accuracy: 20))?.beat.id, "a")
    }

    func testCooldownQueueKeepsOneAndDropsWhenLeft() {
        var e = CorridorVoiceEngine(beats: [beat("a"), beat("b", ["lat": .number(lat + 0.002)])])
        XCTAssertEqual(e.update(at(0))?.beat.id, "a")
        XCTAssertNil(e.update(at(10, dLat: 0.002))); XCTAssertEqual(e.pending, "b")
        XCTAssertNil(e.update(at(50, dLat: -0.01))); XCTAssertEqual(e.pending, "")
        XCTAssertEqual(e.update(at(95, dLat: 0.002))?.beat.id, "b")
    }

    func testNarrationBusyQueues() {
        var e = CorridorVoiceEngine(beats: [beat("a")])
        XCTAssertNil(e.update(at(0, busy: true))); XCTAssertEqual(e.pending, "a")
        XCTAssertEqual(e.update(at(3))?.beat.id, "a")
    }

    func testNodeScopeAndAfterPhase() {
        var e = CorridorVoiceEngine(beats: [beat("go", ["nodeId": .integer(7), "phase": .string("enroute"), "cooldownSec": .integer(0)]),
                                            beat("end", ["nodeId": .integer(7), "phase": .string("after"), "cooldownSec": .integer(0)])])
        XCTAssertNil(e.update(at(0, target: "8")))
        XCTAssertEqual(e.update(at(1, target: "7"))?.beat.id, "go")
        XCTAssertEqual(e.update(at(3, target: "8", done: ["7"]))?.beat.id, "end")
    }

    func testOnceSurvivesReentryAndLandmarkDwell() {
        var e = CorridorVoiceEngine(beats: [beat("a")])
        XCTAssertNotNil(e.update(at(0)))
        var again = CorridorVoiceEngine(beats: [beat("a")], fired: e.firedIDs)
        XCTAssertNil(again.update(at(0)))
        var d = CorridorVoiceEngine(beats: [beat("w", ["dwellSec": .integer(8)])])
        XCTAssertNil(d.update(at(0))); XCTAssertNil(d.update(at(5)))
        XCTAssertNil(d.update(at(6, dLat: -0.01))); XCTAssertNil(d.update(at(7)))
        XCTAssertEqual(d.update(at(15.5))?.beat.id, "w")
    }

    func testDirectionWordsStrippedWhenWalkingTheOtherWay() {
        let b = CorridorBeat(.object(["id": .string("x"), "text": .string("在你的右手边，石库门楣刻着 1932。"), "bearing": .integer(0), "bearingTolerance": .integer(45)]), index: 0)!
        let line = CorridorVoiceEngine.resolveLine(b, heading: 180)
        XCTAssertFalse(line.aligned); XCTAssertFalse(line.text.contains("右手边")); XCTAssertTrue(line.text.contains("石库门楣"))
        XCTAssertEqual(CorridorVoiceEngine.cueDuration("短"), 4); XCTAssertEqual(CorridorVoiceEngine.cueDuration(String(repeating: "字", count: 200)), 15)
    }
}

/// r17-L10 #15: mirrors `tests/unit/r17-l10-cast-moments.test.js`.
final class CastMomentRulesTests: XCTestCase {
    private let target = CastMomentRules.Target(id: "7", latitude: 31.2304, longitude: 121.4737, done: false)
    private let from = (lat: 31.2200, lng: 121.4737)

    func testNearOnceDwellOnceDoneSilent() {
        var s = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2284, longitude: 121.4737, target: target, from: from, now: 0))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2292, longitude: 121.4737, target: target, from: from, now: 1), .near)
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2294, longitude: 121.4737, target: target, from: from, now: 2))
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2304, longitude: 121.4737, target: target, from: from, now: 10))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2304, longitude: 121.4737, target: target, from: from, now: 100), .dwell)
        var done = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&done, latitude: 31.2292, longitude: 121.4737,
            target: .init(id: "7", latitude: 31.2304, longitude: 121.4737, done: true), from: from, now: 0))
    }

    func testOffRouteOver200mWithCooldown() {
        var s = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2254, longitude: 121.4752, target: target, from: from, now: 0))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2254, longitude: 121.4767, target: target, from: from, now: 1), .offroute)
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2254, longitude: 121.4767, target: target, from: from, now: 200))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2254, longitude: 121.4767, target: target, from: from, now: 302), .offroute)
        XCTAssertEqual(CastMomentRules.wrongEvent(count: 1), .wrong1); XCTAssertEqual(CastMomentRules.wrongEvent(count: 2), .wrong2)
        XCTAssertNil(CastMomentRules.wrongEvent(count: 3))
    }

    func testCompanionLineAndMomentUseCastAsSingleSource() {
        XCTAssertNil(CompanionLine(.object(["line": .string("  ")])))
        let line = CompanionLine(.object(["slot": .string("near"), "line": .string("快到了"), "castId": .string("c_bbb222"), "speaker": .string("别名"),
                                          "audioUrl": .string("https://x.test/v.mp3"), "as": .string("call"), "ai": .bool(true)]))!
        let moment = CastMoment(line: line, cast: [], look: CastMomentLook(style: "PAPER"))
        XCTAssertEqual(moment.kind, .call); XCTAssertEqual(moment.look, .paper); XCTAssertEqual(moment.name, "别名"); XCTAssertEqual(moment.castID, "")
        let noAudio = CompanionLine(.object(["line": .string("x"), "as": .string("call")]))!
        XCTAssertEqual(CastMoment(line: noAudio, cast: [], look: .cyber).kind, .message)
        XCTAssertEqual(CastMomentLook(style: nil), .stardust)
    }
}
