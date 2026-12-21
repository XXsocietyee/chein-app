import XCTest
@testable import Questify

final class StudioKitFieldTests: XCTestCase {
    private func board(
        kind: String,
        number: Int,
        cards: [String] = ["档案甲", "档案乙"]
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "请选择操作方式",
            number: number,
            challengeId: UUID()
        )
    }

    func testSupportedModesAndInclusiveBounds() {
        let cases: [(String, Int, StudioKitFieldMode)] = [
            ("steps", 5, .steps(5)),
            ("steps", 300, .steps(300)),
            ("walk", 10, .walk(10)),
            ("walk", 300, .walk(300)),
            ("photoCheck", 0, .photoCheck(0)),
            ("photoCheck", 1, .photoCheck(1)),
            ("photoCheck", 2, .photoCheck(2)),
            ("scan", 0, .scan),
            ("compass", 0, .compass(0)),
            ("compass", 359, .compass(359))
        ]

        for (kind, number, expected) in cases {
            XCTAssertEqual(
                StudioKitFieldMode(board: board(kind: kind, number: number)),
                expected,
                "\(kind) \(number)"
            )
        }
    }

    func testScanDoesNotInventANumberConstraint() {
        for number in [Int.min, -1, 0, 1, 359, Int.max] {
            XCTAssertEqual(
                StudioKitFieldMode(board: board(kind: "scan", number: number)),
                .scan
            )
        }
    }

    func testMalformedParametersAreRejected() {
        let invalid: [(String, Int)] = [
            ("steps", 4),
            ("steps", 301),
            ("steps", Int.min),
            ("walk", 9),
            ("walk", 301),
            ("walk", Int.max),
            ("photoCheck", -1),
            ("photoCheck", 3),
            ("compass", -1),
            ("compass", 360),
            ("compass", Int.max),
            ("Steps", 10),
            ("scan ", 0),
            ("unknown", 10),
            ("", 0)
        ]

        for (kind, number) in invalid {
            XCTAssertNil(
                StudioKitFieldMode(board: board(kind: kind, number: number)),
                "\(kind) \(number)"
            )
        }
    }

    func testEveryModeRequiresExactlyTwoUsableArchiveCards() {
        let modes: [(String, Int)] = [
            ("steps", 10),
            ("walk", 20),
            ("photoCheck", 1),
            ("scan", 0),
            ("compass", 90)
        ]

        let invalidCards: [[String]] = [
            [],
            ["甲"],
            ["甲", "乙", "丙"],
            ["", "乙"],
            ["甲", ""],
            [" \n\t", "乙"],
            ["甲", "　"]
        ]

        for (kind, number) in modes {
            for cards in invalidCards {
                XCTAssertNil(
                    StudioKitFieldMode(
                        board: board(kind: kind, number: number, cards: cards)
                    ),
                    "\(kind) \(cards.count)"
                )
            }
        }
    }

    func testArchiveUsesOriginalZeroBasedIndicesInEveryMode() throws {
        let cases: [(String, Int)] = [
            ("steps", 30),
            ("walk", 50),
            ("photoCheck", 2),
            ("scan", 0),
            ("compass", 359)
        ]

        for (kind, number) in cases {
            let input = board(
                kind: kind,
                number: number,
                cards: ["乙档案", "甲档案"]
            )
            let mode = try XCTUnwrap(StudioKitFieldMode(board: input))

            for index in 0...1 {
                let draft = StudioKitSelection.archive(index)
                let saved = try JSONEncoder().encode(draft)
                XCTAssertEqual(try JSONDecoder().decode(StudioKitSelection.self, from: saved), draft)
                XCTAssertTrue(draft.fits(input))
                XCTAssertFalse(draft.fits(board(kind: "qa", number: 0)))
                XCTAssertFalse(draft.fits(board(kind: kind, number: number, cards: ["甲"])))
            }
            XCTAssertEqual(mode.archiveAnswer(index: 0), ["archive", "0"])
            XCTAssertEqual(mode.archiveAnswer(index: 1), ["archive", "1"])

            for invalid in [Int.min, -1, 2, 3, Int.max] {
                XCTAssertNil(mode.archiveAnswer(index: invalid))
                XCTAssertFalse(StudioKitSelection.archive(invalid).fits(input))
            }
        }
    }

    func testStepReadingRequiresActualWholeStepCount() {
        let mode = StudioKitFieldMode.steps(10)

        XCTAssertEqual(
            mode.motionReading(steps: 0, distance: nil),
            .steps(0)
        )
        XCTAssertEqual(
            mode.motionReading(steps: 17, distance: 99.5),
            .steps(17)
        )

        let invalid: [Double] = [
            -1, -0.5, 9.99, .nan, .infinity, -.infinity,
            .greatestFiniteMagnitude
        ]

        for value in invalid {
            XCTAssertNil(mode.motionReading(steps: value, distance: 20))
        }
    }

    func testStepAnswerRequiresGoalAndPreservesActualCount() {
        let mode = StudioKitFieldMode.steps(20)

        XCTAssertNil(mode.answer(for: .steps(-1)))
        XCTAssertNil(mode.answer(for: .steps(0)))
        XCTAssertNil(mode.answer(for: .steps(19)))
        XCTAssertEqual(mode.answer(for: .steps(20)), ["steps", "20"])
        XCTAssertEqual(mode.answer(for: .steps(27)), ["steps", "27"])
        XCTAssertEqual(mode.answer(for: .steps(456)), ["steps", "456"])
        XCTAssertEqual(mode.answer(for: .steps(999_999)), ["steps", "999999"])
        XCTAssertNil(mode.answer(for: .steps(1_000_000)))
    }

    func testWalkingUsesMeasuredDistanceAndRoundsDown() throws {
        let mode = StudioKitFieldMode.walk(10)

        XCTAssertEqual(
            mode.motionReading(steps: 100, distance: 0),
            .meters(0)
        )

        let short = try XCTUnwrap(
            mode.motionReading(steps: 100, distance: 9.999)
        )
        XCTAssertEqual(short, .meters(9))
        XCTAssertNil(mode.answer(for: short))

        let exact = try XCTUnwrap(
            mode.motionReading(steps: 3, distance: 10)
        )
        XCTAssertEqual(mode.answer(for: exact), ["meters", "10"])

        let exceeded = try XCTUnwrap(
            mode.motionReading(steps: 123, distance: 17.999)
        )
        XCTAssertEqual(exceeded, .meters(17))
        XCTAssertEqual(mode.answer(for: exceeded), ["meters", "17"])
    }

    func testWalkingNeverSubstitutesStepCountForMissingDistance() {
        let mode = StudioKitFieldMode.walk(100)

        XCTAssertNil(mode.motionReading(steps: 10_000, distance: nil))
        XCTAssertNil(mode.answer(for: .steps(10_000)))

        let invalid: [Double] = [
            -1, -0.001, .nan, .infinity, -.infinity,
            .greatestFiniteMagnitude
        ]

        for value in invalid {
            XCTAssertNil(mode.motionReading(steps: 10_000, distance: value))
        }
    }

    func testWalkingAnswerPreservesDistanceBeyondGoalMaximum() {
        let mode = StudioKitFieldMode.walk(300)

        XCTAssertNil(mode.answer(for: .meters(-1)))
        XCTAssertNil(mode.answer(for: .meters(299)))
        XCTAssertEqual(mode.answer(for: .meters(300)), ["meters", "300"])
        XCTAssertEqual(mode.answer(for: .meters(384)), ["meters", "384"])
        XCTAssertNil(mode.answer(for: .meters(Int.max)))
    }

    func testPhotoCheckOnlyAcceptsMatchingDetectionCategory() {
        for expected in 0...2 {
            let mode = StudioKitFieldMode.photoCheck(expected)

            for detected in -1...3 {
                let result = mode.answer(for: .vision(detected))

                if expected == detected {
                    XCTAssertEqual(result, ["vision", String(expected)])
                } else {
                    XCTAssertNil(result)
                }
            }

            XCTAssertNil(mode.answer(for: .clue("CHEIN-ABC")))
        }

        XCTAssertNil(
            StudioKitFieldMode.photoCheck(3).answer(for: .vision(3))
        )
    }

    func testGameClueAcceptsOnlyExactASCIIFormat() {
        let valid = [
            "CHEIN-ABC",
            "CHEIN-000",
            "CHEIN-A1B2C3",
            "CHEIN-0123456789ABCDEFGHIJKLMNO".dropLast().description,
            "CHEIN-" + String(repeating: "Z", count: 24)
        ]

        for value in valid {
            XCTAssertTrue(
                StudioKitFieldMode.isValidClue(value),
                value
            )
            XCTAssertEqual(
                StudioKitFieldMode.scan.answer(for: .clue(value)),
                ["scan", value]
            )
        }
    }

    func testGameClueRejectsLinksPrivateTextAndNormalization() {
        let invalid = [
            "",
            "CHEIN-",
            "CHEIN-A",
            "CHEIN-AB",
            "CHEIN-" + String(repeating: "X", count: 25),
            "chein-ABC",
            "Chein-ABC",
            "CHEIN-abc",
            "CHEIN-AbC",
            "CHEIN-ＡＢＣ",
            "CHEIN-１２３",
            "CHEIN-中文字符",
            "CHEIN-ABC🚶",
            "CHEIN–ABC",
            "CHEIN-AB-C",
            "CHEIN-AB_C",
            "CHEIN-ABC.",
            "CHEIN-ABC/",
            "CHEIN-ABC?token=1",
            "CHEIN-ABC#fragment",
            "CHEIN-ABC%20",
            " CHEIN-ABC",
            "CHEIN-ABC ",
            "\nCHEIN-ABC",
            "CHEIN-ABC\n",
            "CHEIN-ABC\r\n",
            "CHEIN-AB\tC",
            "CHEIN-ABC\u{0000}",
            "CHEIN-A\u{200B}BC",
            "CHEIN-ABC\u{202E}",
            "CHEIN-ABC\nCHEIN-DEF",
            "https://example.com/CHEIN-ABC",
            "http://example.com",
            "mailto:test@example.com",
            "tel:123456789",
            "WIFI:T:WPA;S:Example;P:password;;",
            "BEGIN:VCARD\nFN:Example\nEND:VCARD",
            "CHEIN-ABC@example.com",
            "123456789",
            String(repeating: "A", count: 4096)
        ]

        for value in invalid {
            XCTAssertFalse(StudioKitFieldMode.isValidClue(value))
            XCTAssertNil(
                StudioKitFieldMode.scan.answer(for: .clue(value))
            )
        }
    }

    func testScanDoesNotChangeOrGuessClueContents() {
        let mode = StudioKitFieldMode.scan

        XCTAssertEqual(
            mode.answer(for: .clue("CHEIN-00A007")),
            ["scan", "CHEIN-00A007"]
        )
        XCTAssertEqual(
            mode.answer(for: .clue("CHEIN-Z9Y8X7")),
            ["scan", "CHEIN-Z9Y8X7"]
        )
        XCTAssertNil(mode.answer(for: .vision(2)))
    }

    func testCompassAcceptsInclusiveAccuracyAndErrorLimits() throws {
        let mode = StudioKitFieldMode.compass(90)

        for magnetic in [75.0, 90.0, 105.0] {
            let bearing = try XCTUnwrap(
                StudioKitFieldBearing(
                    magnetic: magnetic,
                    accuracy: 25,
                    target: 90
                )
            )

            XCTAssertTrue(bearing.isReliable)
            XCTAssertTrue(bearing.isAligned)
            XCTAssertEqual(
                mode.answer(for: .bearing(bearing)),
                ["bearing", String(Int(magnetic))]
            )
        }
    }

    func testCompassChecksRawErrorBeforeRounding() throws {
        let mode = StudioKitFieldMode.compass(90)

        for magnetic in [74.999, 105.001] {
            let bearing = try XCTUnwrap(
                StudioKitFieldBearing(
                    magnetic: magnetic,
                    accuracy: 5,
                    target: 90
                )
            )

            XCTAssertFalse(bearing.isAligned)
            XCTAssertNil(mode.answer(for: .bearing(bearing)))
        }
    }

    func testCompassRejectsInsufficientPrecisionEvenWhenAligned() throws {
        let mode = StudioKitFieldMode.compass(180)

        let bearing = try XCTUnwrap(
            StudioKitFieldBearing(
                magnetic: 180,
                accuracy: 25.001,
                target: 180
            )
        )

        XCTAssertTrue(bearing.isAligned)
        XCTAssertFalse(bearing.isReliable)
        XCTAssertNil(mode.answer(for: .bearing(bearing)))
    }

    func testCompassUsesShortestCircularDistanceAcrossNorth() throws {
        let cases: [(Int, Double, Bool, Int)] = [
            (0, 359, true, 359),
            (0, 345, true, 345),
            (0, 344.99, false, 345),
            (0, 15, true, 15),
            (0, 15.01, false, 15),
            (359, 0, true, 0),
            (359, 14, true, 14),
            (359, 14.01, false, 14),
            (1, 346, true, 346),
            (1, 345.99, false, 346),
            (180, 0, false, 0)
        ]

        for (target, magnetic, aligned, degrees) in cases {
            let bearing = try XCTUnwrap(
                StudioKitFieldBearing(
                    magnetic: magnetic,
                    accuracy: 10,
                    target: target
                )
            )

            XCTAssertEqual(bearing.isAligned, aligned)
            XCTAssertEqual(bearing.degrees, degrees)

            let answer = StudioKitFieldMode.compass(target)
                .answer(for: .bearing(bearing))

            if aligned {
                XCTAssertEqual(answer, ["bearing", String(degrees)])
            } else {
                XCTAssertNil(answer)
            }
        }
    }

    func testCompassRoundsToNearestIntegerAndWrapsAt360() throws {
        let values: [(Double, Int)] = [
            (0.0, 0),
            (0.49, 0),
            (0.50, 1),
            (89.49, 89),
            (89.50, 90),
            (359.49, 359),
            (359.50, 0),
            (359.999, 0)
        ]

        for (magnetic, expected) in values {
            let bearing = try XCTUnwrap(
                StudioKitFieldBearing(
                    magnetic: magnetic,
                    accuracy: 0,
                    target: expected
                )
            )

            XCTAssertEqual(bearing.degrees, expected)
            XCTAssertTrue((0...359).contains(bearing.degrees))
            XCTAssertEqual(
                StudioKitFieldMode.compass(expected)
                    .answer(for: .bearing(bearing)),
                ["bearing", String(expected)]
            )
        }
    }

    func testCompassRejectsInvalidSensorValuesAndTargets() {
        let magneticValues: [Double] = [
            -1, -0.01, 360, 360.1, .nan, .infinity, -.infinity
        ]

        for magnetic in magneticValues {
            XCTAssertNil(
                StudioKitFieldBearing(
                    magnetic: magnetic,
                    accuracy: 5,
                    target: 0
                )
            )
        }

        let accuracyValues: [Double] = [
            -1, -0.01, .nan, .infinity, -.infinity
        ]

        for accuracy in accuracyValues {
            XCTAssertNil(
                StudioKitFieldBearing(
                    magnetic: 0,
                    accuracy: accuracy,
                    target: 0
                )
            )
        }

        for target in [Int.min, -1, 360, Int.max] {
            XCTAssertNil(
                StudioKitFieldBearing(
                    magnetic: 0,
                    accuracy: 5,
                    target: target
                )
            )
        }
    }

    func testCompassReadingCannotBeReusedForAnotherTarget() throws {
        let bearing = try XCTUnwrap(
            StudioKitFieldBearing(
                magnetic: 90,
                accuracy: 5,
                target: 90
            )
        )

        XCTAssertNil(
            StudioKitFieldMode.compass(91)
                .answer(for: .bearing(bearing))
        )
    }

    func testCompassFreshnessRejectsCachedFutureAndExpiredSamples() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let startedAt = now.addingTimeInterval(-10)

        XCTAssertTrue(
            StudioKitFieldBearing.isFresh(
                timestamp: now,
                startedAt: startedAt,
                now: now
            )
        )

        XCTAssertTrue(
            StudioKitFieldBearing.isFresh(
                timestamp: now.addingTimeInterval(-5),
                startedAt: startedAt,
                now: now
            )
        )

        XCTAssertFalse(
            StudioKitFieldBearing.isFresh(
                timestamp: now.addingTimeInterval(-5.01),
                startedAt: startedAt,
                now: now
            )
        )

        XCTAssertFalse(
            StudioKitFieldBearing.isFresh(
                timestamp: now.addingTimeInterval(1),
                startedAt: startedAt,
                now: now
            )
        )

        XCTAssertFalse(
            StudioKitFieldBearing.isFresh(
                timestamp: now.addingTimeInterval(-2),
                startedAt: now.addingTimeInterval(-1),
                now: now
            )
        )
    }

    func testDifferentDeviceReadingsCannotBeInterchanged() throws {
        let bearing = try XCTUnwrap(
            StudioKitFieldBearing(
                magnetic: 90,
                accuracy: 10,
                target: 90
            )
        )

        let modes: [StudioKitFieldMode] = [
            .steps(10),
            .walk(10),
            .photoCheck(1),
            .scan,
            .compass(90)
        ]

        let readings: [StudioKitFieldReading] = [
            .steps(10),
            .meters(10),
            .vision(1),
            .clue("CHEIN-ABC"),
            .bearing(bearing)
        ]

        for (modeIndex, mode) in modes.enumerated() {
            for (readingIndex, reading) in readings.enumerated() {
                if modeIndex == readingIndex {
                    XCTAssertNotNil(mode.answer(for: reading))
                } else {
                    XCTAssertNil(mode.answer(for: reading))
                }
            }
        }
    }

    func testNonMotionModesCannotProduceMotionReadings() {
        let modes: [StudioKitFieldMode] = [
            .photoCheck(0),
            .photoCheck(1),
            .photoCheck(2),
            .scan,
            .compass(90)
        ]

        for mode in modes {
            XCTAssertNil(mode.motionReading(steps: 100, distance: 100))
        }
    }
}
