import SwiftUI
#if canImport(WebKit)
import WebKit
#endif
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// HTML5 / WebGL / story / WebXR links play in a sandboxed WKWebView inside native chrome.
/// Close stays on the leading edge. Navigation stays on the submitted host. Pop-ups are refused.
@MainActor struct GameLinkSandboxCover: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let url: URL
    let kind: ExternalGameKind
    var packageRoot: URL? = nil

    var body: some View {
        NavigationStack {
            Group {
                #if canImport(WebKit) && os(iOS)
                GameLinkSandboxWebView(url: url, host: url.host ?? "", packageRoot: packageRoot)
                #else
                ContentUnavailableView(W8Text.t("此环境无法打开网页游戏", "This environment cannot open a web game"), systemImage: "safari")
                #endif
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(W8Text.t("关闭", "Close")) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(verbatim: kind.rawValue + " · " + (packageRoot == nil ? (url.host ?? "") : url.lastPathComponent))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("gameImport.linkHost")
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("gameImport.linkRunner")
    }
}

@MainActor struct GamePackageSandboxCover: View {
    let title: String
    let entry: URL
    let root: URL
    let kind: ExternalGameKind

    var body: some View {
        GameLinkSandboxCover(title: title, url: entry, kind: kind, packageRoot: root)
            .accessibilityIdentifier("gameImport.packageRunner")
    }
}

#if canImport(WebKit) && os(iOS)
@MainActor
final class GameLinkSandboxCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    let host: String
    let packageRoot: URL?
    init(host: String, packageRoot: URL? = nil) {
        self.host = host
        self.packageRoot = packageRoot
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        nil
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.targetFrame != nil, let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        if let root = packageRoot {
            let path = url.standardizedFileURL.path
            let allowed = url.isFileURL && path.hasPrefix(root.standardizedFileURL.path)
            decisionHandler(allowed ? .allow : .cancel)
            return
        }
        guard ExternalGameLinkPolicy.allowsNavigation(to: url, submittedHost: host) else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}

struct GameLinkSandboxWebView: UIViewRepresentable {
    let url: URL
    let host: String
    var packageRoot: URL? = nil

    func makeCoordinator() -> GameLinkSandboxCoordinator { GameLinkSandboxCoordinator(host: host, packageRoot: packageRoot) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = .all
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        if let packageRoot {
            webView.loadFileURL(url, allowingReadAccessTo: packageRoot)
        } else {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif
