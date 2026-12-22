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

    func testHugeOrBadNodeNumberNeverTraps() {
        XCTAssertEqual(beat("big", ["nodeId": .number(1e300)]).nodeID, "")
        XCTAssertEqual(beat("max", ["nodeId": .number(Double(Int.max))]).nodeID, "")
        XCTAssertEqual(beat("text", ["nodeId": .string("1e30")]).nodeID, "")
        XCTAssertEqual(beat("neg", ["nodeId": .integer(-3)]).nodeID, "")
        XCTAssertEqual(beat("ok", ["nodeId": .string("9913021")]).nodeID, "9913021")
        XCTAssertEqual(beat("frac", ["nodeId": .number(12.0)]).nodeID, "12")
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

    func testNearOnceDwellOnceDoneSilent() {
        var s = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2284, longitude: 121.4737, target: target, now: 0))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2292, longitude: 121.4737, target: target, now: 1), .near)
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2294, longitude: 121.4737, target: target, now: 2))
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2304, longitude: 121.4737, target: target, now: 10))
        XCTAssertEqual(CastMomentRules.reaction(&s, latitude: 31.2304, longitude: 121.4737, target: target, now: 100), .dwell)
        var done = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&done, latitude: 31.2292, longitude: 121.4737,
            target: .init(id: "7", latitude: 31.2304, longitude: 121.4737, done: true), now: 0))
    }

    func testOnlyL13ClientConceptsNoOffRoute() {
        // Self-check 2026-12-22: reactions go through L13's reactive API; off-route / trust are not client concepts.
        XCTAssertEqual(CastMomentEvent.allCases.map(\.concept), ["ARRIVE", "IDLE"])
        var s = CastMomentReactionState()
        XCTAssertNil(CastMomentRules.reaction(&s, latitude: 31.2254, longitude: 121.4767, target: target, now: 1))
    }

    func testReactiveLineMatchesCastBySpeakerName() {
        XCTAssertNil(CastMomentLine(.object(["text": .string("  ")])))
        XCTAssertNil(CastMomentLine(.null))
        let member = CastMember(raw: .object(["id": .string("c_abc123"), "name": .string("沈青"), "color": .string("#3D8BFD")]))!
        let line = CastMomentLine(.object(["text": .string("又见面啦。"), "speaker": .string("沈青"), "lineId": .string("r/a"),
                                           "channel": .string("npc"), "concept": .string("ARRIVE")]))!
        let m = CastMoment(line: line, cast: [member], look: CastMomentLook(style: "CYBER"))
        XCTAssertEqual(m.name, "沈青"); XCTAssertEqual(m.castID, "c_abc123"); XCTAssertEqual(m.colorHex, "#3D8BFD"); XCTAssertEqual(m.kind, .message)
        XCTAssertEqual(line.lineID, "r/a")
        let loose = CastMoment(line: CastMomentLine(.object(["text": .string("再看一眼。"), "speaker": .string("老张")]))!, cast: [member], look: .paper)
        XCTAssertEqual(loose.name, "老张"); XCTAssertEqual(loose.castID, "")
        let call = CastMomentLine(.object(["text": .string("x"), "as": .string("call"), "audioUrl": .string("https://x.test/v.mp3"), "ai": .bool(true)]))!
        XCTAssertEqual(CastMoment(line: call, cast: [], look: .cyber).kind, .call)
        XCTAssertEqual(CastMoment(line: CastMomentLine(.object(["text": .string("x"), "as": .string("call")]))!, cast: [], look: .cyber).kind, .message)
        XCTAssertEqual(CastMomentLook(style: nil), .stardust)
    }

    func testL29PhaseNamesAndProposedCastIDs() {
        let beats = CorridorBeat.parse(.array([
            .object(["id": .string("l29-a"), "nodeId": .integer(9913021), "phase": .string("approach"), "castId": .string("host"), "text": .string("a")]),
            .object(["id": .string("l29-b"), "nodeId": .integer(9913021), "phase": .string("arrival"), "castId": .string("zhongbo"), "text": .string("b")]),
            .object(["id": .string("bad"), "phase": .string("later"), "castId": .string("钟伯"), "text": .string("c")]),
        ]))
        XCTAssertEqual(beats[0].phase, .enroute); XCTAssertEqual(beats[0].castID, "host")
        XCTAssertEqual(beats[1].phase, .station); XCTAssertEqual(beats[1].castID, "zhongbo")
        XCTAssertNil(beats[2].phase); XCTAssertEqual(beats[2].castID, "")
    }
}
