import CoreGraphics
import Testing
import CheinDesign

// QA-315: the plain rule that decides what the form dock keeps pinned (CheinFormKit `CheinFormDockRule`).

private let roomy: CGFloat = 760   // a 6.1" phone, no keyboard
private let keyboardUp: CGFloat = 380
private let bigButton: CGFloat = 168 // a 54 pt capsule at accessibility-extra-extra-extra-large

@Test func belowAccessibilitySizesTheWholeDockStaysPinned() {
    for slot in [true, false] {
        for split in [true, false] {
            for height in [nil, 0, keyboardUp, roomy] as [CGFloat?] {
                #expect(CheinFormDockRule.placement(isAccessibilitySize: false, hasSlot: slot, canSplit: split, visibleHeight: height, mainHeight: bigButton) == .pinned)
            }
        }
    }
}

@Test func accessibilitySizeWithRoomPinsOnlyTheMainButton() {
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: roomy, mainHeight: bigButton) == .mainPinned)
    // Not measured yet: assume it fits, then the measurement decides.
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: nil, mainHeight: nil) == .mainPinned)
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: roomy, mainHeight: nil) == .mainPinned)
}

@Test func tooLittleRoomMakesTheWholeDockScroll() {
    // Keyboard up: one big button would take more than the pinned share.
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: keyboardUp, mainHeight: bigButton) == .scrolls)
    // The limit itself: exactly the share still pins, one point more scrolls.
    let padding = CheinFormMetrics.dockTop + CheinFormMetrics.dockBottom
    let visible: CGFloat = 1000
    let fits = visible * CheinFormDockRule.pinnedShare - padding
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: visible, mainHeight: fits) == .mainPinned)
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: true, visibleHeight: visible, mainHeight: fits + 1) == .scrolls)
}

@Test func withoutSplittingTheWholeDockScrolls() {
    // iOS 17 / macOS 14: no Group(subviews:), so the dock moves as one.
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: true, canSplit: false, visibleHeight: roomy, mainHeight: 60) == .scrolls)
}

@Test func pagesWithoutASlotBoxTheDock() {
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: false, canSplit: true, visibleHeight: roomy, mainHeight: bigButton)
        == .boxed(maxHeight: (roomy * CheinFormDockRule.boxedShare).rounded(.down)))
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: false, canSplit: false, visibleHeight: keyboardUp, mainHeight: nil)
        == .boxed(maxHeight: (keyboardUp * CheinFormDockRule.boxedShare).rounded(.down)))
    // Never smaller than one tap target plus the dock padding.
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: false, canSplit: true, visibleHeight: 100, mainHeight: nil)
        == .boxed(maxHeight: CheinFormDockRule.boxedFloor))
    #expect(CheinFormDockRule.boxedFloor >= 44)
    // Not measured yet: no cap.
    #expect(CheinFormDockRule.placement(isAccessibilitySize: true, hasSlot: false, canSplit: true, visibleHeight: 0, mainHeight: nil)
        == .boxed(maxHeight: .infinity))
}

@Test func theMainButtonIsTheFirstPrimaryElseTheFirstView() {
    #expect(CheinFormDockRule.mainIndex([]) == nil)
    #expect(CheinFormDockRule.mainIndex([.other]) == 0)
    #expect(CheinFormDockRule.mainIndex([.main, .other, .other]) == 0)
    // 邀请商家: the deadline caption comes first, the primary capsule second.
    #expect(CheinFormDockRule.mainIndex([.other, .main]) == 1)
    #expect(CheinFormDockRule.mainIndex([.other, .main, .main]) == 1)
    #expect(CheinFormDockRule.mainIndex([.other, .other]) == 0)
}
