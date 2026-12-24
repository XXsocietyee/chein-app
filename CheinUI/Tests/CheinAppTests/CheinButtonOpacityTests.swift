import Testing
import CheinDesign

// U10: a disabled CheinButton is drawn at 46 % as one composited layer (proto.css dims at .38 on a lighter ground;
// on the black ground .46 gives the label 4.6:1), the enabled look unchanged.

@Test func enabledCheinButtonIsFullyOpaque() {
    #expect(CheinButton.capsuleOpacity(isEnabled: true, isPressed: false) == 1)
}

@Test func pressedCheinButtonKeepsTodaysPressDim() {
    #expect(CheinButton.capsuleOpacity(isEnabled: true, isPressed: true) == 0.72)
    #expect(CheinButton.pressedOpacity == 0.72)
}

@Test func disabledCheinButtonIsDrawnAtFortySixPercent() {
    #expect(CheinButton.disabledOpacity == 0.46)
    #expect(CheinButton.capsuleOpacity(isEnabled: false, isPressed: false) == 0.46)
    // A disabled button cannot be pressed; if the flag comes anyway it stays at the disabled look.
    #expect(CheinButton.capsuleOpacity(isEnabled: false, isPressed: true) == 0.46)
}

@Test func everyKitStyleSharesTheDisabledLook() {
    // CheinButtonStyle keeps its own 0.82 press dim; disabled is the one shared 38 %.
    #expect(CheinButton.capsuleOpacity(isEnabled: true, isPressed: true, pressed: 0.82) == 0.82)
    #expect(CheinButton.capsuleOpacity(isEnabled: true, isPressed: false, pressed: 0.82) == 1)
    #expect(CheinButton.capsuleOpacity(isEnabled: false, isPressed: false, pressed: 0.82) == CheinButton.disabledOpacity)
}
