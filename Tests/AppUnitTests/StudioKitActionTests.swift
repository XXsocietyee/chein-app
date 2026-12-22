import XCTest
@testable import Questify

final class StudioKitActionTests: XCTestCase {
    private typealias Round = StudioKitActionRound
    private typealias Meter = StudioKitActionMotionMeter

    private let start = ContinuousClock().now

    private func board(
        _ kind: String,
        number: Int,
        cards: [String] = []
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "测试题目",
            number: number,
            challengeId: UUID()
        )
    }

    private func cards(_ count: Int) -> [String] {
        (0..<count).map { "选项\($0)" }
    }

    private func instant(_ milliseconds: Int) -> ContinuousClock.Instant {
        start.advanced(by: .milliseconds(milliseconds))
    }

    private func assertFailed(
        _ round: Round,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case .failed(let message) = round.phase else {
            XCTFail("应进入可重试的失败状态", file: file, line: line)
            return
        }

        XCTAssertFalse(message.isEmpty, file: file, line: line)
        XCTAssertNil(round.answer, file: file, line: line)
        XCTAssertNil(round.runID, file: file, line: line)
        XCTAssertNil(round.nextWake, file: file, line: line)
    }

    func testValidBoardBoundaries() {
        let valid: [(String, Int, Int)] = [
            ("coinFlip", 0, 2),
            ("coinFlip", 1, 2),
            ("diceRoll", 0, 6),
            ("diceRoll", 5, 6),
            ("random", 0, 2),
            ("random", 7, 8),
            ("reaction", 300, 0),
            ("reaction", 10_000, 0),
            ("ballShake", 3, 0),
            ("ballShake", 24, 0),
            ("quietHold", 2, 0),
            ("quietHold", 15, 0),
            ("countdown", 3, 0),
            ("countdown", 30, 0),
            ("stopwatch", 2, 0),
            ("stopwatch", 30, 0)
        ]

        for (kind, number, count) in valid {
            let input = board(kind, number: number, cards: cards(count))

            XCTAssertEqual(
                StudioKitActionKind(board: input)?.rawValue,
                kind,
                "\(kind) 的合法边界应被接受"
            )
        }
    }

    func testMalformedBoardsCannotStartOrProduceAnswers() {
        let invalid = [
            board("unknown", number: 0),
            board("", number: 0),
            board("coinFlip", number: 0, cards: cards(1)),
            board("coinFlip", number: 2, cards: cards(2)),
            board("coinFlip", number: -1, cards: cards(2)),
            board("coinFlip", number: 0, cards: ["", "反面"]),
            board("coinFlip", number: 1, cards: ["正面", "  \n"]),
            board("diceRoll", number: 4, cards: cards(5)),
            board("diceRoll", number: 6, cards: cards(6)),
            board("diceRoll", number: Int.min, cards: cards(6)),
            board("random", number: 0, cards: cards(1)),
            board("random", number: 0, cards: cards(9)),
            board("random", number: Int.max, cards: cards(8)),
            board("reaction", number: 299),
            board("reaction", number: 10_001),
            board("reaction", number: 500, cards: ["多余选项"]),
            board("ballShake", number: 2),
            board("ballShake", number: 25),
            board("ballShake", number: 3, cards: ["多余选项"]),
            board("quietHold", number: 1),
            board("quietHold", number: 16),
            board("quietHold", number: 3, cards: ["多余选项"]),
            board("countdown", number: 2),
            board("countdown", number: 31),
            board("countdown", number: 3, cards: ["多余选项"]),
            board("stopwatch", number: 1),
            board("stopwatch", number: 31),
            board("stopwatch", number: 3, cards: ["多余选项"])
        ]

        for input in invalid {
            var round = Round()

            XCTAssertNil(StudioKitActionKind(board: input))
            XCTAssertFalse(round.begin(board: input, at: start))
            XCTAssertFalse(
                round.begin(board: input, alternative: true, at: start)
            )
            XCTAssertEqual(round.phase, .ready)
            XCTAssertNil(round.answer)
            XCTAssertNil(round.runID)
        }
    }

    func testDrawsRevealOnlyLockedZeroBasedIndex() throws {
        for (kind, count) in [
            ("coinFlip", 2),
            ("diceRoll", 6),
            ("random", 2),
            ("random", 8)
        ] {
            for index in 0..<count {
                let input = board(kind, number: index, cards: cards(count))
                var round = Round()

                XCTAssertFalse(
                    round.begin(board: input, alternative: true, at: start)
                )
                XCTAssertTrue(round.begin(board: input, at: start))
                XCTAssertEqual(round.phase, .revealing)
                XCTAssertNil(round.answer)

                let id = try XCTUnwrap(round.runID)

                round.reveal(id: UUID())
                XCTAssertNil(round.answer)

                round.reveal(id: id)
                XCTAssertEqual(round.answer, .card(index))
                XCTAssertEqual(round.answer?.encoded, [String(index)])
                XCTAssertNil(round.runID)

                round.reveal(id: id)
                XCTAssertEqual(round.answer?.encoded, [String(index)])

                round.reset()
                XCTAssertTrue(round.begin(board: input, at: instant(2_000)))

                let secondID = try XCTUnwrap(round.runID)
                XCTAssertNotEqual(id, secondID)

                round.reveal(id: id)
                XCTAssertNil(round.answer)

                round.reveal(id: secondID)
                XCTAssertEqual(round.answer?.encoded, [String(index)])
            }
        }
    }

    func testRevealPreservesOriginalCardOrderAndOrdinaryText() throws {
        let input = board(
            "random",
            number: 2,
            cards: ["第七张", "3", "城市漫步", "第一张"]
        )

        var round = Round()
        XCTAssertTrue(round.begin(board: input, at: start))
        let id = try XCTUnwrap(round.runID)

        round.reveal(id: id)

        XCTAssertEqual(round.answer?.encoded, ["2"])
        XCTAssertEqual(input.cards[2], "城市漫步")
    }

    func testActiveRoundRejectsRepeatedStartAndDifferentBoard() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("reaction", number: 800), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        XCTAssertFalse(
            round.begin(board: board("stopwatch", number: 2), at: instant(10))
        )
        XCTAssertFalse(
            round.begin(
                board: board("reaction", number: 800),
                alternative: true,
                at: instant(20)
            )
        )

        XCTAssertEqual(round.phase, .waiting)
        XCTAssertEqual(round.runID, id)
    }

    func testReactionFalseStartRequiresRetryAndIgnoresOldSignal() throws {
        var round = Round()
        let input = board("reaction", number: 500)

        XCTAssertTrue(round.begin(board: input, at: start))
        let oldID = try XCTUnwrap(round.runID)

        round.react(at: instant(800))
        assertFailed(round)

        round.showSignal(id: oldID, at: instant(2_000))
        assertFailed(round)

        round.reset()
        XCTAssertTrue(round.begin(board: input, at: instant(2_100)))

        let currentID = try XCTUnwrap(round.runID)
        round.showSignal(id: oldID, at: instant(3_000))

        XCTAssertEqual(round.phase, .waiting)

        round.showSignal(id: currentID, at: instant(4_000))
        XCTAssertEqual(round.phase, .signal)

        round.react(at: instant(4_246))
        XCTAssertEqual(round.answer?.encoded, ["ms", "246"])
    }

    func testReactionMeasuresFromActualSignalAndAcceptsExactLimit() throws {
        var round = Round()
        let input = board("reaction", number: 300)

        XCTAssertTrue(round.begin(board: input, at: start))
        let id = try XCTUnwrap(round.runID)

        round.showSignal(id: id, at: instant(3_257))
        round.advanceClock(id: id, at: instant(3_557))

        XCTAssertEqual(round.phase, .signal)

        round.react(at: instant(3_557))

        XCTAssertEqual(round.answer, .milliseconds(300))
        XCTAssertEqual(round.answer?.encoded, ["ms", "300"])

        round.react(at: instant(3_650))
        round.advanceClock(id: id, at: instant(4_000))

        XCTAssertEqual(round.answer?.encoded, ["ms", "300"])
    }

    func testReactionTimeoutWorksWithAndWithoutClockCallback() throws {
        let input = board("reaction", number: 700)

        var timerRound = Round()
        XCTAssertTrue(timerRound.begin(board: input, at: start))
        let timerID = try XCTUnwrap(timerRound.runID)

        timerRound.showSignal(id: timerID, at: instant(2_000))
        let deadline = try XCTUnwrap(timerRound.nextWake)

        timerRound.advanceClock(id: timerID, at: deadline)
        assertFailed(timerRound)

        var tapRound = Round()
        XCTAssertTrue(tapRound.begin(board: input, at: start))
        let tapID = try XCTUnwrap(tapRound.runID)

        tapRound.showSignal(id: tapID, at: instant(2_000))
        tapRound.react(at: instant(2_701))

        assertFailed(tapRound)
    }

    func testReactionDoesNotFabricateSubMillisecondResult() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("reaction", number: 500), at: start)
        )

        let id = try XCTUnwrap(round.runID)
        let signal = instant(2_000)

        round.showSignal(id: id, at: signal)
        round.react(at: signal.advanced(by: .microseconds(500)))

        assertFailed(round)
    }

    func testDurationConversionUsesActualPositiveWholeMilliseconds() {
        XCTAssertNil(Round.milliseconds(.zero))
        XCTAssertNil(Round.milliseconds(.milliseconds(-1)))
        XCTAssertNil(Round.milliseconds(.microseconds(999)))

        XCTAssertEqual(Round.milliseconds(.milliseconds(1)), 1)
        XCTAssertEqual(Round.milliseconds(.microseconds(1_999)), 1)
        XCTAssertEqual(
            Round.milliseconds(.seconds(2) + .microseconds(345_678)),
            2_345
        )
        XCTAssertEqual(Round.milliseconds(.seconds(30)), 30_000)
        XCTAssertEqual(Round.milliseconds(.milliseconds(999_999)), 999_999)
        XCTAssertNil(Round.milliseconds(.seconds(1_000)))
        XCTAssertNil(Round.milliseconds(.seconds(Int64.max)))
    }

    func testShakeRequiresLowBaselineAndSeparatePeaks() {
        var meter = Meter(mode: .shake)

        XCTAssertTrue(meter.ingest(timestamp: 0, acceleration: 1.2, rotation: 0))
        XCTAssertEqual(meter.value, 0)

        meter.ingest(timestamp: 0.05, acceleration: 0.1, rotation: 0)
        meter.ingest(timestamp: 0.10, acceleration: 0.5, rotation: 0)

        XCTAssertEqual(meter.value, 0)

        meter.ingest(timestamp: 0.15, acceleration: 1.1, rotation: 0)
        XCTAssertEqual(meter.value, 1)

        meter.ingest(timestamp: 0.20, acceleration: 1.3, rotation: 0)
        meter.ingest(timestamp: 0.25, acceleration: 1.4, rotation: 0)
        XCTAssertEqual(meter.value, 1)

        meter.ingest(timestamp: 0.30, acceleration: 0.1, rotation: 0)
        meter.ingest(timestamp: 0.35, acceleration: 1.2, rotation: 0)
        XCTAssertEqual(meter.value, 1)

        meter.ingest(timestamp: 0.50, acceleration: 0.1, rotation: 0)
        meter.ingest(timestamp: 0.55, acceleration: 1.0, rotation: 0)
        XCTAssertEqual(meter.value, 2)
    }

    func testShakeSensorCompletesOnlyAfterRequiredCount() throws {
        var round = Round()
        var meter = Meter(mode: .shake)

        XCTAssertTrue(
            round.begin(board: board("ballShake", number: 3), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        for index in 0..<3 {
            let timestamp = Double(index) * 0.5

            meter.ingest(
                timestamp: timestamp,
                acceleration: 0.02,
                rotation: 0
            )

            meter.ingest(
                timestamp: timestamp + 0.10,
                acceleration: 1.05,
                rotation: 0
            )

            round.receiveMotion(meter, id: id)

            if index < 2 {
                XCTAssertEqual(round.phase, .shaking)
                XCTAssertNil(round.answer)
            }
        }

        XCTAssertEqual(round.answer, .shake(3))
        XCTAssertEqual(round.answer?.encoded, ["shake", "3"])
        XCTAssertNil(round.runID)
    }

    func testShakeAlternativeDebouncesAndUsesTapEncoding() {
        var round = Round()

        XCTAssertTrue(
            round.begin(
                board: board("ballShake", number: 3),
                alternative: true,
                at: start
            )
        )

        XCTAssertEqual(round.phase, .tapping)
        XCTAssertEqual(round.progress, 0)
        XCTAssertNil(round.answer)

        round.tap(at: instant(100))
        round.tap(at: instant(100))
        round.tap(at: instant(200))
        round.tap(at: instant(339))

        XCTAssertEqual(round.progress, 1)
        XCTAssertNil(round.answer)

        round.tap(at: instant(340))
        XCTAssertEqual(round.progress, 2)

        round.tap(at: instant(580))
        XCTAssertEqual(round.answer?.encoded, ["tap", "3"])

        round.tap(at: instant(1_000))
        XCTAssertEqual(round.answer?.encoded, ["tap", "3"])
    }

    func testMotionRejectsInvalidOrRepeatedSamples() {
        var meter = Meter(mode: .shake)

        XCTAssertFalse(meter.ingest(timestamp: .nan, acceleration: 0, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: -1, acceleration: 0, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: 1, acceleration: .infinity, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: 1, acceleration: 0, rotation: .nan))
        XCTAssertFalse(meter.ingest(timestamp: 1, acceleration: -1, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: 1, acceleration: 0, rotation: -1))

        XCTAssertTrue(meter.ingest(timestamp: 1, acceleration: 0, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: 1, acceleration: 1, rotation: 0))
        XCTAssertFalse(meter.ingest(timestamp: 0.9, acceleration: 1, rotation: 0))

        XCTAssertEqual(meter.value, 0)
    }

    func testStillnessRequiresContinuousSamplesAndResetsOnMovement() {
        var meter = Meter(mode: .still)

        for step in 0...12 {
            meter.ingest(
                timestamp: Double(step) / 10,
                acceleration: 0.01,
                rotation: 0.02
            )
        }

        XCTAssertEqual(meter.value, 1)
        XCTAssertFalse(meter.disturbed)

        meter.ingest(timestamp: 1.3, acceleration: 0.2, rotation: 0.02)

        XCTAssertEqual(meter.value, 0)
        XCTAssertTrue(meter.disturbed)

        for step in 14...25 {
            meter.ingest(
                timestamp: Double(step) / 10,
                acceleration: 0.01,
                rotation: 0.02
            )
        }

        XCTAssertEqual(meter.value, 1)
        XCTAssertFalse(meter.disturbed)

        meter.ingest(timestamp: 2.6, acceleration: 0.01, rotation: 0.5)

        XCTAssertEqual(meter.value, 0)
        XCTAssertTrue(meter.disturbed)
    }

    func testStillnessCannotCountMissingSensorInterval() {
        var meter = Meter(mode: .still)

        for step in 0...11 {
            meter.ingest(
                timestamp: Double(step) / 10,
                acceleration: 0,
                rotation: 0
            )
        }

        XCTAssertEqual(meter.value, 1)

        meter.ingest(timestamp: 12, acceleration: 0, rotation: 0)

        XCTAssertEqual(meter.value, 0)

        for step in 1...9 {
            meter.ingest(
                timestamp: 12 + Double(step) / 10,
                acceleration: 0,
                rotation: 0
            )
        }

        XCTAssertEqual(meter.value, 0)
    }

    func testStillnessCompletesWithActualWholeSeconds() throws {
        var round = Round()
        var meter = Meter(mode: .still)

        XCTAssertTrue(
            round.begin(board: board("quietHold", number: 2), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        for step in 0...19 {
            meter.ingest(
                timestamp: Double(step) / 10,
                acceleration: 0.01,
                rotation: 0.01
            )
            round.receiveMotion(meter, id: id)
        }

        XCTAssertEqual(round.phase, .keepingStill)
        XCTAssertEqual(round.progress, 1)
        XCTAssertNil(round.answer)

        meter.ingest(timestamp: 2, acceleration: 0.01, rotation: 0.01)
        round.receiveMotion(meter, id: id)

        XCTAssertEqual(round.answer?.encoded, ["still", "2"])
    }

    func testQuietAlternativeUsesMonotonicElapsedTime() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(
                board: board("quietHold", number: 3),
                alternative: true,
                at: start
            )
        )

        let id = try XCTUnwrap(round.runID)

        XCTAssertEqual(round.phase, .holding)
        XCTAssertEqual(round.nextWake, instant(1_000))

        round.advanceClock(id: id, at: instant(1_000))
        XCTAssertEqual(round.progress, 1)

        round.advanceClock(id: id, at: instant(2_999))
        XCTAssertEqual(round.progress, 2)
        XCTAssertNil(round.answer)

        round.advanceClock(id: id, at: instant(3_000))

        XCTAssertEqual(round.answer?.encoded, ["hold", "3"])
        XCTAssertNil(round.nextWake)
    }

    func testDelayedHoldCallbackReportsActualSeconds() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(
                board: board("quietHold", number: 2),
                alternative: true,
                at: start
            )
        )

        let id = try XCTUnwrap(round.runID)

        round.advanceClock(id: id, at: instant(4_750))

        XCTAssertEqual(round.answer?.encoded, ["hold", "4"])
    }

    func testUnavailableMotionAllowsExplicitAlternativeRetry() throws {
        for kind in ["ballShake", "quietHold"] {
            let input = board(kind, number: 3)
            var round = Round()

            XCTAssertTrue(round.begin(board: input, at: start))
            let id = try XCTUnwrap(round.runID)

            round.motionUnavailable(id: UUID())
            XCTAssertEqual(round.runID, id)

            round.motionUnavailable(id: id)
            assertFailed(round)

            round.reset()

            XCTAssertTrue(
                round.begin(board: input, alternative: true, at: instant(500))
            )

            XCTAssertEqual(
                round.phase,
                kind == "ballShake" ? .tapping : .holding
            )
            XCTAssertNil(round.answer)

            round.motionUnavailable(id: id)
            XCTAssertNil(round.answer)
            XCTAssertNotNil(round.runID)
        }
    }

    func testMotionDataCannotCompleteWrongMode() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("quietHold", number: 2), at: start)
        )

        let id = try XCTUnwrap(round.runID)
        var shake = Meter(mode: .shake)

        for index in 0..<3 {
            let time = Double(index) * 0.5
            shake.ingest(timestamp: time, acceleration: 0, rotation: 0)
            shake.ingest(timestamp: time + 0.1, acceleration: 1, rotation: 0)
        }

        XCTAssertEqual(shake.value, 3)

        round.receiveMotion(shake, id: id)

        XCTAssertEqual(round.phase, .keepingStill)
        XCTAssertEqual(round.progress, 0)
        XCTAssertNil(round.answer)
    }

    func testCountdownRequiresFourDistinctSignalsAndRecordsElapsedTime() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("countdown", number: 3), at: start)
        )

        let id = try XCTUnwrap(round.runID)
        var visited = Set<Int>()

        for (step, milliseconds) in [310, 750, 1_240, 2_345].enumerated() {
            let target = try XCTUnwrap(round.target)

            XCTAssertTrue((0..<4).contains(target))
            XCTAssertTrue(visited.insert(target).inserted)

            round.choose(target, at: instant(milliseconds))

            if step < 3 {
                XCTAssertEqual(round.phase, .countdown)
                XCTAssertEqual(round.progress, step + 1)
                XCTAssertNil(round.answer)
            }
        }

        XCTAssertEqual(visited, Set(0..<4))
        XCTAssertEqual(round.answer?.encoded, ["ms", "2345"])
        XCTAssertNil(round.target)
        XCTAssertNil(round.runID)

        round.advanceClock(id: id, at: instant(3_500))
        XCTAssertEqual(round.answer?.encoded, ["ms", "2345"])
    }

    func testCountdownDebouncesRapidSuccessiveSelections() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("countdown", number: 3), at: start)
        )

        let first = try XCTUnwrap(round.target)
        round.choose(first, at: instant(200))

        let second = try XCTUnwrap(round.target)

        XCTAssertNotEqual(first, second)

        round.choose(second, at: instant(210))
        round.choose(second, at: instant(250))

        XCTAssertEqual(round.progress, 1)
        XCTAssertEqual(round.target, second)

        round.choose(second, at: instant(320))

        XCTAssertEqual(round.progress, 2)
        XCTAssertNil(round.answer)
    }

    func testCountdownFailsAfterDeadlineEvenWithoutTimerCallback() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("countdown", number: 3), at: start)
        )

        for milliseconds in [300, 750, 1_500] {
            let target = try XCTUnwrap(round.target)
            round.choose(target, at: instant(milliseconds))
        }

        let fourth = try XCTUnwrap(round.target)
        round.choose(fourth, at: instant(3_001))

        assertFailed(round)
    }

    func testCountdownAllowsFourthSignalExactlyAtLimit() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("countdown", number: 3), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        for milliseconds in [300, 750, 1_500] {
            let target = try XCTUnwrap(round.target)
            round.choose(target, at: instant(milliseconds))
        }

        round.advanceClock(id: id, at: instant(3_000))
        let fourth = try XCTUnwrap(round.target)

        round.choose(fourth, at: instant(3_000))

        XCTAssertEqual(round.answer?.encoded, ["ms", "3000"])
    }

    func testCountdownClockExpiresAndAllowsRestart() throws {
        let input = board("countdown", number: 3)
        var round = Round()

        XCTAssertTrue(round.begin(board: input, at: start))
        let id = try XCTUnwrap(round.runID)

        round.advanceClock(id: id, at: instant(1_000))
        XCTAssertEqual(round.remainingSeconds, 2)

        round.advanceClock(id: id, at: instant(2_000))
        XCTAssertEqual(round.remainingSeconds, 1)

        round.advanceClock(id: id, at: instant(3_001))
        assertFailed(round)

        round.reset()
        XCTAssertTrue(round.begin(board: input, at: instant(4_000)))

        round.advanceClock(id: id, at: instant(8_000))

        XCTAssertEqual(round.phase, .countdown)
        XCTAssertEqual(round.progress, 0)
        XCTAssertEqual(round.remainingSeconds, 3)
    }

    func testStopwatchHasNoAutomaticCompletionAndSubmitsActualTime() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("stopwatch", number: 5), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        XCTAssertEqual(round.phase, .stopwatch)
        XCTAssertNil(round.nextWake)

        round.advanceClock(id: id, at: instant(5_000))
        XCTAssertNil(round.answer)

        round.advanceClock(id: id, at: instant(8_000))
        XCTAssertNil(round.answer)

        round.stop(at: instant(8_417))

        XCTAssertEqual(round.answer?.encoded, ["ms", "8417"])

        round.stop(at: instant(9_000))
        XCTAssertEqual(round.answer?.encoded, ["ms", "8417"])
    }

    func testStopwatchDoesNotSnapEarlyResultToTarget() {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("stopwatch", number: 30), at: start)
        )

        round.stop(at: instant(1_234))

        XCTAssertEqual(round.answer?.encoded, ["ms", "1234"])
    }

    func testStopwatchRejectsZeroAndNegativeElapsedTime() {
        for stopTime in [start, instant(-10)] {
            var round = Round()

            XCTAssertTrue(
                round.begin(board: board("stopwatch", number: 2), at: start)
            )

            round.stop(at: stopTime)

            assertFailed(round)
        }
    }

    func testUntimedAlternativesRequireFourDifferentCorrectPatterns() throws {
        for (kind, number) in [
            ("reaction", 300),
            ("countdown", 3),
            ("stopwatch", 2)
        ] {
            var round = Round()

            XCTAssertTrue(
                round.begin(
                    board: board(kind, number: number),
                    alternative: true,
                    at: start
                )
            )

            XCTAssertEqual(round.phase, .patterns)
            XCTAssertNil(round.nextWake)
            XCTAssertNil(round.answer)

            let id = try XCTUnwrap(round.runID)
            var visited = Set<Int>()

            for step in 0..<4 {
                let target = try XCTUnwrap(round.target)
                XCTAssertTrue(visited.insert(target).inserted)

                let time = instant((step + 1) * 60_000)

                round.advanceClock(id: id, at: time)
                XCTAssertEqual(round.phase, .patterns)

                round.choose(target, at: time)

                if step < 3 {
                    XCTAssertNil(round.answer)
                    XCTAssertEqual(round.progress, step + 1)
                }
            }

            XCTAssertEqual(visited, Set(0..<4))
            XCTAssertEqual(round.answer, .accessible)
            XCTAssertEqual(round.answer?.encoded, ["accessible", "4"])
            XCTAssertNil(round.runID)
        }
    }

    func testWrongPatternFailsAndRequiresNewAttempt() throws {
        var round = Round()
        let input = board("reaction", number: 500)

        XCTAssertTrue(
            round.begin(board: input, alternative: true, at: start)
        )

        let target = try XCTUnwrap(round.target)

        round.choose((target + 1) % 4, at: instant(500))

        assertFailed(round)

        round.choose(target, at: instant(1_000))
        assertFailed(round)

        round.reset()

        XCTAssertTrue(
            round.begin(board: input, alternative: true, at: instant(2_000))
        )

        XCTAssertEqual(round.progress, 0)
        XCTAssertNil(round.answer)
    }

    func testOutOfBoundsPatternIndicesDoNotAdvance() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(
                board: board("stopwatch", number: 2),
                alternative: true,
                at: start
            )
        )

        let original = try XCTUnwrap(round.target)

        for index in [-1, 4, Int.min, Int.max] {
            round.choose(index, at: instant(500))
        }

        XCTAssertEqual(round.target, original)
        XCTAssertEqual(round.progress, 0)
        XCTAssertNil(round.answer)
    }

    func testInterruptionInvalidatesEveryActiveMode() throws {
        let inputs: [(StudioKitBoard, Bool)] = [
            (board("coinFlip", number: 1, cards: cards(2)), false),
            (board("diceRoll", number: 4, cards: cards(6)), false),
            (board("random", number: 2, cards: cards(4)), false),
            (board("reaction", number: 500), false),
            (board("reaction", number: 500), true),
            (board("ballShake", number: 3), false),
            (board("ballShake", number: 3), true),
            (board("quietHold", number: 2), false),
            (board("quietHold", number: 2), true),
            (board("countdown", number: 3), false),
            (board("countdown", number: 3), true),
            (board("stopwatch", number: 2), false),
            (board("stopwatch", number: 2), true)
        ]

        for (input, alternative) in inputs {
            var round = Round()

            XCTAssertTrue(
                round.begin(board: input, alternative: alternative, at: start)
            )

            let id = try XCTUnwrap(round.runID)
            let target = round.target

            round.interrupt()
            assertFailed(round)

            round.advanceClock(id: id, at: instant(40_000))
            round.reveal(id: id)
            round.showSignal(id: id, at: instant(2_000))
            round.react(at: instant(2_200))
            round.stop(at: instant(2_500))
            round.tap(at: instant(3_000))

            if let target {
                round.choose(target, at: instant(4_000))
            }

            assertFailed(round)

            round.reset()

            XCTAssertTrue(
                round.begin(
                    board: input,
                    alternative: alternative,
                    at: instant(50_000)
                )
            )

            XCTAssertNotEqual(round.runID, id)
            XCTAssertNil(round.answer)
            XCTAssertEqual(round.progress, 0)
        }
    }

    func testInterruptionInvalidatesLitReactionSignal() throws {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("reaction", number: 500), at: start)
        )

        let id = try XCTUnwrap(round.runID)

        round.showSignal(id: id, at: instant(2_000))
        XCTAssertEqual(round.phase, .signal)

        round.interrupt()
        round.react(at: instant(2_200))

        assertFailed(round)
    }

    func testInterruptionInvalidatesUnsubmittedResult() {
        var round = Round()

        XCTAssertTrue(
            round.begin(board: board("stopwatch", number: 3), at: start)
        )

        round.stop(at: instant(2_974))
        XCTAssertEqual(round.answer?.encoded, ["ms", "2974"])

        round.interrupt()

        assertFailed(round)
    }

    func testResetPreventsStaleMotionAndTimerCallbacks() throws {
        var round = Round()
        let input = board("quietHold", number: 2)

        XCTAssertTrue(round.begin(board: input, at: start))
        let oldID = try XCTUnwrap(round.runID)

        var meter = Meter(mode: .still)

        for step in 0...20 {
            meter.ingest(
                timestamp: Double(step) / 10,
                acceleration: 0,
                rotation: 0
            )
        }

        XCTAssertEqual(meter.value, 2)

        round.reset()
        XCTAssertTrue(round.begin(board: input, at: instant(5_000)))

        let newID = try XCTUnwrap(round.runID)

        round.receiveMotion(meter, id: oldID)
        round.advanceClock(id: oldID, at: instant(8_000))
        round.motionUnavailable(id: oldID)

        XCTAssertEqual(round.phase, .keepingStill)
        XCTAssertEqual(round.runID, newID)
        XCTAssertEqual(round.progress, 0)
        XCTAssertNil(round.answer)
    }

    func testIdleStateCannotBeCompletedByUnrelatedEvents() {
        var round = Round()
        let id = UUID()

        round.reveal(id: id)
        round.showSignal(id: id, at: instant(100))
        round.react(at: instant(200))
        round.tap(at: instant(300))
        round.stop(at: instant(400))
        round.choose(0, at: instant(500))
        round.advanceClock(id: id, at: instant(60_000))
        round.motionUnavailable(id: id)
        round.interrupt()

        XCTAssertEqual(round.phase, .ready)
        XCTAssertNil(round.answer)
        XCTAssertNil(round.runID)
        XCTAssertNil(round.target)
    }
}
