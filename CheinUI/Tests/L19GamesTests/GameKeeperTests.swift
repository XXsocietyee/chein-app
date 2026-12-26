#if canImport(WebKit)
import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
import WebKit
@testable import L19Games

// The paused city game itself (L19GameKeeper) with real web views; no game file is loaded. The pure rules behind it are in
// GameKeepTests.swift. Every step runs without a wait, so no other suite sees the made-up account.

@MainActor
private final class KeeperAccount: L19GamesData {
    var l19AccountKey: String?
    init(_ key: String?) { l19AccountKey = key }
    var l19SignedIn: Bool { l19AccountKey != nil }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

/// One game page as `L19WebBox` makes it.
@MainActor
private final class KeeperPage {
    let relay: L19GameHapticRelay
    let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    let pageID: String
    var failures = 0, restarts: [Bool] = [], haptics: [CheinHaptic] = []

    init(_ pageID: String, navPhase: String? = nil) {
        self.pageID = pageID
        relay = L19GameHapticRelay(play: { _ in }, nav: { _ in })
        relay.play = { [weak self] in self?.haptics.append($0) }
        relay.failed = { [weak self] in self?.failures += 1 }
        relay.restarted = { [weak self] in self?.restarts.append($0) }
        L19GameKeeper.shared.adopt(web, relay: relay, pageID: pageID, navPhase: navPhase)
    }

    /// The player leaves the page. True when the game is kept.
    func close() -> Bool { L19GameKeeper.shared.park(web, relay: relay) }
    /// The game file could not be loaded.
    func breakDown() { relay.webView(web, didFail: nil, withError: URLError(.cannotOpenFile)) }
    /// The pause script is on every kept page and gone from a page that was taken down.
    var scripts: Int { web.configuration.userContentController.userScripts.count }
}

@Suite(.serialized) @MainActor
struct GameKeeperTests {
    private let keeper = L19GameKeeper.shared

    /// Runs `body` with this account signed in and gives the registry back as it was.
    private func signedIn(_ key: String?, _ body: (KeeperAccount) throws -> Void) rethrows {
        let before = CheinData.resolve(L19GamesData.self), untouched = !CheinData.isLive
        let account = KeeperAccount(key)
        CheinData.register(L19GamesData.self, account)
        keeper.drop()
        defer {
            keeper.drop()
            if let before { CheinData.register(L19GamesData.self, before) } else if untouched { CheinData.reset() }
        }
        try body(account)
    }

    @Test func aClosedGameGoesOnInTheSameWebView() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            #expect(keeper.keptPage == "city-fog")
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil, "it is still on screen")
            #expect(page.close())
            #expect(keeper.keptPage == "city-fog")
            #expect(page.scripts == 1)
            let relay = keeper.relay(for: "city-fog", navPhase: nil)
            #expect(relay === page.relay)
            #expect(keeper.resume(relay: page.relay) === page.web)
            #expect(keeper.resume(relay: page.relay) == nil, "one web view is in one place only")
        }
    }

    @Test func bothOrienteeringPagesAreOneGame() {
        signedIn("7:player") { _ in
            let page = KeeperPage("orienteering")
            #expect(page.close())
            #expect(keeper.relay(for: "orient-world", navPhase: nil) === page.relay)
        }
    }

    @Test func thePausedGameNoLongerReachesTheClosedPage() {
        signedIn("7:player") { _ in
            let page = KeeperPage("monopoly")
            #expect(page.close())
            page.relay.play(.light)
            page.relay.restarted(true)
            page.relay.failed()
            #expect(page.haptics.isEmpty)
            #expect(page.restarts.isEmpty)
            #expect(page.failures == 0)
        }
    }

    // MARK: Another member

    @Test func anotherMemberNeverGetsThePausedGame() {
        signedIn("7:player") { account in
            let page = KeeperPage("city-fog")
            #expect(page.close())
            account.l19AccountKey = "8:player"
            #expect(keeper.keptPage == nil, "the lists offer nothing to continue")
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil)
            #expect(page.scripts == 0, "the page is taken down")
            // Signing in as the first member again does not bring it back.
            account.l19AccountKey = "7:player"
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil)
        }
    }

    @Test func aSignOutOrAnotherRoleEndsThePausedGame() {
        for next in [nil, "7:merchant"] as [String?] {
            signedIn("7:player") { account in
                let page = KeeperPage("orienteering")
                #expect(page.close())
                account.l19AccountKey = next
                #expect(keeper.keptPage == nil)
                #expect(keeper.relay(for: "orienteering", navPhase: nil) == nil)
                #expect(page.scripts == 0)
            }
        }
    }

    @Test func aGuestsGameDoesNotBecomeTheMembers() {
        signedIn(nil) { account in
            let page = KeeperPage("monopoly")
            #expect(page.close())
            #expect(keeper.keptPage == "monopoly")
            account.l19AccountKey = "7:player"
            #expect(keeper.relay(for: "monopoly", navPhase: nil) == nil)
        }
    }

    // MARK: Leaving and opening another

    @Test func openingAnotherGameEndsThePausedOne() {
        signedIn("7:player") { _ in
            let fog = KeeperPage("city-fog")
            #expect(fog.close())
            let monopoly = KeeperPage("monopoly")
            #expect(keeper.keptPage == "monopoly")
            #expect(fog.scripts == 0)
            #expect(monopoly.scripts == 1)
            #expect(monopoly.close())
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil)
        }
    }

    @Test func aRealPlayAndAReviewStateAreNeverKept() {
        signedIn("7:player") { _ in
            #expect(!KeeperPage("play-session").close())
            #expect(!KeeperPage("monopoly", navPhase: "go").close())
            #expect(keeper.keptPage == nil)
        }
    }

    @Test func aRealPlayLeavesThePausedGameAlone() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            #expect(page.close())
            _ = KeeperPage("play-session").close()
            #expect(keeper.relay(for: "city-fog", navPhase: nil) === page.relay)
        }
    }

    @Test func endingAGameOnScreenLeavesItsPageToTheShell() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            keeper.drop()
            #expect(keeper.keptPage == nil)
            #expect(page.scripts == 1)
            #expect(!page.close(), "the shell takes it down")
        }
    }

    // MARK: A game that failed

    @Test func aFailedGameIsNotContinued() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            page.breakDown()
            #expect(page.failures == 1)
            #expect(page.relay.broken)
            #expect(keeper.keptPage == nil)
            #expect(!page.close())
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil)
        }
    }

    @Test func aGameThatFailsWhilePausedStartsAnew() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            #expect(page.close())
            page.breakDown()
            #expect(page.failures == 0, "its page is gone, so nothing is shown")
            #expect(keeper.keptPage == nil)
            #expect(keeper.relay(for: "city-fog", navPhase: nil) == nil)
            #expect(page.scripts == 0)
        }
    }

    @Test func aFailureIsSaidOnceAndACancelledLoadIsNone() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            page.relay.webView(page.web, didFail: nil, withError: URLError(.cancelled))
            #expect(page.failures == 0)
            #expect(!page.relay.broken)
            page.breakDown()
            page.relay.webViewWebContentProcessDidTerminate(page.web)
            #expect(page.failures == 1)
        }
    }

    @Test func aPausedGameWhoseProcessEndedIsDroppedAndOneOnScreenIsNot() {
        signedIn("7:player") { _ in
            let page = KeeperPage("orienteering")
            #expect(!keeper.processEnded(page.web), "on screen it is loaded again")
            #expect(page.close())
            #expect(!keeper.processEnded(WKWebView(frame: .zero)))
            #expect(keeper.processEnded(page.web))
            #expect(keeper.keptPage == nil)
        }
    }

    @Test func aRestartSaysWhetherTheGameHadBeenOnScreen() {
        signedIn("7:player") { _ in
            let page = KeeperPage("city-fog")
            page.relay.restart()
            page.relay.webView(page.web, didFinish: nil)
            page.relay.restart()
            #expect(page.restarts == [false, true])
            #expect(!page.relay.finished)
        }
    }

    // MARK: Behind a page of the app

    @Test func aCoveredGameStaysTheKeptOne() {
        signedIn("7:player") { _ in
            let page = KeeperPage("orienteering")
            keeper.cover()
            keeper.cover()
            #expect(keeper.keptPage == "orienteering")
            #expect(keeper.relay(for: "orienteering", navPhase: nil) == nil, "its own shell still holds it")
            keeper.uncover()
            #expect(page.close())
            #expect(keeper.resume(relay: page.relay) === page.web)
        }
    }

    // MARK: What the lists hear

    @Test func theListsHearOfAPausedGameAndOfItsEnd() async {
        func listed(_ page: String?) async -> Bool {
            for _ in 0..<100 where CheinPausedGame.shared.pageID != page { try? await Task.sleep(for: .milliseconds(10)) }
            return CheinPausedGame.shared.pageID == page
        }
        keeper.drop()
        let page = KeeperPage("city-fog")
        #expect(page.close())
        #expect(await listed("city-fog"))
        CheinPausedGame.shared.end()
        #expect(await listed(nil))
        #expect(page.scripts == 0)
    }
}
#endif
