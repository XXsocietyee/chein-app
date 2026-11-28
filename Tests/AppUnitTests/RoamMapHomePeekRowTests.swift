import XCTest
import SwiftUI
@testable import Questify

/// Sweep 11-28 21:30 (mp-roam): the map sheet at its smallest detent showed only a clipped 开始漫游 header.
/// The peek now holds the grabber, title, search field and the first section's header + first row.
@MainActor final class RoamMapHomePeekRowTests: XCTestCase {
    func testPeekLeavesRoomForTheFirstRowUnderTheSearchField() {
        // 172 pt was grabber + inline title + search field; one inset-grouped header + a two-line row needs ~80 pt more.
        XCTAssertGreaterThanOrEqual(RoamMapHomeModel.peekHeight, 252)
    }

    func testPeekStaysBelowTheMediumDetentOnAnIPhone() {
        let available: CGFloat = 780
        let peek = RoamMapHomePanelMetrics.height(of: RoamMapHomeModel.peek, available: available)
        let medium = RoamMapHomePanelMetrics.height(of: .medium, available: available)
        XCTAssertEqual(peek, RoamMapHomeModel.peekHeight)
        XCTAssertLessThan(peek, medium)
    }
}
