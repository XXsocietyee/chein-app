import Foundation
import Testing
@testable import L19Games

// G7: the pure rules behind L19GameCounter.

@Test func onlyTheThreeCityGamesAreCountedUnderTheirKeys() {
    #expect(L19GameCount.game(pageID: "monopoly", navPhase: nil, fixture: false) == "monopoly")
    #expect(L19GameCount.game(pageID: "city-fog", navPhase: nil, fixture: false) == "mist")
    #expect(L19GameCount.game(pageID: "orienteering", navPhase: nil, fixture: false) == "orienteering")
    // orient-world is the same game as orienteering.
    #expect(L19GameCount.game(pageID: "orient-world", navPhase: nil, fixture: false) == "orienteering")
    for page in ["play-session", "play-nav", "theme-picker", "xmas-hunt", ""] {
        #expect(L19GameCount.game(pageID: page, navPhase: nil, fixture: false) == nil, "\(page)")
    }
}

@Test func reviewNavStatesAndTheFixtureWorldAreNeverCounted() {
    for phase in ["go", "arrive", "reroute", "weak", "paused"] {
        #expect(L19GameCount.game(pageID: "monopoly", navPhase: phase, fixture: false) == nil, "\(phase)")
    }
    for page in ["monopoly", "city-fog", "orienteering", "orient-world"] {
        #expect(L19GameCount.game(pageID: page, navPhase: nil, fixture: true) == nil, "\(page)")
    }
}

@Test func monopolyHasNoFinishWatcher() {
    #expect(L19GameCount.script(game: "monopoly") == nil)
    #expect(L19GameCount.script(game: "mist")?.hasSuffix("('mist');") == true)
    #expect(L19GameCount.script(game: "orienteering")?.hasSuffix("('world');") == true)
    #expect(L19GameCount.script(game: "play-session") == nil)
}

@Test func onlyTheFixedMessageIsAnEnd() {
    #expect(L19GameCount.isEnd("end"))
    let others: [Any] = ["End", "end ", "", 1, ["end"], ["v": 1]]
    for body in others {
        #expect(!L19GameCount.isEnd(body), "\(body)")
    }
}

@Test func aLoadCountsOneStartAndTheReloadAfterACrashDoesNot() {
    var run = L19GameCount.Run()
    let first: L19GameCount.Event? = run.didLoad()
    #expect(first == .started(resumed: false))
    // L19GameGuard reloads once after a first crash: the same opening.
    let again: L19GameCount.Event? = run.didLoad()
    #expect(again == nil)
}

@Test func aFailureCountsOnceWithItsReason() {
    var load = L19GameCount.Run()
    let failed: L19GameCount.Event? = load.didFail(crash: false)
    #expect(failed == .failed(reason: "load"))
    let twice: L19GameCount.Event? = load.didFail(crash: true)
    #expect(twice == nil)
    // A failed game counts no start or finish afterwards.
    let late: L19GameCount.Event? = load.didLoad()
    #expect(late == nil)

    var crash = L19GameCount.Run()
    _ = crash.didLoad()
    let crashed: L19GameCount.Event? = crash.didFail(crash: true)
    #expect(crashed == .failed(reason: "crash"))
    let end: L19GameCount.Event? = crash.didFinish(at: Date())
    #expect(end == nil)
}

@Test func aPausedGameCountsNothingAndContinuingCountsOneResumedStart() {
    var run = L19GameCount.Run()
    _ = run.didLoad()
    run.didPause()
    let finish: L19GameCount.Event? = run.didFinish(at: Date())
    #expect(finish == nil)
    let failure: L19GameCount.Event? = run.didFail(crash: true)
    #expect(failure == nil)

    var kept = L19GameCount.Run()
    _ = kept.didLoad()
    kept.didPause()
    let resumed: L19GameCount.Event? = kept.didContinue()
    #expect(resumed == .started(resumed: true))
    // Continuing twice without a pause between is one opening.
    let twice: L19GameCount.Event? = kept.didContinue()
    #expect(twice == nil)
}

@Test func aLoadThatFinishesWhilePausedCountsWhenContinued() {
    var run = L19GameCount.Run()
    run.didPause()
    let quiet: L19GameCount.Event? = run.didLoad()
    #expect(quiet == nil)
    let shown: L19GameCount.Event? = run.didContinue()
    #expect(shown == .started(resumed: true))
}

@Test func finishesCountOnlyAfterTheLoadAndNotTwiceInAMoment() {
    var run = L19GameCount.Run()
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let early: L19GameCount.Event? = run.didFinish(at: start)
    #expect(early == nil)
    _ = run.didLoad()
    let first: L19GameCount.Event? = run.didFinish(at: start)
    #expect(first == .finished)
    let echo: L19GameCount.Event? = run.didFinish(at: start.addingTimeInterval(1))
    #expect(echo == nil)
    // Mist: a second walk later in the same opening is a second finish.
    let next: L19GameCount.Event? = run.didFinish(at: start.addingTimeInterval(L19GameCount.finishGap + 60))
    #expect(next == .finished)
}
