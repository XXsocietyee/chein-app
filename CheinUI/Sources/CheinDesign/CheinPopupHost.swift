import SwiftUI

// MARK: - Hosts

/// Kit pop-ups for screens that show a pop-up by mounting a view (`if let item { Host(...) }` in an overlay).
/// The host presents the system pop-up while it is mounted; closing it from the system side calls `onClose`.
/// Unmounting it dismisses the pop-up without calling `onClose`, so swapping to another pop-up never clears the new one.

/// A — the system alert, hosted.
public struct CheinAlertHost: View {
    private let title: String
    private let message: String?
    private let actions: [CheinPopupAction]
    private let cancel: String?
    private let showsCancel: Bool
    private let onClose: () -> Void
    @State private var presented = false
    @State private var mount = CheinHostMount()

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
        CheinHostAnchor(presented: $presented, mount: mount, key: title + (message ?? ""))
            .cheinAlert(
                title,
                message: message,
                isPresented: mount.binding($presented, onClose: onClose),
                actions: mount.wrap(actions),
                cancel: cancel,
                showsCancel: showsCancel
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
    @State private var presented = false
    @State private var mount = CheinHostMount()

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
        CheinHostAnchor(presented: $presented, mount: mount, key: (title ?? "") + actions.map(\.title).joined())
            .cheinActions(
                title,
                message: message,
                isPresented: mount.binding($presented, onClose: onClose),
                actions: mount.wrap(actions),
                cancel: cancel
            )
    }
}

/// C (`.medium`) or D (`.tall`) — a system sheet, hosted.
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
        CheinHostAnchor(presented: $presented, mount: mount, key: "")
            .sheet(isPresented: mount.binding($presented, onClose: onClose)) {
                content()
                    .cheinDirtyGuard(isDirty)
                    .cheinPresentation(kind)
            }
    }
}

// MARK: - Plumbing

@MainActor
private final class CheinHostMount {
    var mounted = false
    var picked = false

    func binding(_ presented: Binding<Bool>, onClose: @escaping () -> Void) -> Binding<Bool> {
        Binding(
            get: { presented.wrappedValue },
            set: { [self] value in
                presented.wrappedValue = value
                guard !value, mounted, !picked else { return }
                onClose()
            }
        )
    }

    func wrap(_ actions: [CheinPopupAction]) -> [CheinPopupAction] {
        actions.map { item in
            CheinPopupAction(item.title, role: item.role) { [self] in
                picked = true
                item.action()
            }
        }
    }
}

private struct CheinHostAnchor: View {
    @Binding var presented: Bool
    let mount: CheinHostMount
    let key: String

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                mount.mounted = true
                mount.picked = false
                presented = true
            }
            .onDisappear { mount.mounted = false }
            .onChange(of: key) { _, _ in
                mount.picked = false
                presented = true
            }
    }
}
