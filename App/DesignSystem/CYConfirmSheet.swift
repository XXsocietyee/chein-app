import SwiftUI

/// One icon row inside the consequence box of a `CYConfirmSheet`.
public struct CYConfirmConsequence: Identifiable {
    public let id = UUID()
    public let systemImage: String
    public let text: String
    public init(systemImage: String, text: String) { self.systemImage = systemImage; self.text = text }
}

/// Confirmation content. Present it with `cyConfirmAlert` (the system alert, per the A–F rule); the sheet layout
/// below remains for design fixtures.
public struct CYConfirmSheet: View {
    private let title: String
    private let message: String
    private let confirmTitle: String
    private let cancelTitle: String?
    private let onCancel: (() -> Void)?
    private let onConfirm: () -> Void
    private let isDestructive: Bool
    private let confirmDisabled: Bool
    private let confirmIdentifier: String?
    private let cancelIdentifier: String?
    private let titleIdentifier: String?
    private let consequences: [CYConfirmConsequence]
    /// Join only: the sheet itself plays a stamp seal and lantern burst before it dismisses.
    private let showsJoinReward: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var rewarding = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(title: String, message: String, confirmTitle: String,
                cancelTitle: String? = nil,
                isDestructive: Bool = false, confirmDisabled: Bool = false,
                confirmIdentifier: String? = nil,
                cancelIdentifier: String? = nil, titleIdentifier: String? = nil,
                consequences: [CYConfirmConsequence] = [],
                showsJoinReward: Bool = false,
                onCancel: (() -> Void)? = nil,
                onConfirm: @escaping () -> Void) {
        self.isDestructive = isDestructive
        self.confirmDisabled = confirmDisabled
        self.consequences = consequences
        self.showsJoinReward = showsJoinReward && !isDestructive
        self.confirmIdentifier = confirmIdentifier
        self.cancelIdentifier = cancelIdentifier
        self.titleIdentifier = titleIdentifier
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.cancelTitle = cancelTitle
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    @ViewBuilder private var confirmButton: some View {
        let label = Button(action: confirm) {
            Text(confirmTitle).frame(maxWidth: .infinity)
        }
        .disabled(confirmDisabled)
        .sensoryFeedback(.success, trigger: rewarding)
        if let confirmIdentifier {
            styled(label).accessibilityIdentifier(confirmIdentifier)
        } else {
            styled(label)
        }
    }

    @ViewBuilder private var cancelButton: some View {
        Button {
            onCancel?()
            dismiss()
        } label: {
            if let cancelTitle {
                Text(cancelTitle).frame(maxWidth: .infinity)
            } else {
                Text("action.cancel").frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(CYDSButtonStyle(kind: .secondary, fullWidth: false))
        .pageTemplateControl(label: cancelTitle.map { Text($0) } ?? Text("action.cancel"), traits: .isButton)
        .cyOptionalAccessibilityIdentifier(cancelIdentifier)
    }

    @ViewBuilder private func styled(_ label: some View) -> some View {
        if isDestructive {
            label.buttonStyle(CYDSButtonStyle(kind: .destructive, fullWidth: false))
                .pageTemplateControl(label: Text(verbatim: confirmTitle), traits: .isButton)
        } else {
            label.buttonStyle(CYDSButtonStyle(kind: .primary, fullWidth: false))
                .pageTemplateControl(label: Text(verbatim: confirmTitle), traits: .isButton)
        }
    }

    /// Native r2: a system sheet (`.presentationDetents`, drag indicator, system background). The CYConfirmSheet
    /// API is a view callers present in their own `.sheet`, so it cannot become `.confirmationDialog` here; inside
    /// the sheet everything is system: a `.headline` title, `.body` secondary message, the consequences as `Label`
    /// rows in an inset grouped `Form` section, and system `.borderedProminent` / `.bordered` large buttons.
    /// No glass, burst or seal animation.
    public var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    Text(title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .cyOptionalAccessibilityIdentifier(titleIdentifier)
                    if !message.isEmpty {
                        Text(message)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
            }
            if !consequences.isEmpty {
                Section {
                    ForEach(consequences) { item in
                        Label {
                            Text(item.text)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: item.systemImage)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier("confirm.consequences")
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Group {
                if consequences.isEmpty {
                    // Visual order is top to bottom: confirm, then cancel.
                    VStack(spacing: CYSpacing.sm) {
                        confirmButton.pageTemplateReadingOrder(2)
                        cancelButton.pageTemplateReadingOrder(1)
                    }
                } else {
                    // Cancel left, confirm right. The stacked fallback keeps confirm above cancel.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CYSpacing.sm) {
                            cancelButton.pageTemplateReadingOrder(2)
                            confirmButton.pageTemplateReadingOrder(1)
                        }
                        VStack(spacing: CYSpacing.sm) {
                            confirmButton.pageTemplateReadingOrder(2)
                            cancelButton.pageTemplateReadingOrder(1)
                        }
                    }
                }
            }
            .padding()
            // The system sheet background (`CYColor.sheetGlass` resolves to `systemBackground` since native r1).
            .background(CYColor.sheetGlass)
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// `showsJoinReward` no longer plays a seal/burst (native r2: no decorative motion); the system success haptic
    /// marks the moment and the action runs at once.
    private func confirm() {
        if showsJoinReward { rewarding.toggle() }
        onConfirm()
    }
}

extension CYConfirmSheet {
    /// The same decision as the system alert's buttons: confirm (red when destructive), then Cancel.
    @ViewBuilder fileprivate var alertButtons: some View {
        Button(confirmTitle, role: isDestructive ? .destructive : nil, action: onConfirm)
            .disabled(confirmDisabled)
            .cyOptionalAccessibilityIdentifier(confirmIdentifier)
        Button(role: .cancel) { onCancel?() } label: {
            if let cancelTitle { Text(verbatim: cancelTitle) } else { Text("action.cancel") }
        }
        .cyOptionalAccessibilityIdentifier(cancelIdentifier)
    }

    fileprivate var alertTitle: String { title }

    /// The message plus each consequence row as a line (an alert has no icon rows).
    fileprivate var alertMessage: String {
        ([message] + consequences.map(\.text)).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

public extension View {
    /// A–F rule: a confirm is the system centred alert. Presents a `CYConfirmSheet`'s title, message, consequences
    /// and buttons as `.alert`, so callers keep building the same value they used to put in a sheet.
    func cyConfirmAlert(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        _ confirm: @escaping () -> CYConfirmSheet?
    ) -> some View {
        modifier(CYConfirmAlertModifier(isPresented: isPresented, onDismiss: onDismiss, confirm: confirm))
    }

    func cyConfirmAlert<Item: Identifiable>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        _ confirm: @escaping (Item) -> CYConfirmSheet
    ) -> some View {
        cyConfirmAlert(
            isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
            onDismiss: onDismiss
        ) { item.wrappedValue.map(confirm) }
    }
}

private struct CYConfirmAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    let confirm: () -> CYConfirmSheet?

    func body(content: Content) -> some View {
        let sheet = isPresented ? confirm() : nil
        content.alert(sheet?.alertTitle ?? "", isPresented: Binding(get: { isPresented }, set: { shown in
            isPresented = shown
            if !shown { onDismiss?() }
        })) {
            sheet?.alertButtons
        } message: {
            if let message = sheet?.alertMessage, !message.isEmpty { Text(verbatim: message) }
        }
    }
}

private extension View {
    @ViewBuilder func cyOptionalAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier { accessibilityIdentifier(identifier) } else { self }
    }
}

#Preview("Confirm") {
    CYConfirmSheet(title: "Preview title", message: "Preview message for this confirmation.", confirmTitle: "Continue", onConfirm: {})
}
