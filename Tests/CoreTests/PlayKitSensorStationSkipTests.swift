import XCTest
@testable import QuestifyCore

/// MP `playkit-view.js` P-23 / round 11 i1 (`tests/unit/r11-i1-sensor-skip.test.js`): the four sensor kits
/// report a failed read and ask to skip with `{game}` only; skip follows the server's `canSkip`.
final class PlayKitSensorStationSkipTests: XCTestCase {
    private func wire(_ text: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)) }

    func testReportAndSkipCarryOnlyTheGame() throws {
        for kind in ["compass", "ballShake", "quietHold", "shout"] {
            XCTAssertTrue(PlayKitActionCatalog.actions[kind]!.contains("REPORT_SENSOR_FAILURE"), kind)
            XCTAssertTrue(PlayKitActionCatalog.actions[kind]!.contains("SKIP_SENSOR_STATION"), kind)
            XCTAssertEqual(try PlayKitActionCatalog.payload(kind: kind, action: "REPORT_SENSOR_FAILURE", detail: ["denied": .bool(false), "x": .integer(1)]),
                           ["game": .string(kind)], kind)
            XCTAssertEqual(try PlayKitActionCatalog.payload(kind: kind, action: "REPORT_SENSOR_FAILURE", detail: ["denied": .bool(true)]),
                           ["game": .string(kind), "denied": .bool(true)], kind)
            XCTAssertEqual(try PlayKitActionCatalog.payload(kind: kind, action: "SKIP_SENSOR_STATION", detail: ["denied": .bool(true)]),
                           ["game": .string(kind)], kind)
        }
        XCTAssertThrowsError(try PlayKitActionCatalog.payload(kind: "reaction", action: "SKIP_SENSOR_STATION", detail: [:]))
    }

    func testSkipOnlyWhenTheServerSaysCanSkip() throws {
        let skip = ["game": PlayWireValue.string("ballShake")]
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "ballShake", action: "SKIP_SENSOR_STATION", payload: skip,
                                                               segment: wire(#"{"goal":5,"failedReads":2}"#)))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "ballShake", action: "SKIP_SENSOR_STATION", payload: skip,
                                                           segment: wire(#"{"goal":5,"canSkip":true}"#)))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "ballShake", action: "SKIP_SENSOR_STATION", payload: skip,
                                                               segment: wire(#"{"goal":5,"canSkip":true,"skipped":true}"#)))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "ballShake", action: "SKIP_SENSOR_STATION",
                                                               payload: ["game": .string("shout")], segment: wire(#"{"canSkip":true}"#)))
    }

    func testReportShapeAndSkippedStationIsFinished() throws {
        let segment = try wire(#"{"seconds":5}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "shout", action: "REPORT_SENSOR_FAILURE",
                                                           payload: ["game": .string("shout")], segment: segment))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "shout", action: "REPORT_SENSOR_FAILURE",
                                                           payload: ["game": .string("shout"), "denied": .bool(true)], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "shout", action: "REPORT_SENSOR_FAILURE",
                                                               payload: ["game": .string("shout"), "denied": .bool(false)], segment: segment))
        for kind in [PlayKitScreenKind.compass, .ballShake, .quietHold, .shout] {
            XCTAssertTrue(PlayKitScreenProjection(kind: kind, segment: try wire(#"{"skipped":true}"#)).complete, kind.rawValue)
            XCTAssertFalse(PlayKitSensorStation.offersSkip(try wire(#"{"canSkip":true,"skipped":true}"#)))
        }
        // The dispatcher accepts a server-side skip for clocks. This does not grant a client skip action.
        for kind in [PlayKitScreenKind.reaction, .countdown, .stopwatch] {
            XCTAssertTrue(PlayKitScreenProjection(kind: kind, segment: try wire(#"{"skipped":true}"#)).complete)
            XCTAssertFalse(PlayKitScreenProjection(kind: kind, segment: try wire(#"{"skipped":false}"#)).complete)
            XCTAssertThrowsError(try PlayKitInputContract.validate(kind: kind.rawValue, action: "SKIP_SENSOR_STATION",
                payload: ["game": .string(kind.rawValue)], segment: try wire(#"{"canSkip":true}"#)))
        }
    }

    /// MP `playkit-view.js` `walk:readfail` / `walk:skip` → `{game: steps}` (`SENSOR_GAME_OF.walk = 'steps'`);
    /// `isDone('steps')` = reached or skipped; the skip never shows once the goal is reached.
    func testWalkStationReportsAndSkipsAsSteps() throws {
        XCTAssertTrue(PlayKitActionCatalog.actions["steps"]!.isSuperset(of: ["SUBMIT_STEPS", "REPORT_SENSOR_FAILURE", "SKIP_SENSOR_STATION"]))
        XCTAssertEqual(try PlayKitActionCatalog.payload(kind: "steps", action: "REPORT_SENSOR_FAILURE", detail: ["denied": .bool(true)]),
                       ["game": .string("steps"), "denied": .bool(true)])
        let open = try wire(#"{"goal":5000,"todaySteps":0,"failedReads":1,"canSkip":true}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "steps", action: "SKIP_SENSOR_STATION",
                                                           payload: ["game": .string("steps")], segment: open))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "steps", action: "REPORT_SENSOR_FAILURE",
                                                           payload: ["game": .string("steps"), "denied": .bool(true)], segment: open))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "steps", action: "SKIP_SENSOR_STATION",
                                                               payload: ["game": .string("walk")], segment: open))
        XCTAssertFalse(PlayKitSensorStation.offersSkip(try wire(#"{"canSkip":true,"reached":true}"#)))
        XCTAssertTrue(PlayKitScreenProjection(kind: .steps, segment: try wire(#"{"skipped":true}"#)).complete)
        XCTAssertFalse(PlayKitScreenProjection(kind: .walk, segment: try wire(#"{"skipped":true}"#)).complete)
    }

    /// MP `utils/sensor-contract.js` `attemptOf` / `freshAttempt` / `withAttempt` (G1-playkit-c).
    func testChallengeAttemptIsCarriedOnlyWhenFresh() throws {
        XCTAssertEqual(PlayKitChallengeAttempt.id(.integer(42)), 42)
        XCTAssertEqual(PlayKitChallengeAttempt.id(.string(" 7 ")), 7)
        XCTAssertNil(PlayKitChallengeAttempt.id(.integer(0)))
        XCTAssertNil(PlayKitChallengeAttempt.id(.string("7a")))
        XCTAssertNil(PlayKitChallengeAttempt.fresh(current: .integer(5), atRunStart: 5))
        XCTAssertEqual(PlayKitChallengeAttempt.fresh(current: .integer(6), atRunStart: 5), 6)
        let quiet = try PlayKitActionCatalog.payload(kind: "quietHold", action: "SUBMIT_QUIET_HOLD",
                                                     detail: ["heldSeconds": .number(2), "attemptId": .integer(9)])
        XCTAssertEqual(quiet, ["heldMs": .integer(2000), "attemptId": .integer(9)])
        let segment = try wire(#"{"rounds":1}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "reaction", action: "SUBMIT_REACTION",
                                                           payload: ["roundsMs": .array([.integer(300)]), "attemptId": .integer(3)], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "reaction", action: "SUBMIT_REACTION",
                                                               payload: ["roundsMs": .array([.integer(300)]), "attemptId": .integer(0)], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "reaction", action: "START_CHALLENGE",
                                                               payload: ["game": .string("reaction"), "attemptId": .integer(3)], segment: segment))
    }
}
