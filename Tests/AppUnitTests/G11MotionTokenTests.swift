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
}
