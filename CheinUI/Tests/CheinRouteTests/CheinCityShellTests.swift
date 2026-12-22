import Testing
import SwiftUI
@testable import CheinRoute

// The three screens around the owner's City Orienteering page (12-22): pure rules and the seam.

@Test func onlyOrienteeringHasTheThreeScreens() {
    #expect(CheinCityShellRules.hosts("orienteering"))
    #expect(CheinCityShellRules.hosts("orient-world"))
    for page in ["monopoly", "city-fog", "play-session", "play-nav", ""] {
        #expect(!CheinCityShellRules.hosts(page), "\(page)")
    }
}

@Test func noSwipeStartsOverTheGame() {
    #expect(!CheinCityShellRules.swipes(from: .story))
    #expect(CheinCityShellRules.neighbor(of: .story, forward: true) == nil)
    #expect(CheinCityShellRules.neighbor(of: .story, forward: false) == nil)
}

@Test func theSideScreensSwipeBackToTheStory() {
    #expect(CheinCityShellRules.neighbor(of: .messages, forward: true) == .story)
    #expect(CheinCityShellRules.neighbor(of: .messages, forward: false) == nil)
    #expect(CheinCityShellRules.neighbor(of: .pet, forward: false) == .story)
    #expect(CheinCityShellRules.neighbor(of: .pet, forward: true) == nil)
}

@Test func theBarOrderGivesTheDirection() {
    #expect(CheinCityShellRules.isForward(from: .messages, to: .pet))
    #expect(CheinCityShellRules.isForward(from: .story, to: .pet))
    #expect(!CheinCityShellRules.isForward(from: .story, to: .messages))
}

@Test func theGameRunsOnlyOnItsOwnScreen() {
    #expect(CheinCityShellRules.gameRuns(settled: .story))
    #expect(!CheinCityShellRules.gameRuns(settled: .messages))
    #expect(!CheinCityShellRules.gameRuns(settled: .pet))
}

@MainActor
@Test func anUnfilledShellLeavesTheGameAlone() {
    let shell = CheinCityShell()
    #expect(shell.slots == nil)
    shell.fill(messages: { _ in AnyView(EmptyView()) }, pet: { _ in AnyView(EmptyView()) })
    #expect(shell.slots != nil)
    #expect(shell.slots?.channel == nil)
}
