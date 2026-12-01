import XCTest
import SwiftUI
@testable import Questify

/// G10-polish: the finished report's 结算 button and the Release-safe certificate label.
@MainActor final class G10PolishTests: XCTestCase {
    /// MP report wxml `jn-footer`: 结算 secondary beside 分享 (primary). Alone it is the bar's one primary, so the
    /// label is never the tinted `.bordered` text that failed AA on the dark ground (shot 18).
    func testSettleIsPrimaryAloneAndSecondaryBesideShare() {
        XCTAssertEqual(JourneyReportView.settleStyle(hasShare: false), .primary)
        XCTAssertEqual(JourneyReportView.settleStyle(hasShare: true), .secondary)
    }

    /// The status a production view can draw for a preview pillar carries no fixture wording.
    func testPreviewPillarStatusCarriesNoFixtureWord() {
        let rows = FinalReleaseCertificateSnapshot.previewReadyFixture.pillars
        XCTAssertFalse(rows.isEmpty)
        for row in rows {
            XCTAssertEqual(row.statusText, "PREVIEW_NOT_FORMAL")
            XCTAssertFalse(row.statusText.uppercased().contains("FIXTURE"))
        }
    }

    /// The dock band's fade is one page margin tall.
    func testDockGroundFadeIsOnePageMargin() {
        XCTAssertEqual(PlayWave2DockHost.groundFade, CYSpacing.lg)
    }
}
