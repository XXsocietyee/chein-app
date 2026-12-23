import Foundation
import Testing
@testable import L12Passes

// QA-416: 我的参与 pushed by the games result page must show only the system back.

@Test func l12OwnBackOnlyWithoutSystemBack() {
    // Opened as its own route with an exit: the lane's own back.
    #expect(L12OwnBack.draws(showsBack: false, pushed: false, hasExit: true))
    #expect(!L12OwnBack.draws(showsBack: false, pushed: false, hasExit: false))
    // A page this lane pushed, or the lane root another lane pushed: the system back only.
    #expect(!L12OwnBack.draws(showsBack: true, pushed: false, hasExit: true))
    #expect(!L12OwnBack.draws(showsBack: false, pushed: true, hasExit: true))
}

@Test func l12NavAsksForCheinPushedPage() throws {
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // L12PassesTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CheinUI
        .appendingPathComponent("Sources/L12Passes")
    let chrome = try String(contentsOf: sources.appendingPathComponent("Chrome.swift"), encoding: .utf8)
    let library = try String(contentsOf: sources.appendingPathComponent("LibraryScreen.swift"), encoding: .utf8)
    let nav = try #require(chrome.range(of: "struct L12Nav<Content: View>: View"))
    let rest = chrome[nav.upperBound...]
    #expect(rest.contains("@Environment(\\.cheinPushedPage) private var pushed"))
    #expect(rest.contains("L12OwnBack.draws(showsBack: showsBack, pushed: pushed, hasExit: CheinRoute.hasExit)"))
    #expect(!chrome.contains("if !showsBack && CheinRoute.hasExit {"))
    // The participation pages draw their bar through L12Nav, so they follow the same rule.
    let participation = try #require(library.range(of: "struct L12ParticipationNav<Content: View>: View"))
    #expect(library[participation.upperBound...].contains("L12Nav(title: \"\", showsBack: showsBack, clear: true)"))
}
