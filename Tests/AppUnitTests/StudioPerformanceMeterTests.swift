#if DEBUG
import XCTest
@testable import Questify

final class StudioPerformanceMeterTests: XCTestCase {
    private let second: UInt64 = 1_000_000_000
    private let millisecond: UInt64 = 1_000_000

    func testInitiallyInactiveAndEmpty() {
        var stats = StudioPerformanceMeterStats()
        stats.frame(at: second)
        stats.enter("map")
        stats.pause(at: 2 * second)

        XCTAssertTrue(stats.bins.isEmpty)
        XCTAssertEqual(stats.samples, 0)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.maximum, 0)
        XCTAssertEqual(stats.switches, 0)
        XCTAssertEqual(stats.entries.reduce(0, +), 0)
        XCTAssertEqual(stats.activeNanoseconds(at: 3 * second), 0)
        XCTAssertNil(stats.percentileBin(50))
        XCTAssertNil(stats.percentileBin(95))
        XCTAssertNil(stats.percentileBin(99))
    }

    func testFirstCallbackOnlyEstablishesBaseline() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "menu")
        stats.frame(at: 5 * second)

        XCTAssertEqual(stats.samples, 0)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.maximum, 0)

        stats.frame(at: 5 * second + 16 * millisecond)

        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.maximum, 16 * millisecond)
        XCTAssertEqual(stats.percentileBin(50), 160)
        XCTAssertEqual(stats.percentileBin(95), 160)
        XCTAssertEqual(stats.percentileBin(99), 160)
    }

    func testPauseAndResumeExcludeInactiveTimeAndInterruptedInterval() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: second, scene: "menu")
        stats.frame(at: second)
        stats.frame(at: second + 16 * millisecond)
        stats.pause(at: 3 * second)

        stats.frame(at: 40 * second)
        stats.enter("video")
        stats.pause(at: 50 * second)

        XCTAssertEqual(stats.activeNanoseconds(at: 80 * second), 2 * second)
        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.entries.reduce(0, +), 1)

        stats.resume(at: 100 * second, scene: "menu")
        stats.frame(at: 101 * second)

        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.switches, 0)
        XCTAssertEqual(stats.entries[0], 1)

        stats.frame(at: 101 * second + 20 * millisecond)
        stats.pause(at: 103 * second)

        XCTAssertEqual(stats.activeNanoseconds(at: 200 * second), 5 * second)
        XCTAssertEqual(stats.samples, 2)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.maximum, 20 * millisecond)
        XCTAssertEqual(stats.percentileBin(50), 160)
        XCTAssertEqual(stats.percentileBin(99), 200)
    }

    func testRepeatedResumeDoesNotResetActiveClockOrBaseline() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: second, scene: "puzzle")
        stats.frame(at: second)
        stats.resume(at: second + 5 * millisecond, scene: "map")
        stats.frame(at: second + 17 * millisecond)

        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.maximum, 17 * millisecond)
        XCTAssertEqual(stats.activeNanoseconds(at: 3 * second), 2 * second)
        XCTAssertEqual(stats.entries[1], 1)
        XCTAssertEqual(stats.entries[2], 0)
        XCTAssertEqual(stats.switches, 0)
    }

    func testResumeCountsChangedSceneExactlyOnce() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "menu")
        stats.pause(at: second)
        stats.enter("ar")
        stats.enter("web")
        stats.resume(at: 10 * second, scene: "map")
        stats.enter("map")
        stats.pause(at: 11 * second)
        stats.resume(at: 20 * second, scene: "map")

        XCTAssertEqual(stats.entries, [1, 0, 1, 0, 0, 0, 0, 0])
        XCTAssertEqual(stats.switches, 1)
        XCTAssertEqual(stats.activeNanoseconds(at: 21 * second), 3 * second)
    }

    func testWhitelistAndDuplicateScenes() {
        XCTAssertEqual(
            StudioPerformanceMeterStats.labels,
            ["menu", "puzzle", "map", "video", "ar", "audio", "web", "director"]
        )

        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "unknown")
        XCTAssertEqual(stats.entries.reduce(0, +), 0)

        for label in StudioPerformanceMeterStats.labels {
            stats.enter(label)
            stats.enter(label)
            stats.enter("unapproved-scene")
            stats.enter(label)
        }

        XCTAssertEqual(stats.entries, Array(repeating: 1, count: 8))
        XCTAssertEqual(stats.switches, 7)

        stats.enter("")
        stats.enter("MENU")
        stats.enter(" map")
        stats.enter("video ")
        stats.enter("director")
        stats.enter("menu")

        XCTAssertEqual(stats.entries, [2, 1, 1, 1, 1, 1, 1, 1])
        XCTAssertEqual(stats.switches, 8)

        let report = stats.report(at: second)
        XCTAssertFalse(report.contains("unknown"))
        XCTAssertFalse(report.contains("unapproved-scene"))
        XCTAssertFalse(report.contains("MENU"))
    }

    func testNearestRankPercentilesWithUnsortedSamples() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "puzzle")
        var now: UInt64 = 0
        stats.frame(at: now)

        for milliseconds in (1...100).reversed() {
            now += UInt64(milliseconds) * millisecond
            stats.frame(at: now)
        }

        XCTAssertEqual(stats.samples, 100)
        XCTAssertEqual(stats.bins.reduce(0, +), 100)
        XCTAssertEqual(stats.percentileBin(1), 10)
        XCTAssertEqual(stats.percentileBin(50), 500)
        XCTAssertEqual(stats.percentileBin(95), 950)
        XCTAssertEqual(stats.percentileBin(99), 990)
        XCTAssertEqual(stats.percentileBin(100), 1000)
        XCTAssertEqual(stats.maximum, 100 * millisecond)
        XCTAssertEqual(stats.slowFrames, 50)
        XCTAssertNil(stats.percentileBin(0))
        XCTAssertNil(stats.percentileBin(-1))
        XCTAssertNil(stats.percentileBin(101))
    }

    func testNearestRankRoundsUpForSmallSampleCounts() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "ar")
        stats.frame(at: 0)
        stats.frame(at: 10 * millisecond)
        stats.frame(at: 40 * millisecond)
        stats.frame(at: 60 * millisecond)

        XCTAssertEqual(stats.samples, 3)
        XCTAssertEqual(stats.percentileBin(50), 200)
        XCTAssertEqual(stats.percentileBin(95), 300)
        XCTAssertEqual(stats.percentileBin(99), 300)
    }

    func testStrictSlowFrameThresholdUsesUnroundedIntervals() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "video")
        var now: UInt64 = 0
        stats.frame(at: now)

        for interval: UInt64 in [49_999_999, 50_000_000, 50_000_001] {
            now += interval
            stats.frame(at: now)
        }

        XCTAssertEqual(stats.samples, 3)
        XCTAssertEqual(stats.slowFrames, 1)
        XCTAssertEqual(stats.maximum, 50_000_001)
        XCTAssertEqual(stats.bins[499], 1)
        XCTAssertEqual(stats.bins[500], 2)
    }

    func testDuplicateAndOutOfOrderTimestampsAreIgnored() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: second, scene: "audio")
        stats.frame(at: second - 1)
        stats.frame(at: second)
        stats.frame(at: second)
        stats.frame(at: second + 10 * millisecond)
        stats.frame(at: second + 5 * millisecond)
        stats.frame(at: second + 10 * millisecond)
        stats.frame(at: second + 30 * millisecond)

        XCTAssertEqual(stats.samples, 2)
        XCTAssertEqual(stats.maximum, 20 * millisecond)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.percentileBin(50), 100)
        XCTAssertEqual(stats.percentileBin(99), 200)
    }

    func testExtremeIntervalsPreserveExactMaximumAndBoundHistogram() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "web")
        stats.frame(at: 0)
        stats.frame(at: 1)
        stats.frame(at: 1_000_000_000)
        stats.frame(at: 2_000_000_000)
        stats.frame(at: UInt64.max)

        let overflow = StudioPerformanceMeterStats.overflowBin
        XCTAssertEqual(stats.samples, 4)
        XCTAssertEqual(stats.bins.count, overflow + 1)
        XCTAssertEqual(stats.bins[0], 1)
        XCTAssertEqual(stats.bins[overflow - 1], 1)
        XCTAssertEqual(stats.bins[overflow], 2)
        XCTAssertEqual(stats.percentileBin(95), overflow)
        XCTAssertEqual(stats.percentileBin(99), overflow)
        XCTAssertEqual(stats.maximum, UInt64.max - 2_000_000_000)
        XCTAssertEqual(stats.slowFrames, 3)
        XCTAssertTrue(stats.report(at: UInt64.max).contains("≥1000"))
    }

    func testMaximumRepresentableIntervalDoesNotOverflow() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "director")
        stats.frame(at: 0)
        stats.frame(at: UInt64.max)
        stats.pause(at: UInt64.max)

        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.maximum, UInt64.max)
        XCTAssertEqual(stats.slowFrames, 1)
        XCTAssertEqual(stats.activeNanoseconds(at: UInt64.max), UInt64.max)
        XCTAssertEqual(stats.percentileBin(50), StudioPerformanceMeterStats.overflowBin)
    }

    func testMoreThanFortyFiveMinutesAt120HzUsesFixedStorage() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "map")
        let initialCapacity = stats.bins.count
        let sampleCount = 50 * 60 * 120

        for index in 0...sampleCount {
            let now = UInt64(index) * second / 120
            stats.frame(at: now)
        }

        let end = UInt64(50 * 60) * second
        stats.pause(at: end)

        XCTAssertEqual(initialCapacity, 10_001)
        XCTAssertEqual(stats.bins.count, initialCapacity)
        XCTAssertEqual(stats.bins.reduce(0, +), sampleCount)
        XCTAssertEqual(stats.samples, 360_000)
        XCTAssertEqual(stats.activeNanoseconds(at: end + second), end)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.maximum, 8_333_334)
        XCTAssertEqual(stats.percentileBin(50), 83)
        XCTAssertEqual(stats.percentileBin(95), 83)
        XCTAssertEqual(stats.percentileBin(99), 83)
        XCTAssertEqual(stats.entries, [0, 0, 1, 0, 0, 0, 0, 0])
        XCTAssertEqual(stats.switches, 0)
    }

    func testFreshMeasurementDoesNotRetainPreviousResults() {
        var stats = StudioPerformanceMeterStats()
        stats.resume(at: 0, scene: "menu")
        stats.frame(at: 0)
        stats.enter("director")
        stats.frame(at: second)
        stats.pause(at: 2 * second)

        stats = StudioPerformanceMeterStats()
        stats.resume(at: 10 * second, scene: "audio")
        stats.frame(at: 10 * second)
        stats.frame(at: 10 * second + 15 * millisecond)

        XCTAssertEqual(stats.samples, 1)
        XCTAssertEqual(stats.maximum, 15 * millisecond)
        XCTAssertEqual(stats.slowFrames, 0)
        XCTAssertEqual(stats.switches, 0)
        XCTAssertEqual(stats.entries, [0, 0, 0, 0, 0, 1, 0, 0])
        XCTAssertEqual(stats.percentileBin(99), 150)
        XCTAssertEqual(stats.activeNanoseconds(at: 11 * second), second)
    }
}
#endif
