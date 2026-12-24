import Foundation
import Testing
@testable import L03RoamLive

/// Native behaviour 4: the apply note on 附近的局 has a short VoiceOver name in both languages, not its placeholder.
@Test func applyNoteHasAShortName() {
    let name = L03NearbyLive.applyNoteName
    #expect(name.zh == "给队长的话")
    #expect(!name.en.isEmpty)
    #expect(name.zh != L03NearbyLive.applyHint.zh)
}

/// Source guard, check 6: every roam sheet with a text field lets a scroll put the keyboard away.
@Test func roamFieldSheetsDismissTheKeyboardOnScroll() throws {
    let here = URL(fileURLWithPath: #filePath)
    let sources = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L03RoamLive")
    for file in ["RoamNearbyView.swift", "POIDetailLiveParts.swift", "L03PlaceSafety.swift"] {
        let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
        let fields = text.components(separatedBy: "TextField(").count - 1
        let dismissals = text.components(separatedBy: ".scrollDismissesKeyboard(").count - 1
        #expect(fields > 0, "\(file) has no text field")
        #expect(dismissals >= fields, "\(file): \(fields) fields, \(dismissals) scroll dismissals")
    }
}

/// Source guard, check 2: the missing-place sheet of 地点卡 has the card's Close and takes its height from the kit.
@Test func missingPlaceSheetHasCloseAndKitHeight() throws {
    let here = URL(fileURLWithPath: #filePath)
    let file = here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L03RoamLive/PlaceCardSheet.swift")
    let text = try String(contentsOf: file, encoding: .utf8)
    let start = try #require(text.range(of: "@ViewBuilder private var live: some View"))
    let end = try #require(text.range(of: "struct PlaceCardHostPage"))
    let live = text[start.upperBound..<end.lowerBound]
    let missing = try #require(live.range(of: "} else {"))
    let branch = live[missing.upperBound...]
    #expect(branch.contains("placement: .cancellationAction"))
    #expect(branch.contains("PlaceCardText.close"))
    #expect(branch.contains("PlaceCardText.missing"))
    #expect(branch.contains(".cheinSheetBody()") && branch.contains(".cheinPresentation(.medium)"))
    #expect(!branch.contains(".presentationDetents("))
}
