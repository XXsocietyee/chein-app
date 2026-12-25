import CheinDesign
import Testing
@testable import L19Games

// The channel button over City Orienteering: when the server hears that the player left the game.

private final class Visit {}

@Test func leavingTheGameIsSaidOnce() {
    var visits = L19CityVisits()
    let visit = Visit()
    visits.opened(ObjectIdentifier(visit))
    #expect(visits.closed(ObjectIdentifier(visit)) == true)
    #expect(visits.closed(ObjectIdentifier(visit)) == false)
}

@Test func aVisitThatEndsLateDoesNotEndTheNextOne() {
    var visits = L19CityVisits()
    let first = Visit(), second = Visit()
    visits.opened(ObjectIdentifier(first))
    visits.opened(ObjectIdentifier(second))
    #expect(visits.closed(ObjectIdentifier(first)) == false)
    #expect(visits.closed(ObjectIdentifier(second)) == true)
}

// One back arrow at a time (L19GameBack): what the page says it shows.

@Test func thePageSaysWhatItShows() {
    #expect(L19GameBack.chrome(from: ["back": true, "panel": false]) == L19GameChrome(ownBack: true, panel: false))
    #expect(L19GameBack.chrome(from: ["back": false, "panel": true]) == L19GameChrome(ownBack: false, panel: true))
    #expect(L19GameBack.chrome(from: ["back": true]) == nil)
    #expect(L19GameBack.chrome(from: "back") == nil)
}

@Test func onlyTheWorldGameIsAsked() {
    #expect(["orienteering", "orient-world", "play-session"].allSatisfy { L19GameBack.applies(pageID: $0) })
    #expect(["monopoly", "city-fog"].allSatisfy { !L19GameBack.applies(pageID: $0) })
}

// The corner while `playTogether` is unknown: it stays without a team, so its visit mark reads the switch again.

@Test func anUnknownSwitchKeepsTheCornerWithoutATeam() {
    #expect(L19CityCornerRules.draws(hasTeam: false, available: false, playSwitch: .unknown))
    #expect(!L19CityCornerRules.draws(hasTeam: false, available: false, playSwitch: .off))
    #expect(L19CityCornerRules.draws(hasTeam: false, available: true, playSwitch: .on))
    #expect(L19CityCornerRules.draws(hasTeam: true, available: false, playSwitch: .off))
}

// Loading a city game: the spinner waits half a second, and VoiceOver hears 加载中 / Loading.

@Test func theLoadingSpinnerWaitsHalfASecond() {
    #expect(L19GameLoading.delay == .milliseconds(500))
    #expect(L19GameLoading.spoken.zh == "加载中")
    #expect(L19GameLoading.spoken.en == "Loading")
}

// The review nav states of the city games draw sample streets and minutes: outside previews they fall back.

@MainActor @Test func navStatesNeedSamples() {
    for page in ["monopoly", "orienteering"] {
        #expect(L19Session.known(page, "nav", samples: false) == "normal")
        #expect(L19Session.known(page, "nav-arrive", samples: false) == "normal")
        #expect(L19Session.known(page, "nav", samples: true) == "nav")
    }
    #expect(L19Session.known("monopoly", "recover-web", samples: false) == "recover-web")
    #expect(L19Session.known("play-nav", "navigating", samples: false) == "navigating")
}
