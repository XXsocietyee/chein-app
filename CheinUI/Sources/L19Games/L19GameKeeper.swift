import CheinRoute
import Foundation
#if canImport(WebKit)
import WebKit
#endif
#if os(iOS)
import UIKit
#endif

/// G3 / G4 rules, pure so they are tested without a web view (Tests/L19GamesTests/GameKeepTests.swift).
enum L19GameKeep {
    /// The owner's city games that pause instead of ending when the player closes them. Never play-session (a real
    /// play keeps its own rules) and never a review nav state (`navPhase`, Monopoly's `?nav=`).
    static let pages: Set<String> = ["monopoly", "city-fog", "orienteering", "orient-world"]

    static func keeps(pageID: String, navPhase: String?) -> Bool {
        navPhase == nil && pages.contains(pageID)
    }

    /// Close asks "leave this run?" (L19Copy.localRunLost) only for pages that are not kept: the others pause.
    static func asksBeforeClose(pageID: String, navPhase: String?) -> Bool {
        !keeps(pageID: pageID, navPhase: navPhase)
    }

    /// A page being made continues the kept game when it is the same page, the kept one is off screen (a web view
    /// can only be in one place) and it did not fail.
    static func continues(kept: String?, keptOnScreen: Bool, keptBroken: Bool, opening: String, navPhase: String?) -> Bool {
        guard let kept, CheinGamePause.continues(opening, paused: kept), !keptOnScreen, !keptBroken else { return false }
        return keeps(pageID: opening, navPhase: navPhase)
    }

    /// A web view leaving the screen is paused (kept) only when the keeper owns it and it did not fail. A failed one
    /// goes to recover-web, whose reload must make a fresh one.
    static func parks(owned: Bool, broken: Bool) -> Bool {
        owned && !broken
    }

    /// Sign-out, sign-in or another account since the game was paused. Any difference counts, also nil on one side.
    static func accountMoved(parked: String?, now: String?) -> Bool {
        parked != now
    }

    /// The game runs only in front of the player: not closed, not behind a page of the app, and not while the app is
    /// inactive (a phone call, another app). Its clocks stand still until then.
    static func runs(onScreen: Bool, covered: Bool, appActive: Bool) -> Bool {
        onScreen && !covered && appActive
    }

    /// G4: the screen does not dim while a game is on screen and the app is active.
    static func keepsScreenOn(gamesOnScreen: Int, appActive: Bool) -> Bool {
        gamesOnScreen > 0 && appActive
    }
}

#if canImport(WebKit)
/// G3: holds at most one paused game web view with its page id, so closing Monopoly, Mist or Orienteering pauses the
/// game and opening the same page again continues it. G4: keeps the screen on while a game web view is on screen.
///
/// How a web view moves between SwiftUI containers without a reload: `makeCoordinator` gets the kept relay back
/// (`relay(for:navPhase:)`), so the message handlers and L19GameGuard (whose `next` is that relay) stay wired, and the
/// relay's callbacks are pointed at the new shell. `makeUIView` then gets the kept web view (`resume(relay:)`).
/// `dismantleUIView` asks `park` first and returns without tearing down when the web view was kept.
///
/// Dropped (and fully torn down: handlers, scripts, media, the page itself) on a memory warning, sign-out or account
/// change, when its web process ends, when another game is opened, and when the app is closed (memory only).
@MainActor
final class L19GameKeeper {
    static let shared = L19GameKeeper()

    private struct Kept {
        let pageID: String
        let web: WKWebView
        let relay: L19GameHapticRelay
        var onScreen: Bool
        var account: String?
        /// The visit goes on, but a page of the app is in front of the game (CheinCityShell.held).
        var covered = false
    }

    private var kept: Kept?
    /// Every game web view that is on screen (kept or not), for G4.
    private var shown: Set<ObjectIdentifier> = []
    private var appActive = true
    private var holdsScreen = false
    private var started = false
    private var observers: [NSObjectProtocol] = []
    /// What waits until the app is active again (`whenActive`).
    private var waiting: [() -> Void] = []

    private init() {}

    /// The page of the kept game that opening another game would end, on screen or paused. Reads only, so a view body may
    /// ask; a paused game that failed or belongs to another account counts as none (`check` drops it).
    var keptPage: String? {
        guard let entry = kept, !entry.relay.broken else { return nil }
        if !entry.onScreen, L19GameKeep.accountMoved(parked: entry.account, now: Self.account()) { return nil }
        return entry.pageID
    }

    /// Tells the lists which game is paused. Next turn of the main queue: `resume`, `adopt` and `park` run inside a SwiftUI
    /// update, where publishing is not allowed. Reads the state then, so the last change always wins.
    private func announce() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                let entry = L19GameKeeper.shared.kept
                CheinPausedGame.shared.publish(entry?.onScreen == false ? entry?.pageID : nil)
            }
        }
    }

    // MARK: - Called by L19WebBox

    /// `makeCoordinator`: the paused game's relay when this page continues it, otherwise nil (make a new relay).
    func relay(for pageID: String, navPhase: String?) -> L19GameHapticRelay? {
        start()
        check()
        guard let kept else { return nil }
        let goesOn = L19GameKeep.continues(
            kept: kept.pageID, keptOnScreen: kept.onScreen, keptBroken: kept.relay.broken, opening: pageID, navPhase: navPhase
        )
        return goesOn ? kept.relay : nil
    }

    /// `makeUIView`: the paused web view when `relay` is its relay. It is un-paused and shown again as it was.
    func resume(relay: L19GameHapticRelay) -> WKWebView? {
        guard var entry = kept, entry.relay === relay, !entry.onScreen else { return nil }
        entry.onScreen = true
        entry.covered = false
        kept = entry
        let web = entry.web
        goOn(web)
        // G7: a continued game counts as started again (resumed).
        relay.counter?.continued()
        announce()
        show(web)
        return web
    }

    /// `makeUIView`, for a new web view, before L19GameGuard loads it: a kept page gets the pause script and becomes
    /// the kept game (the one paused before, if any, ends). Every game web view counts as on screen for G4.
    func adopt(_ web: WKWebView, relay: L19GameHapticRelay, pageID: String, navPhase: String?) {
        start()
        show(web)
        guard L19GameKeep.keeps(pageID: pageID, navPhase: navPhase) else { return }
        drop()
        web.configuration.userContentController.addUserScript(L19GamePause.userScript)
        kept = Kept(pageID: pageID, web: web, relay: relay, onScreen: true, account: nil)
    }

    /// `dismantleUIView`: true when the web view is now paused and kept; the caller must then not tear it down.
    /// False for every other web view, which the caller tears down as before.
    func park(_ web: WKWebView, relay: L19GameHapticRelay) -> Bool {
        hide(web)
        guard var entry = kept, entry.web === web else { return false }
        guard L19GameKeep.parks(owned: entry.relay === relay, broken: relay.broken) else {
            kept = nil
            return false
        }
        entry.onScreen = false
        entry.account = Self.account()
        kept = entry
        // The closed shell is gone: nothing may reach it, nothing vibrates while paused.
        relay.play = { _ in }
        relay.nav = { _ in }
        relay.failed = {}
        relay.giveUp = {}
        relay.restarted = { _ in }
        relay.picture?.report = { _, _ in }
        // G7: a paused game counts nothing until it is continued.
        relay.counter?.paused()
        pause(web)
        announce()
        return true
    }

    // MARK: - Called by L19GameShell

    /// A page of the app, e.g. the channel, is in front of the game: it pauses where it is and the phone may dim again.
    /// The web view stays with its shell (not parked), so nothing is rewired. Safe to call twice.
    func cover() {
        guard var entry = kept, entry.onScreen, !entry.covered else { return }
        entry.covered = true
        kept = entry
        hide(entry.web)
        pause(entry.web)
    }

    /// Nothing is in front of the game any more: it goes on from the same point.
    func uncover() {
        guard var entry = kept, entry.onScreen, entry.covered else { return }
        entry.covered = false
        kept = entry
        if runs(entry) { goOn(entry.web) }
        show(entry.web)
    }

    /// The page finished loading. A game left before that (or reloaded after its web process ended) starts out of sight,
    /// so it is paused again: the earlier call reached a page that is gone.
    func loaded(_ web: WKWebView) {
        guard let entry = kept, entry.web === web, !runs(entry) else { return }
        pause(web)
    }

    private func runs(_ entry: Kept) -> Bool {
        L19GameKeep.runs(onScreen: entry.onScreen, covered: entry.covered, appActive: appActive)
    }

    /// Both calls may be repeated: a page that already runs is left as it is.
    private func goOn(_ web: WKWebView) {
        web.setAllMediaPlaybackSuspended(false, completionHandler: nil)
        web.evaluateJavaScript(L19GamePause.resumeCall, completionHandler: nil)
    }

    /// Page first (it records what was playing), then WebKit's own media stop. Both go to the web process in order.
    private func pause(_ web: WKWebView) {
        web.evaluateJavaScript(L19GamePause.pauseCall, completionHandler: nil)
        web.setAllMediaPlaybackSuspended(true, completionHandler: nil)
    }

    // MARK: - Called by L19GameGuard

    /// Runs `then` now, or once the app is active again.
    func whenActive(_ then: @escaping () -> Void) {
        if appActive { then() } else { waiting.append(then) }
    }

    /// The web content process of `web` ended. True when it was the paused game: it is dropped, not reloaded off screen.
    func processEnded(_ web: WKWebView) -> Bool {
        guard let entry = kept, entry.web === web, !entry.onScreen else { return false }
        drop()
        return true
    }

    // MARK: - Dropping

    /// Ends the kept game. A kept web view still on screen is only forgotten: its own dismantle tears it down.
    func drop() {
        guard let entry = kept else { return }
        kept = nil
        announce()
        if !entry.onScreen { Self.tearDown(entry.web, relay: entry.relay) }
    }

    /// Drops the paused game when it failed or the account moved since it was paused.
    private func check() {
        guard let entry = kept, !entry.onScreen else { return }
        if entry.relay.broken || L19GameKeep.accountMoved(parked: entry.account, now: Self.account()) { drop() }
    }

    private func activeChanged(_ active: Bool) {
        appActive = active
        if active { check() }
        // A phone call or another app in front: the game on screen stands still and goes on from the same point.
        if let entry = kept, entry.onScreen, !entry.covered {
            if active { goOn(entry.web) } else { pause(entry.web) }
        }
        updateScreen()
        guard active else { return }
        let ready = waiting
        waiting = []
        ready.forEach { $0() }
    }

    private func memoryWarning() {
        guard let entry = kept, !entry.onScreen else { return }
        drop()
    }

    /// Everything L19WebBox's dismantle does, for every channel (other features add their own), plus the page itself.
    private static func tearDown(_ web: WKWebView, relay: L19GameHapticRelay) {
        relay.started?.end(record: false)
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.pauseAllMediaPlayback(completionHandler: nil)
        web.stopLoading()
        let controller = web.configuration.userContentController
        controller.removeAllScriptMessageHandlers()
        controller.removeAllUserScripts()
        controller.removeAllContentRuleLists()
        // Unloading the page ends its timers, audio and workers even if something still holds the web view.
        web.loadHTMLString("", baseURL: nil)
    }

    private static func account() -> String? {
        CheinData.resolve(L19GamesData.self)?.l19AccountKey
    }

    // MARK: - G4 screen on

    private func show(_ web: WKWebView) {
        shown.insert(ObjectIdentifier(web))
        updateScreen()
    }

    private func hide(_ web: WKWebView) {
        shown.remove(ObjectIdentifier(web))
        updateScreen()
    }

    private func updateScreen() {
        #if os(iOS)
        let on = L19GameKeep.keepsScreenOn(gamesOnScreen: shown.count, appActive: appActive)
        guard on != holdsScreen else { return }
        holdsScreen = on
        UIApplication.shared.isIdleTimerDisabled = on
        #endif
    }

    private func start() {
        guard !started else { return }
        started = true
        CheinPausedGame.shared.attach(
            refresh: { [weak self] in self?.check() },
            end: { [weak self] in self?.drop() }
        )
        #if os(iOS)
        appActive = UIApplication.shared.applicationState == .active
        let center = NotificationCenter.default
        // The keeper lives for the whole app, so the observers reach it through `shared` (no capture of self).
        observers.append(center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { L19GameKeeper.shared.memoryWarning() }
        })
        observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { L19GameKeeper.shared.activeChanged(false) }
        })
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { L19GameKeeper.shared.activeChanged(true) }
        })
        #endif
    }
}
#endif
