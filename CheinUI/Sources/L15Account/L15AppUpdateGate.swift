import CheinAssets
import CheinDesign
import Combine
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// st-update (ui-1 12-22, design ui1-settings D1 「需要更新」).
//
// The server stops serving an old version with HTTP 426 (or business code 426). Core's `URLSessionTransport`
// classifies every answer (`Core/AppUpdateRequiredSignal.swift`) and posts one of two notifications by name; this file
// listens for them, so CheinUI never imports Core. A walk's screens post a "hold" while they are on screen: the cover
// waits until the player leaves them, and nothing about the walk or its track is touched.
//
// The cover is its own window above the main one (and above any sheet or cover the app has open), so it can always
// appear, never stacks (one window at most) and has no close: its only action opens the App Store page.

/// Notification names shared with Core and with the walk screens. Plain strings so no module imports another.
public enum L15AppUpdateSignal {
    /// Core: a response said this version is no longer served.
    public static let required = Notification.Name("chein.appUpdate.required")
    /// Core: a later request succeeded.
    public static let cleared = Notification.Name("chein.appUpdate.cleared")
    /// A walk screen: `userInfo["holder"]` (String, unique per screen) and `userInfo["on"]` (Bool).
    public static let hold = Notification.Name("chein.appUpdate.hold")
}

/// The rule, as a plain value so it can be tested without UIKit.
public struct L15AppUpdateState: Equatable, Sendable {
    public private(set) var required = false
    public private(set) var holders: Set<String> = []

    public init() {}

    /// The cover is up only while the server refuses this version and no walk screen is on screen.
    public var showsCover: Bool { required && holders.isEmpty }

    public mutating func serverRefusedVersion() { required = true }
    public mutating func requestSucceeded() { required = false }
    public mutating func hold(_ holder: String, on: Bool) {
        if on { holders.insert(holder) } else { holders.remove(holder) }
    }
}

@MainActor
public final class L15AppUpdateGate: ObservableObject {
    public static let shared = L15AppUpdateGate()

    @Published public private(set) var state = L15AppUpdateState()
    private var observers: [NSObjectProtocol] = []

    public init(center: NotificationCenter = .default) {
        self.center = center
        // queue nil: the block runs on the posting thread (Core posts on the main queue, screens post from views),
        // so tests and the app see the new state at once; anything posted elsewhere hops to the main actor.
        observers = [
            center.addObserver(forName: L15AppUpdateSignal.required, object: nil, queue: nil) { [weak self] _ in
                Self.onMain { self?.state.serverRefusedVersion() }
            },
            center.addObserver(forName: L15AppUpdateSignal.cleared, object: nil, queue: nil) { [weak self] _ in
                Self.onMain { self?.state.requestSucceeded() }
            },
            center.addObserver(forName: L15AppUpdateSignal.hold, object: nil, queue: nil) { [weak self] note in
                guard let holder = note.userInfo?["holder"] as? String, let on = note.userInfo?["on"] as? Bool else { return }
                Self.onMain { self?.state.hold(holder, on: on) }
            },
        ]
    }

    private let center: NotificationCenter

    nonisolated private static func onMain(_ work: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { work() }
        } else {
            Task { @MainActor in work() }
        }
    }

    deinit {
        observers.forEach(center.removeObserver)
    }
}

extension L15AppUpdateGate {
    /// The store page from Info.plist `QuestifyAppStoreID` (digits only). Without one the App Store app opens on its
    /// front page, where 更新 is one tap away (see the PR: the real id is an owner value).
    nonisolated static func storeURL(appStoreID raw: String?) -> URL? {
        let id = (raw ?? "").trimmingCharacters(in: .whitespaces)
        if !id.isEmpty, id.count <= 12, id.allSatisfy(\.isASCIIDigit) {
            return URL(string: "itms-apps://apps.apple.com/app/id\(id)")
        }
        return URL(string: "itms-apps://apps.apple.com/")
    }

    nonisolated static var storeURL: URL? {
        storeURL(appStoreID: Bundle.main.object(forInfoDictionaryKey: "QuestifyAppStoreID") as? String)
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}

// MARK: - Cover

/// D1: the night photo, 「需要更新」, 「当前版本已停止支持」, one white button. No close.
public struct L15AppUpdateCover: View {
    let lang: CheinLang
    let open: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var viewport: CGFloat = 0

    public init(lang: CheinLang, open: @escaping () -> Void) {
        self.lang = lang
        self.open = open
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: CheinSpace.sectionTop)
                VStack(alignment: .leading, spacing: L15AppUpdateMetrics.subtitleGap) {
                    Text(L15AppUpdateCopy.title.text(lang))
                        .font(.chein(.largeTitle, weight: .heavy))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L15AppUpdateCopy.detail.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary.opacity(L15AppUpdateMetrics.detailOpacity))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, L15AppUpdateMetrics.textSide)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // D1 .ut bottom 122 = the button (52) + the foot's 30 bottom padding + 40 between them.
                .padding(.bottom, L15AppUpdateMetrics.textToButton)
                CheinButton(L15AppUpdateCopy.action.text(lang), identifier: "appUpdate.openStore", action: open)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, L15AppUpdateMetrics.footBottom)
            }
            .frame(maxWidth: .infinity, minHeight: viewport, alignment: .bottom)
        }
        .scrollBounceBehavior(.basedOnSize)
        // The scroll view's own height (no GeometryReader): content fills it and sits at the bottom; taller
        // content (accessibility sizes) scrolls.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
        .background {
            ZStack {
                CheinColor.ground
                CheinPicture("fe-night.jpg")
                // Increase Contrast and accessibility text sizes: the photo is darkened under the text.
                if contrast == .increased || typeSize.isAccessibilitySize {
                    CheinColor.ground.opacity(L15AppUpdateMetrics.scrim)
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("appUpdate.cover")
    }
}

enum L15AppUpdateCopy {
    static let title = CheinCopy(zh: "需要更新", en: "Update required")
    static let detail = CheinCopy(zh: "当前版本已停止支持", en: "This version is no longer supported")
    static let action = CheinCopy(zh: "前往 App Store 更新", en: "Update on the App Store")
}

/// D1 measurements (ui1-settings/index.html `.ut`, `.foot`).
enum L15AppUpdateMetrics {
    static let textSide: CGFloat = 24
    static let subtitleGap: CGFloat = 8
    static let textToButton: CGFloat = 40
    static let footBottom: CGFloat = 30
    /// `#d1d1d6` on black ≈ white at 82 %.
    static let detailOpacity: Double = 0.82
    static let scrim: Double = 0.55
}

// MARK: - Presentation

extension View {
    /// Attach once at the app root (Shared entries: App/QuestifyApp.swift). Shows `L15AppUpdateCover` in its own
    /// window whenever `L15AppUpdateGate.shared.state.showsCover` is true.
    public func cheinAppUpdateCover(lang: CheinLang) -> some View {
        modifier(L15AppUpdateCoverHost(lang: lang))
    }

    /// For a screen of a running walk: the cover waits while it is on screen. `holder` must be unique per screen.
    public func cheinAppUpdateHold(_ holder: String, active: Bool = true) -> some View {
        modifier(L15AppUpdateHold(holder: holder, active: active))
    }
}

private struct L15AppUpdateHold: ViewModifier {
    let holder: String
    let active: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: active, initial: true) { _, on in post(on) }
            .onDisappear { post(false) }
    }

    private func post(_ on: Bool) {
        NotificationCenter.default.post(name: L15AppUpdateSignal.hold, object: nil, userInfo: ["holder": holder, "on": on])
    }
}

private struct L15AppUpdateCoverHost: ViewModifier {
    let lang: CheinLang
    @ObservedObject private var gate = L15AppUpdateGate.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .onChange(of: gate.state.showsCover, initial: true) { _, shows in
                #if canImport(UIKit)
                L15AppUpdateWindow.shared.sync(shows: shows, lang: lang, animated: !reduceMotion)
                #endif
            }
            .onChange(of: lang) { _, next in
                #if canImport(UIKit)
                L15AppUpdateWindow.shared.relabel(lang: next)
                #endif
            }
    }
}

#if canImport(UIKit)
/// One window at most, so the cover is shown once and never stacked. It sits above the main window's sheets and
/// covers and above the celebration window (`alert - 1`), below the permission primer and system alerts.
@MainActor
final class L15AppUpdateWindow {
    static let shared = L15AppUpdateWindow()
    private var window: UIWindow?
    private var controller: UIHostingController<L15AppUpdateCover>?

    func sync(shows: Bool, lang: CheinLang, animated: Bool) {
        if shows {
            guard window == nil else { return }
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
            // The cover never becomes the key window, so a keyboard that is up would stay over its button.
            scene.windows.forEach { $0.endEditing(true) }
            let controller = UIHostingController(rootView: Self.cover(lang))
            controller.view.backgroundColor = .clear
            controller.overrideUserInterfaceStyle = .dark
            controller.view.accessibilityViewIsModal = true
            let window = UIWindow(windowScene: scene)
            window.rootViewController = controller
            window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue - 0.5)
            window.backgroundColor = .clear
            window.alpha = animated ? 0 : 1
            window.isHidden = false
            self.window = window
            self.controller = controller
            if animated { UIView.animate(withDuration: 0.25) { window.alpha = 1 } }
            UIAccessibility.post(notification: .screenChanged, argument: controller.view)
        } else if let window {
            self.window = nil
            controller = nil
            let finish = { window.isHidden = true; window.rootViewController = nil }
            if animated {
                UIView.animate(withDuration: 0.2, animations: { window.alpha = 0 }, completion: { _ in finish() })
            } else {
                finish()
            }
        }
    }

    func relabel(lang: CheinLang) {
        controller?.rootView = Self.cover(lang)
    }

    private static func cover(_ lang: CheinLang) -> L15AppUpdateCover {
        L15AppUpdateCover(lang: lang) {
            guard let url = L15AppUpdateGate.storeURL else { return }
            UIApplication.shared.open(url)
        }
    }
}
#endif

#Preview("D1 需要更新") {
    L15AppUpdateCover(lang: .zh) {}
}

#Preview("D1 Update needed · en") {
    L15AppUpdateCover(lang: .en) {}
}

#Preview("D1 · AX5") {
    L15AppUpdateCover(lang: .zh) {}
        .environment(\.dynamicTypeSize, .accessibility5)
}
