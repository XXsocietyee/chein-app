import CheinRoute
import Foundation
#if canImport(WebKit)
import WebKit
#endif

/// G7 (docs/games/GAME-HOST-1222.md): count starts, finishes and failures of the owner's three city games.
///
/// What is counted, per opening of City Monopoly, City Mist or City Orienteering (orienteering and orient-world are
/// the same game):
/// - started: the web view finished loading the game, or a paused game was continued (`resumed`); once per opening;
/// - finished: the game reached its own end. Mist: the walk result (`endWalk()` shows the `settle` screen).
///   Orienteering: the game's `finale()` (souvenir card, plain finish, Christmas card), once per run. City Monopoly
///   has no end in its code (its `.finish` / `.settle` styles are unused; the `?nav=` arrival is a review state), so
///   it never counts a finish;
/// - failed: the game file did not load, or its web content crashed a second time (`L19GameGuard`); once.
/// Never play-session (its plays have their own moments), Monopoly's review nav states, the fixture world, or a
/// paused game. Only the game key and fixed codes leave this file, through `CheinUsage.data`, which the signed-in app
/// alone registers; the app records nothing without the accepted privacy agreement (`UsageMomentRecorder`).
enum L19GameCount {
    /// The finish watcher's channel. Its one message is `endMessage`: no text, number, place or coordinate.
    static let channel = "cheinGameEnd"
    static let endMessage = "end"
    /// Two finishes of one opening closer together than this count once.
    static let finishGap: TimeInterval = 3

    enum Event: Equatable, Sendable {
        case started(resumed: Bool)
        case finished
        case failed(reason: String)
    }

    /// The game key a page is counted under, or nil when it is not counted.
    static func game(pageID: String, navPhase: String?, fixture: Bool) -> String? {
        guard navPhase == nil, !fixture else { return nil }
        switch pageID {
        case "monopoly": return "monopoly"
        case "city-fog": return "mist"
        case "orienteering", "orient-world": return "orienteering"
        default: return nil
        }
    }

    /// The document-end finish watcher for one counted game; nil for City Monopoly, which has no end.
    static func script(game: String) -> String? {
        switch game {
        case "mist": return page + "('mist');"
        case "orienteering": return page + "('world');"
        default: return nil
        }
    }

    /// True only for the watcher's one fixed message.
    static func isEnd(_ body: Any) -> Bool {
        (body as? String) == endMessage
    }

    /// The counts of one opening (one web view). Pure, so it is tested without a web view.
    struct Run: Equatable, Sendable {
        private(set) var loaded = false
        private(set) var failed = false
        private(set) var paused = false
        private var lastFinish: Date?

        init() {}

        /// The web view finished a load. Only the first counts: the reload after a first crash is the same opening.
        /// A load that finishes while the game is paused counts when it is continued.
        mutating func didLoad() -> Event? {
            let first = !loaded
            loaded = true
            guard first, !paused, !failed else { return nil }
            return .started(resumed: false)
        }

        /// The game failed (`crash` false: the load failed). Counted once, never while paused.
        mutating func didFail(crash: Bool) -> Event? {
            guard !failed else { return nil }
            failed = true
            guard !paused else { return nil }
            return .failed(reason: crash ? "crash" : "load")
        }

        /// The player closed the game and the app keeps it paused: nothing counts until it is continued.
        mutating func didPause() {
            paused = true
        }

        /// The paused game is on screen again: a new opening, started with `resumed` true.
        mutating func didContinue() -> Event? {
            guard paused else { return nil }
            paused = false
            lastFinish = nil
            guard loaded, !failed else { return nil }
            return .started(resumed: true)
        }

        /// The page reported the game's end.
        mutating func didFinish(at now: Date) -> Event? {
            guard loaded, !paused, !failed else { return nil }
            if let lastFinish {
                let gap = now.timeIntervalSince(lastFinish)
                if gap >= 0, gap < L19GameCount.finishGap { return nil }
            }
            lastFinish = now
            return .finished
        }
    }

    /// The finish watcher, called with `mist` or `world`. Tests/GamesTogether runs this same text in the real games.
    /// It never changes what the game does: Mist is only observed; the world game's `finale()` is called as before
    /// and the message goes out after it returned. Without the `cheinGameEnd` handler it installs nothing.
    static let page = #"""
    (function (GAME) {
        'use strict';
        try {
            var hs = window.webkit && window.webkit.messageHandlers, h = hs && hs.cheinGameEnd;
            if (!h || window.__cheinGameEnd) return;
            Object.defineProperty(window, '__cheinGameEnd', {value: true});
            var post = function () { try { h.postMessage('end'); } catch (e) {} };
            if (GAME === 'mist') {
                // endWalk() sets the settle screen and render() writes it to #phone's data-screen: the walk result.
                var phone = document.getElementById('phone');
                if (!phone || typeof MutationObserver !== 'function') return;
                var was = phone.getAttribute('data-screen');
                new MutationObserver(function () {
                    try {
                        var now = phone.getAttribute('data-screen');
                        if (now === 'settle' && was !== 'settle') post();
                        was = now;
                    } catch (e) {}
                }).observe(phone, {attributes: true, attributeFilter: ['data-screen']});
            } else if (GAME === 'world') {
                // Every end of the world game goes through the global finale(); a run (S) counts once.
                var fin = window.finale;
                if (typeof fin !== 'function' || typeof WeakSet !== 'function') return;
                var seen = new WeakSet();
                window.finale = function () {
                    var result = fin.apply(this, arguments);
                    try {
                        var run = typeof S === 'object' && S ? S : null;
                        if (run && !seen.has(run)) { seen.add(run); post(); }
                    } catch (e) {}
                    return result;
                };
            }
        } catch (e) {}
    })
    """#
}

#if canImport(WebKit)
/// Counts one game web view (`L19GameHapticRelay.counter`) and receives `cheinGameEnd` from its main frame.
@MainActor
final class L19GameCounter: NSObject, WKScriptMessageHandler {
    let game: String
    private var run = L19GameCount.Run()
    private var attached = false

    init(game: String) {
        self.game = game
    }

    /// Adds the finish watcher and this handler where the game has an end; call before `L19GameGuard.install`.
    func attach(to configuration: WKWebViewConfiguration) {
        guard let source = L19GameCount.script(game: game) else { return }
        configuration.userContentController.addUserScript(WKUserScript(
            source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true
        ))
        configuration.userContentController.add(self, name: L19GameCount.channel)
        attached = true
    }

    /// `dismantleUIView` / `dismantleNSView`. L19GameKeeper's tear-down removes every handler itself.
    func detach(from controller: WKUserContentController) {
        guard attached else { return }
        attached = false
        controller.removeScriptMessageHandler(forName: L19GameCount.channel)
    }

    func loaded() { send(run.didLoad()) }
    func failed(crash: Bool) { send(run.didFail(crash: crash)) }
    func paused() { run.didPause() }
    func continued() { send(run.didContinue()) }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == L19GameCount.channel, message.frameInfo.isMainFrame, L19GameCount.isEnd(message.body) else { return }
        send(run.didFinish(at: Date()))
    }

    private func send(_ event: L19GameCount.Event?) {
        guard let event, let usage = CheinUsage.data else { return }
        switch event {
        case .started(let resumed): usage.cityGameStarted(game: game, resumed: resumed)
        case .finished: usage.cityGameFinished(game: game)
        case .failed(let reason): usage.cityGameFailed(game: game, reason: reason)
        }
    }
}
#endif
