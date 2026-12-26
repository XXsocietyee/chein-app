import XCTest
import SwiftUI
@testable import Questify

/// Synthetic App-hosted construction/size checks, not screenshots, VoiceOver
/// acceptance, real member data or verified Apple execution in this workspace.
@MainActor final class PlayPlayerTeamStatusTests: XCTestCase {
    private func member(_ status: PlayPlayerTeamMember.Status, name: String? = "Synthetic teammate", role: String? = "OBSERVER") -> PlayPlayerTeamMember {
        .init(id: 8, displayName: name, roleCode: role, status: status)
    }
    func testSevenStatusesConstructInBothLocales() {
        for status in PlayPlayerTeamMember.Status.allCases {
            for language in ["en", "zh-Hans"] {
                let view = PlayPlayerTeamStatusView(state: .members([member(status)]))
                    .environment(\.locale, Locale(identifier: language))
                let size = UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: 20_000))
                XCTAssertGreaterThan(size.height, 0); XCTAssertLessThanOrEqual(size.width, 301)
            }
        }
    }
    func testValidEmptyProjectionDoesNotMakeAnEmptyTeamCard() {
        let size = UIHostingController(rootView: PlayPlayerTeamStatusView(state: .empty))
            .sizeThatFits(in: CGSize(width: 300, height: 20_000))
        XCTAssertEqual(size.height, 0, accuracy: 0.1)
    }
    func testUnknownStateAndOptionalNamesConstructWithoutPrivateFields() {
        let unknown = PlayPlayerTeamStatusView(state: .unconfirmed)
        let unnamed = PlayPlayerTeamStatusView(state: .members([member(.joined, name: nil, role: nil)]))
        _ = UIHostingController(rootView: List { unknown; unnamed })
        XCTAssertNotEqual(PlayPlayerTeamMember.Status.joined.titleKey, PlayPlayerTeamMember.Status.assigned.titleKey)
    }
    func testLongPublicNameGrowsAtAccessibilitySizeWithoutHorizontalOverflow() {
        let record = member(.fallbackCompleted, name: String(repeating: "Synthetic 队友 ", count: 6), role: String(repeating: "ROLE_", count: 12))
        func measure(_ size: DynamicTypeSize) -> CGSize {
            UIHostingController(rootView: PlayPlayerTeamStatusView(state: .members([record])).dynamicTypeSize(size))
                .sizeThatFits(in: CGSize(width: 300, height: 20_000))
        }
        let normal = measure(.large), accessible = measure(.accessibility5)
        XCTAssertGreaterThan(accessible.height, normal.height); XCTAssertLessThanOrEqual(accessible.width, 301)
    }
    func testServerOrderAndFallbackRemainDistinctFromOrdinaryCompletion() {
        let rows = [member(.submitted), PlayPlayerTeamMember(id: 7, displayName: "Second", roleCode: nil, status: .fallbackCompleted)]
        _ = UIHostingController(rootView: List { PlayPlayerTeamStatusView(state: .members(rows)) })
        XCTAssertEqual(rows.map(\.id), [8, 7])
        XCTAssertNotEqual(PlayPlayerTeamMember.Status.fallbackCompleted.titleKey, PlayPlayerTeamMember.Status.completed.titleKey)
    }
}

/// games-1226: what the player's tools and team pages may claim, checked without a server.
@MainActor final class PlayToolsHonestStateTests: XCTestCase {
    private let zh = Locale(identifier: "zh-Hans"), en = Locale(identifier: "en")

    func testClueDrawerSaysNoCluesOnlyAfterAnAnsweredRead() {
        func state(_ phase: PlayThemeBackpackCoordinator.Phase?, bag: Bool = false, answered: Bool = true) -> PlayClueDrawer.ReadState {
            PlayClueDrawer.readState(phase: phase, hasBackpack: bag, answered: answered)
        }
        XCTAssertEqual(state(.idle, answered: false), .loading)
        XCTAssertEqual(state(.loading), .loading)
        XCTAssertEqual(state(.failed(message: "稍后再试")), .failed("稍后再试"))
        XCTAssertEqual(state(.failed(message: nil), bag: true), .failed(nil))
        XCTAssertEqual(state(.idle), .failed(nil))
        XCTAssertEqual(state(.loading, bag: true), .settled)
        XCTAssertEqual(state(.ready, bag: true), .settled)
        XCTAssertEqual(state(nil), .settled)
        XCTAssertEqual(PlayClueDrawer.failureTitle(hasBackpack: true), "play.refreshFailed")
        XCTAssertEqual(PlayClueDrawer.failureTitle(hasBackpack: false), "mp.common.loadFailed")
    }
    func testRoleCodeIsNeverShown() {
        XCTAssertEqual(PlayPlayerRoleName.display("NAVIGATOR", locale: en), "Navigator")
        XCTAssertEqual(PlayPlayerRoleName.display("NAVIGATOR", locale: zh), "领航员")
        XCTAssertEqual(PlayPlayerRoleName.display("守夜人", locale: en), "守夜人")
        XCTAssertNil(PlayPlayerRoleName.display("ROLE_7", locale: zh))
        XCTAssertNil(PlayPlayerRoleName.display(" ", locale: zh))
        XCTAssertNil(PlayPlayerRoleName.display(nil, locale: zh))
    }
    func testOutcomeWordNeverCarriesTheWireValue() {
        XCTAssertEqual(PlayPlayerSessionView.outcomeKey("APPLIED"), "sharedPlan.outcome.applied")
        XCTAssertEqual(PlayPlayerSessionView.outcomeKey("FAILED"), "sharedPlan.outcome.failed")
        XCTAssertEqual(PlayPlayerSessionView.outcomeKey("PENDING"), "playx.phase.unknown")
        XCTAssertEqual(PlayPlayerSessionView.outcomeKey("SOMETHING_NEW"), "playx.phase.unknown")
    }
    func testBoardShowsTheServerReasonInChineseOnlyAndIgnoresACancelledPull() {
        let refused = PlayCompanionBoardFailure.server("本场榜单未开放")
        XCTAssertEqual(refused.serverLine(chinese: true), "本场榜单未开放")
        XCTAssertNil(refused.serverLine(chinese: false))
        XCTAssertNil(PlayCompanionBoardFailure.server("BOARD_CLOSED_403").serverLine(chinese: true))
        XCTAssertNil(PlayCompanionBoardFailure.network.serverLine(chinese: true))
        XCTAssertTrue(PlayCompanionBoardView.wasCancelled(URLError(.cancelled)))
        XCTAssertTrue(PlayCompanionBoardView.wasCancelled(CancellationError()))
        XCTAssertFalse(PlayCompanionBoardView.wasCancelled(URLError(.notConnectedToInternet)))
    }
    func testRunNoticeKeepsTheServerLineInChineseOnly() {
        XCTAssertEqual(PlayRunNoticeBanner.timeText("活动未开始", chinese: true), "活动未开始")
        XCTAssertEqual(PlayRunNoticeBanner.timeText("活动未开始", chinese: false), "This run isn't open right now")
    }
    func testBusinessRefusalUsesOurOwnLineInEnglish() throws {
        let lost = try XCTUnwrap(PlayBusinessRefusal.state(errorCode: PlayBusinessRefusal.passRequired, message: "通行证已过期", selfPlay: true))
        XCTAssertEqual(PlayBusinessRefusalView.line(lost, chinese: true), "通行证已过期")
        XCTAssertEqual(PlayBusinessRefusalView.line(lost, chinese: false), "Your self-play pass is no longer valid")
        for unsafe in ["PASS_REQUIRED", "java.lang.Exception: 通行证"] {
            let coded = try XCTUnwrap(PlayBusinessRefusal.state(errorCode: PlayBusinessRefusal.passRequired, message: unsafe, selfPlay: true))
            XCTAssertEqual(PlayBusinessRefusalView.line(coded, chinese: true), "当前自玩资格已失效")
        }
        let ended = try XCTUnwrap(PlayBusinessRefusal.state(errorCode: PlayBusinessRefusal.sessionEnded, message: nil, selfPlay: false))
        XCTAssertEqual(PlayBusinessRefusalView.line(ended, chinese: false), "This run has ended")
    }
}
