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

@Test func theEdgeSwipeIsOffUntilTurnedOn() async {
    #expect(await MainActor.run { !CheinCityShell().storyEdgeSwipe })
    #expect(CheinCityShellRules.neighbor(of: .story, forward: true, edgeSwipe: true) == .pet)
    #expect(CheinCityShellRules.neighbor(of: .story, forward: false, edgeSwipe: true) == .messages)
}

@Test func onlyASidewaysMoveFromTheEdgeLeavesTheStory() {
    func touch(_ x: CGFloat, _ dx: CGFloat, _ dy: CGFloat) -> CheinCityShellRules.EdgeTouch {
        CheinCityShellRules.edgeTouch(startX: x, width: 393, moved: CGSize(width: dx, height: dy))
    }
    // the middle always belongs to the game, at once
    #expect(touch(200, 0, 0) == .game)
    #expect(touch(200, 90, 0) == .game)
    // the edge waits for a few points
    #expect(touch(5, 0, 0) == .waiting)
    #expect(touch(5, 4, 3) == .waiting)
    // inward and sideways is a swipe, from both sides
    #expect(touch(5, 20, 4) == .swipe)
    #expect(touch(390, -20, 4) == .swipe)
    // up, down or outward is the game's
    #expect(touch(5, 4, 30) == .game)
    #expect(touch(390, 9, 0) == .game)
}

@Test func theStoryIsReadOnlyWhenItIsComplete() {
    let good = """
    {"themeID":"1","themeName":"A","chapter":"B","stopsDone":2,"stopsTotal":5,"nextStop":"C","character":"D","opening":"E","questions":["q"],"replies":["r"]}
    """
    #expect(CheinCityStory.read(good)?.stopsDone == 2)
    #expect(CheinCityStory.read(good)?.nextStop == "C")
    #expect(CheinCityStory.read(good.replacingOccurrences(of: "\"C\"", with: "null"))?.nextStop == nil)
    // no story running, another type, a count that cannot be, a missing name
    #expect(CheinCityStory.read(nil) == nil)
    #expect(CheinCityStory.read(7) == nil)
    #expect(CheinCityStory.read(good.replacingOccurrences(of: ":2,", with: ":9,")) == nil)
    #expect(CheinCityStory.read(good.replacingOccurrences(of: "\"D\"", with: "\"\"")) == nil)
}
