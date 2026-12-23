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
    /// At the spot the host is mounted (the default, and the behaviour before `bottomEdge` existed).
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
    /// Bottom-edge hosts: from the mount point to the bottom centre of the page, once measured.
    @State private var edgeOffset: CGSize?

    private func open() {
        mount.opened = true
        presented = true
    }

    var body: some View {
        // QA-152: SwiftUI's own alert / confirmationDialog, attached to the mounted anchor. The previous UIKit
        // "topmost controller" presenter silently failed in the app's window setup, so LaneDeck menus/dialogs
        // (清除缓存, 联系我们, order ⋯, inbox ⋯) never showed while screen-level `.confirmationDialog`s did.
        let binding = Binding(get: { presented }, set: { value in
            presented = value
            guard !value else { return }
            // Closing without choosing an action (Cancel, tap outside) reports back; an action reports itself.
            if mount.mounted, !mount.chose { onClose() }
            mount.chose = false
        })
        let wrapped = actions.map { item in
            CheinPopupAction(item.title, role: item.role) {
                mount.chose = true
                item.action()
            }
        }
        return Group {
            if kind == .alert {
                CheinHostAnchor().cheinAlert(title ?? "", message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle, showsCancel: showsCancel)
            } else if bottomEdge {
                // The 0 × 0 host stays where it is mounted; the dialog's own 0 × 0 anchor is laid out (`position`, not a
                // render offset) at the bottom centre of the page the probe measured, so the system opens it there.
                CheinHostAnchor()
                    .overlay(alignment: .topLeading) {
                        CheinHostAnchor()
                            .cheinActions(title, message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle)
                            .position(x: edgeOffset?.width ?? 0, y: edgeOffset?.height ?? 0)
                    }
                    .background {
                        CheinBottomEdgeProbe { offset in
                            guard edgeOffset != offset else { return }
                            edgeOffset = offset
                            if mount.mounted, !mount.opened { open() }
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
            } else {
                CheinHostAnchor().cheinActions(title, message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle)
            }
        }
        .onAppear {
            mount.mounted = true
            mount.chose = false
            mount.opened = false
            // A bottom-edge host opens on its first measure, so the dialog never starts at the mount point.
            if !bottomEdge || edgeOffset != nil || !CheinBottomEdgeProbe.measures { open() }
        }
        .task {
            // Fallback: a probe that never got a window must not leave the pop-up unopened.
            guard bottomEdge else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            if mount.mounted, !mount.opened { open() }
        }
        .onDisappear {
            mount.mounted = false
            presented = false
        }
        .onChange(of: key) { _, _ in open() }
    }
}

#if canImport(UIKit) && !os(watchOS)
/// Measures, from the 0 × 0 host it sits behind, the offset to the bottom centre of the nearest view controller's view
/// (the page, or the sheet when hosted in one) minus that view's bottom safe area. Takes no space, touches or focus.
private struct CheinBottomEdgeProbe: UIViewRepresentable {
    static let measures = true
    let onMeasure: (CGSize) -> Void

    func makeUIView(context: Context) -> CheinBottomEdgeProbeView {
        let view = CheinBottomEdgeProbeView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.backgroundColor = .clear
        view.onMeasure = onMeasure
        return view
    }

    func updateUIView(_ uiView: CheinBottomEdgeProbeView, context: Context) {
        uiView.onMeasure = onMeasure
        uiView.measure()
    }
}

final class CheinBottomEdgeProbeView: UIView {
    var onMeasure: ((CGSize) -> Void)?
    private var last: CGSize?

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
            guard let self, self.window != nil, let page = self.pageView() else { return }
            let edge = CGPoint(x: page.bounds.midX, y: page.bounds.maxY - page.safeAreaInsets.bottom)
            let point = page.convert(edge, to: self)
            let offset = CGSize(width: point.x.rounded(), height: point.y.rounded())
            guard offset != self.last else { return }
            self.last = offset
            self.onMeasure?(offset)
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
/// No UIKit: a bottom-edge host opens at its mount point.
private struct CheinBottomEdgeProbe: View {
    static let measures = false
    let onMeasure: (CGSize) -> Void

    var body: some View { Color.clear.frame(width: 0, height: 0) }
}
#endif
