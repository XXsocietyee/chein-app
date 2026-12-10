import SwiftUI
import UIKit

/// P0-14 生成式 AI 内容显式标识 (mini-program `utils/aigc-label.js`).
/// - `AIGCLabel`: the mono 「AI 生成」 tag, shown where the content's `publishMode == ai_simple`
///   (topic story header, play title card kicker).
/// - Filing number: `/api/config/features → aigcFilingNo` (≤ 64 chars), shown in About and under the AI draft
///   tool; empty ⇒ nothing rendered. Injected from root composition via `.environment(\.aigcFilingNumber, …)`.
enum AIGCDisclosure {
    /// Mirrors `isAiGenerated(publishMode)`.
    static func isAIGenerated(publishMode: String?) -> Bool {
        publishMode?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "ai_simple"
    }
    /// Mirrors `filingNo`: trimmed, first 64 characters, empty ⇒ nil.
    static func filingNumber(_ raw: String?) -> String? {
        let value = String((raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        return value.isEmpty ? nil : value
    }
}

private struct AIGCFilingNumberKey: EnvironmentKey { static let defaultValue: String? = nil }
/// About sets this so the shared filing line drops 「内容由 AI 生成」. Other screens leave it false.
private struct AIGCFilingOmitsGeneratedPrefixKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var aigcFilingNumber: String? {
        get { self[AIGCFilingNumberKey.self] }
        set { self[AIGCFilingNumberKey.self] = newValue }
    }
    var aigcFilingOmitsGeneratedPrefix: Bool {
        get { self[AIGCFilingOmitsGeneratedPrefixKey.self] }
        set { self[AIGCFilingOmitsGeneratedPrefixKey.self] = newValue }
    }
}

struct AIGCLabel: View {
    var body: some View {
        Label("mpd.aigc.label", systemImage: "sparkles")
            .cyText(.caption, weight: .semibold)
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, CYSpacing.sm).padding(.vertical, CYSpacing.xxs)
            .foregroundStyle(CYColor.textSecondary)
            .background(CYColor.bgSurfaceSubtle, in: Capsule())
            .overlay(Capsule().strokeBorder(CYColor.textTertiary.opacity(0.35), lineWidth: 0.5))
            .accessibilityIdentifier("aigc.label")
    }
}

/// The filing line itself; renders nothing without a number.
/// About paints the trimmed number alone. AI tools keep `mpd.aigc.filing` (「内容由 AI 生成 · 备案号」).
struct AIGCFilingNumberText: View {
    @Environment(\.aigcFilingNumber) private var raw
    @Environment(\.aigcFilingOmitsGeneratedPrefix) private var omitsGeneratedPrefix
    @Environment(\.locale) private var locale
    /// Nil until a presenter that cannot set the environment is identified. About's own navigation title resolves it.
    @State private var onAboutScreen: Bool?

    var body: some View {
        if let number = AIGCDisclosure.filingNumber(raw) {
            // Unconfirmed screens keep the labeled line, so AI tools do not change.
            // Only a positive About detection drops 「内容由 AI 生成」.
            let rawLine = omitsGeneratedPrefix || onAboutScreen == true
            Group {
                if rawLine {
                    Text(verbatim: number)
                } else {
                    Text("mpd.aigc.filing \(number)")
                }
            }
            .cyText(.caption).foregroundStyle(CYColor.textTertiary)
            .textSelection(.enabled)
            .accessibilityIdentifier("aigc.filing")
            .background {
                if !omitsGeneratedPrefix, onAboutScreen != true {
                    AboutFilingScreenProbe(aboutTitle: appLocalized("settingsNative.about.title", locale: locale)) { onAbout in
                        if onAbout { onAboutScreen = true }
                    }
                }
            }
        }
    }
}

/// The filing view is shared, and several about presenters cannot pass a flag.
/// Once this page is visible, its navigation title is the about title only on that screen.
private struct AboutFilingScreenProbe: UIViewControllerRepresentable {
    let aboutTitle: String
    let onAbout: (Bool) -> Void

    func makeUIViewController(context: Context) -> AboutFilingScreenController {
        let controller = AboutFilingScreenController()
        controller.aboutTitle = aboutTitle
        controller.onAbout = onAbout
        return controller
    }

    func updateUIViewController(_ controller: AboutFilingScreenController, context: Context) {
        controller.aboutTitle = aboutTitle
        controller.onAbout = onAbout
    }
}

private final class AboutFilingScreenController: UIViewController {
    var aboutTitle = ""
    var onAbout: ((Bool) -> Void)?
    private var settled = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.accessibilityElementsHidden = true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The bar can still show the previous title for a turn. Decide off the update cycle.
        DispatchQueue.main.async { [weak self] in self?.poll(remaining: 4) }
    }

    private func poll(remaining: Int) {
        guard !settled else { return }
        if isAboutPage {
            settled = true
            onAbout?(true)
            return
        }
        guard remaining > 0 else {
            settled = true
            onAbout?(false)
            return
        }
        DispatchQueue.main.async { [weak self] in self?.poll(remaining: remaining - 1) }
    }

    private var isAboutPage: Bool {
        guard let navigation = navigationController, let top = navigation.topViewController, let topView = top.view,
              view.isDescendant(of: topView) || top === self || top === parent else { return false }
        if Self.contains(topView, "settingsNative.about.appName") { return true }
        let title = top.navigationItem.title ?? navigation.navigationBar.topItem?.title
        return title == aboutTitle
    }

    private static func contains(_ view: UIView, _ identifier: String) -> Bool {
        if view.accessibilityIdentifier == identifier { return true }
        return view.subviews.contains { contains($0, identifier) }
    }
}
