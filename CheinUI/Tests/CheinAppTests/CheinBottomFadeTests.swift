import CoreGraphics
import Testing
import CheinDesign

// U10: the one fade above a bottom button bar (CheinFormKit `CheinBottomFade`), `.cta` in the approved HTML.

@Test func bottomFadeIsTheHTMLHeight() {
    // `.cta`: linear-gradient(transparent, var(--bg) 36%) over a 100 pt bar.
    #expect(CheinBottomFade.height == 36)
}

@Test func bottomFadeCoversTheBarsOwnTopPaddingFirst() {
    #expect(CheinBottomFade.band(overlapping: 0) == 36)
    #expect(CheinBottomFade.band(overlapping: CheinFormMetrics.dockTop) == 36 - CheinFormMetrics.dockTop)
    // Padding taller than the fade adds no band; a negative value is treated as none.
    #expect(CheinBottomFade.band(overlapping: 50) == 0)
    #expect(CheinBottomFade.band(overlapping: -4) == 36)
}
