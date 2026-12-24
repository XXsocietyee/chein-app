import Testing
@testable import L20Play

// PICTURES-27D (12-24): repairs found in the pictures of batch 27, one test per point.

// 3. play-hub's large title and play-recap's docked buttons stood at 20 pt while the cards stand at 16 pt.
@Test func paperPagesUseTheSamePageEdgeAsTheirCards() {
    #expect(PlayMeasure.edge(paper: true) == 16)
    #expect(PlayMeasure.edge(paper: false) == 16)
}
