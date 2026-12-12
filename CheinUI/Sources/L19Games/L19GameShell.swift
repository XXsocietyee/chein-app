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
        case "orienteering": relative = "proto/games/world/index.html"
        default: return nil
        }
        return L19Media.locate(relative)
    }
}

struct L19GameShell: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        namedState
    }

    @ViewBuilder
    private var namedState: some View {
        switch model.pageID {
        case "monopoly":
            switch model.state {
            case "normal", "place", "place-mine", "place-rival", "claim", "deed", "pay", "challenge", "dice", "dice-win", "dice-lose", "chance", "buyout", "buyout-sent", "offer-in", "wall", "settings", "privacy-off", "my-shops", "rent", "weekly", "season", "season-end", "list", "loading", "empty", "unavailable":
                frame
            default:
                frame
            }
        case "city-fog":
            switch model.state {
            case "normal", "ledger", "walking", "street-done", "loop", "riddles", "pocket", "place", "paused", "settle", "fog-off", "no-location", "loading":
                frame
            default:
                frame
            }
        case "orienteering":
            switch model.state {
            case "normal", "running", "checkpoint", "paused", "done", "loading", "no-location", "not-started":
                frame
            default:
                frame
            }
        default:
            frame
        }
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
