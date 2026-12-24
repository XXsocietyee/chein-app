import Testing
@testable import L03RoamLive

/// Native behaviour 4: the apply note on 附近的局 has a short VoiceOver name in both languages, not its placeholder.
@Test func applyNoteHasAShortName() {
    let name = L03NearbyLive.applyNoteName
    #expect(name.zh == "给队长的话")
    #expect(!name.en.isEmpty)
    #expect(name.zh != L03NearbyLive.applyHint.zh)
}
