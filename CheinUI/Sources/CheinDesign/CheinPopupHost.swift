import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Hosts

/// Kit pop-ups for screens that show a pop-up by mounting a view (`if let item { Host(...) }` in an overlay).
/// The host presents the system pop-up while it is mounted; closing it from the system side calls `onClose`.
/// Unmounting it dismisses the pop-up without calling `onClose`, so swapping to another pop-up never clears the new one.
/// The A and B hosts use SwiftUI's alert / confirmationDialog from the anchor, so they present wherever the anchor is mounted (inside a sheet included).

/// A — the system alert, hosted.
public struct CheinAlertHost: View {
    private let title: String
    private let message: String?
    private let actions: [CheinPopupAction]
    private let cancel: String?
    private let showsCancel: Bool
    private let onClose: () -> Void

    public init(
        _ title: String,
        message: String? = nil,
        actions: [CheinPopupAction],
        cancel: String? = nil,
        showsCancel: Bool = true,
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.actions = actions
        self.cancel = cancel
        self.showsCancel = showsCancel
        self.onClose = onClose
    }

    public var body: some View {
        CheinSystemPopupHost(
            kind: .alert,
            title: title,
            message: message,
            actions: Array(actions.prefix(2)),
            cancel: cancel,
            showsCancel: showsCancel,
            onClose: onClose
        )
    }
}

/// Where a hosted action sheet (B) opens from. It is always the system `confirmationDialog`; only its anchor moves.
public enum CheinActionsPlacement: Sendable, Equatable {
    /// At the control that was tapped to open it, when that control carries `cheinMenuSource()`; otherwise at the spot
    /// the host is mounted (the default, and the behaviour before `bottomEdge` existed).
    case mountPoint
    /// At the bottom centre of the page (inside a sheet: of the sheet), above the bottom safe area — where the
    /// prototype's `.asheet` stands. The host still takes no space, no touches and no VoiceOver focus wherever it is
    /// mounted (overlay, ZStack, VStack, background).
    case bottomEdge
}

/// B — the system action sheet, hosted.
public struct CheinActionsHost: View {
    private let title: String?
    private let message: String?
    private let actions: [CheinPopupAction]
    private let cancel: String?
    private let placement: CheinActionsPlacement
    private let onClose: () -> Void

    public init(
        _ title: String? = nil,
        message: String? = nil,
        actions: [CheinPopupAction],
        cancel: String? = nil,
        placement: CheinActionsPlacement = .mountPoint,
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.actions = actions
        self.cancel = cancel
        self.placement = placement
        self.onClose = onClose
    }

    public var body: some View {
        CheinSystemPopupHost(
            kind: .actionSheet,
            title: title,
            message: message,
            actions: actions.filter { $0.role == .destructive } + actions.filter { $0.role != .destructive },
            cancel: cancel,
            showsCancel: true,
            bottomEdge: placement == .bottomEdge,
            onClose: onClose
        )
    }
}

/// C (`.medium`) or D (`.tall`) — a system sheet, hosted. A sheet opened from a sheet must be hosted inside it.
public struct CheinSheetHost<Content: View>: View {
    private let kind: CheinPresentationKind
    private let isDirty: Binding<Bool>
    private let onClose: () -> Void
    private let content: () -> Content
    @State private var presented = false
    @State private var mount = CheinHostMount()

    public init(
        kind: CheinPresentationKind = .medium,
        isDirty: Binding<Bool> = .constant(false),
        onClose: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.kind = kind
        self.isDirty = isDirty
        self.onClose = onClose
        self.content = content
    }

    public var body: some View {
        CheinHostAnchor()
            .onAppear {
                mount.mounted = true
                presented = true
            }
            .onDisappear { mount.mounted = false }
            .sheet(isPresented: Binding(
                get: { presented },
                set: { value in
                    presented = value
                    if !value, mount.mounted { onClose() }
                }
            )) {
                content()
                    .cheinDirtyGuard(isDirty)
                    .cheinPresentation(kind)
            }
    }
}

// MARK: - Plumbing

private final class CheinHostMount {
    var mounted = false
    var chose = false
    /// The pop-up was asked to open at least once since this mount (a bottom-edge host waits for its first measure).
    var opened = false
    /// The player chose an action of the pop-up on screen, so that pop-up is closing. A key change after this is a new
    /// pop-up (a menu item that opens a menu); before it, it is the same pop-up with new words.
    var acted = false
    /// The latest request to open. An older one that still waits for a closing pop-up is dropped.
    var request = 0
}

private struct CheinHostAnchor: View {
    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct CheinSystemPopupHost: View {
    let kind: CheinPresentationKind
    let title: String?
    let message: String?
    let actions: [CheinPopupAction]
    let cancel: String?
    let showsCancel: Bool
    var bottomEdge = false
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    private var cancelTitle: String? {
        showsCancel ? (cancel ?? CheinCopy(zh: "取消", en: "Cancel").text(lang)) : nil
    }

    private var key: String {
        [title ?? "", message ?? ""].joined(separator: "\u{1}") + actions.map(\.title).joined(separator: "\u{1}")
    }

    @State private var presented = false
    @State private var mount = CheinHostMount()
    /// Where the dialog's own anchor stands, in the host's coordinates, once measured: the bottom centre of the page
    /// (a bottom-edge host) or the frame of the tapped `cheinMenuSource()` control. nil: at the mount point.
    @State private var anchorRect: CGRect?
    /// The control tapped just before this host was mounted (`cheinMenuSource()`); nil for a host opened otherwise.
    @State private var source: CheinMenuSourceBox?

    /// The host waits for its first measure before it opens, so the dialog never starts at the mount point.
    private var measured: Bool { bottomEdge || source != nil }

    private func open() {
        mount.opened = true
        mount.acted = false
        mount.chose = false
        presented = true
    }

    /// Opens now, or as soon as the system pop-up that is still closing has left the screen (QA-386).
    private func openWhenClear() {
        mount.opened = true
        mount.request += 1
        guard CheinSystemPopupGate.isBusy else { return open() }
        openAfterClose(request: mount.request)
    }

    /// A menu item that opens another menu through the same host changes `key` in the moment its own menu closes.
    /// `presented` would then go true → false → true in one update: SwiftUI sees no change and shows nothing (QA-386).
    /// So the old pop-up closes first, and the new one opens after it.
    private func keyChanged() {
        guard mount.acted else { return open() }
        mount.acted = false
        presented = false
        mount.request += 1
        openAfterClose(request: mount.request)
    }

    private func openAfterClose(request: Int) {
        Task { @MainActor in
            await CheinSystemPopupGate.closed()
            guard mount.mounted, mount.request == request else { return }
            open()
        }
    }

    var body: some View {
        // QA-152: SwiftUI's own alert / confirmationDialog, attached to the mounted anchor. The previous UIKit
        // "topmost controller" presenter silently failed in the app's window setup, so LaneDeck menus/dialogs
        // (清除缓存, 联系我们, order ⋯, inbox ⋯) never showed while screen-level `.confirmationDialog`s did.
        let binding = Binding(get: { presented }, set: { value in
            // The system says "closed" again when the old menu has left the screen. By then the host holds the menu that
            // a row opened: a second false must not run that menu's `onClose`, which would clear it (QA-386).
            guard value != presented else { return }
            presented = value
            guard !value else { return }
            // Closing without choosing an action (Cancel, tap outside) reports back; an action reports itself.
            if mount.mounted, !mount.chose { onClose() }
            mount.chose = false
        })
        let wrapped = actions.map { item in
            CheinPopupAction(item.title, role: item.role) {
                mount.chose = true
                mount.acted = true
                CheinSystemPopupGate.rowChosen()
                // A menu that this item opens (a reason list after 举报) opens at the same control.
                if let source { CheinMenuSource.mark(source) }
                item.action()
            }
        }
        return Group {
            if kind == .alert {
                CheinHostAnchor().cheinAlert(title ?? "", message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle, showsCancel: showsCancel)
            } else {
                // The 0 × 0 host stays where it is mounted; the dialog's own anchor is laid out (`position`, not a render
                // offset) where the probe measured: the bottom centre of the page or the tapped control. Unmeasured, it
                // stands at the host's own point, as an anchor attached to the host itself.
                let rect = anchorRect ?? .zero
                CheinHostAnchor()
                    .overlay(alignment: .topLeading) {
                        Color.clear
                            .frame(width: rect.width, height: rect.height)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                            .cheinActions(title, message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle)
                            .position(x: rect.midX, y: rect.midY)
                    }
                    .background {
                        if measured {
                            CheinAnchorProbe(source: source) { rect in
                                guard anchorRect != rect else { return }
                                anchorRect = rect
                                if mount.mounted, !mount.opened { openWhenClear() }
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        }
                    }
            }
        }
        .onAppear {
            mount.mounted = true
            mount.chose = false
            mount.opened = false
            mount.acted = false
            // A menu opened by a tap on a `cheinMenuSource()` control opens at that control.
            let tapped = kind == .actionSheet && !bottomEdge ? CheinMenuSource.take() : nil
            let kept = tapped === source ? anchorRect : nil
            if tapped !== source {
                source = tapped
                anchorRect = nil
            }
            // A measured host opens on its first measure, so the dialog never starts at the mount point.
            if !(bottomEdge || tapped != nil) || kept != nil || !CheinAnchorProbe.measures { openWhenClear() }
        }
        .task {
            // Fallback: a probe that never got a window must not leave the pop-up unopened.
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard measured else { return }
            if mount.mounted, !mount.opened { openWhenClear() }
        }
        .onDisappear {
            mount.mounted = false
            presented = false
        }
        .onChange(of: key) { _, _ in keyChanged() }
    }
}

/// Whether a system alert or action sheet is still on screen, closing included. UIKit drops, without a word, a pop-up
/// that is presented while another one is closing. A page whose menu hangs on a bar button waits for `closed()` before
/// it opens a sheet from a menu row (QA-390).
@MainActor public enum CheinSystemPopupGate {
    /// The system's own closing animation; the shortest wait before the next pop-up.
    static let shortest: UInt64 = 350_000_000
    static let step: UInt64 = 50_000_000
    /// After about two more seconds the next pop-up opens anyway, so a menu is never lost for good.
    static let steps = 40
    /// A chosen row runs before or while its menu closes, when the system may not show it as on screen any more.
    static let afterRow: TimeInterval = 0.5
    private static var chosenAt = Date.distantPast

    static func rowChosen() { chosenAt = Date() }

    public static var isBusy: Bool {
        if abs(chosenAt.timeIntervalSinceNow) < afterRow { return true }
        #if canImport(UIKit) && !os(watchOS)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).contains { window in
            var controller = window.rootViewController
            while let next = controller?.presentedViewController {
                if next is UIAlertController { return true }
                controller = next
            }
            return false
        }
        #else
        return false
        #endif
    }

    public static func closed() async {
        try? await Task.sleep(nanoseconds: shortest)
        for _ in 0..<steps {
            guard isBusy else { return }
            try? await Task.sleep(nanoseconds: step)
        }
    }
}

// MARK: - Menu source

extension View {
    /// The control that opens a hosted menu (B, `CheinActionsHost` at `.mountPoint`): a menu opened by a tap on it
    /// opens at this control, not at the spot the host is mounted (on iOS 26 the bubble points at the control). Takes no
    /// space, touches or VoiceOver focus. Without a tap (VoiceOver, a long press) the menu opens where its host is mounted.
    public func cheinMenuSource() -> some View {
        modifier(CheinMenuSourceMarker())
    }
}

private struct CheinMenuSourceMarker: ViewModifier {
    @State private var box = CheinMenuSourceBox()

    func body(content: Content) -> some View {
        content
            .background {
                CheinMenuSourceProbe(box: box)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .simultaneousGesture(TapGesture().onEnded { CheinMenuSource.mark(box) })
    }
}

/// The view behind a `cheinMenuSource()` control, held weakly: a control that left the screen anchors nothing.
final class CheinMenuSourceBox {
    #if canImport(UIKit) && !os(watchOS)
    weak var view: UIView?
    #endif
}

/// The control tapped last. A host mounted within `freshness` after the tap takes it, once.
@MainActor enum CheinMenuSource {
    static let freshness: TimeInterval = 1
    private static var last: CheinMenuSourceBox?
    private static var at = Date.distantPast

    static func mark(_ box: CheinMenuSourceBox) {
        last = box
        at = Date()
    }

    static func take() -> CheinMenuSourceBox? {
        defer { last = nil }
        guard let box = last, Date().timeIntervalSince(at) < freshness else { return nil }
        #if canImport(UIKit) && !os(watchOS)
        guard box.view?.window != nil else { return nil }
        #endif
        return box
    }
}

#if canImport(UIKit) && !os(watchOS)
/// The view behind a `cheinMenuSource()` control; the host's probe converts its frame into the host's coordinates.
private struct CheinMenuSourceProbe: UIViewRepresentable {
    let box: CheinMenuSourceBox

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.backgroundColor = .clear
        box.view = view
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        box.view = uiView
    }
}

/// Measures, from the 0 × 0 host it sits behind, where the dialog's anchor goes: the frame of the tapped source control
/// when there is one (window coordinates, so a control in a sheet works too), otherwise the bottom centre of the nearest
/// view controller's view (the page, or the sheet when hosted in one) minus that view's bottom safe area.
/// Takes no space, touches or focus.
private struct CheinAnchorProbe: UIViewRepresentable {
    static let measures = true
    let source: CheinMenuSourceBox?
    let onMeasure: (CGRect) -> Void

    func makeUIView(context: Context) -> CheinAnchorProbeView {
        let view = CheinAnchorProbeView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.backgroundColor = .clear
        view.source = source
        view.onMeasure = onMeasure
        return view
    }

    func updateUIView(_ uiView: CheinAnchorProbeView, context: Context) {
        uiView.source = source
        uiView.onMeasure = onMeasure
        uiView.measure()
    }
}

final class CheinAnchorProbeView: UIView {
    var source: CheinMenuSourceBox?
    var onMeasure: ((CGRect) -> Void)?
    private var last: CGRect?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        measure()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        measure()
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        measure()
    }

    /// Deferred to the next main-queue turn: SwiftUI state must not change in the middle of a view update.
    func measure() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            let rect: CGRect
            if let control = self.source?.view, control.window === window {
                rect = control.convert(control.bounds, to: self).integral
            } else if let page = self.pageView() {
                let edge = CGPoint(x: page.bounds.midX, y: page.bounds.maxY - page.safeAreaInsets.bottom)
                let point = page.convert(edge, to: self)
                rect = CGRect(x: point.x.rounded(), y: point.y.rounded(), width: 0, height: 0)
            } else {
                return
            }
            guard rect != self.last else { return }
            self.last = rect
            self.onMeasure?(rect)
        }
    }

    private func pageView() -> UIView? {
        var responder: UIResponder? = next
        while let current = responder {
            if let controller = current as? UIViewController, let view = controller.viewIfLoaded { return view }
            responder = current.next
        }
        return window
    }
}
#else
/// No UIKit: a measured host opens at its mount point.
private struct CheinAnchorProbe: View {
    static let measures = false
    let source: CheinMenuSourceBox?
    let onMeasure: (CGRect) -> Void

    var body: some View { Color.clear.frame(width: 0, height: 0) }
}

private struct CheinMenuSourceProbe: View {
    let box: CheinMenuSourceBox

    var body: some View { Color.clear }
}
#endif
