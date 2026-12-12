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
        var directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for _ in 0..<8 {
            let candidate = directory.appendingPathComponent(relative)
            if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            directory.deleteLastPathComponent()
        }
        return nil
    }
}

struct L19GameShell: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .topLeading) {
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
            CheinBackButton { model.leaveGame() }
                .background(.ultraThinMaterial, in: Circle())
                .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.content)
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
        web.backgroundColor = .clear
        web.scrollView.contentInsetAdjustmentBehavior = .never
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
