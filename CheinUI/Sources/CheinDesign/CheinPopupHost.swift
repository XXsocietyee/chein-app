import SwiftUI
#if os(iOS)
import UIKit
#endif

// MARK: - Hosts

/// Kit pop-ups for screens that show a pop-up by mounting a view (`if let item { Host(...) }` in an overlay).
/// The host presents the system pop-up while it is mounted; closing it from the system side calls `onClose`.
/// Unmounting it dismisses the pop-up without calling `onClose`, so swapping to another pop-up never clears the new one.
/// On iOS the A and B hosts present over whatever is on screen (a sheet included) and wait for a closing sheet to go.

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

/// B — the system action sheet, hosted.
public struct CheinActionsHost: View {
    private let title: String?
    private let message: String?
    private let actions: [CheinPopupAction]
    private let cancel: String?
    private let onClose: () -> Void

    public init(
        _ title: String? = nil,
        message: String? = nil,
        actions: [CheinPopupAction],
        cancel: String? = nil,
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.actions = actions
        self.cancel = cancel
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
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    private var cancelTitle: String? {
        showsCancel ? (cancel ?? CheinCopy(zh: "取消", en: "Cancel").text(lang)) : nil
    }

    private var key: String {
        [title ?? "", message ?? ""].joined(separator: "\u{1}") + actions.map(\.title).joined(separator: "\u{1}")
    }

    #if os(iOS)
    @State private var presenter = CheinUIKitPopup()

    var body: some View {
        CheinWindowProbe { presenter.anchor = $0 }
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear(perform: show)
            .onDisappear { presenter.dismiss() }
            .onChange(of: key) { _, _ in show() }
    }

    private func show() {
        presenter.present(
            style: kind == .alert ? .alert : .actionSheet,
            title: title,
            message: message,
            actions: actions,
            cancel: cancelTitle,
            onClose: onClose
        )
    }
    #else
    @State private var presented = false

    var body: some View {
        let binding = Binding(get: { presented }, set: { value in
            presented = value
        })
        let wrapped = actions.map { item in CheinPopupAction(item.title, role: item.role, action: item.action) }
        return Group {
            if kind == .alert {
                CheinHostAnchor().cheinAlert(title ?? "", message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle, showsCancel: showsCancel)
            } else {
                CheinHostAnchor().cheinActions(title, message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle)
            }
        }
        .onAppear { presented = true }
        .onChange(of: key) { _, _ in presented = true }
    }
    #endif
}

#if os(iOS)
/// Presents a `UIAlertController` from the topmost view controller, after any presentation that is still closing.
@MainActor
private final class CheinUIKitPopup {
    weak var anchor: UIView?
    private weak var controller: UIAlertController?
    private var pending: Task<Void, Never>?

    func present(
        style: UIAlertController.Style,
        title: String?,
        message: String?,
        actions: [CheinPopupAction],
        cancel: String?,
        onClose: @escaping () -> Void
    ) {
        dismiss()
        let shownTitle = (title ?? "").isEmpty ? nil : title
        let shownMessage = (message ?? "").isEmpty ? nil : message
        let alert = UIAlertController(title: shownTitle, message: shownMessage, preferredStyle: style)
        for item in actions {
            alert.addAction(UIAlertAction(title: item.title, style: item.role == .destructive ? .destructive : .default) { _ in
                item.action()
            })
        }
        if let cancel {
            alert.addAction(UIAlertAction(title: cancel, style: .cancel) { _ in onClose() })
        }
        controller = alert
        pending = Task { @MainActor [weak self, weak alert] in
            for _ in 0..<40 {
                guard let self, let alert, self.controller === alert, !Task.isCancelled else { return }
                if let top = Self.topController(in: self.anchor?.window), top.presentedViewController == nil, !top.isBeingPresented, !top.isBeingDismissed {
                    if let popover = alert.popoverPresentationController {
                        popover.sourceView = top.view
                        popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY, width: 0, height: 0)
                        popover.permittedArrowDirections = []
                    }
                    top.present(alert, animated: true)
                    return
                }
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
    }

    func dismiss() {
        pending?.cancel()
        pending = nil
        if let alert = controller, alert.presentingViewController != nil, !alert.isBeingDismissed {
            alert.dismiss(animated: true)
        }
        controller = nil
    }

    /// Overlay windows above `.normal` (the island, celebrations) only pass touches through, so a pop-up shown
    /// from them is unreachable or hidden: present from the host's own window, else the key app-level window.
    private static func topController(in own: UIWindow?) -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows).filter { !$0.isHidden && $0.windowLevel == .normal }
        var top = (own ?? windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed {
            top = next
        }
        return top
    }
}

private struct CheinWindowProbe: UIViewRepresentable {
    let found: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        found(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
