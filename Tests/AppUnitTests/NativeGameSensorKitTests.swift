import SwiftUI
import XCTest
@testable import Questify

/// G8-kits sensor group: the shell's 通过 line for the sensor / timing kits (MP `stage.win`), the JS number text they use
/// and the stopwatch bar clock.
@MainActor final class NativeGameSensorKitTests: XCTestCase {
    /// QA-520: these stops carry no kicker, title or attempt cap, so the kit's first list section has no row.
    func testSensorKitsWithoutAKickerPublishAnEnabledStart() async throws {
        for kind in [PlayKitScreenKind.compass, .ballShake, .shout, .quietHold] {
            var published: [NativeGameSubmit?] = []
            let kit = NativeGameSensorKit(kind: kind, segment: .object([:]), enabled: true, active: true, onDirty: {},
                                          requestReview: { _, _, _ in }, makeSensorProvider: { SilentSensors() },
                                          publish: { published.append($0) }, container: { rows in AnyView(List { rows }) })
            try await show(kit)
            XCTAssertEqual(published.count, 1, kind.rawValue)
            let start = try XCTUnwrap(published.last ?? nil, kind.rawValue)
            XCTAssertEqual(start.identifier, "playkit.sensor.calibrate", kind.rawValue)
            XCTAssertTrue(start.enabled, kind.rawValue)
        }
    }
    func testTimedKitsWithoutAFirstRowPublishTheirButton() async throws {
        for kind in [PlayKitScreenKind.countdown, .typeIn, .reaction] {
            var published: [NativeGameSubmit?] = []
            let kit = NativeGameTimedKit(kind: kind, segment: .object(["seconds": .integer(5), "text": .string("abc")]), enabled: true,
                                         active: true, onDirty: {}, requestReview: { _, _, _ in },
                                         publish: { published.append($0) }, container: { rows in AnyView(List { rows }) })
            try await show(kit)
            XCTAssertEqual(published.count, 1, kind.rawValue)
            // The reaction stage is its own button: it publishes, but nothing for the bottom bar yet.
            let button = try XCTUnwrap(published.last, kind.rawValue)
            XCTAssertEqual(button?.identifier, kind == .reaction ? nil : "playkit.challenge.start", kind.rawValue)
        }
    }
    private func show(_ view: some View) async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        window.isHidden = true
        window.rootViewController = nil
    }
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

/// Has every sensor and sends nothing.
@MainActor private final class SilentSensors: PlayKitSensorProviding {
    let supported = Set(PlayKitSensorKind.allCases)
    func samples(_ kind: PlayKitSensorKind) -> AsyncThrowingStream<PlayKitSensorSample, Error> { AsyncThrowingStream { _ in } }
    func cancel() {}
}
