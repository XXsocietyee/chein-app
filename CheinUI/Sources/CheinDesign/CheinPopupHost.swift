import SwiftUI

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
    var chose = false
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

    @State private var presented = false
    @State private var mount = CheinHostMount()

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
            } else {
                CheinHostAnchor().cheinActions(title, message: message, isPresented: binding, actions: wrapped, cancel: cancelTitle)
            }
        }
        .onAppear {
            mount.mounted = true
            mount.chose = false
            presented = true
        }
        .onDisappear {
            mount.mounted = false
            presented = false
        }
        .onChange(of: key) { _, _ in presented = true }
    }
}
