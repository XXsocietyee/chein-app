import XCTest
@testable import QuestifyCore

/// r17 L10: the same cases as the mini program's `r17-l10-walking-sync-hardening.test.js` and `r17-l10-cast-moments.test.js`.
final class PlayWalkingLinesTests: XCTestCase {
    private let lat = 31.2304, lng = 121.4737

    private func beats(_ rows: [String]) throws -> [PlayCorridorBeat] {
        PlayCorridorBeat.parse(try JSONDecoder().decode(PlayWireValue.self, from: Data(("[" + rows.joined(separator: ",") + "]").utf8)))
    }
    private func row(_ id: String, _ extra: String = "", lat other: Double? = nil) -> String {
        #"{"id":"\#(id)","triggerType":"LANDMARK","lat":\#(other ?? lat),"lng":\#(lng),"radiusM":35,"text":"\#(id)"\#(extra)}"#
    }
    private func step(_ sync: inout PlayWalkingSync, _ now: TimeInterval, dLat: Double = 0, accuracy: Double? = nil,
                      target: Int? = nil, done: Set<Int> = [], busy: Bool = false) -> String? {
        sync.update(latitude: lat + dLat, longitude: lng, accuracy: accuracy, progress: nil, targetNodeID: target,
                    doneNodeIDs: done, busy: busy, now: now)?.id
    }

    func testOptionalFieldsAndTheirDefaults() throws {
        let list = try beats([
            row("a", #","nodeId":12,"phase":"approach","cooldownSec":30,"minAccuracyM":40,"castId":"host","once":false,"dwellSec":8"#),
            row("b", #","phase":"nowhere","castId":"Bad Id","cooldownSec":-1"#)])
        XCTAssertEqual(list[0].nodeID, 12); XCTAssertEqual(list[0].phase, .enroute); XCTAssertEqual(list[0].cooldownSec, 30)
        XCTAssertEqual(list[0].minAccuracyM, 40); XCTAssertEqual(list[0].castID, "host"); XCTAssertFalse(list[0].once)
        XCTAssertEqual(list[0].landmarkDwellSec, 8)
        XCTAssertNil(list[1].nodeID); XCTAssertNil(list[1].phase); XCTAssertNil(list[1].castID); XCTAssertTrue(list[1].once)
        XCTAssertEqual(list[1].cooldownSec, 90); XCTAssertEqual(list[1].minAccuracyM, 50); XCTAssertEqual(list[1].landmarkDwellSec, 0)
    }

    func testACoarseFixNeitherSpeaksNorSpendsTheLine() throws {
        var sync = PlayWalkingSync(beats: try beats([row("a")]))
        XCTAssertNil(step(&sync, 1, accuracy: 120))
        XCTAssertEqual(step(&sync, 2, accuracy: 20), "a")
    }

    func testOneLineWaitsForTheCooldownAndIsDroppedWhenThePlayerLeaves() throws {
        var sync = PlayWalkingSync(beats: try beats([row("a"), row("b", lat: lat + 0.002)]))
        XCTAssertEqual(step(&sync, 0), "a")
        XCTAssertNil(step(&sync, 10, dLat: 0.002)); XCTAssertEqual(sync.pending, "b")
        XCTAssertNil(step(&sync, 50, dLat: -0.01)); XCTAssertNil(sync.pending)
        XCTAssertEqual(step(&sync, 95, dLat: 0.002), "b")
    }

    func testNarrationIsNotInterrupted() throws {
        var sync = PlayWalkingSync(beats: try beats([row("a")]))
        XCTAssertNil(step(&sync, 0, busy: true)); XCTAssertEqual(sync.pending, "a")
        XCTAssertEqual(step(&sync, 3), "a")
    }

    func testAStopsLinesKeepToTheirStopAndPhase() throws {
        var sync = PlayWalkingSync(beats: try beats([row("go", #","nodeId":7,"phase":"enroute","cooldownSec":0"#),
                                                     row("end", #","nodeId":7,"phase":"after","cooldownSec":0"#)]))
        XCTAssertNil(step(&sync, 0, target: 8))
        XCTAssertEqual(step(&sync, 1, target: 7), "go")
        XCTAssertEqual(step(&sync, 3, target: 8, done: [7]), "end")
    }

    func testSaidLinesStaySaidAndALandmarkCanAskForAStay() throws {
        var first = PlayWalkingSync(beats: try beats([row("a")]))
        XCTAssertEqual(step(&first, 0), "a")
        var again = PlayWalkingSync(beats: try beats([row("a")]), fired: first.fired)
        XCTAssertNil(step(&again, 0))
        var stay = PlayWalkingSync(beats: try beats([row("w", #","dwellSec":8"#)]))
        XCTAssertNil(step(&stay, 0)); XCTAssertNil(step(&stay, 5))
        XCTAssertNil(step(&stay, 6, dLat: -0.01)); XCTAssertNil(step(&stay, 7))
        XCTAssertEqual(step(&stay, 15.5), "w")
    }

    func testARepeatableLineSpeaksAgainOnlyAfterLeaving() throws {
        var sync = PlayWalkingSync(beats: try beats([row("r", #","once":false,"cooldownSec":0"#)]))
        XCTAssertEqual(step(&sync, 0), "r"); XCTAssertNil(step(&sync, 5))
        XCTAssertNil(step(&sync, 10, dLat: -0.01)); XCTAssertEqual(step(&sync, 20), "r")
        XCTAssertTrue(sync.fired.isEmpty)
    }

    func testSubtitleTimeFollowsLength() {
        XCTAssertEqual(PlayWalkingSync.cueSeconds("短"), 4)
        XCTAssertEqual(PlayWalkingSync.cueSeconds(String(repeating: "字", count: 24)), 6)
        XCTAssertEqual(PlayWalkingSync.cueSeconds(String(repeating: "字", count: 200)), 15)
    }

    func testCharactersSpeakOnceNearAndOnceAfterALongStay() {
        var moments = PlayWalkMoments()
        XCTAssertNil(moments.update(nodeID: 7, meters: 220, now: 0))
        XCTAssertEqual(moments.update(nodeID: 7, meters: 130, now: 1), .near)
        XCTAssertNil(moments.update(nodeID: 7, meters: 110, now: 2))
        XCTAssertNil(moments.update(nodeID: 7, meters: 5, now: 10))
        XCTAssertNil(moments.update(nodeID: 7, meters: 5, now: 60))
        XCTAssertEqual(moments.update(nodeID: 7, meters: 5, now: 100), .dwell)
        XCTAssertNil(moments.update(nodeID: 7, meters: 5, now: 200))
        XCTAssertEqual(PlayWalkMoments.Moment.near.concept, "ARRIVE"); XCTAssertEqual(PlayWalkMoments.Moment.dwell.concept, "IDLE")
    }
}
