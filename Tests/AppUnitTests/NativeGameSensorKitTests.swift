import Observation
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
    /// A refused answer or a failed read greys the kit's own button, so exactly one other button leads on.
    func testEveryBlockedStateHasOneWayOn() {
        func way(_ phase: String, state: Bool = true, pending: Bool = false, start: Bool = false) -> PlayKitWayOn? {
            PlayKitWayOn.of(phase: phase, hasState: state, hasPending: pending, startUnknown: start, recoveryRequired: false)
        }
        for phase in ["rejected", "idle", "disabled", "unknown"] { XCTAssertEqual(way(phase), .reload, phase) }
        XCTAssertEqual(way("unknown", pending: true), .check)
        XCTAssertEqual(way("unknown", state: false, start: true), .check)
        XCTAssertEqual(way("unknown", state: false), .check, "a failed first store read reopens the start button")
        XCTAssertEqual(way("retryable", pending: true), .sendAgain)
        for phase in ["rejected", "idle", "disabled"] { XCTAssertNil(way(phase, state: false), phase) }
        for phase in ["ready", "loading", "submitting", "stale", "refused"] { XCTAssertNil(way(phase), phase) }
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
    /// The container is the whole game screen: it is built again only when the kit's own body runs, never for a sample.
    func testACompassSampleDoesNotRedrawTheWholeScreen() async throws {
        var published: [NativeGameSubmit?] = [], draws = 0
        let sensors = TurningCompass()
        let kit = NativeGameSensorKit(kind: .compass, segment: .object(["bearing": .int(180)]), enabled: true, active: true, onDirty: {},
                                      requestReview: { _, _, _ in }, makeSensorProvider: { sensors },
                                      publish: { published.append($0) }, container: { rows in draws += 1; return AnyView(List { rows }) })
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: kit)
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        try XCTUnwrap(published.last ?? nil).action()
        try await Task.sleep(for: .milliseconds(200))
        let sentBefore = sensors.sent, drawsBefore = draws
        try await Task.sleep(for: .milliseconds(600))
        let sent = sensors.sent - sentBefore, drawn = draws - drawsBefore
        window.isHidden = true
        window.rootViewController = nil
        XCTAssertGreaterThan(sent, 10)
        XCTAssertLessThan(drawn, 3, "\(sent) samples drew the whole screen \(drawn) times")
    }
    func testTheRunningClockTellsItsReadersOnlyAboutANewReading() {
        let clock = NativeTimedClock()
        let changes = ChangeCount()
        withObservationTracking { _ = clock.elapsed } onChange: { changes.value += 1 }
        clock.show(0)
        XCTAssertEqual(changes.value, 0)
        clock.show(20)
        XCTAssertEqual(changes.value, 1)
        XCTAssertEqual(clock.elapsed, 20)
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

    // MARK: games-w6: as in the mini-program

    private func countdown(_ seconds: Int, submitted: Bool = false) -> PlayWireValue {
        .object(["seconds": .int(seconds), "submitted": .bool(submitted)])
    }
    func testARunningCountdownOutlivesANewVersionOfItsSession() {
        XCTAssertTrue(NativeGameTimedKit.countdownGoesOn(from: "7:1", to: "7:2", length: 60, segment: countdown(60)))
    }
    func testACountdownEndsWithItsSessionItsLengthOrItsAnswer() {
        XCTAssertFalse(NativeGameTimedKit.countdownGoesOn(from: "7:1", to: "8:2", length: 60, segment: countdown(60)))
        XCTAssertFalse(NativeGameTimedKit.countdownGoesOn(from: "7:1", to: "7:2", length: 60, segment: countdown(90)))
        XCTAssertFalse(NativeGameTimedKit.countdownGoesOn(from: "7:1", to: "7:2", length: 60, segment: countdown(60, submitted: true)))
        XCTAssertFalse(NativeGameTimedKit.countdownGoesOn(from: "", to: "", length: 60, segment: countdown(60)))
    }
    func testTheStopwatchFigureCanBeReadForThreeSeconds() {
        XCTAssertEqual(NativeGameTimedKit.hideAfterMs, 3000)
    }
    func testOnlyTheExactTextHandsItselfIn() {
        let free = PlayWireValue.object(["target": .string("Hello World")])
        XCTAssertTrue(NativeGameTimedKit.typedExactly("hello world", segment: free))
        XCTAssertFalse(NativeGameTimedKit.typedExactly("hello worl", segment: free))
        XCTAssertFalse(NativeGameTimedKit.typedExactly("hello world!", segment: free))
        let strict = PlayWireValue.object(["target": .string("Hello World"), "caseSensitive": .bool(true)])
        XCTAssertFalse(NativeGameTimedKit.typedExactly("hello world", segment: strict))
        XCTAssertTrue(NativeGameTimedKit.typedExactly("Hello World", segment: strict))
        XCTAssertFalse(NativeGameTimedKit.typedExactly("", segment: .object([:])))
        XCTAssertFalse(NativeGameTimedKit.typedExactly(" ", segment: .object(["target": .string(" ")])))
    }
    /// ◀ ▲ ▼ ▶ move the ball the way they point, and only while it runs.
    func testAPushMovesTheBallTheWayItPoints() {
        for (x, y) in [(-1.0, 0.0), (1, 0), (0, -1), (0, 1)] {
            let stage = runningBall()
            let from = stage.ball
            stage.pushBall(x: x, y: y)
            XCTAssertEqual(stage.ball.kicks, 1); XCTAssertEqual(stage.ball.hits, 0, "a push is no hit")
            let now = ProcessInfo.processInfo.systemUptime
            for step in 0...3 { stage.ball.ingest(x: 0, y: 0, timestamp: now + Double(step) * 0.016, randomUnit: 0.5) }
            let dx = stage.ball.x - from.x, dy = stage.ball.y - from.y
            XCTAssertGreaterThan(dx * x + dy * y, 1, "\(x) \(y)")
            XCTAssertLessThan(abs(x == 0 ? dx : dy), 1, "\(x) \(y)")
        }
    }
    func testNoPushWithoutARunningBall() {
        let idle = PlayKitSensorStageModel(kind: .ballShake, segment: .object([:]), provider: PlayKitDormantSensorProvider())
        idle.pushBall(x: 1, y: 0)
        XCTAssertEqual(idle.ball.kicks, 0)
        let still = runningBall()
        still.pushBall(x: 0, y: 0)
        XCTAssertEqual(still.ball.kicks, 0)
    }
    private func runningBall() -> PlayKitSensorStageModel {
        let stage = PlayKitSensorStageModel(kind: .ballShake, segment: .object(["goal": .int(30)]), provider: PlayKitDormantSensorProvider())
        stage.ball.calibrate()
        for index in 0...12 { stage.ball.ingest(x: 0, y: 0, timestamp: Double(index) / 10, randomUnit: 0.5) }
        stage.ball.beginAfterAcknowledgement()
        stage.phase = .running
        return stage
    }
}

/// Has every sensor and sends nothing.
@MainActor private final class SilentSensors: PlayKitSensorProviding {
    let supported = Set(PlayKitSensorKind.allCases)
    func samples(_ kind: PlayKitSensorKind) -> AsyncThrowingStream<PlayKitSensorSample, Error> { AsyncThrowingStream { _ in } }
    func cancel() {}
}

private final class ChangeCount: @unchecked Sendable { var value = 0 }

/// A phone that keeps turning, about fifty readings a second.
@MainActor private final class TurningCompass: PlayKitSensorProviding {
    let supported = Set(PlayKitSensorKind.allCases)
    private(set) var sent = 0
    private var feed: Task<Void, Never>?
    func samples(_ kind: PlayKitSensorKind) -> AsyncThrowingStream<PlayKitSensorSample, Error> {
        AsyncThrowingStream { continuation in
            feed = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    guard let self else { return }
                    self.sent += 1
                    continuation.yield(.heading(Double(self.sent % 60), accuracy: 5, timestamp: ProcessInfo.processInfo.systemUptime))
                    try? await Task.sleep(for: .milliseconds(20))
                }
            }
        }
    }
    func cancel() { feed?.cancel(); feed = nil }
}
