import XCTest
import SwiftUI
@testable import Questify

/// G11-motion: the one motion token set (DESIGN-MOTION-SPEC §6.2), its Reduce Motion fallbacks, the theme
/// signatures (§6.4) and the haptics map (§6.5).
@MainActor final class G11MotionTokenTests: XCTestCase {
    func testTheSevenTokensMatchTheSpec() {
        XCTAssertEqual(CYMotion.press, Animation.spring(duration: 0.2, bounce: 0))
        XCTAssertEqual(CYMotion.snappy, Animation.snappy(duration: 0.26, extraBounce: 0.04))
        XCTAssertEqual(CYMotion.smooth, Animation.smooth(duration: 0.35))
        XCTAssertEqual(CYMotion.morph, Animation.spring(duration: 0.42, bounce: 0.12))
        XCTAssertEqual(CYMotion.enter, Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.3))
        XCTAssertEqual(CYMotion.exit, Animation.timingCurve(0.7, 0, 0.84, 0, duration: 0.18))
        XCTAssertEqual(CYMotion.celebrate, Animation.spring(duration: 0.5, bounce: 0.35))
        XCTAssertEqual(CYMotion.Token.allCases.count, 7)
    }

    func testEveryTokenCarriesItsOwnReduceMotionFallback() {
        for token in CYMotion.Token.allCases {
            XCTAssertEqual(token.resolved(reduceMotion: false), token.animation)
            XCTAssertEqual(token.resolved(reduceMotion: true), token.reduced)
            XCTAssertNotEqual(token.reduced, token.animation, "\(token.rawValue) must change under Reduce Motion")
            XCTAssertEqual(CYMotion.token(token, reduceMotion: true), token.reduced)
        }
        XCTAssertEqual(CYMotion.Token.smooth.reduced, CYMotion.fade)
    }

    func testExitIsShorterThanEnterAndScalarsMatchTheSpec() {
        XCTAssertLessThan(CYMotion.Duration.exit, CYMotion.Duration.enter)
        XCTAssertEqual(CYMotion.Stagger.item, 0.035)
        XCTAssertEqual(CYMotion.Stagger.char, 0.016)
        XCTAssertEqual(CYMotion.Stagger.itemDelay(100), 0.4, "a long list never waits past 0.4 s")
        XCTAssertEqual(CYMotion.Scale.press, 0.97)
        XCTAssertEqual(CYMotion.Scale.modal, 0.96)
        XCTAssertEqual(CYMotion.Blur.subtle, 2); XCTAssertEqual(CYMotion.Blur.soft, 4); XCTAssertEqual(CYMotion.Blur.text, 8)
        XCTAssertEqual(CYMotion.Distance.micro, 4); XCTAssertEqual(CYMotion.Distance.base, 8); XCTAssertEqual(CYMotion.Distance.medium, 12)
    }

    func testSecondaryTokenSetsPointAtTheOneSet() {
        XCTAssertEqual(MotionR2.spring, CYMotion.morph)
        XCTAssertEqual(MotionR2.press, CYMotion.celebrate)
        XCTAssertEqual(QuestifyMotion.press, CYMotion.press)
        XCTAssertEqual(EditorKitMotion.reveal(reduceMotion: false), CYMotion.enter)
        XCTAssertEqual(EditorKitMotion.reveal(reduceMotion: true), CYMotion.fade)
    }

    func testThemeSignaturesFollowTheLook() {
        XCTAssertEqual(CYThemeMotion.transition(for: .stardust), .iris)
        XCTAssertEqual(CYThemeMotion.transition(for: .paper), .page)
        XCTAssertEqual(CYThemeMotion.transition(for: .survival), .gust)
        XCTAssertEqual(CYThemeMotion.transition(for: .cyber), .surge)
        XCTAssertEqual(CYThemeMotion.effect(for: .cyber, role: .title), .neon)
        XCTAssertEqual(CYThemeMotion.effect(for: .paper, role: .option), .drop)
        for style in CYThemeLook.Style.allCases {
            let first = CYThemeMotion.effect(for: style, role: .body, paragraph: 0)
            let second = CYThemeMotion.effect(for: style, role: .body, paragraph: 1)
            XCTAssertNotEqual(first, second, "neighbouring paragraphs use different effects")
        }
        XCTAssertEqual(CYThemeLook(style: .paper).transition, "PAGE")
    }

    func testDecodeAndTypeSettleOnTheRealText() {
        let line = "夜城 2077"
        XCTAssertEqual(CYThemeMotion.decoded(line, progress: 1, frame: 3), line)
        XCTAssertEqual(CYThemeMotion.decoded(line, progress: 0, frame: 3).count, line.count)
        XCTAssertEqual(CYThemeMotion.typed(line, progress: 1), line)
        XCTAssertEqual(CYThemeMotion.typed(line, progress: 0), "")
    }

    func testHapticMomentsMapToTheSpec() {
        XCTAssertEqual(CYHapticMoment.select.haptic, .selection)
        XCTAssertEqual(CYHapticMoment.primaryPress.haptic, .impactLight)
        XCTAssertEqual(CYHapticMoment.success.haptic, .success)
        XCTAssertEqual(CYHapticMoment.error.haptic, .error)
        XCTAssertEqual(CYHapticMoment.warning.haptic, .warning)
        XCTAssertEqual(CYHapticMoment.medalDrop.haptic, .impactHeavy)
        XCTAssertTrue(CYHapticMoment.snap.usesSystemFeedback)
        XCTAssertTrue(CYHapticMoment.step.usesSystemFeedback)
        XCTAssertEqual(CYHapticMoment.allCases.count, 8)
    }

    func testSubmitPhaseTransitions() {
        XCTAssertTrue(CYSubmitPhase.becameDone(.working, .done))
        XCTAssertFalse(CYSubmitPhase.becameDone(.done, .done))
        XCTAssertTrue(CYSubmitPhase.becameFailed(.working, .failed))
    }

    // cloud-1205 page-motion: page arrival.
    func testPageArrivalPlaysOncePerPagePerLedger() {
        let ledger = CYPageArrivalLedger()
        XCTAssertFalse(ledger.hasArrived("home"))
        ledger.markArrived("home")
        ledger.markArrived("home")
        XCTAssertTrue(ledger.hasArrived("home"), "a repeat visit in the same session does not replay")
        XCTAssertFalse(ledger.hasArrived("activity.list"), "pages are tracked one by one")
        XCTAssertFalse(CYPageArrivalLedger().hasArrived("home"), "a fresh ledger (a new session) starts empty")
    }

    func testPageArrivalDelaysStayInsideTheStaggerCapAndVanishUnderReduceMotion() {
        XCTAssertEqual(CYPageArrival.rowDelay(index: 0, reduceMotion: false), 0)
        XCTAssertEqual(CYPageArrival.rowDelay(index: 2, reduceMotion: false), 2 * CYMotion.Stagger.item, accuracy: 0.0001)
        XCTAssertEqual(CYPageArrival.rowDelay(index: 500, reduceMotion: false), CYMotion.Stagger.itemCap)
        XCTAssertEqual(CYPageArrival.rowDelay(index: 5, reduceMotion: true), 0)

        XCTAssertEqual(CYPageArrival.maxGroups, 3)
        XCTAssertEqual(CYPageArrival.groupDelay(order: 0, after: 0.12, reduceMotion: false), 0.12, accuracy: 0.0001)
        XCTAssertEqual(CYPageArrival.groupDelay(order: 2, after: 0.12, reduceMotion: false), 0.21, accuracy: 0.0001)
        XCTAssertEqual(CYPageArrival.groupDelay(order: 9, after: 0.12, reduceMotion: false),
                       CYPageArrival.groupDelay(order: 2, after: 0.12, reduceMotion: false), "later groups share the last slot")
        XCTAssertEqual(CYPageArrival.groupDelay(order: -1, after: -1, reduceMotion: false), 0)
        XCTAssertEqual(CYPageArrival.groupDelay(order: 2, after: 0.12, reduceMotion: true), 0)
        // The last group starts and finishes (`enter`) about 0.4 s to 0.5 s after the page shows.
        XCTAssertLessThanOrEqual(CYPageArrival.groupDelay(order: 2, after: CYMotion.Delay.beat, reduceMotion: false) + CYMotion.Duration.enter, 0.52)
    }

    /// cloud-1205 mp-effects: the hold-to-end clock (MP `END_HOLD_MS` 3000 after a 180 ms tap window).
    func testHoldToEndOnlyCompletesAfterTheWholeHold() {
        XCTAssertEqual(CYHoldToEndTiming.arm, 0.18)
        XCTAssertEqual(CYHoldToEndTiming.hold, 3.0)
        XCTAssertEqual(CYHoldToEndTiming.outcome(heldFor: 0.05), .tap, "a brush of the thumb is a tap")
        XCTAssertEqual(CYHoldToEndTiming.outcome(heldFor: 0.179), .tap)
        XCTAssertEqual(CYHoldToEndTiming.outcome(heldFor: 0.18), .cancelled)
        XCTAssertEqual(CYHoldToEndTiming.outcome(heldFor: 3.0), .cancelled, "3 s from touch-down is not yet 3 s of fill")
        XCTAssertEqual(CYHoldToEndTiming.outcome(heldFor: 3.18), .completed)
        XCTAssertEqual(CYHoldToEndTiming.progress(heldFor: 0.1), 0)
        XCTAssertEqual(CYHoldToEndTiming.progress(heldFor: 1.68), 0.5, accuracy: 0.0001)
        XCTAssertEqual(CYHoldToEndTiming.progress(heldFor: 10), 1)
    }

    /// cloud-1205 mp-effects: the story fan poses are the mini-program's `poseOf` (story-fan/index.js), in px.
    func testStoryFanPosesMatchTheMiniProgram() {
        XCTAssertEqual(TopicStoryFanPose.initialCenter(count: 5), 2)
        XCTAssertEqual(TopicStoryFanPose.initialCenter(count: 4), 1)
        XCTAssertEqual(TopicStoryFanPose.initialCenter(count: 0), 0)

        let middle = TopicStoryFanPose.pose(index: 2, spread: 1, focus: nil, center: 2)
        XCTAssertEqual(middle, TopicStoryFanPose(x: 0, y: 0, degrees: 0, scale: 1, z: 20, opacity: 1))
        let right = TopicStoryFanPose.pose(index: 3, spread: 1, focus: nil, center: 2)
        XCTAssertEqual(right, TopicStoryFanPose(x: 46, y: 10, degrees: 14, scale: 1, z: 19, opacity: 1))
        XCTAssertEqual(TopicStoryFanPose.pose(index: 5, spread: 1, focus: nil, center: 2).opacity, 0.25, "far cards dim")

        let focused = TopicStoryFanPose.pose(index: 3, spread: 0.4, focus: 3, center: 3)
        XCTAssertEqual(focused, TopicStoryFanPose(x: 0, y: -22, degrees: 0, scale: 1.55, z: 40, opacity: 1))
        let aside = TopicStoryFanPose.pose(index: 2, spread: 1, focus: 3, center: 3)
        XCTAssertEqual(aside, TopicStoryFanPose(x: -70, y: 30, degrees: -16, scale: 1, z: 19, opacity: 1))

        let folded = TopicStoryFanPose.pose(index: 3, spread: 0, focus: nil, center: 2)
        XCTAssertEqual(folded.x, 0); XCTAssertEqual(folded.y, 60); XCTAssertEqual(folded.scale, 0.55, accuracy: 0.0001)
        XCTAssertEqual(folded.opacity, 0, accuracy: 0.0001)

        XCTAssertEqual(TopicStoryFanPose.collapse(top: 120, barBottom: 100, height: 300), 0)
        XCTAssertEqual(TopicStoryFanPose.collapse(top: -50, barBottom: 100, height: 300), 0.5)
        XCTAssertEqual(TopicStoryFanPose.collapse(top: -500, barBottom: 100, height: 300), 1)
    }

    /// cloud-1205 mp-effects: route progress only ever shows the real share, and dots light as the fill passes them.
    func testRouteProgressLightsDotsAsTheFillReachesThem() {
        XCTAssertEqual(CYRouteProgress.target(done: 0, total: 0), 0, "an unknown total is empty, not a made-up value")
        XCTAssertEqual(CYRouteProgress.target(done: 2, total: 4), 0.5)
        XCTAssertEqual(CYRouteProgress.target(done: 9, total: 4), 1)
        XCTAssertEqual(CYRouteProgress.litCount(fill: 0, total: 4), 0)
        XCTAssertEqual(CYRouteProgress.litCount(fill: 0.24, total: 4), 0)
        XCTAssertEqual(CYRouteProgress.litCount(fill: 0.25, total: 4), 1)
        XCTAssertEqual(CYRouteProgress.litCount(fill: 0.5, total: 4), 2)
        XCTAssertEqual(CYRouteProgress.litCount(fill: 1, total: 4), 3, "the last stop has no dot")
        XCTAssertEqual(CYRouteProgress.litCount(fill: 1, total: 1), 0)
    }


    /// cloud-1205 sheet-height: a pop-up fits its content.
    func testFittedSheetHeightIsTheContentHeightUpToTheCap() {
        XCTAssertNil(CYSheetFit.target(measured: 0, cap: 700), "nothing measured yet")
        XCTAssertEqual(CYSheetFit.target(measured: 311.2, cap: 700), 312, "whole points, rounded up")
        XCTAssertEqual(CYSheetFit.target(measured: 900, cap: 700), 700, "taller content scrolls under the cap")
        XCTAssertLessThan(CYSheetFit.capFraction, 1, "below full height, so the page behind does not scale back")
    }

    func testFittedSheetGlidesBetweenTwoDetentsExceptOnFirstMeasureAndReduceMotion() {
        XCTAssertEqual(CYSheetFit.detentHeights(current: nil, target: 320, reduceMotion: false), [320])
        XCTAssertEqual(CYSheetFit.detentHeights(current: 320, target: 480, reduceMotion: false), [320, 480])
        XCTAssertEqual(CYSheetFit.detentHeights(current: 480, target: 320, reduceMotion: false), [480, 320])
        XCTAssertEqual(CYSheetFit.detentHeights(current: 320, target: 480, reduceMotion: true), [480], "at once")
        XCTAssertTrue(CYSheetFit.changes(current: nil, target: 320))
        XCTAssertTrue(CYSheetFit.changes(current: 320, target: 480))
        XCTAssertFalse(CYSheetFit.changes(current: 320, target: 320.2), "layout noise is not a content change")
    }

    func testPopupContentTravelsInTheDirectionOfTheTabOrder() {
        XCTAssertTrue(CYPopupSwapMotion.isForward(from: 0, to: 2))
        XCTAssertFalse(CYPopupSwapMotion.isForward(from: 2, to: 1))
        // Later tab: the old content leaves to the left, the new one arrives from the right.
        XCTAssertLessThan(CYPopupSwapMotion.leavingOffset(forward: true), 0)
        XCTAssertGreaterThan(CYPopupSwapMotion.arrivingOffset(forward: true), 0)
        // Going back is the mirror image.
        XCTAssertGreaterThan(CYPopupSwapMotion.leavingOffset(forward: false), 0)
        XCTAssertLessThan(CYPopupSwapMotion.arrivingOffset(forward: false), 0)
    }

    /// cloud-1205 sheet-card: the floating card's height follows the paging progress.
    func testCardPagerHeightIsInterpolatedByThePagingProgress() {
        let heights: [CGFloat] = [400, 200, 300]
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: 0), 400)
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: 0.5), 300, "halfway between the two pages")
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: 1.25), 225, accuracy: 0.001)
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: 2), 300)
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: -0.3), 400, "past the first page")
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: heights, position: 2.4), 300, "past the last page")
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: [0, 250], position: 0.5), 250, "unmeasured page")
        XCTAssertEqual(CYCardSheetMetrics.pagerHeight(heights: [], position: 0), 0)
    }

    func testCardPagerTurnsOnePageAtATimeFromTheProjectedPosition() {
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 0, projected: 0.4, count: 3), 0, "short swipe springs back")
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 0, projected: 0.6, count: 3), 1)
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 0, projected: 2.8, count: 3), 1, "one page per swipe")
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 1, projected: 0.3, count: 3), 0)
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 0, projected: -1, count: 3), 0, "never before the first")
        XCTAssertEqual(CYCardSheetMetrics.targetPage(start: 2, projected: 3, count: 3), 2, "never past the last")
        XCTAssertEqual(CYCardSheetMetrics.resisted(-1, count: 3), -CYCardSheetMetrics.edgeResistance)
        XCTAssertEqual(CYCardSheetMetrics.resisted(1.5, count: 3), 1.5)
    }

    func testFloatingCardGrowsIntoAPage() {
        XCTAssertEqual(CYCardSheetMetrics.cardHeight(natural: 300, full: 800, grow: 0), 300)
        XCTAssertEqual(CYCardSheetMetrics.cardHeight(natural: 300, full: 800, grow: 0.5), 550)
        XCTAssertEqual(CYCardSheetMetrics.cardHeight(natural: 300, full: 800, grow: 1), 800)
        XCTAssertEqual(CYCardSheetMetrics.cardHeight(natural: 1000, full: 800, grow: 0), 800 * CYSheetFit.capFraction, "capped")
        let resting = CYCardSheetMetrics.radii(grow: 0, roundedScreen: true)
        XCTAssertEqual(resting.top, 24)
        XCTAssertEqual(resting.bottom, 44)
        XCTAssertEqual(CYCardSheetMetrics.radii(grow: 1, roundedScreen: false).bottom, 0, "square screen, square page")
        XCTAssertEqual(CYCardSheetMetrics.inset, 12)
        XCTAssertEqual(CYCardSheetMetrics.relativeVelocity(velocity: 3, remaining: 0), 0)
        XCTAssertEqual(CYCardSheetMetrics.relativeVelocity(velocity: 3, remaining: 0.5), 6)
    }

    // MARK: cloud-1209 springs items 5 to 9

    func testPopupsLeaveOnAPlainShortFadeAndNumbersPopOnce() {
        // Exits never overshoot: a 150 ms ease-out, shorter than any entrance.
        XCTAssertEqual(CYMotion.Duration.popupExit, 0.15)
        XCTAssertLessThan(CYMotion.Duration.popupExit, CYMotion.Duration.enter)
        // Count badges and balances pop to 1.15 and settle on the bouncy spring (one visible bounce, underdamped).
        XCTAssertEqual(CYMotion.numberPopScale, 1.15)
        XCTAssertLessThan(CYMotion.Strength.bouncy.dampingRatio, 1)
        // Dialogs and toasts enter on the soft spring: the smallest overshoot of the three.
        XCTAssertGreaterThan(CYMotion.Strength.soft.dampingRatio, CYMotion.Strength.standard.dampingRatio)
    }

    // MARK: cloud-1205 wallet-springs

    func testSpringStrengthsMatchTheSharedPhysics() {
        XCTAssertEqual(CYMotion.Strength.soft.stiffness, 260); XCTAssertEqual(CYMotion.Strength.soft.damping, 26)
        XCTAssertEqual(CYMotion.Strength.standard.stiffness, 400); XCTAssertEqual(CYMotion.Strength.standard.damping, 30)
        XCTAssertEqual(CYMotion.Strength.bouncy.stiffness, 300); XCTAssertEqual(CYMotion.Strength.bouncy.damping, 20)
        // Bigger surface, smaller overshoot: soft < standard < bouncy.
        func overshoot(_ s: CYMotion.Strength) -> Double {
            let run = CYSpringRun(from: 0, velocity: 0, to: 1, start: Date(timeIntervalSince1970: 0), strength: s)
            return stride(from: 0.0, through: 2.0, by: 0.001).map { run.value(elapsed: $0) }.max()! - 1
        }
        XCTAssertLessThan(overshoot(.soft), overshoot(.standard))
        XCTAssertLessThan(overshoot(.standard), overshoot(.bouncy))
        XCTAssertLessThan(overshoot(.soft), 0.03)
        XCTAssertGreaterThan(overshoot(.bouncy), 0.08)
    }

    func testSpringRunStartsWhereItIsAndSettles() {
        let start = Date(timeIntervalSince1970: 100)
        let run = CYSpringRun(from: 2, velocity: -3, to: 3, start: start, strength: .soft)
        XCTAssertEqual(run.value(elapsed: 0), 2, accuracy: 1e-9)
        XCTAssertEqual(run.velocity(elapsed: 0), -3, accuracy: 1e-9)
        let settle = run.settleTime(epsilon: 0.0005)
        XCTAssertGreaterThan(settle, 0)
        XCTAssertEqual(run.value(elapsed: settle + 0.5), 3, accuracy: 0.001)
        // Retargeting keeps position and velocity: no jump when a new touch or target arrives.
        let now = start.addingTimeInterval(0.1)
        let next = run.retargeted(to: 4, strength: .standard, at: now)
        XCTAssertEqual(next.value(at: now), run.value(at: now), accuracy: 1e-9)
        XCTAssertEqual(next.velocity(at: now), run.velocity(at: now), accuracy: 1e-9)
        XCTAssertEqual(CYSpringRun.rest(5).value(at: Date()), 5, accuracy: 1e-9)
    }

    func testPeekCarouselGeometryFollowsThePrototype() {
        let centre = CYPeekCarouselMath.geometry(distance: 0)
        XCTAssertEqual(centre.offset, 0); XCTAssertEqual(centre.scale, 1); XCTAssertEqual(centre.dim, 0)
        let next = CYPeekCarouselMath.geometry(distance: 1)
        XCTAssertEqual(next.offset, 601); XCTAssertEqual(next.scale, 0.86, accuracy: 1e-9)
        XCTAssertEqual(next.turn, 18); XCTAssertEqual(next.dim, 0.45, accuracy: 1e-9); XCTAssertFalse(next.anchorsTrailing)
        let previous = CYPeekCarouselMath.geometry(distance: -1)
        XCTAssertEqual(previous.offset, -601); XCTAssertEqual(previous.turn, -18); XCTAssertTrue(previous.anchorsTrailing)
        // The inner edge of a neighbour sits 24 units off the centre card, so about 8 % of the stage shows.
        let innerEdge = 375 - 288.5 + next.offset
        XCTAssertEqual(innerEdge - (375 + 288.5), 24, accuracy: 1e-9)
        XCTAssertEqual((750 - innerEdge) / 750, 0.083, accuracy: 0.001)
        // Continuous through the centre (no jump in scale, turn or dim).
        XCTAssertEqual(CYPeekCarouselMath.geometry(distance: 0.001).dim, 0.00045, accuracy: 1e-9)
    }

    func testPeekCarouselLiveCardsAndWrapping() {
        XCTAssertEqual(CYPeekCarouselMath.liveKeys(position: 0, count: 1), [0])
        XCTAssertEqual(CYPeekCarouselMath.liveKeys(position: 0, count: 2), [0, 1], "two tickets peek on one side")
        XCTAssertEqual(CYPeekCarouselMath.liveKeys(position: 1, count: 2), [0, 1])
        XCTAssertEqual(CYPeekCarouselMath.liveKeys(position: 0, count: 5), [-1, 0, 1], "three or more wrap")
        XCTAssertEqual(CYPeekCarouselMath.index(key: -1, count: 5), 4)
        XCTAssertEqual(CYPeekCarouselMath.index(key: 7, count: 5), 2)
        XCTAssertEqual(CYPeekCarouselMath.key(showing: 4, near: 0, count: 5), -1, "the short way round")
        XCTAssertEqual(CYPeekCarouselMath.key(showing: 1, near: 0, count: 2), 1)
    }

    func testPeekCarouselReleaseRules() {
        // 80 pt of travel commits.
        XCTAssertEqual(CYPeekCarouselMath.releaseTarget(base: 0, translation: -81, velocity: 0, position: 0.3, count: 5), 1)
        // 8 pt with a flick faster than 500 pt/s commits.
        XCTAssertEqual(CYPeekCarouselMath.releaseTarget(base: 2, translation: 9, velocity: 600, position: 1.97, count: 5), 1)
        // Slow and short returns.
        XCTAssertEqual(CYPeekCarouselMath.releaseTarget(base: 2, translation: 40, velocity: 100, position: 1.86, count: 5), 2)
        // Two tickets do not wrap.
        XCTAssertEqual(CYPeekCarouselMath.releaseTarget(base: 0, translation: 120, velocity: 0, position: -0.2, count: 2), 0)
        XCTAssertEqual(CYPeekCarouselMath.releaseTarget(base: 0, translation: -120, velocity: 0, position: 0, count: 1), 0)
        // Drag: 1:1 at the centre, 25 % for a single ticket, rubber past the ends of a short row.
        XCTAssertEqual(CYPeekCarouselMath.dragPosition(start: 0, translation: -100, step: 200, count: 5), 0.5, accuracy: 1e-9)
        XCTAssertEqual(CYPeekCarouselMath.dragPosition(start: 0, translation: -100, step: 200, count: 1), 0.125, accuracy: 1e-9)
        let pastStart = CYPeekCarouselMath.dragPosition(start: 0, translation: 400, step: 200, count: 2)
        XCTAssertLessThan(pastStart, 0); XCTAssertGreaterThan(pastStart, -1)
    }
}
