import Foundation
import Testing
@testable import L05Journey

// QA-416: 本局战报 pushed by the games lane showed the system back and the lane's own back side by side.

@Test func l05OwnBackOnlyWithoutSystemBack() {
    // Opened as its own route (or shown in place by the play lane): own arrow when it can go back.
    #expect(L05Bridge.drawsOwnBack(canGoBack: true, systemBack: false))
    #expect(!L05Bridge.drawsOwnBack(canGoBack: false, systemBack: false))
    // Pushed by another lane, or a frame this lane pushed: the system back is the only one.
    #expect(!L05Bridge.drawsOwnBack(canGoBack: true, systemBack: true))
    #expect(L05Bridge.hasSystemBack(pushed: false, cheinPushedPage: true))
    #expect(L05Bridge.hasSystemBack(pushed: true, cheinPushedPage: false))
    #expect(!L05Bridge.hasSystemBack(pushed: false, cheinPushedPage: false))
}

@Test func l05OwnBackAsksForCheinPushedPage() throws {
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // L05JourneyTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CheinUI
        .appendingPathComponent("Sources/L05Journey")
    let chrome = try String(contentsOf: sources.appendingPathComponent("Chrome.swift"), encoding: .utf8)
    let diary = try String(contentsOf: sources.appendingPathComponent("U3CrewDiaryPage.swift"), encoding: .utf8)
    let ask = "L05Bridge.hasSystemBack(pushed: l05.pushed, cheinPushedPage: cheinPushedPage)"
    let back = try #require(chrome.range(of: "struct L05Back: View"))
    let screen = try #require(chrome.range(of: "struct L05Screen<Content: View>: View"))
    #expect(chrome[back.upperBound..<screen.lowerBound].contains(ask))
    #expect(chrome[screen.upperBound...].contains(ask))
    #expect(!chrome.contains("if !hidesNav && l05.canGoBack {"))
    #expect(diary.contains(ask))
    #expect(!diary.contains("if l05.canGoBack {"))
}
