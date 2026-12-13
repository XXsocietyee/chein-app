import CheinDesign
import SwiftUI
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
        // An app that ships the games as a folder reference (`games/` or `proto/games/`) is used first;
        // the source-tree lookup covers previews and the simulator.
        let inGames = String(relative.dropFirst("proto/".count))
        for candidate in [relative, inGames] {
            if let url = Bundle.main.resourceURL?.appendingPathComponent(candidate),
               FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return L19Media.locate(relative)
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
    @Environment(\.cheinLang) private var lang

    /// zz-games.js registers every state of these pages as the same full-screen game frame plus a back button.
    var body: some View {
        frame
    }

    private var frame: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            #if canImport(WebKit)
            if let url = L19GameFile.url(for: model.pageID) {
                L19WebBox(url: url)
                    .ignoresSafeArea()
            } else {
                missing
            }
            #else
            missing
            #endif
            gameBack
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.settings)
    }

    private var gameBack: some View {
        // proto.css .gm-back: a 44 pt glass circle, rgba(20,20,24,.55) over blur, 12 pt in, 56 pt down (just under the status bar).
        CheinBackButton { model.leaveGame() }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .background(CheinColor.ground.opacity(0.55), in: Circle())
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
            .clipShape(Circle())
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
                title: L19Games.title(for: model.pageID),
                detail: L19Copy.gameMissing.text(lang),
                actionTitle: L19Copy.back.text(lang),
                action: { model.leaveGame() }
            )
            .frame(maxHeight: CheinSpace.rowHeight * 5)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }
}

#if canImport(WebKit)
#if os(iOS)
private struct L19WebBox: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#elseif os(macOS)
private struct L19WebBox: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: L19WebBox.configuration)
        web.setValue(false, forKey: "drawsBackground")
        web.allowsBackForwardNavigationGestures = false
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return web
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif

private extension L19WebBox {
    static var configuration: WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        // the prototype's iframe allows autoplay + fullscreen
        configuration.mediaTypesRequiringUserActionForPlayback = []
        #if os(iOS)
        configuration.allowsInlineMediaPlayback = true
        #endif
        let script = WKUserScript(
            source: "document.documentElement.classList.add('embedded')",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(script)
        return configuration
    }
}
#endif
