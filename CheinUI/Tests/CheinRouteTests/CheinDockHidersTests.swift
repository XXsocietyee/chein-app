import Foundation
import Testing
@testable import CheinRoute

/// FRAME-STACK-29: only a screen shown in place in a tab page hides the tab bar; a pushed page covers it by itself.
@Test func onlyAScreenInPlaceHidesTheTabBar() {
    #expect(CheinDockHiders.hides(pushed: false))
    #expect(!CheinDockHiders.hides(pushed: true))
}

@MainActor @Test func theBarComesBackWhenTheLastHiderLeaves() {
    let hiders = CheinDockHiders()
    let map = UUID()
    hiders.insert(map)
    #expect(hiders.hidesDock)
    hiders.remove(map)
    #expect(!hiders.hidesDock)
}
