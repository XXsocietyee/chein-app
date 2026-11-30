import SwiftUI

/// The injected normal-app factory owns scoped issuance; default composition stays disabled.
@MainActor struct OrderPassPreviewView: View {
    let orderID: Int
    let coordinator: OrderLifecycleCoordinator
    @Environment(\.verificationCodeFactory) private var codeFactory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    var body: some View {
        Group {
            if let codeFactory {
                VerificationCodeView(model: codeFactory(.init(kind: .ticket, id: orderID)))
                    .id(coordinator.scope)
            } else {
                ContentUnavailableView {
                    Label { Text("verificationCode.ticket.title").accessibilityIdentifier("orderLifecycle.pass.preview") } icon: { Image(systemName: "ticket") }
                } description: {
                    Text("verificationCode.phase.disabled")
                } actions: {
                    // k60-states #827 (F11): a pushed page with no code factory still offers 返回 / Back.
                    if isPresented {
                        CYStateActionButton(style: .secondary, action: { dismiss() }) { Text("action.back") }
                            .accessibilityIdentifier("verificationCode.disabled.back")
                    }
                }
                .accessibilityIdentifier("verificationCode.disabled")
            }
        }
    }
}

/// Receipt preview preserves chapter/station choice without treating it as success.
/// This screen accepts metadata only; selection cannot consume an entitlement.
struct OrderVerificationPreviewView: View {
    let receipt: OrderVerificationReceipt
    @State private var selected: Int?
    var body: some View {
        List {
            Section {
                Text("orderLifecycle.verification.preview").font(.headline).accessibilityAddTraits(.isHeader)
                Text(LocalizedStringKey("orderLifecycle.verification." + receipt.outcome.rawValue))
                    .accessibilityIdentifier("orderLifecycle.verification.outcome")
                if let message = receipt.message, !message.isEmpty { Text(verbatim: message) }
            }
            if receipt.outcome == .needsChoice {
                Section(receipt.choiceKind == .station ? "orderLifecycle.verification.stations" : "orderLifecycle.verification.chapters") {
                    if receipt.choices.isEmpty { Text("orderLifecycle.verification.emptyChoice") }
                    ForEach(receipt.choices) { choice in
                        Button {
                            guard receipt.containsChoice(choice.id) else { return }
                            selected = choice.id
                        } label: {
                            HStack {
                                if let name = choice.name, !name.isEmpty { Text(verbatim: name) }
                                else { Text(verbatim: "#\(choice.id)") }
                                Spacer(minLength: 8)
                                if selected == choice.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).accessibilityHidden(true) }
                            }.fixedSize(horizontal: false, vertical: true)
                        }.accessibilityAddTraits(selected == choice.id ? [.isSelected] : [])
                            .accessibilityIdentifier("orderLifecycle.verification.choice.\(choice.id)")
                    }
                }
            }
            Section {
                Text("orderLifecycle.verification.role")
                Text("orderLifecycle.hardOff").font(.subheadline).foregroundStyle(.secondary)
                Button(action: {}) { Text("orderLifecycle.verification.disabled").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(true)
                    .accessibilityIdentifier("orderLifecycle.verification.disabled")
            }
        }.listStyle(.insetGrouped).navigationTitle(Text("orderLifecycle.pass.verification")).navigationBarTitleDisplayMode(.inline)
    }
}
