import XCTest
import Foundation
@testable import Questify

final class StudioKitRhythmTests: XCTestCase {
    private func board(
        _ kind: String,
        cards: [String] = [],
        number: Int = 0
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "按题意完成操作",
            number: number,
            challengeId: UUID()
        )
    }

    private func cards(_ count: Int) -> [String] {
        (0..<count).map { "音轨 \($0 + 1)" }
    }

    // MARK: - 题面校验

    func testSupportedBoardBoundaries() {
        for count in 3...8 {
            XCTAssertEqual(
                StudioKitRhythmGame(board("musicCorner", cards: cards(count))),
                .musicCorner
            )
        }

        for count in 2...4 {
            XCTAssertEqual(
                StudioKitRhythmGame(board("mixer", cards: cards(count))),
                .mixer
            )
        }

        for count in 2...6 {
            XCTAssertEqual(
                StudioKitRhythmGame(board("blindTaste", cards: cards(count))),
                .blindTaste
            )
        }

        for number in [2, 10, 30] {
            XCTAssertEqual(
                StudioKitRhythmGame(board("slowTask", number: number)),
                .slowTask
            )
        }

        XCTAssertEqual(
            StudioKitRhythmGame(board("shout", number: .min)),
            .shout
        )
        XCTAssertEqual(
            StudioKitRhythmGame(board("shout", number: .max)),
            .shout
        )
        XCTAssertEqual(
            StudioKitRhythmGame(board("dailySign", cards: ["2026-08-15"])),
            .dailySign
        )
    }

    func testInvalidBoardsDoNotProduceAnswers() {
        let invalidBoards = [
            board("unknown"),
            board("musicCorner", cards: cards(2)),
            board("musicCorner", cards: cards(9)),
            board("mixer", cards: cards(1)),
            board("mixer", cards: cards(5)),
            board("blindTaste", cards: cards(1)),
            board("blindTaste", cards: cards(7)),
            board("shout", cards: ["多余"]),
            board("slowTask", number: 0),
            board("slowTask", number: 1),
            board("slowTask", number: 31),
            board("slowTask", number: .max),
            board("slowTask", cards: ["多余"], number: 10),
            board("dailySign"),
            board("dailySign", cards: ["2024-02-30"]),
            board("dailySign", cards: ["2024-01-01", "多余"]),
            board("timeWindow", cards: ["09:00", "18:00"]),
            board("timeWindow", cards: ["09:00", "18:00", "选项"]),
            board("timeWindow", cards: ["25:00", "18:00", "甲", "乙"]),
            board("timeWindow", cards: ["09:00", "18:00", "甲", "乙", "丙"]),
            board("musicCorner", cards: ["甲", "", "乙"]),
            board("blindTaste", cards: ["香气", "   "]),
            board("mixer", cards: ["音轨\n分行", "另一轨"])
        ]

        var play = StudioKitRhythmPlay()
        play.revealed = Set(0...9)
        play.selection = 2
        play.stamped = true
        play.levels = [0: 1, 1: 2]

        for invalid in invalidBoards {
            XCTAssertNil(
                StudioKitRhythmGame(invalid),
                "异常题面不应被接受 \(invalid.kind)"
            )

            XCTAssertNil(
                play.answer(for: invalid, voicePassed: true),
                "异常题面不应产生提交 \(invalid.kind)"
            )
        }
    }

    func testFreshPlayNeverSubmitsAutomatically() {
        let boards = [
            board("musicCorner", cards: cards(3)),
            board("mixer", cards: cards(4)),
            board("shout"),
            board("blindTaste", cards: ["清甜", "微苦"]),
            board("slowTask", number: 2),
            board("dailySign", cards: ["2026-01-01"]),
            board("timeWindow", cards: ["00:00", "23:59", "甲", "乙"])
        ]

        let play = StudioKitRhythmPlay()

        for item in boards {
            XCTAssertNil(play.answer(for: item), item.kind)
        }
    }

    // MARK: - 音乐角

    func testMusicCornerRequiresReviewAndExplicitSelection() {
        let item = board(
            "musicCorner",
            cards: ["雨巷", "晚风", "晨钟"]
        )

        var play = StudioKitRhythmPlay()

        play.selection = 2
        XCTAssertNil(play.answer(for: item))

        play.revealed = [0, 2]
        XCTAssertNil(play.answer(for: item))

        play.revealed.insert(1)
        XCTAssertEqual(play.answer(for: item), ["2"])

        play.selection = 0
        XCTAssertEqual(play.answer(for: item), ["0"])

        play.selection = nil
        XCTAssertNil(play.answer(for: item))

        play.selection = -1
        XCTAssertNil(play.answer(for: item))

        play.selection = 3
        XCTAssertNil(play.answer(for: item))
    }

    func testMusicCornerUsesOriginalOrderEvenWithDuplicateLabels() {
        let item = board(
            "musicCorner",
            cards: ["鼓点", "鼓点", "鼓点", "鼓点"]
        )

        var play = StudioKitRhythmPlay()
        play.revealed = [3, 0, 2, 1]
        play.selection = 3

        XCTAssertEqual(play.answer(for: item), ["3"])
    }

    func testReviewCannotBeFakedByOutOfRangeIndices() {
        let item = board("musicCorner", cards: cards(3))

        var play = StudioKitRhythmPlay()
        play.selection = 0
        play.revealed = [0, 1, 99]

        XCTAssertNil(play.answer(for: item))
    }

    func testAllEightTracksHaveDistinctRhythmsAndPitches() throws {
        var rhythms = Set<[Int]>()
        var frequencies = Set<Double>()

        for track in 0..<8 {
            let beats = try XCTUnwrap(
                StudioKitRhythmScore.beats(track: track)
            )
            let frequency = try XCTUnwrap(
                StudioKitRhythmScore.frequency(track: track)
            )

            XCTAssertEqual(beats.count, 8)
            XCTAssertTrue(beats.allSatisfy { (0...3).contains($0) })
            XCTAssertTrue(beats.contains(0))
            XCTAssertTrue(beats.contains(where: { $0 > 0 }))
            XCTAssertGreaterThan(frequency, 0)

            rhythms.insert(beats)
            frequencies.insert(frequency)
        }

        XCTAssertEqual(rhythms.count, 8)
        XCTAssertEqual(frequencies.count, 8)
    }

    func testScoreRejectsInvalidTracksAndLevels() {
        XCTAssertNil(StudioKitRhythmScore.beats(track: -1))
        XCTAssertNil(StudioKitRhythmScore.beats(track: 8))
        XCTAssertNil(StudioKitRhythmScore.frequency(track: Int.max))
        XCTAssertNil(StudioKitRhythmScore.solo(track: 0, count: 0))
        XCTAssertNil(StudioKitRhythmScore.solo(track: 0, count: 9))
        XCTAssertNil(StudioKitRhythmScore.solo(track: -1, count: 3))
        XCTAssertNil(StudioKitRhythmScore.solo(track: 3, count: 3))
        XCTAssertNil(StudioKitRhythmScore.mix([]))
        XCTAssertNil(StudioKitRhythmScore.mix([0, -1]))
        XCTAssertNil(StudioKitRhythmScore.mix([4, 1]))
        XCTAssertNil(StudioKitRhythmScore.mix([Int.max]))
        XCTAssertNil(StudioKitRhythmScore.mix(Array(repeating: 1, count: 9)))
        XCTAssertNil(StudioKitRhythmScore.waveData(levels: []))
        XCTAssertNil(StudioKitRhythmScore.waveData(levels: [0, 0]))
        XCTAssertNil(StudioKitRhythmScore.waveData(levels: [-1, 3]))
        XCTAssertNil(StudioKitRhythmScore.waveData(levels: [3, 4]))
    }

    func testSoloScoreMatchesSelectedOriginalTrack() throws {
        let levels = try XCTUnwrap(
            StudioKitRhythmScore.solo(track: 6, count: 8)
        )

        XCTAssertEqual(levels, [0, 0, 0, 0, 0, 0, 3, 0])

        let beats = try XCTUnwrap(
            StudioKitRhythmScore.beats(track: 6)
        )

        XCTAssertEqual(
            StudioKitRhythmScore.mix(levels),
            beats.map { $0 * 3 }
        )
    }

    // MARK: - WAV 数据

    private func uint16(_ data: Data, offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private func uint32(_ data: Data, offset: Int) -> UInt32 {
        UInt32(uint16(data, offset: offset)) |
            (UInt32(uint16(data, offset: offset + 2)) << 16)
    }

    private func samples(_ data: Data) -> [Int16] {
        guard data.count >= 44 else { return [] }

        return stride(from: 44, to: data.count - 1, by: 2).map { offset in
            Int16(bitPattern: uint16(data, offset: offset))
        }
    }

    func testWaveHeaderDurationAndConservativePeak() throws {
        let data = try XCTUnwrap(
            StudioKitRhythmScore.waveData(levels: [3, 3, 3, 3])
        )

        guard data.count >= 44 else {
            XCTFail("WAV 文件头不完整")
            return
        }

        XCTAssertEqual(String(decoding: data[0..<4], as: UTF8.self), "RIFF")
        XCTAssertEqual(String(decoding: data[8..<12], as: UTF8.self), "WAVE")
        XCTAssertEqual(String(decoding: data[12..<16], as: UTF8.self), "fmt ")
        XCTAssertEqual(String(decoding: data[36..<40], as: UTF8.self), "data")

        XCTAssertEqual(Int(uint32(data, offset: 4)), data.count - 8)
        XCTAssertEqual(uint32(data, offset: 16), 16)
        XCTAssertEqual(uint16(data, offset: 20), 1)
        XCTAssertEqual(uint16(data, offset: 22), 1)
        XCTAssertEqual(uint32(data, offset: 24), 16_000)
        XCTAssertEqual(uint32(data, offset: 28), 32_000)
        XCTAssertEqual(uint16(data, offset: 32), 2)
        XCTAssertEqual(uint16(data, offset: 34), 16)
        XCTAssertEqual(Int(uint32(data, offset: 40)), data.count - 44)

        let pcm = samples(data)
        let duration = Double(pcm.count) / 16_000

        XCTAssertEqual(duration, 0.88, accuracy: 0.0001)
        XCTAssertLessThanOrEqual(duration, 1)
        XCTAssertGreaterThan(duration, 0)

        let peak = pcm.map { abs(Int($0)) }.max() ?? 0
        XCTAssertGreaterThan(peak, 100)
        XCTAssertLessThanOrEqual(peak, 5_900)
    }

    func testAudioIsDeterministicAndDifferentAcrossTracks() throws {
        var tracks = Set<Data>()

        for index in 0..<8 {
            let levels = try XCTUnwrap(
                StudioKitRhythmScore.solo(track: index, count: 8)
            )
            let first = try XCTUnwrap(
                StudioKitRhythmScore.waveData(levels: levels)
            )
            let second = try XCTUnwrap(
                StudioKitRhythmScore.waveData(levels: levels)
            )

            XCTAssertEqual(first, second)
            tracks.insert(first)
        }

        XCTAssertEqual(tracks.count, 8)
    }

    func testAudioRestSlotsAndVisualScoreAgree() throws {
        let levels = [3, 0, 0]
        let data = try XCTUnwrap(
            StudioKitRhythmScore.waveData(levels: levels)
        )
        let score = try XCTUnwrap(StudioKitRhythmScore.mix(levels))
        let pcm = samples(data)
        let slotLength = StudioKitRhythmScore.framesPerSlot

        guard pcm.count == score.count * slotLength else {
            XCTFail("音频帧数与谱面拍数不符")
            return
        }

        for slot in score.indices {
            let start = slot * slotLength
            let end = start + slotLength
            let segment = pcm[start..<end]

            if score[slot] == 0 {
                XCTAssertTrue(segment.allSatisfy { $0 == 0 })
            } else {
                XCTAssertTrue(segment.contains(where: { $0 != 0 }))
            }

            XCTAssertEqual(segment.first, 0)
            XCTAssertEqual(segment.last, 0)
        }
    }

    func testHigherSoloLevelProducesHigherPeak() throws {
        let low = try XCTUnwrap(
            StudioKitRhythmScore.waveData(levels: [1, 0])
        )
        let high = try XCTUnwrap(
            StudioKitRhythmScore.waveData(levels: [3, 0])
        )

        let lowPeak = samples(low).map { abs(Int($0)) }.max() ?? 0
        let highPeak = samples(high).map { abs(Int($0)) }.max() ?? 0

        XCTAssertGreaterThan(lowPeak, 0)
        XCTAssertGreaterThan(highPeak, lowPeak)
        XCTAssertEqual(Double(highPeak) / Double(lowPeak), 3, accuracy: 0.01)
    }

    // MARK: - 混音

    func testMixerRequiresEveryLevelIncludingExplicitZero() {
        let item = board("mixer", cards: ["风", "雨", "雷"])

        var play = StudioKitRhythmPlay()
        XCTAssertNil(play.answer(for: item))

        play.levels[2] = 3
        play.levels[0] = 1
        XCTAssertNil(play.answer(for: item))

        play.levels[1] = 0
        XCTAssertEqual(play.answer(for: item), ["1", "0", "3"])

        play.levels[0] = 0
        play.levels[2] = 0
        XCTAssertEqual(play.answer(for: item), ["0", "0", "0"])
    }

    func testMixerPreservesCardOrderAndAllowsChangingLevels() {
        let item = board("mixer", cards: ["甲", "乙"])

        var play = StudioKitRhythmPlay()
        play.levels = [1: 3, 0: 1]
        XCTAssertEqual(play.answer(for: item), ["1", "3"])

        play.levels[1] = 2
        XCTAssertEqual(play.answer(for: item), ["1", "2"])
    }

    func testMixerRejectsInvalidOrExtraneousLevels() {
        let item = board("mixer", cards: cards(2))
        var play = StudioKitRhythmPlay()

        for levels in [
            [0: -1, 1: 3],
            [0: 4, 1: 1],
            [0: 1, 2: 2],
            [-1: 1, 1: 2],
            [0: 1, 1: 2, 2: 3]
        ] {
            play.levels = levels
            XCTAssertNil(play.answer(for: item))
        }

        XCTAssertNil(play.mixerLevels(count: 0))
        XCTAssertNil(play.mixerLevels(count: 5))
    }

    func testMixerVisualScoreCombinesEveryTrack() throws {
        let first = try XCTUnwrap(StudioKitRhythmScore.beats(track: 0))
        let second = try XCTUnwrap(StudioKitRhythmScore.beats(track: 1))
        let third = try XCTUnwrap(StudioKitRhythmScore.beats(track: 2))

        let result = try XCTUnwrap(
            StudioKitRhythmScore.mix([1, 3, 2])
        )

        for index in result.indices {
            let expected = first[index] + second[index] * 3 + third[index] * 2
            XCTAssertEqual(result[index], expected)
        }

        XCTAssertEqual(
            StudioKitRhythmScore.mix([0, 0, 0]),
            Array(repeating: 0, count: 8)
        )
    }

    // MARK: - 轻声检测与点按

    private func feed(
        _ values: [Float],
        to meter: StudioKitRhythmPeakMeter,
        stride: Int = 1
    ) {
        values.withUnsafeBufferPointer { buffer in
            meter.consume(buffer, stride: stride)
        }
    }

    func testPeakMeterRejectsInvalidSampleRates() {
        for rate in [
            Double.nan,
            Double.infinity,
            -1,
            0,
            7_999,
            384_001
        ] {
            XCTAssertNil(StudioKitRhythmPeakMeter(sampleRate: rate))
        }

        XCTAssertNotNil(StudioKitRhythmPeakMeter(sampleRate: 44_100))
        XCTAssertNotNil(StudioKitRhythmPeakMeter(sampleRate: 48_000))
    }

    func testLoudButInsufficientSamplesCannotPass() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        XCTAssertEqual(meter.result(), .insufficientSamples)

        feed(Array(repeating: 0.1, count: 7_999), to: meter)
        XCTAssertEqual(meter.result(), .insufficientSamples)

        feed([0], to: meter)
        XCTAssertEqual(meter.result(), .passed)
    }

    func testSilenceAndQuietInputFail() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        feed(Array(repeating: 0, count: 8_000), to: meter)
        XCTAssertEqual(meter.result(), .quiet)

        let quiet = StudioKitRhythmPeakMeter.threshold / 2
        feed(Array(repeating: quiet, count: 8_000), to: meter)
        XCTAssertEqual(meter.result(), .quiet)
    }

    func testSoftNegativePeakAtThresholdPasses() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        var input = Array(repeating: Float.zero, count: 8_000)
        input[4_200] = -StudioKitRhythmPeakMeter.threshold

        feed(input, to: meter)
        XCTAssertEqual(meter.result(), .passed)
    }

    func testPeakMeterIgnoresNonFiniteSamples() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        var input = Array(repeating: Float.zero, count: 8_000)
        input[0] = .nan
        input[1] = .infinity
        input[2] = -.infinity

        feed(input, to: meter)
        XCTAssertEqual(meter.result(), .quiet)
    }

    func testPeakMeterDoesNotConsumeAudioBeyondTwoSeconds() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        feed(Array(repeating: 0, count: 16_000), to: meter)
        XCTAssertEqual(meter.result(), .quiet)

        feed(Array(repeating: 1, count: 8_000), to: meter)
        XCTAssertEqual(meter.result(), .quiet)
    }

    func testPeakMeterHandlesInterleavedInputAndInvalidStride() throws {
        let meter = try XCTUnwrap(
            StudioKitRhythmPeakMeter(sampleRate: 8_000)
        )

        feed([1, 1], to: meter, stride: 0)
        feed([1, 1], to: meter, stride: -1)
        feed([], to: meter)

        XCTAssertEqual(meter.result(), .insufficientSamples)

        var input = Array(repeating: Float.zero, count: 16_000)

        for index in stride(from: 1, to: input.count, by: 2) {
            input[index] = 1
        }

        feed(input, to: meter, stride: 2)
        XCTAssertEqual(meter.result(), .quiet)

        feed([0.01, 0], to: meter, stride: 2)
        XCTAssertEqual(meter.result(), .passed)
    }

    func testVoiceAnswerRequiresCompletedDetection() {
        let item = board("shout", number: 99)
        var play = StudioKitRhythmPlay()

        XCTAssertNil(play.answer(for: item, voicePassed: false))
        XCTAssertEqual(play.answer(for: item, voicePassed: true), ["voice"])

        play.tapMode = true
        XCTAssertNil(play.answer(for: item, voicePassed: true))
    }

    func testTapAlternativeRequiresExactlyFourPlayerActions() {
        let item = board("shout")
        var play = StudioKitRhythmPlay()

        play.tapBeat()
        XCTAssertEqual(play.beats, 0)

        play.tapMode = true

        for expected in 1...3 {
            play.tapBeat()
            XCTAssertEqual(play.beats, expected)
            XCTAssertNil(play.answer(for: item))
        }

        play.tapBeat()

        XCTAssertEqual(play.beats, 4)
        XCTAssertEqual(play.answer(for: item), ["tap", "4"])

        play.tapBeat()
        XCTAssertEqual(play.beats, 4)
        XCTAssertEqual(play.answer(for: item), ["tap", "4"])

        play.resetBeats()
        XCTAssertEqual(play.beats, 0)
        XCTAssertNil(play.answer(for: item))

        play.tapMode = false
        XCTAssertNil(play.answer(for: item))
    }

    // MARK: - 香签

    func testBlindTasteRequiresRevealAndUsesOriginalIndex() {
        let item = board(
            "blindTaste",
            cards: ["微苦回甘", "清甜花香", "淡淡木香"]
        )

        var play = StudioKitRhythmPlay()

        play.revealed.insert(2)
        play.selection = 2
        XCTAssertNil(play.answer(for: item))

        play.revealed.insert(0)
        XCTAssertNil(play.answer(for: item))

        play.revealed.insert(1)
        XCTAssertEqual(play.answer(for: item), ["2"])

        play.selection = 1
        XCTAssertEqual(play.answer(for: item), ["1"])

        play.selection = 0
        XCTAssertEqual(play.answer(for: item), ["0"])

        play.selection = Int.max
        XCTAssertNil(play.answer(for: item))
    }

    func testRevealingAllAromaTagsDoesNotSelectOne() {
        let item = board("blindTaste", cards: ["清新", "醇厚"])
        var play = StudioKitRhythmPlay()

        play.revealed = [0, 1]
        XCTAssertNil(play.answer(for: item))

        play.selection = 1
        XCTAssertEqual(play.answer(for: item), ["1"])
    }

    // MARK: - 前台观察计时

    func testObservationDoesNotAdvanceBeforeManualStart() {
        let now = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.update(at: now.advanced(by: .seconds(100)), target: 3)

        XCTAssertEqual(observation.seconds, 0)
        XCTAssertFalse(observation.isRunning)
        XCTAssertNil(observation.answer(target: 3))
        XCTAssertNil(observation.delayToNextSecond(at: now))
    }

    func testObservationUsesWholeElapsedSeconds() {
        let start = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.start(at: start, target: 3)

        observation.update(
            at: start.advanced(by: .milliseconds(999)),
            target: 3
        )

        XCTAssertEqual(observation.seconds, 0)
        XCTAssertTrue(observation.isRunning)
        XCTAssertNil(observation.answer(target: 3))

        observation.update(
            at: start.advanced(by: .milliseconds(2_999)),
            target: 3
        )

        XCTAssertEqual(observation.seconds, 2)
        XCTAssertNil(observation.answer(target: 3))

        observation.update(
            at: start.advanced(by: .seconds(3)),
            target: 3
        )

        XCTAssertTrue(observation.isFinished(target: 3))
        XCTAssertFalse(observation.isRunning)
        XCTAssertEqual(observation.answer(target: 3), ["seconds", "3"])
    }

    func testObservationExcludesBackgroundAndPreservesPartialSeconds() {
        let start = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.start(at: start, target: 3)
        observation.update(
            at: start.advanced(by: .milliseconds(1_500)),
            target: 3,
            pause: true
        )

        XCTAssertEqual(observation.seconds, 1)
        XCTAssertFalse(observation.isRunning)
        XCTAssertNil(observation.answer(target: 3))

        let returnTime = start.advanced(by: .seconds(3_600))

        observation.update(at: returnTime, target: 3)

        XCTAssertEqual(observation.seconds, 1)
        XCTAssertNil(observation.answer(target: 3))

        observation.start(at: returnTime, target: 3)

        XCTAssertEqual(
            observation.delayToNextSecond(at: returnTime),
            .milliseconds(500)
        )

        observation.update(
            at: returnTime.advanced(by: .milliseconds(1_499)),
            target: 3
        )

        XCTAssertEqual(observation.seconds, 2)
        XCTAssertNil(observation.answer(target: 3))

        observation.update(
            at: returnTime.advanced(by: .milliseconds(1_500)),
            target: 3
        )

        XCTAssertEqual(observation.answer(target: 3), ["seconds", "3"])
    }

    func testRepeatedPauseDoesNotAccumulateBackgroundTime() {
        let start = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.start(at: start, target: 5)

        observation.update(
            at: start.advanced(by: .seconds(2)),
            target: 5,
            pause: true
        )

        observation.update(
            at: start.advanced(by: .seconds(1_000)),
            target: 5,
            pause: true
        )

        XCTAssertEqual(observation.seconds, 2)
        XCTAssertNil(observation.answer(target: 5))
    }

    func testObservationReportsActualSecondsAfterDelayedTick() {
        let start = ContinuousClock().now
        var play = StudioKitRhythmPlay()
        let item = board("slowTask", number: 3)

        play.observation.start(at: start, target: 3)
        play.observation.update(
            at: start.advanced(by: .milliseconds(4_900)),
            target: 3
        )

        XCTAssertEqual(play.observation.seconds, 4)
        XCTAssertEqual(play.answer(for: item), ["seconds", "4"])

        play.observation.start(
            at: start.advanced(by: .seconds(10)),
            target: 3
        )

        XCTAssertFalse(play.observation.isRunning)
        XCTAssertEqual(play.answer(for: item), ["seconds", "4"])
    }

    func testObservationResetInvalidatesPreviousCompletion() {
        let start = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.start(at: start, target: 2)
        observation.update(
            at: start.advanced(by: .seconds(2)),
            target: 2
        )

        XCTAssertNotNil(observation.answer(target: 2))

        observation.reset()

        XCTAssertEqual(observation.seconds, 0)
        XCTAssertFalse(observation.isRunning)
        XCTAssertNil(observation.answer(target: 2))

        observation.update(
            at: start.advanced(by: .seconds(30)),
            target: 2
        )

        XCTAssertNil(observation.answer(target: 2))
    }

    func testObservationRejectsInvalidTargetAndDuplicateStart() {
        let start = ContinuousClock().now
        var observation = StudioKitRhythmObservation()

        observation.start(at: start, target: 1)
        XCTAssertFalse(observation.isRunning)

        observation.start(at: start, target: 31)
        XCTAssertFalse(observation.isRunning)

        observation.start(at: start, target: 30)
        observation.start(
            at: start.advanced(by: .seconds(5)),
            target: 30
        )

        XCTAssertEqual(observation.startedAt, start)

        observation.update(
            at: start.advanced(by: .seconds(30)),
            target: 30
        )

        XCTAssertEqual(observation.answer(target: 30), ["seconds", "30"])
        XCTAssertNil(observation.answer(target: 31))
    }

    // MARK: - 游戏日

    func testStrictGregorianGameDayValidation() {
        let valid = [
            "2024-02-29",
            "2000-02-29",
            "2025-02-28",
            "2026-01-01",
            "2026-12-31",
            "2026-04-30",
            "0001-01-01",
            "9999-12-31"
        ]

        for text in valid {
            XCTAssertTrue(
                StudioKitRhythmGame.isValidGameDay(text),
                text
            )
        }

        let invalid = [
            "",
            "0000-01-01",
            "2025-02-29",
            "1900-02-29",
            "2100-02-29",
            "2024-02-30",
            "2026-04-31",
            "2026-00-01",
            "2026-13-01",
            "2026-01-00",
            "2026-01-32",
            "2026-1-01",
            "2026-01-1",
            "2026/01/01",
            "2026-01-01 ",
            " 2026-01-01",
            "2026-01-01T00:00:00",
            "２０２６-０１-０１",
            "202x-01-01"
        ]

        for text in invalid {
            XCTAssertFalse(
                StudioKitRhythmGame.isValidGameDay(text),
                text
            )
        }
    }

    func testDailySignUsesServerDayOnlyAfterManualStamp() {
        let item = board("dailySign", cards: ["2024-02-29"])
        var play = StudioKitRhythmPlay()

        XCTAssertNil(play.answer(for: item))

        play.stamped = true

        XCTAssertEqual(play.answer(for: item), ["day", "2024-02-29"])

        play.stamped = true
        XCTAssertEqual(play.answer(for: item), ["day", "2024-02-29"])

        let newRound = StudioKitRhythmPlay()
        XCTAssertNil(newRound.answer(for: item))
    }

    // MARK: - 北京时间与查档路线

    func testStrictTimeParsing() {
        XCTAssertEqual(StudioKitRhythmWindow.parseMinute("00:00"), 0)
        XCTAssertEqual(StudioKitRhythmWindow.parseMinute("00:01"), 1)
        XCTAssertEqual(StudioKitRhythmWindow.parseMinute("09:05"), 545)
        XCTAssertEqual(StudioKitRhythmWindow.parseMinute("12:30"), 750)
        XCTAssertEqual(StudioKitRhythmWindow.parseMinute("23:59"), 1_439)

        for text in [
            "",
            "9:00",
            "09:0",
            "24:00",
            "23:60",
            "00:99",
            "-1:00",
            "09.00",
            "09:00 ",
            " 09:00",
            "09:00:00",
            "０９:００",
            "aa:bb"
        ] {
            XCTAssertNil(StudioKitRhythmWindow.parseMinute(text), text)
        }

        XCTAssertEqual(StudioKitRhythmWindow.displayMinute(0), "00:00")
        XCTAssertEqual(StudioKitRhythmWindow.displayMinute(545), "09:05")
        XCTAssertEqual(StudioKitRhythmWindow.displayMinute(1_439), "23:59")
        XCTAssertNil(StudioKitRhythmWindow.displayMinute(-1))
        XCTAssertNil(StudioKitRhythmWindow.displayMinute(1_440))
    }

    func testDaytimeWindowIncludesStartAndExcludesEnd() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "09:30", end: "18:00")
        )

        XCTAssertFalse(window.contains(minute: 569))
        XCTAssertTrue(window.contains(minute: 570))
        XCTAssertTrue(window.contains(minute: 571))
        XCTAssertTrue(window.contains(minute: 1_079))
        XCTAssertFalse(window.contains(minute: 1_080))
        XCTAssertFalse(window.contains(minute: 1_081))
        XCTAssertFalse(window.contains(minute: -1))
        XCTAssertFalse(window.contains(minute: 1_440))
    }

    func testOvernightWindowAcrossMidnight() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "22:30", end: "02:15")
        )

        XCTAssertFalse(window.contains(minute: 1_349))
        XCTAssertTrue(window.contains(minute: 1_350))
        XCTAssertTrue(window.contains(minute: 1_439))
        XCTAssertTrue(window.contains(minute: 0))
        XCTAssertTrue(window.contains(minute: 134))
        XCTAssertFalse(window.contains(minute: 135))
        XCTAssertFalse(window.contains(minute: 720))
    }

    func testMidnightEndIsExclusive() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "23:00", end: "00:00")
        )

        XCTAssertTrue(window.contains(minute: 1_380))
        XCTAssertTrue(window.contains(minute: 1_439))
        XCTAssertFalse(window.contains(minute: 0))
        XCTAssertFalse(window.contains(minute: 1))
    }

    func testEqualEndpointsProduceEmptyHalfOpenWindow() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "08:00", end: "08:00")
        )

        for minute in 0..<1_440 {
            XCTAssertFalse(window.contains(minute: minute))
        }

        XCTAssertNil(
            window.nextBoundary(
                after: Date(timeIntervalSince1970: 1_704_067_200)
            )
        )
    }

    func testBeijingTimeIsIndependentOfDeviceTimeZone() throws {
        // 2024-01-01 00:00:00 UTC 对应北京时间 08:00。
        let utcMidnight = Date(timeIntervalSince1970: 1_704_067_200)

        XCTAssertEqual(
            StudioKitRhythmWindow.beijingMinute(at: utcMidnight),
            480
        )

        let beforeBeijingMidnight = utcMidnight.addingTimeInterval(
            15 * 3_600 + 59 * 60 + 59
        )

        XCTAssertEqual(
            StudioKitRhythmWindow.beijingMinute(at: beforeBeijingMidnight),
            1_439
        )

        let beijingMidnight = utcMidnight.addingTimeInterval(16 * 3_600)

        XCTAssertEqual(
            StudioKitRhythmWindow.beijingMinute(at: beijingMidnight),
            0
        )
    }

    func testWindowAnswerRechecksCurrentInstant() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "08:00", end: "08:01")
        )

        let opening = Date(timeIntervalSince1970: 1_704_067_200)

        XCTAssertNil(window.windowAnswer(at: opening.addingTimeInterval(-1)))
        XCTAssertEqual(window.windowAnswer(at: opening), ["window"])
        XCTAssertEqual(
            window.windowAnswer(at: opening.addingTimeInterval(59.99)),
            ["window"]
        )
        XCTAssertNil(window.windowAnswer(at: opening.addingTimeInterval(60)))
    }

    func testNextBoundaryUsesBeijingClock() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "09:00", end: "18:00")
        )

        let eightAM = Date(timeIntervalSince1970: 1_704_067_200)

        let opening = try XCTUnwrap(window.nextBoundary(after: eightAM))
        XCTAssertEqual(
            opening.timeIntervalSince(eightAM),
            3_600,
            accuracy: 0.01
        )

        let closing = try XCTUnwrap(window.nextBoundary(after: opening))
        XCTAssertEqual(
            closing.timeIntervalSince(opening),
            9 * 3_600,
            accuracy: 0.01
        )

        let nextOpening = try XCTUnwrap(
            window.nextBoundary(after: closing)
        )

        XCTAssertEqual(
            nextOpening.timeIntervalSince(closing),
            15 * 3_600,
            accuracy: 0.01
        )
    }

    func testOvernightBoundaryMovesToFollowingDay() throws {
        let window = try XCTUnwrap(
            StudioKitRhythmWindow(start: "22:00", end: "02:00")
        )

        let eightAM = Date(timeIntervalSince1970: 1_704_067_200)
        let elevenPM = eightAM.addingTimeInterval(15 * 3_600)

        let closing = try XCTUnwrap(
            window.nextBoundary(after: elevenPM)
        )

        XCTAssertEqual(
            closing.timeIntervalSince(elevenPM),
            3 * 3_600,
            accuracy: 0.01
        )
        XCTAssertFalse(window.contains(date: closing))
    }

    func testArchiveUsesOriginalIndicesAndIsAlwaysAvailable() {
        let item = board(
            "timeWindow",
            cards: ["22:00", "02:00", "查阅旧地图", "查阅旧报纸"]
        )

        for index in -1...4 {
            XCTAssertEqual(StudioKitSelection.archive(index).fits(item), (2...3).contains(index))
        }
        let malformed = board("timeWindow", cards: ["25:00", "02:00", "甲", "乙"])
        XCTAssertFalse(StudioKitSelection.archive(2).fits(malformed))

        var play = StudioKitRhythmPlay()

        XCTAssertNil(play.answer(for: item))

        play.selection = 0
        XCTAssertNil(play.answer(for: item))

        play.selection = 1
        XCTAssertNil(play.answer(for: item))

        play.selection = 2
        XCTAssertEqual(play.answer(for: item), ["archive", "2"])

        play.selection = 3
        XCTAssertEqual(play.answer(for: item), ["archive", "3"])

        play.selection = 4
        XCTAssertNil(play.answer(for: item))

        play.selection = -1
        XCTAssertNil(play.answer(for: item))
    }

    func testArchiveRemainsAvailableForEmptyWindow() {
        let item = board(
            "timeWindow",
            cards: ["00:00", "00:00", "甲", "乙"]
        )

        var play = StudioKitRhythmPlay()
        play.selection = 3

        XCTAssertEqual(play.answer(for: item), ["archive", "3"])
    }
}
