import Foundation
import Testing
@testable import CheinRoute

// The app's part of the owner's City Orienteering page (12-22): who gets the channel button, and what pauses the game.

@Test func onlyOrienteeringHasTheChannelButton() {
    #expect(CheinCityShellRules.hosts("orienteering"))
    #expect(CheinCityShellRules.hosts("orient-world"))
    for page in ["monopoly", "city-fog", "play-session", "play-nav", ""] {
        #expect(!CheinCityShellRules.hosts(page), "\(page)")
    }
}

@MainActor
@Test func aPageInFrontPausesTheGame() {
    let shell = CheinCityShell(), page = UUID()
    #expect(!shell.held)
    shell.hold(true, by: page)
    #expect(shell.held)
    shell.hold(false, by: page)
    #expect(!shell.held)
}

@MainActor
@Test func aQuestionThatGoesAwayUnderThePageDoesNotStartTheGame() {
    let shell = CheinCityShell(), page = UUID(), question = UUID()
    shell.hold(true, by: question)
    shell.hold(true, by: page)
    shell.hold(false, by: question)
    #expect(shell.held)
    // letting go twice changes nothing
    shell.hold(false, by: question)
    #expect(shell.held)
    shell.hold(false, by: page)
    #expect(!shell.held)
}
