import XCTest
@testable import Questify

/// mp-home r3: the 仅预览路线 note shows only when the route preview has no live walk and no map-app hand-off.
@MainActor final class SearchRoutePreviewNoteTests: XCTestCase {
    func testNoteHiddenWhenWalkingOrMapsAreOffered() {
        XCTAssertTrue(SearchRoutePreviewView.offersNavigation(walkingAvailable: true, externalMaps: false))
        XCTAssertTrue(SearchRoutePreviewView.offersNavigation(walkingAvailable: false, externalMaps: true))
        XCTAssertTrue(SearchRoutePreviewView.offersNavigation(walkingAvailable: true, externalMaps: true))
    }

    func testNoteShownWhenNothingNavigates() {
        XCTAssertFalse(SearchRoutePreviewView.offersNavigation(walkingAvailable: false, externalMaps: false))
    }
}
