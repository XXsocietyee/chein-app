import Foundation
import CheinAssets
#if canImport(WebKit)
import WebKit
import ObjectiveC
#endif

/// What the owner's bundled games may load and ask for. Pure, so it is tested without a web view.
enum L19GamePolicy {
    /// Every network load in the game web view is blocked: the games are bundled and must work offline.
    static let blockNetworkRules = #"[{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]"#

    /// The bundled folder that holds the games: the nearest folder named `games` above the game file.
    static func gamesRoot(for file: URL) -> URL? {
        guard file.isFileURL else { return nil }
        var folder = file.standardizedFileURL.deletingLastPathComponent()
        while folder.pathComponents.count > 1 {
            if folder.lastPathComponent == "games" { return folder }
            folder = folder.deletingLastPathComponent()
        }
        return nil
    }

    /// Only file URLs inside the games folder, plus about:, blob: and data:. Everything else is cancelled.
    static func allows(_ url: URL?, gamesRoot: URL?) -> Bool {
        guard let url, let scheme = url.scheme?.lowercased() else { return false }
        switch scheme {
        case "about", "blob", "data":
            return true
        case "file":
            guard let gamesRoot else { return false }
            let root = gamesRoot.standardizedFileURL.path
            let prefix = root.hasSuffix("/") ? root : root + "/"
            return url.standardizedFileURL.path.hasPrefix(prefix)
        default:
            return false
        }
    }

    /// world/index.html loads three.js r128 from cdnjs in its head; the app supplies the same file from the bundle.
    static func usesThree(_ file: URL) -> Bool {
        file.isFileURL && file.standardizedFileURL.path.hasSuffix("/games/world/index.html")
    }

    /// Device orientation and motion (the world's card tilt) only for the bundled game's own main frame.
    static func grantsMotion(frameURL: URL?, isMainFrame: Bool, game: URL) -> Bool {
        guard isMainFrame, let frameURL, frameURL.isFileURL else { return false }
        return frameURL.standardizedFileURL.path == game.standardizedFileURL.path
    }

    /// A game whose web process ended is loaded again. Only a second end soon after that counts as a failure: iOS also ends
    /// the process of a game that waited long in the background, and that may happen many times in one visit.
    static let reloadGap: TimeInterval = 60

    static func mayReload(now: Date, last: Date?) -> Bool {
        guard let last else { return true }
        let gap = now.timeIntervalSince(last)
        return gap < 0 || gap >= reloadGap
    }

    static let threePath = "vendor/three/three.min.js"

    static func vendorURL(_ path: String) -> URL? { CheinVendorFile.url(path) }
}

#if canImport(WebKit)
/// The content rule list that blocks the network, compiled once per launch and shared by every game web view.
@MainActor
enum L19GameRules {
    private static var compiled = false
    private static var list: WKContentRuleList?
    private static var waiting: [(WKContentRuleList?) -> Void] = []

    static func whenReady(_ then: @escaping (WKContentRuleList?) -> Void) {
        if compiled {
            then(list)
            return
        }
        waiting.append(then)
        guard waiting.count == 1 else { return }
        guard let store = WKContentRuleListStore.default() else {
            finish(nil)
            return
        }
        store.compileContentRuleList(
            forIdentifier: "l19-games-offline",
            encodedContentRuleList: L19GamePolicy.blockNetworkRules
        ) { compiledList, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { finish(compiledList) }
            }
        }
    }

    /// A failed compile still loads the game, only without the block.
    private static func finish(_ result: WKContentRuleList?) {
        compiled = true
        list = result
        let ready = waiting
        waiting = []
        ready.forEach { $0(result) }
    }
}

/// three.js r128 from CheinAssets (`vendor/three`), read once.
@MainActor
enum L19GameScripts {
    static let three: String? = CheinVendorFile.text(L19GamePolicy.threePath)
}

/// Navigation and UI delegate of a game web view: keeps it on the bundled files, reloads after a web content crash
/// (L19GamePolicy.mayReload), and reports a failed load (or a second crash at once) so the shell shows its missing view.
/// A delegate the web view already had (load timing, the recovery screen) keeps hearing about finished loads and about
/// the failures this guard could not recover from; it never sees navigations the guard cancelled.
@MainActor
final class L19GameGuard: NSObject, WKNavigationDelegate, WKUIDelegate {
    private static var key: UInt8 = 0

    private let game: URL
    private let root: URL?
    private let load: (WKWebView) -> Void
    private let giveUp: () -> Void
    private let restarted: () -> Void
    private weak var next: WKNavigationDelegate?
    private var finished = false
    private var lastReload: Date?
    private var gaveUp = false

    private init(game: URL, next: WKNavigationDelegate?, load: @escaping (WKWebView) -> Void, giveUp: @escaping () -> Void,
                 restarted: @escaping () -> Void) {
        self.game = game
        self.next = next
        self.root = L19GamePolicy.gamesRoot(for: game)
        self.load = load
        self.giveUp = giveUp
        self.restarted = restarted
    }

    /// Attaches the guard, the network block and (world only) three.js, then loads. `load` gets the web view
    /// passed in so the guard never holds it. `restarted` runs just before a game is loaded again. Set any other
    /// navigation delegate before calling this.
    static func install(on web: WKWebView, game: URL, giveUp: @escaping () -> Void, restarted: @escaping () -> Void,
                        load: @escaping (WKWebView) -> Void) {
        let keeper = L19GameGuard(game: game, next: web.navigationDelegate, load: load, giveUp: giveUp, restarted: restarted)
        objc_setAssociatedObject(web, &L19GameGuard.key, keeper, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        web.navigationDelegate = keeper
        web.uiDelegate = keeper
        let controller = web.configuration.userContentController
        if L19GamePolicy.usesThree(game), let three = L19GameScripts.three {
            controller.addUserScript(WKUserScript(source: three, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        }
        L19GameRules.whenReady { [weak web] list in
            guard let web else { return }
            if let list { web.configuration.userContentController.add(list) }
            load(web)
        }
    }

    private func fail() {
        guard !gaveUp else { return }
        gaveUp = true
        giveUp()
    }

    private static func ignorable(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return true }
        // WebKitErrorFrameLoadInterruptedByPolicyChange: a navigation this guard cancelled
        return error.domain == "WebKitErrorDomain" && error.code == 102
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        decisionHandler(L19GamePolicy.allows(navigationAction.request.url, gamesRoot: root) ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finished = true
        next?.webView?(webView, didFinish: navigation)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard !finished, !Self.ignorable(error) else { return }
        next?.webView?(webView, didFailProvisionalNavigation: navigation, withError: error)
        fail()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard !finished, !Self.ignorable(error) else { return }
        next?.webView?(webView, didFail: navigation, withError: error)
        fail()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // G3: a paused game whose process ended is dropped (L19GameKeeper), not reloaded off screen.
        if L19GameKeeper.shared.processEnded(webView) { return }
        guard L19GamePolicy.mayReload(now: Date(), last: lastReload) else {
            next?.webViewWebContentProcessDidTerminate?(webView)
            fail()
            return
        }
        finished = false
        // In the background iOS would end the new process too: the game loads when the player is back.
        L19GameKeeper.shared.whenActive { [weak self, weak webView] in
            guard let self, let webView, webView.navigationDelegate === self else { return }
            self.lastReload = Date()
            self.restarted()
            self.load(webView)
        }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        nil
    }

    #if os(iOS)
    func webView(
        _ webView: WKWebView,
        requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        let grant = L19GamePolicy.grantsMotion(frameURL: frame.request.url, isMainFrame: frame.isMainFrame, game: game)
        decisionHandler(grant ? .grant : .deny)
    }
    #endif

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.deny)
    }
}
#endif
