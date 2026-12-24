import Testing
import CheinDesign

// CheinSwitch (UISwitch) flips by itself; it follows the page's binding after the page has had its turn.

@Test func switchLeavesItselfWhenItShowsThePageValue() {
    #expect(CheinSwitchSync.correction(shown: true, wanted: true) == nil)
    #expect(CheinSwitchSync.correction(shown: false, wanted: false) == nil)
}

@Test func switchGoesBackWhenThePageRefused() {
    // Flipped on, but the page kept "off" (refused, asked first, or the server call failed).
    #expect(CheinSwitchSync.correction(shown: true, wanted: false) == false)
    #expect(CheinSwitchSync.correction(shown: false, wanted: true) == true)
}
