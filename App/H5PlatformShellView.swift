import SwiftUI
#if canImport(WebKit)
import UIKit
import WebKit
#endif

/// Platform shell. The close control stays outside the page. No universal script bridge.
/// After the shell request is built, the same request id reads the original install receipt.
struct H5PlatformShellView: View {
    let shellURL: URL?
    let launch: H5LaunchDescription?
    let requestID: String
    let identity: WorkshopInstallIdentity
    let source: any WorkshopOriginalInstallReading
    let onClose: () -> Void
    @State private var flow: H5ShellParentFlow
    /// k60-states #400: a failed install-receipt read is shown with 重试 instead of being swallowed.
    @State private var receiptFailed = false

    init(shellURL: URL?,
         launch: H5LaunchDescription?,
         requestID: String,
         identity: WorkshopInstallIdentity,
         source: any WorkshopOriginalInstallReading,
         onClose: @escaping () -> Void) {
        self.shellURL = shellURL
        self.launch = launch
        self.requestID = requestID
        self.identity = identity
        self.source = source
        self.onClose = onClose
        _flow = State(initialValue: H5ShellParentFlow(requestID: requestID))
    }

    private var request: URLRequest? {
        guard let shellURL, let launch else { return nil }
        return H5ShellLoad.request(shellURL: shellURL, launch: launch)
    }

    var originalReceipt: WorkshopOriginalInstallFact? { flow.receipt }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text("h5.title").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).cyWrapText()
                    .padding(.horizontal, CYSpacing.minTouchTarget + CYSpacing.sm)
                HStack {
                    Button(action: onClose) {
                        Label("action.close", systemImage: "xmark").labelStyle(.iconOnly)
                            .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("h5.close")
                    Spacer()
                }
            }.padding(.horizontal, CYSpacing.sm)
            Divider().overlay(CYColor.borderSubtle)
            if receiptFailed {
                receiptFailure
            }
            if let shellURL, let request {
                H5ShellContainer(request: request, shellURL: shellURL)
            } else {
                CYSkeleton(variant: .detail, label: "h5.launchTicket")
                    .padding(.horizontal, CYSpacing.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("h5.launchTicket.loading")
            }
        }
        .task(id: requestID) { await readReceipt() }
    }

    private var receiptFailure: some View {
        CYSectionFailure {
            Text("h5.receiptFailed")
        } actions: {
            Button { Task { await readReceipt() } } label: { Text("action.retry") }
                .accessibilityIdentifier("h5.receipt.retry")
        }
        .padding(.horizontal, CYSpacing.md)
        .padding(.vertical, CYSpacing.xs)
        .accessibilityIdentifier("h5.receipt.failed")
    }

    /// The shell request is already built. The receipt read uses that same request id.
    private func readReceipt() async {
        guard request != nil else { return }
        var current = flow
        defer { flow = current }
        guard current.open(shellURL: shellURL, launch: launch) != nil else { return }
        do {
            _ = try await current.readOriginalReceipt(identity: identity, source: source)
            receiptFailed = false
        } catch {
            receiptFailed = true
        }
    }
}

#if canImport(WebKit)
private struct H5ShellContainer: UIViewRepresentable {
    let request: URLRequest
    let shellURL: URL
    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.load(request)
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(shellURL: shellURL) }
    final class Coordinator: NSObject, WKNavigationDelegate {
        let shellURL: URL
        init(shellURL: URL) { self.shellURL = shellURL }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url, H5ShellLoad.allowsNavigation(to: url, shellURL: shellURL) else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
#else
private struct H5ShellContainer: View {
    let request: URLRequest
    let shellURL: URL
    var body: some View { CYSkeleton(variant: .detail, label: "h5.launchTicket") }
}
#endif
