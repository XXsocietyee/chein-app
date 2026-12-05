import XCTest
@testable import Questify

/// cloud-1205 reward-moments: the app-level celebration queue. Pure engine checks (no screen, no timers):
/// one at a time, deduped by id for the session, one haptic per moment, real art only.
final class CYCelebrationQueueTests: XCTestCase {
    private func badge(_ id: String) -> CYCelebrationPayload { .badge(CYBadgePayload(id: id, name: "Night Walker")) }
    private func stamp(_ id: String) -> CYCelebrationPayload { .stamp(CYStampPayload(id: id, place: "Lantern Gate")) }
    private func roam(_ id: String) -> CYCelebrationPayload { .roamSummary(CYRoamSummaryPayload(id: id, kilometers: 2.4, tiles: 31, stamps: 2)) }

    func testSameIDIsShownOnceEvenAfterItWasDismissed() {
        var state = CYCelebrationState()
        XCTAssertFalse(state.reduce(.enqueue(badge("b1")), now: 0).isEmpty)
        // A second caller (the Growth Center after a play receipt) delivers the same badge: nothing happens.
        XCTAssertTrue(state.reduce(.enqueue(badge("b1")), now: 1).isEmpty)
        state.reduce(.dismiss, now: 2)
        XCTAssertNil(state.current)
        // A later read never replays it.
        XCTAssertTrue(state.reduce(.enqueue(badge("b1")), now: 10).isEmpty)
        XCTAssertNil(state.current)
        XCTAssertTrue(state.pending.isEmpty)
    }

    func testOneAtATimeInPriorityOrder() {
        var state = CYCelebrationState()
        state.reduce(.enqueue(roam("r1")), now: 0)
        state.reduce(.enqueue(badge("b1")), now: 0.1)
        state.reduce(.enqueue(stamp("s1")), now: 0.2)
        // The first arrival is already on screen; the rest wait, stamp before badge.
        XCTAssertEqual(state.current?.kind, .roamSummary)
        XCTAssertEqual(state.pending.map(\.kind), [.stamp, .badge])
        state.reduce(.dismiss, now: 1)
        XCTAssertNil(state.current, "the next one waits for the gap")
        state.reduce(.tick, now: 1 + CYCelebrationState.gapBetween)
        XCTAssertEqual(state.current?.kind, .stamp)
        state.reduce(.dismiss, now: 3)
        state.reduce(.tick, now: 3 + CYCelebrationState.gapBetween)
        XCTAssertEqual(state.current?.kind, .badge)
        XCTAssertTrue(state.pending.isEmpty)
    }

    func testEveryMomentFiresExactlyOneHaptic() {
        for kind in [CYCelebrationKind.stamp, .badge, .roamSummary] {
            for reduceMotion in [false, true] {
                let timeline = CYCelebrationTimeline.make(for: kind, reduceMotion: reduceMotion)
                XCTAssertEqual(timeline.cues.count, 1, "\(kind) reduceMotion=\(reduceMotion)")
            }
        }
        XCTAssertEqual(CYCelebrationTimeline.make(for: .badge, reduceMotion: false).cues.first?.haptic, CYHapticMoment.medalDrop.haptic)
        XCTAssertEqual(CYCelebrationTimeline.make(for: .stamp, reduceMotion: false).cues.first?.haptic, .success)
        XCTAssertEqual(CYCelebrationTimeline.make(for: .roamSummary, reduceMotion: false).cues.first?.haptic, .success)
    }

    func testOnlyTheStampLeavesByItself() {
        XCTAssertEqual(CYCelebrationTimeline.make(for: .stamp, reduceMotion: false).autoDismissAfter, CYCelebrationTimeline.stampStay)
        XCTAssertEqual(CYCelebrationTimeline.make(for: .stamp, reduceMotion: true).autoDismissAfter, CYCelebrationTimeline.stampStay)
        XCTAssertNil(CYCelebrationTimeline.make(for: .badge, reduceMotion: false).autoDismissAfter)
        XCTAssertNil(CYCelebrationTimeline.make(for: .roamSummary, reduceMotion: false).autoDismissAfter)

        var state = CYCelebrationState()
        state.reduce(.enqueue(stamp("s1")), now: 0)
        state.reduce(.tick, now: CYCelebrationTimeline.stampStay - 0.1)
        XCTAssertNotNil(state.current)
        state.reduce(.tick, now: CYCelebrationTimeline.stampStay)
        XCTAssertNil(state.current)
    }

    func testAPersonCanDismissAtOnce() {
        var state = CYCelebrationState()
        state.reduce(.enqueue(badge("b1")), now: 0)
        let effects = state.reduce(.dismiss, now: 0.01)
        XCTAssertNil(state.current)
        XCTAssertTrue(effects.contains { if case .dismiss = $0 { return true } else { return false } })
    }

    func testSeenSetStaysBounded() {
        var state = CYCelebrationState()
        for index in 0...CYCelebrationState.seenLimit { state.reduce(.enqueue(stamp("s\(index)")), now: 0) }
        let waiting = state.pending.count
        // The oldest key has aged out of the bounded set; a recent one is still deduped.
        state.reduce(.enqueue(stamp("s\(CYCelebrationState.seenLimit)")), now: 0)
        XCTAssertEqual(state.pending.count, waiting)
        state.reduce(.enqueue(stamp("s0")), now: 0)
        XCTAssertEqual(state.pending.count, waiting + 1)
    }

    func testArtIsHTTPSOnly() {
        XCTAssertEqual(CYCelebrationArt.url(" https://cdn.example.com/badge/night.png ")?.host, "cdn.example.com")
        XCTAssertNil(CYCelebrationArt.url(nil))
        XCTAssertNil(CYCelebrationArt.url(""))
        XCTAssertNil(CYCelebrationArt.url("http://cdn.example.com/badge.png"))
        XCTAssertNil(CYCelebrationArt.url("/images/badge.png"))
        XCTAssertNil(CYCelebrationArt.url("file:///tmp/badge.png"))
    }

    func testInitialComesFromTheNameOrIsAbsent() {
        XCTAssertEqual(CYCelebrationArt.initial("  lantern gate"), "L")
        XCTAssertEqual(CYCelebrationArt.initial("灯笼门"), "灯")
        XCTAssertNil(CYCelebrationArt.initial("   "))
        XCTAssertNil(CYCelebrationArt.initial(nil))
    }

    func testAStampOutsideTheAlbumIsADifferentPayloadButTheSameKey() {
        // `inAlbum` changes what the moment shows, never whether it is a duplicate.
        var state = CYCelebrationState()
        state.reduce(.enqueue(.stamp(CYStampPayload(id: "play-7-3", place: "Old Quay", inAlbum: false))), now: 0)
        XCTAssertTrue(state.reduce(.enqueue(.stamp(CYStampPayload(id: "play-7-3", place: "Old Quay"))), now: 1).isEmpty)
    }
}
