import XCTest
@testable import Questify

/// G8-kits sensor group: the shell's 通过 line for the sensor / timing kits (MP `stage.win`), the JS number text they use
/// and the stopwatch bar clock.
@MainActor final class NativeGameSensorKitTests: XCTestCase {
    func testSensorNumberWritesTheConfiguredNumberAsJavaScriptDoes() {
        XCTAssertEqual(NativeGameVerdictLine.sensorNumber(5), "5")
        XCTAssertEqual(NativeGameVerdictLine.sensorNumber(7.5), "7.5")
        XCTAssertEqual(NativeGameVerdictLine.sensorNumber(1200), "1200")
        XCTAssertEqual(NativeGameVerdictLine.sensorNumber(.nan), "—")
    }
    func testSensorVerdictLinesUseServerValuesWithMiniProgramDefaults() {
        let compass = NativeGameVerdictLine.text(kind: .compass, segment: .object(["holdSeconds": .int(4)]))
        XCTAssertNotNil(compass); XCTAssertTrue(compass?.contains("4") == true)
        XCTAssertTrue(NativeGameVerdictLine.text(kind: .compass, segment: .object([:]))?.contains("3") == true, "MP holdSeconds || 3")
        XCTAssertTrue(NativeGameVerdictLine.text(kind: .quietHold, segment: .object([:]))?.contains("15") == true, "MP seconds || 15")
        XCTAssertTrue(NativeGameVerdictLine.text(kind: .shout, segment: .object(["seconds": .int(8)]))?.contains("8") == true)
        XCTAssertTrue(NativeGameVerdictLine.text(kind: .reaction, segment: .object(["bestMs": .int(231)]))?.contains("231") == true)
        XCTAssertNil(NativeGameVerdictLine.text(kind: .reaction, segment: .object([:])), "no server bestMs, no invented number")
        XCTAssertTrue(NativeGameVerdictLine.text(kind: .steps, segment: .object(["todaySteps": .int(6200)]))?.contains("6") == true)
        XCTAssertNil(NativeGameVerdictLine.text(kind: .steps, segment: .object(["todaySteps": .int(0)])))
    }
    func testStopwatchVerdictLineIsTheTierFromTheServerDifference() {
        let fine = NativeGameVerdictLine.text(kind: .stopwatch, segment: .object(["passed": .bool(true), "lastDiffMs": .int(20), "toleranceMs": .int(300)]))
        let ok = NativeGameVerdictLine.text(kind: .stopwatch, segment: .object(["passed": .bool(true), "lastDiffMs": .int(200), "toleranceMs": .int(300)]))
        XCTAssertNotNil(fine); XCTAssertNotNil(ok); XCTAssertNotEqual(fine, ok)
        XCTAssertNil(NativeGameVerdictLine.text(kind: .stopwatch, segment: .object(["passed": .bool(false), "lastDiffMs": .int(900), "toleranceMs": .int(300)])))
    }
    func testStopwatchBarClockIsMinutesSecondsHundredths() {
        XCTAssertEqual(NativeGameTimedKit.stopwatchBarText(0), "00:00.00")
        XCTAssertEqual(NativeGameTimedKit.stopwatchBarText(950), "00:00.95")
        XCTAssertEqual(NativeGameTimedKit.stopwatchBarText(61_230), "01:01.23")
    }
}
