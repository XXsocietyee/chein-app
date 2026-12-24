import CoreGraphics
import Testing
@testable import L01Frame

/// Kit owner's decision 12-24: the tab bar ends 22 pt above the screen edge (`.tabbar{bottom:22px}`) on a phone with a
/// home indicator, the template + 30 pt (`.dock-plus{bottom:30px}`); without a home indicator both keep 16 pt.
@Test func tabBarSitsTwentyTwoPointsAboveTheScreenEdge() {
    #expect(L01DockInset.barBottom(safeBottom: 34) == -12)
    #expect(L01DockInset.barBottom(safeBottom: 0) == 16)
    #expect(L01DockInset.barBottom(safeBottom: 21) == 1)
}

@Test func templatePlusSitsThirtyPointsAboveTheScreenEdge() {
    #expect(L01DockInset.plusBottom(safeBottom: 34) == -4)
    #expect(L01DockInset.plusBottom(safeBottom: 0) == 16)
}
