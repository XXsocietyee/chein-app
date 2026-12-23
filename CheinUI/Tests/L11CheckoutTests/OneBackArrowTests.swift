import Foundation
import Testing
@testable import L11Checkout

// QA-416: 我发布的 / 邀约 pushed from another lane must show only the system back.

@Test func l11OpsOwnBackOnlyWithoutSystemBack() {
    // Opened as its own route with an exit: the lane back.
    #expect(L11OpsBack.draws(isRoot: true, pushed: false, hasExit: true))
    #expect(!L11OpsBack.draws(isRoot: true, pushed: false, hasExit: false))
    // A page this lane pushed, or the root another lane pushed: the system back only.
    #expect(!L11OpsBack.draws(isRoot: false, pushed: false, hasExit: true))
    #expect(!L11OpsBack.draws(isRoot: true, pushed: true, hasExit: true))
}

@Test func l11OpsNavAsksForCheinPushedPage() throws {
    let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // L11CheckoutTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CheinUI
        .appendingPathComponent("Sources/L11Checkout/L11OfficialOps.swift")
    let text = try String(contentsOf: file, encoding: .utf8)
    let nav = try #require(text.range(of: "private struct L11OpsNav: ViewModifier"))
    let rest = text[nav.upperBound...]
    #expect(rest.contains("@Environment(\\.cheinPushedPage) private var pushed"))
    #expect(rest.contains("L11OpsBack.draws(isRoot: isRoot, pushed: pushed, hasExit: CheinRoute.hasExit)"))
    #expect(!text.contains("if isRoot && CheinRoute.hasExit {"))
}
