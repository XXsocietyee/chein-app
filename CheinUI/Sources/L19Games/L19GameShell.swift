import CheinDesign
import SwiftUI
import CheinRoute
#if canImport(WebKit)
import WebKit
#endif

enum L19GameFile {
    static func url(for pageID: String) -> URL? {
        let relative: String
        switch pageID {
        case "monopoly": relative = "proto/games/monopoly.html"
        case "city-fog": relative = "proto/games/mist.html"
        // owner 12-12 (decision 22): play-session and orienteering are the embedded theme-world game, never a stand-in page.
        case "orienteering", "play-session": relative = "proto/games/world/index.html"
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

    /// zz-games.js titles (i18n.js English): 城市大富翁 City Monopoly, 城市迷雾 City Mist, 城市定向 City Orienteering.
    static func title(for pageID: String) -> CheinCopy {
        switch pageID {
        case "monopoly": return CheinCopy(zh: "城市大富翁", en: "City Monopoly")
        case "city-fog": return CheinCopy(zh: "城市迷雾", en: "City Mist")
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

struct L19GameShell: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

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

    private var frame: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            #if canImport(WebKit)
            if let url = L19GameFile.url(for: model.pageID) {
                L19WebBox(url: url, launch: launch) { haptic in model.pulse(haptic) }
                    // Both maps draw their first counter under the native back button.
                    .padding(.top, model.pageID == "city-fog" || model.pageID == "monopoly" ? CheinHit.minimum + CheinRadius.s : 0)
                    .ignoresSafeArea()
            } else {
                missing
            }
            #else
            missing
            #endif
            edgeStrip
            HStack(spacing: CheinRadius.xs) {
                gameBack
                if sessionPage != nil {
                    Text(CheinCopy(zh: "本地试玩", en: "Local game").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.xs)
                        .background(.ultraThinMaterial, in: Capsule())
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.settings)
    }

    /// The prototype's velocity swipe-back works over the game iframe. WKWebView swallows touches before SwiftUI sees
    /// them, so a 24 pt leading strip (the stage's edge-swipe start zone) stays SwiftUI-hit-testable above the web view;
    /// touches there drive L19Stage's edge swipe, everywhere else reaches the game.
    private var edgeStrip: some View {
        Color.clear
            .frame(width: CheinSpace.titleToContent)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    private var gameBack: some View {
        // proto.css .gm-back on .glass-btn: a 44 pt glass circle, rgba(20,20,24,.55) over a 20 pt blur, 12 pt in,
        // 56 pt down (just under the status bar), chevron P.icon('back', 20); :active scales to .9 on the glass spring.
        Button {
            model.leaveGame()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.ground.opacity(0.55), in: Circle())
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L19GameBackPress())
        .padding(.leading, CheinRadius.s)
        .accessibilityLabel(Text(L19Copy.back.text(lang)))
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
            L19Empty(
                title: L19GameFile.title(for: model.pageID).text(lang),
                detail: L19Copy.gameMissing.text(lang),
                actionTitle: L19Copy.back.text(lang),
                action: { model.leaveGame() }
            )
            .frame(maxHeight: CheinSpace.rowHeight * 5)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }
}

/// .glass-btn:active{transform:scale(.9)} with the glass spring.
fileprivate struct L19GameBackPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(CheinMotion.glass, value: configuration.isPressed)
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

#if canImport(WebKit)
@MainActor
final class L19GameHapticRelay: NSObject, WKScriptMessageHandler {
    var play: (CheinHaptic) -> Void

    init(play: @escaping (CheinHaptic) -> Void) {
        self.play = play
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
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

#if os(iOS)
private struct L19WebBox: UIViewRepresentable {
    let url: URL
    let launch: String?
    var onHaptic: (CheinHaptic) -> Void = { _ in }

    func makeCoordinator() -> L19GameHapticRelay {
        L19GameHapticRelay(play: onHaptic)
    }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration(relay: context.coordinator, launch: launch))
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.contentInsetAdjustmentBehavior = .never
        // the iframe never rubber-bands; the games scroll their own panels
        web.scrollView.bounces = false
        web.allowsBackForwardNavigationGestures = false
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.play = onHaptic
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: L19GameHapticRelay) {
        // leaving the page removes the iframe in the prototype: sound and timers stop with it
        uiView.pauseAllMediaPlayback(completionHandler: nil)
        uiView.stopLoading()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: L19GameHaptic.channel)
    }
}
#elseif os(macOS)
private struct L19WebBox: NSViewRepresentable {
    let url: URL
    let launch: String?
    var onHaptic: (CheinHaptic) -> Void = { _ in }

    func makeCoordinator() -> L19GameHapticRelay {
        L19GameHapticRelay(play: onHaptic)
    }

    func makeNSView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration(relay: context.coordinator, launch: launch))
        web.setValue(false, forKey: "drawsBackground")
        web.allowsBackForwardNavigationGestures = false
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return web
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.play = onHaptic
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: L19GameHapticRelay) {
        nsView.stopLoading()
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: L19GameHaptic.channel)
    }
}
#endif

private extension L19WebBox {
    static func configuration(relay: L19GameHapticRelay, launch: String?) -> WKWebViewConfiguration {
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
        configuration.userContentController.addUserScript(embedded)
        configuration.userContentController.addUserScript(vibrate)
        if let launch {
            configuration.userContentController.addUserScript(WKUserScript(
                source: launch, injectionTime: .atDocumentEnd, forMainFrameOnly: true
            ))
        }
        configuration.userContentController.add(relay, name: L19GameHaptic.channel)
        return configuration
    }
}
#endif
