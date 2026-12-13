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
        return L19Media.locate(relative)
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
        CheinBackButton { model.leaveGame() }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .background(CheinColor.surface.opacity(0.55), in: Circle())
            .padding(.leading, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .accessibilityLabel(Text(L19Copy.back.text(lang)))
    }

    private var missing: some View {
        L19Empty(
            title: L19Games.title(for: model.pageID),
            detail: L19Copy.gameMissing.text(lang),
            actionTitle: L19Copy.back.text(lang),
            action: { model.leaveGame() }
        )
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
        configuration.mediaTypesRequiringUserActionForPlayback = .all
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
