import CoreGraphics
import SwiftUI
import Testing
@testable import CheinDesign

/// The touch target of the kit's button styles: at least 44 pt each way around the drawn button.
@MainActor struct CheinHitAreaTests {
    @Test func aSmallButtonGetsTheWholeTarget() {
        let area = CheinHitArea().path(in: CGRect(x: 0, y: 0, width: 30, height: 20)).boundingRect
        #expect(area == CGRect(x: -7, y: -12, width: 44, height: 44))
    }

    @Test func aLargeButtonKeepsItsFrame() {
        let drawn = CGRect(x: 0, y: 0, width: 320, height: 54)
        #expect(CheinHitArea().path(in: drawn).boundingRect == drawn)
    }
}
