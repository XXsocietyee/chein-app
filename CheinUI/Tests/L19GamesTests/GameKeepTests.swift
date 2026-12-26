import Foundation
import Testing
@testable import L19Games

// G3 / G4: the pure rules behind L19GameKeeper.

@Test func onlyTheCityGamesAreKept() {
    for page in ["monopoly", "city-fog", "orienteering", "orient-world"] {
        #expect(L19GameKeep.keeps(pageID: page, navPhase: nil), "\(page)")
    }
    // play-session keeps its own rules; the other pages are not web games.
    for page in ["play-session", "play-nav", "theme-picker", "xmas-hunt", ""] {
        #expect(!L19GameKeep.keeps(pageID: page, navPhase: nil), "\(page)")
    }
}

@Test func reviewNavStatesAreNeverKept() {
    for phase in ["go", "arrive", "reroute", "weak", "paused"] {
        #expect(!L19GameKeep.keeps(pageID: "monopoly", navPhase: phase), "\(phase)")
        #expect(L19GameKeep.asksBeforeClose(pageID: "monopoly", navPhase: phase), "\(phase)")
    }
}

@Test func closeAsksOnlyWhereProgressIsLost() {
    #expect(!L19GameKeep.asksBeforeClose(pageID: "monopoly", navPhase: nil))
    #expect(!L19GameKeep.asksBeforeClose(pageID: "city-fog", navPhase: nil))
    #expect(!L19GameKeep.asksBeforeClose(pageID: "orienteering", navPhase: nil))
    #expect(L19GameKeep.asksBeforeClose(pageID: "play-session", navPhase: nil))
}

@Test func theSamePageContinuesThePausedGame() {
    #expect(L19GameKeep.continues(kept: "city-fog", keptOnScreen: false, keptBroken: false, opening: "city-fog", navPhase: nil))
}

@Test func anythingElseMakesANewWebView() {
    // nothing kept
    #expect(!L19GameKeep.continues(kept: nil, keptOnScreen: false, keptBroken: false, opening: "city-fog", navPhase: nil))
    // another game
    #expect(!L19GameKeep.continues(kept: "monopoly", keptOnScreen: false, keptBroken: false, opening: "city-fog", navPhase: nil))
    // orient-world and orienteering are the same game
    #expect(L19GameKeep.continues(kept: "orienteering", keptOnScreen: false, keptBroken: false, opening: "orient-world", navPhase: nil))
    // the kept one is still on screen (a web view can only be in one place)
    #expect(!L19GameKeep.continues(kept: "city-fog", keptOnScreen: true, keptBroken: false, opening: "city-fog", navPhase: nil))
    // it failed: recover-web's reload must be fresh
    #expect(!L19GameKeep.continues(kept: "city-fog", keptOnScreen: false, keptBroken: true, opening: "city-fog", navPhase: nil))
    // a review nav state of the same page
    #expect(!L19GameKeep.continues(kept: "monopoly", keptOnScreen: false, keptBroken: false, opening: "monopoly", navPhase: "go"))
}

@Test func onlyAnOwnedWorkingWebViewIsParked() {
    #expect(L19GameKeep.parks(owned: true, broken: false))
    #expect(!L19GameKeep.parks(owned: true, broken: true))
    #expect(!L19GameKeep.parks(owned: false, broken: false))
}

@Test func anyAccountChangeDropsThePausedGame() {
    #expect(!L19GameKeep.accountMoved(parked: nil, now: nil))
    #expect(!L19GameKeep.accountMoved(parked: "7:player", now: "7:player"))
    #expect(L19GameKeep.accountMoved(parked: "7:player", now: nil))          // signed out
    #expect(L19GameKeep.accountMoved(parked: nil, now: "7:player"))          // signed in
    #expect(L19GameKeep.accountMoved(parked: "7:player", now: "8:player"))   // another account
    #expect(L19GameKeep.accountMoved(parked: "7:player", now: "7:merchant")) // another role
}

@Test func screenStaysOnOnlyWithAGameOnScreenInAnActiveApp() {
    #expect(L19GameKeep.keepsScreenOn(gamesOnScreen: 1, appActive: true))
    #expect(L19GameKeep.keepsScreenOn(gamesOnScreen: 2, appActive: true))
    #expect(!L19GameKeep.keepsScreenOn(gamesOnScreen: 0, appActive: true))
    #expect(!L19GameKeep.keepsScreenOn(gamesOnScreen: 1, appActive: false))
}

@Test func aGameRunsOnlyInFrontOfThePlayer() {
    #expect(L19GameKeep.runs(onScreen: true, covered: false, appActive: true))
    #expect(!L19GameKeep.runs(onScreen: true, covered: false, appActive: false)) // a phone call, another app
    #expect(!L19GameKeep.runs(onScreen: true, covered: true, appActive: true))   // the channel is in front
    #expect(!L19GameKeep.runs(onScreen: false, covered: false, appActive: true)) // closed
}

@Test func pauseCallsNeverThrowIntoThePage() {
    for call in [L19GamePause.pauseCall, L19GamePause.resumeCall] {
        #expect(call.hasPrefix("(function(){try{"))
        #expect(call.contains("window.__cheinKeep"))
        #expect(call.contains("catch(e){return false;}"))
    }
}

@Test func pauseScriptIsOneGuardedBlock() {
    let script = L19GamePause.script
    #expect(script.hasPrefix("/*chein-keep*/(function () {"))
    #expect(script.hasSuffix("})();/*end-chein-keep*/"))
    #expect(script.contains("if (window.__cheinKeep) return;"))
    // it never touches the games' own sound settings or storage
    for word in ["localStorage", "SND", "muted", "volume"] {
        #expect(!script.contains(word), "\(word)")
    }
}
