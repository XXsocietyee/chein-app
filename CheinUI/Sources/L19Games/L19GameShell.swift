import CheinDesign
import SwiftUI
import CheinRoute
#if canImport(WebKit)
import WebKit
#endif

enum L19GameFile {
    /// O6: the game body asks for its file on every render (twice: the web box and the run-close guard). The bundle does
    /// not change at run time, so each page's answer is looked up on disk once.
    private static let lock = NSLock()
    nonisolated(unsafe) private static var resolved: [String: URL?] = [:]

    static func url(for pageID: String) -> URL? {
        lock.lock()
        if let hit = resolved[pageID] {
            lock.unlock()
            return hit
        }
        lock.unlock()
        let found = lookUp(pageID)
        lock.lock()
        resolved[pageID] = .some(found)
        lock.unlock()
        return found
    }

    private static func lookUp(_ pageID: String) -> URL? {
        let relative: String
        switch pageID {
        case "monopoly": relative = "proto/games/monopoly.html"
        case "city-fog": relative = "proto/games/mist.html"
        // owner 12-12 (decision 22): play-session and orienteering are the embedded theme-world game, never a stand-in page.
        // zz-games.js def('orient-world', 'orient'): the theme-world home is the same embedded build.
        case "orienteering", "play-session", "orient-world": relative = "proto/games/world/index.html"
        default: return nil
        }
        // Simulator builds must exercise the same installed files as real devices.
        let inGames = String(relative.dropFirst("proto/".count))
        for candidate in [relative, inGames] {
            if let url = Bundle.main.resourceURL?.appendingPathComponent(candidate),
               FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    /// zz-games.js titles (i18n.js English): 城市大富翁 City Monopoly, 城市定向 City Orienteering; 城市迷雾 is City Fog in the app (#1101).
    static func title(for pageID: String) -> CheinCopy {
        switch pageID {
        case "monopoly": return CheinCopy(zh: "城市大富翁", en: "City Monopoly")
        case "city-fog": return CheinCopy(zh: "城市迷雾", en: "City Fog")
        default: return CheinCopy(zh: "城市定向", en: "City Orienteering")
        }
    }

    static func cover(for pageID: String) -> String {
        switch pageID {
        case "monopoly": return "cover-9914601"
        case "city-fog": return "map-9914601-light"
        default: return "cover-9913601"
        }
    }
}

extension L19Copy {
    /// The game's web process ended and the app loaded the game again: the run started over.
    static let gameRestarted = CheinCopy(zh: "游戏已重新开始", en: "Game restarted")
}

/// 本地试玩 over a game that is not a real play, for the first seconds of a visit. Then the game stands alone as in the approved
/// page: the label lay over the map's name and the pet's name. The list the games are opened from says 本地试玩 too.
private struct L19LocalGameLabel: View {
    @State private var shown = true
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if shown {
            Text(CheinCopy(zh: "本地试玩", en: "Local game").text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs)
                .background(.ultraThinMaterial, in: Capsule())
                .allowsHitTesting(false)
                .transition(.opacity)
                .task {
                    try? await Task.sleep(for: .seconds(4))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.3)) { shown = false }
                }
        }
    }
}

struct L19GameShell: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    @State private var webLive: L19NavLive?
    @State private var command = L19WebCommand()
    @State private var gaveUp = false
    /// The web box (by its id) whose game page has finished loading; until then L19GameLoading may show.
    @State private var drawnBox: String?
    /// City Orienteering only: pauses the game while the channel page is open.
    @ObservedObject private var city = CheinCityShell.shared
    @ObservedObject private var gameBack = L19GameBackState.shared
    /// Whether the channel button may take the 队伍 button's place.
    @ObservedObject private var cityPlay = L19CityPlay.shared

    private var reviewPhase: L19NavPhase? {
        L19NavPhase.of(pageID: model.pageID, state: model.state)
    }

    /// ui-1 team-panel: the three 城市定向 pages are the owner's theme-world game, which has its own navigation in the
    /// Dynamic Island. The app draws no 开始导航, turn-by-turn sheet or island over it; it adds only the 队伍 button.
    private var orientGame: Bool {
        model.pageID == "play-session" || model.pageID == "orienteering" || model.pageID == "orient-world"
    }

    /// City Fog keeps the plain fog map; 城市定向 navigates inside the game. A review nav state wins over whatever the
    /// page just posted (Monopoly).
    private var islandLive: L19NavLive? {
        if model.pageID == "city-fog" || orientGame { return nil }
        if let reviewPhase {
            return L19NavPreset.make(pageID: model.pageID, tn: model.routeParams["tn"], phase: reviewPhase).live(phase: reviewPhase)
        }
        return webLive
    }

    /// The 队伍 button over 城市定向 (B1 / B2), except under the audit overlay. Monopoly and City Fog keep their own HUD.
    /// Only when there is a team to show; the channel button is not affected.
    private var showsTeamPanel: Bool {
        orientGame && !(model.pageID == "play-session" && L19AuditOverlay.applies(model.state))
    }

    /// A play scope with the live team provider, or the review app's sample team. Never on orient-world (the start page):
    /// the button would cover its first card.
    private var hasTeam: Bool {
        if model.pageID == "orient-world" { return false }
        if !CheinData.samplesAllowed {
            return L19PlayScope.from(params: model.routeParams) != nil && CheinData.resolve(L19TeamPanelData.self) != nil
        }
        // The review app's plain state is the theme list: no play, so no team. The team states keep the sample team.
        if model.pageID == "play-session", model.state == "normal" { return false }
        return L19TeamPanelInfo.current(state: model.state).team != nil
    }

    /// The back button lies over the game and there is no bar. Not under the audit overlay (review states of a real play), and
    /// not without a game file: that page keeps the system's bar and back button.
    private var floatsBack: Bool {
        L19GameFile.url(for: model.pageID) != nil && !(model.pageID == "play-session" && L19AuditOverlay.applies(model.state))
    }

    /// The app's own pieces at the top start one row lower, below the back button.
    private var rowInset: CGFloat { floatsBack ? CheinHit.minimum : 0 }

    /// The web box's identity: a new one (another page, nav state or reload) loads again.
    private var webBoxID: String { model.pageID + ":" + (monopolyNav ?? "") + ":\(model.webReloadTick)" }

    private var monopolyNav: String? {
        guard model.pageID == "monopoly", let reviewPhase else { return nil }
        return reviewPhase.rawValue
    }

    /// zz-games.js registers every state of these pages as the same full-screen game frame plus a back button.
    var body: some View {
        frame
    }

    /// v36 world boots at its first theme. Only a local picker/editor selection may override it.
    private var launch: String? {
        guard sessionPage != nil, model.pageID == "play-session",
              model.routeParams["theme"] == model.theme.id, let id = Int(model.theme.id),
              let data = try? JSONEncoder().encode(model.look),
              let json = String(data: data, encoding: .utf8) else { return nil }
        return """
        (() => {
          if (typeof GAMES === 'undefined' || typeof startGame !== 'function' || typeof OVR === 'undefined') return;
          const index = GAMES.findIndex(game => String(game.id) === '\(id)');
          if (index < 0) return;
          const look = \(json);
          PICK = index;
          OVR = {style: look.family, pal: look.palette};
          startGame(GAMES[index]);
        })();
        """
    }

    /// 城市定向 from the games list or the theme-world home, in a signed-in visit: the channel button may stand over the game.
    private var hostsChannel: Bool {
        #if os(iOS)
        sessionPage != nil && CheinCityShellRules.hosts(model.pageID)
        #else
        false
        #endif
    }

    /// Both maps draw their name and first counter where the back button is, so they start below it. 城市定向 fills the screen as
    /// in the approved page: its title row is made for a back button at its left.
    private var barInset: CGFloat {
        model.pageID == "city-fog" || model.pageID == "monopoly" ? CheinHit.minimum + CheinRadius.s : 0
    }

    private var frame: some View {
        game
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // VoiceOver reads the back button over the game (L19RunClose) before the whole game page.
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(-1)
            .cheinGround(.settings)
            .modifier(L19RunClose(running: L19GameFile.url(for: model.pageID) != nil, message: L19Copy.localRunLost,
                                  asks: gaveUp || L19GameKeep.asksBeforeClose(pageID: model.pageID, navPhase: monopolyNav),
                                  floats: floatsBack, gameHasBack: orientGame && gameBack.now.ownBack && !gaveUp))
            #if os(iOS)
            .toolbar(floatsBack ? .hidden : .automatic, for: .navigationBar)
            #endif
            // zzz-1219c-play-menu.js: team-pos / board / station open their sheet on arrival (the 队伍 sheet owns the rest).
            .task(id: model.state) { model.openPlayMenuState() }
            // A game that gave up must not keep the next game of the same shell on the "missing" page.
            .onChange(of: model.pageID) { gaveUp = false }
            .onChange(of: city.held) { runGame() }
    }

    /// The game pauses while a page of the app is in front of it (`cheinHoldsCityGame`) and goes on from the same point.
    private func runGame() {
        #if canImport(WebKit)
        if city.held {
            L19GameKeeper.shared.cover()
        } else {
            L19GameKeeper.shared.uncover()
        }
        #endif
    }

    private var game: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            #if canImport(WebKit)
            if let url = L19GameFile.url(for: model.pageID), !gaveUp {
                // Behind the status bar: the games' own black, so no strip shows above the maps.
                Color.black.ignoresSafeArea()
                let box = webBoxID
                L19WebBox(url: url, launch: launch, navPhase: monopolyNav, command: command, onHaptic: { model.pulse($0) }, onNav: { webLive = $0 },
                          onFailure: { model.webGameFailed() }, onGiveUp: { gaveUp = true }, onDrawn: { drawnBox = box },
                          onRestart: { gameRestarted(ran: $0) }, pageID: model.pageID,
                          pictureGame: L19GamePicture.game(for: model.pageID), onPicture: { model.report($0, haptic: $1) })
                    .padding(.top, barInset)
                    .ignoresSafeArea()
                    .cheinFrameMeter(.web)
                    .id(model.pageID + ":" + (monopolyNav ?? "") + ":\(model.webReloadTick)")
                if drawnBox != box {
                    L19GameLoading()
                        .id(box)
                }
            } else {
                missing
            }
            #else
            missing
            #endif
            if let reviewPhase, !orientGame, L19NavPhase.showsSheet(pageID: model.pageID, state: model.state) {
                let preset = L19NavPreset.make(pageID: model.pageID, tn: model.routeParams["tn"], phase: reviewPhase)
                L19TurnSheet(phase: reviewPhase, preset: preset, onEnd: endNav, onBegin: beginNav, onResume: resumeNav)
            }
            if model.pageID == "play-session", L19AuditOverlay.applies(model.state) {
                L19AuditOverlay()
            }
            if let islandLive {
                L19NavIsland(live: islandLive, onPause: pauseNav, onHint: hintNav)
                    .frame(maxWidth: .infinity)
                    .padding(.top, rowInset)
            }
            if showsTeamPanel {
                // ui-1 team-panel: one round 队伍 button bottom leading and one sheet (L19TeamPanel.swift). Replaces the
                // 开始导航 pill, the glass 广播 pill and the 更多 pill that repeated the game's own tools.
                if hostsChannel, L19CityCornerRules.draws(hasTeam: hasTeam, available: cityPlay.available, playSwitch: cityPlay.playSwitch) {
                    L19CityCorner(pageID: model.pageID, showsTeam: hasTeam)
                } else if hasTeam {
                    L19TeamPanelOverlay()
                }
            }
            if sessionPage != nil {
                L19LocalGameLabel()
                    .padding(.leading, CheinRadius.s)
                    .padding(.top, rowInset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The game loads again after its web process ended: the spinner may show again, and the player hears that the run
    /// started over. Nothing is said when the game had not been on screen yet.
    private func gameRestarted(ran: Bool) {
        drawnBox = nil
        guard ran else { return }
        model.report(L19Copy.gameRestarted, haptic: .warning)
    }

    private func endNav() {
        model.show("normal")
        model.report(CheinCopy(zh: "导航已结束", en: "Navigation ended"))
    }

    private func beginNav() {
        model.pulse(.success)
        model.show(model.pageID == "orienteering" ? "running" : "normal")
    }

    private func resumeNav() {
        model.show("nav")
    }

    private func pauseNav() {
        if let reviewPhase {
            if reviewPhase == .paused {
                model.show("nav")
                model.report(CheinCopy(zh: "继续导航", en: "Resume navigation"))
            } else if reviewPhase != .arrive {
                model.show("nav-paused")
                model.report(CheinCopy(zh: "导航已暂停", en: "Navigation paused"), haptic: .warning)
            }
        } else {
            command.run(L19GameNav.pauseScript)
        }
    }

    /// The game's own hint. In English the island offers 提示 only when the game sent an English hint.
    private func hintNav() {
        let zh = islandLive?.hint ?? ""
        let en = islandLive?.hintEn ?? ""
        let text = CheinCopy(zh: zh.isEmpty ? "沿路线继续" : zh, en: en)
        guard !text.text(lang).isEmpty else { return }
        model.report(text)
    }

    /// Without the bundled game file, show the play platform's card art for that mode
    /// (zz-platform.js: monopoly cover-9914601, orient cover-9913601, mist map-9914601-light).
    private var missing: some View {
        ZStack(alignment: .bottom) {
            L19Photo(name: L19GameFile.cover(for: model.pageID))
                .ignoresSafeArea()
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.35),
                    .init(color: CheinColor.settingsGround.opacity(0.92), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            // No height cap: at AX5 the card scrolls instead of being cut.
            ViewThatFits(in: .vertical) {
                missingCard
                ScrollView { missingCard }
            }
        }
    }

    private var missingCard: some View {
        L19Empty(
            title: L19GameFile.title(for: model.pageID).text(lang),
            detail: (gaveUp ? L19Copy.gameFailed : L19Copy.gameMissing).text(lang),
            actionTitle: (gaveUp ? L19Copy.retry : L19Copy.back).text(lang),
            // The game never ran: 返回 leaves quietly.
            action: { if gaveUp { gaveUp = false; drawnBox = nil } else { model.back(quietly: true) } }
        )
        .padding(.bottom, CheinSpace.sectionTop)
    }
}

/// The games call `navigator.vibrate(ms | [ms, gap, ms])` for their haptics (world: vibrate(8) charge taps,
/// vibrate(10) pokes, [8, 40, 8] shakes, vibrate(80) wrong answers). WKWebView has no vibrate, so a shim posts
/// the pattern to `cheinHaptic` and it plays as the nearest CheinHaptic.
enum L19GameHaptic {
    static let channel = "cheinHaptic"

    static let shim = """
    (function(){var w=window.webkit,h=w&&w.messageHandlers&&w.messageHandlers.cheinHaptic;if(!h)return;\
    var f=function(p){try{var a=Array.isArray(p)?p:[p];h.postMessage(a.map(function(x){return Number(x)||0;}));}catch(e){}return true;};\
    try{Object.defineProperty(Navigator.prototype,'vibrate',{value:f,configurable:true,writable:true});}catch(e){try{navigator.vibrate=f;}catch(e2){}}})();
    """

    static func haptic(for pattern: [Double]) -> CheinHaptic? {
        // even entries vibrate, odd entries are gaps
        let pulses: [Double] = pattern.enumerated().compactMap { (pair: (offset: Int, element: Double)) -> Double? in
            if pair.offset % 2 == 0, pair.element > 0 { return pair.element }
            return nil
        }
        guard let longest = pulses.max() else { return nil }
        if pulses.count >= 3 { return .success }
        if pulses.count == 2 { return .rigid }
        if longest >= 60 { return .error }
        if longest >= 40 { return .heavy }
        if longest > 12 { return .medium }
        if longest > 8 { return .light }
        return .selection
    }
}

@MainActor
final class L19WebCommand {
    var run: (String) -> Void = { _ in }
}

#if canImport(WebKit)
@MainActor
final class L19GameHapticRelay: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var play: (CheinHaptic) -> Void
    var nav: (L19NavLive?) -> Void
    /// O6 `game.start`: the web box is made → the game page finished loading.
    var started: CheinPerfInterval?
    /// O5: the game's web content crashed or the game file failed to load. Called once per load.
    var failed: () -> Void = {}
    /// G3: L19GameGuard gave up on this game. Goes through the relay so a continued game reaches the current shell.
    var giveUp: () -> Void = {}
    /// G3: this game failed once; it is never kept (L19GameKeeper).
    private(set) var broken = false
    /// The game page finished loading: the shell's loading spinner goes (L19GameLoading).
    var drawn: () -> Void = {}
    /// The game is loaded again after its web process ended; true when it had been on screen before.
    var restarted: (Bool) -> Void = { _ in }
    private(set) var finished = false
    /// G1/G2: share or save a game picture (L19GamePicture.swift); nil where the page gets no picture script.
    var picture: L19GamePictureRelay?
    /// G7: counts starts, finishes and failures (L19GameCount.swift); nil where the page is not counted.
    var counter: L19GameCounter?
    private var reported = false

    init(play: @escaping (CheinHaptic) -> Void, nav: @escaping (L19NavLive?) -> Void) {
        self.play = play
        self.nav = nav
    }

    private func fail(_ error: Error?) {
        if let error = error as NSError?, error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return }
        broken = true
        counter?.failed(crash: error == nil)
        guard !reported else { return }
        reported = true
        failed()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        reported = false
        finished = true
        drawn()
        started?.end()
        counter?.loaded()
        L19GameKeeper.shared.loaded(webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        started?.end(record: false)
        fail(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        started?.end(record: false)
        fail(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // A crashed game is never left as a black screen: the shell offers reload or save and exit.
        fail(nil)
    }

    /// L19GameGuard, just before it loads the game again: nothing the ended page said about itself counts any more.
    func restart() {
        let ran = finished
        finished = false
        nav(nil)
        L19GameBackState.shared.show(L19GameChrome())
        restarted(ran)
    }

    /// A continued game is already drawn: says so on the next turn of the main queue, never during a SwiftUI update.
    func drawnIfFinished() {
        guard finished else { return }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.drawn() }
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == L19GameNav.channel {
            nav(L19NavLive.decode(message.body))
            return
        }
        guard message.name == L19GameHaptic.channel else { return }
        let values: [Double]
        if let list = message.body as? [NSNumber] {
            values = list.map { $0.doubleValue }
        } else if let one = message.body as? NSNumber {
            values = [one.doubleValue]
        } else {
            values = []
        }
        if let haptic = L19GameHaptic.haptic(for: values) { play(haptic) }
    }
}

/// O6: the first embedded game paid for WebKit's process launch (web content, networking, GPU) and a cold read of the
/// 1.5 MB game page. After launch settles, one off-screen web view loads an empty page so those processes are up, and
/// the game files are read once off the main thread so they are in the file cache. Nothing is shown or changed.
public enum L19GameWarmup {
    @MainActor private static var warm: WKWebView?

    @MainActor
    public static func schedule(after delay: TimeInterval = 1.5) {
        guard warm == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            MainActor.assumeIsolated {
                guard warm == nil else { return }
                let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
                web.loadHTMLString("<html></html>", baseURL: nil)
                warm = web
            }
            let files = ["play-session", "monopoly", "city-fog"].compactMap { L19GameFile.url(for: $0) }
            DispatchQueue.global(qos: .utility).async {
                for file in files { _ = try? Data(contentsOf: file, options: .mappedIfSafe).count }
            }
        }
    }
}

@MainActor
private func l19LoadGame(_ web: WKWebView, url: URL, navPhase: String?) {
    var target = url
    if let navPhase, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
        parts.queryItems = [URLQueryItem(name: "nav", value: navPhase)]
        if let next = parts.url { target = next }
    }
    web.loadFileURL(target, allowingReadAccessTo: url.deletingLastPathComponent())
}

@MainActor
private func l19Bind(_ web: WKWebView, command: L19WebCommand) {
    command.run = { [weak web] script in
        web?.evaluateJavaScript(script, completionHandler: nil)
    }
}

#if os(iOS)
private struct L19WebBox: UIViewRepresentable {
    let url: URL
    let launch: String?
    var navPhase: String?
    var command: L19WebCommand
    var onHaptic: (CheinHaptic) -> Void
    var onNav: (L19NavLive?) -> Void
    var onFailure: () -> Void = {}
    var onGiveUp: () -> Void = {}
    var onDrawn: () -> Void = {}
    var onRestart: (Bool) -> Void = { _ in }
    /// The page in the web view: which game pauses on close (L19GameKeep) and whose map button opens Apple Maps (L19GameMaps).
    var pageID = ""
    var pictureGame: String? = nil
    var onPicture: (CheinCopy, CheinHaptic?) -> Void = { _, _ in }

    func makeCoordinator() -> L19GameHapticRelay {
        // G3: the paused game's relay when this page continues it (L19GameKeeper), so nothing is rewired in WebKit.
        let relay = L19GameKeeper.shared.relay(for: pageID, navPhase: navPhase) ?? L19GameHapticRelay(play: onHaptic, nav: onNav)
        relay.play = onHaptic
        relay.nav = onNav
        relay.failed = onFailure
        relay.giveUp = onGiveUp
        relay.drawn = onDrawn
        relay.restarted = onRestart
        // G7: a continued game keeps its own counter.
        if relay.counter == nil, let game = L19GameCount.game(pageID: pageID, navPhase: navPhase, fixture: L19FixtureWorld.active) {
            relay.counter = L19GameCounter(game: game)
        }
        // A continued game keeps its own picture relay: that one is wired into its web view.
        if let pictureGame, relay.picture == nil { relay.picture = L19GamePictureRelay(game: pictureGame, report: onPicture) }
        relay.picture?.report = onPicture
        return relay
    }

    func makeUIView(context: Context) -> WKWebView {
        // G3: continue the paused game where it was, without a reload.
        if let paused = L19GameKeeper.shared.resume(relay: context.coordinator) {
            l19Bind(paused, command: command)
            L19GameBackRelay.continued(paused)
            context.coordinator.drawnIfFinished()
            return paused
        }
        context.coordinator.started = CheinPerf.begin(.startGame)
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration(relay: context.coordinator, launch: launch, navPhase: navPhase))
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.contentInsetAdjustmentBehavior = .never
        // A bar would dim the game's own first row (title, sound, music, bag).
        if #available(iOS 26.0, *) { web.scrollView.topEdgeEffect.isHidden = true }
        // the iframe never rubber-bands; the games scroll their own panels
        web.scrollView.bounces = false
        web.allowsBackForwardNavigationGestures = false
        // The guard forwards to the relay, so the relay must be the delegate before it is installed.
        web.navigationDelegate = context.coordinator
        L19GameMapsRelay.attach(to: web.configuration.userContentController, pageID: pageID)
        L19GameBackRelay.attach(to: web.configuration.userContentController, pageID: pageID)
        L19GameKeeper.shared.adopt(web, relay: context.coordinator, pageID: pageID, navPhase: navPhase)
        L19GameGuard.install(on: web, game: url, giveUp: { [weak relay = context.coordinator] in relay?.giveUp() },
                            restarted: { [weak relay = context.coordinator] in relay?.restart() }) { [url, navPhase] in
            l19LoadGame($0, url: url, navPhase: navPhase)
        }
        l19Bind(web, command: command)
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.play = onHaptic
        context.coordinator.nav = onNav
        context.coordinator.failed = onFailure
        context.coordinator.giveUp = onGiveUp
        context.coordinator.drawn = onDrawn
        context.coordinator.restarted = onRestart
        context.coordinator.picture?.report = onPicture
        l19Bind(uiView, command: command)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: L19GameHapticRelay) {
        coordinator.started?.end(record: false)
        // G3: a closed city game is paused and kept (L19GameKeeper), not torn down.
        if L19GameKeeper.shared.park(uiView, relay: coordinator) { return }
        // leaving the page removes the iframe in the prototype: sound and timers stop with it
        uiView.pauseAllMediaPlayback(completionHandler: nil)
        uiView.stopLoading()
        let controller = uiView.configuration.userContentController
        controller.removeScriptMessageHandler(forName: L19GameHaptic.channel)
        controller.removeScriptMessageHandler(forName: L19GameNav.channel)
        L19GameMapsRelay.detach(from: controller)
        L19GameBackRelay.detach(from: controller)
        if coordinator.picture != nil { controller.removeScriptMessageHandler(forName: L19GamePicture.channel) }
        coordinator.counter?.detach(from: controller)
    }
}
#elseif os(macOS)
private struct L19WebBox: NSViewRepresentable {
    let url: URL
    let launch: String?
    var navPhase: String?
    var command: L19WebCommand
    var onHaptic: (CheinHaptic) -> Void
    var onNav: (L19NavLive?) -> Void
    var onFailure: () -> Void = {}
    var onGiveUp: () -> Void = {}
    var onDrawn: () -> Void = {}
    var onRestart: (Bool) -> Void = { _ in }
    /// The page in the web view: which game pauses on close (L19GameKeep) and whose map button opens Apple Maps (L19GameMaps).
    var pageID = ""
    /// G1/G2 are iPhone only; the shared call site passes them here too.
    var pictureGame: String? = nil
    var onPicture: (CheinCopy, CheinHaptic?) -> Void = { _, _ in }

    func makeCoordinator() -> L19GameHapticRelay {
        // G3: the paused game's relay when this page continues it (L19GameKeeper), so nothing is rewired in WebKit.
        let relay = L19GameKeeper.shared.relay(for: pageID, navPhase: navPhase) ?? L19GameHapticRelay(play: onHaptic, nav: onNav)
        relay.play = onHaptic
        relay.nav = onNav
        relay.failed = onFailure
        relay.giveUp = onGiveUp
        relay.drawn = onDrawn
        relay.restarted = onRestart
        if relay.counter == nil, let game = L19GameCount.game(pageID: pageID, navPhase: navPhase, fixture: L19FixtureWorld.active) {
            relay.counter = L19GameCounter(game: game)
        }
        return relay
    }

    func makeNSView(context: Context) -> WKWebView {
        if let paused = L19GameKeeper.shared.resume(relay: context.coordinator) {
            l19Bind(paused, command: command)
            L19GameBackRelay.continued(paused)
            context.coordinator.drawnIfFinished()
            return paused
        }
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration(relay: context.coordinator, launch: launch, navPhase: navPhase))
        web.setValue(false, forKey: "drawsBackground")
        web.allowsBackForwardNavigationGestures = false
        // The guard forwards to the relay, so the relay must be the delegate before it is installed.
        web.navigationDelegate = context.coordinator
        L19GameMapsRelay.attach(to: web.configuration.userContentController, pageID: pageID)
        L19GameBackRelay.attach(to: web.configuration.userContentController, pageID: pageID)
        L19GameKeeper.shared.adopt(web, relay: context.coordinator, pageID: pageID, navPhase: navPhase)
        L19GameGuard.install(on: web, game: url, giveUp: { [weak relay = context.coordinator] in relay?.giveUp() },
                            restarted: { [weak relay = context.coordinator] in relay?.restart() }) { [url, navPhase] in
            l19LoadGame($0, url: url, navPhase: navPhase)
        }
        l19Bind(web, command: command)
        return web
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.play = onHaptic
        context.coordinator.nav = onNav
        context.coordinator.failed = onFailure
        context.coordinator.giveUp = onGiveUp
        context.coordinator.drawn = onDrawn
        context.coordinator.restarted = onRestart
        l19Bind(nsView, command: command)
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: L19GameHapticRelay) {
        if L19GameKeeper.shared.park(nsView, relay: coordinator) { return }
        nsView.stopLoading()
        let controller = nsView.configuration.userContentController
        controller.removeScriptMessageHandler(forName: L19GameHaptic.channel)
        controller.removeScriptMessageHandler(forName: L19GameNav.channel)
        L19GameMapsRelay.detach(from: controller)
        L19GameBackRelay.detach(from: controller)
        coordinator.counter?.detach(from: controller)
    }
}
#endif

private extension L19WebBox {
    static func configuration(relay: L19GameHapticRelay, launch: String?, navPhase: String?) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        // the prototype's iframe allows autoplay + fullscreen
        configuration.mediaTypesRequiringUserActionForPlayback = []
        #if os(iOS)
        configuration.allowsInlineMediaPlayback = true
        #endif
        // the games keep their coach marks, sound and progress in localStorage across visits
        configuration.websiteDataStore = .default()
        let embedded = WKUserScript(
            source: "document.documentElement.classList.add('embedded')",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        let vibrate = WKUserScript(
            source: L19GameHaptic.shim,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        let bridge = WKUserScript(
            source: L19GameNav.shim,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(embedded)
        configuration.userContentController.addUserScript(vibrate)
        configuration.userContentController.addUserScript(bridge)
        if let navPhase {
            configuration.userContentController.addUserScript(WKUserScript(
                source: L19GameNav.phaseScript(navPhase),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if let launch {
            configuration.userContentController.addUserScript(WKUserScript(
                source: launch, injectionTime: .atDocumentEnd, forMainFrameOnly: true
            ))
        }
        configuration.userContentController.add(relay, name: L19GameHaptic.channel)
        configuration.userContentController.add(relay, name: L19GameNav.channel)
        relay.picture?.attach(to: configuration)
        relay.counter?.attach(to: configuration)
        return configuration
    }
}
#endif
