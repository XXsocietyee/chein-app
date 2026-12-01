import SwiftUI

struct IMConversationRowButtonToken: Equatable {
    enum Operation: Equatable { case confirm, retryUnchanged }
    let id: UUID
    let appearance: UUID
    let operation: Operation
    let mutation: IMMutation
}

@MainActor final class IMConversationRowReviewModel: ObservableObject {
    @Published private(set) var state: IMReviewState
    @Published private(set) var appearance: UUID?
    @Published private(set) var isActionPending = false
    let actions: IMConversationRowActions
    private var queued: IMConversationRowButtonToken?
    private var executing: IMConversationRowButtonToken?
    private let invalidateList: () -> Void
    init(actions: IMConversationRowActions, invalidateList: @escaping () -> Void = {}) {
        self.actions = actions; self.invalidateList = invalidateList; state = actions.state
    }
    func observe() {
        let lifetime = UUID()
        appearance = lifetime; queued = nil; executing = nil; isActionPending = false
        actions.coordinator.onChange = { [weak self] in
            guard let self, self.appearance == lifetime else { return }
            self.state = self.actions.state
        }
        state = actions.state
    }
    /// Called synchronously by a button in this exact rendered appearance. Tasks
    /// may consume this token once; they cannot create or restore an appearance.
    func prepare(_ operation: IMConversationRowButtonToken.Operation,
                 appearance expected: UUID?) -> IMConversationRowButtonToken? {
        guard let expected, appearance == expected, actions.isCurrent,
              queued == nil, executing == nil else { return nil }
        let mutation: IMMutation
        switch (operation, actions.state) {
        case (.confirm, .reviewing(let value)), (.retryUnchanged, .outcomeUnknown(let value)): mutation = value
        default: return nil
        }
        guard let action = actions.action,
              mutation == action.mutation(conversationID: actions.conversation.id) else { return nil }
        let token = IMConversationRowButtonToken(id: UUID(), appearance: expected,
            operation: operation, mutation: mutation)
        queued = token; isActionPending = true
        return token
    }
    func perform(_ token: IMConversationRowButtonToken) async -> Bool {
        guard queued == token, appearance == token.appearance else { return false }
        queued = nil
        guard actions.isCurrent, !Task.isCancelled, matchesPendingMutation(token) else {
            isActionPending = false; state = actions.state; return false
        }
        executing = token
        let accepted: Bool
        switch token.operation {
        case .confirm: accepted = await actions.confirm()
        case .retryUnchanged: accepted = await actions.retryUnchanged()
        }
        // Receipt ownership and UI ownership are separate. A confirmed operation
        // still invalidates its exact list cache after Close, without reviving UI.
        let matchingReceipt = accepted && actions.isCurrent && actions.hasMatchingAcknowledgment
            && actions.action?.mutation(conversationID: actions.conversation.id) == token.mutation
        if matchingReceipt { invalidateList() }
        // An old completion cannot overwrite or notify a newly opened sheet.
        guard appearance == token.appearance, executing == token else { return false }
        executing = nil; isActionPending = false
        guard actions.isCurrent else { state = .idle; return false }
        state = actions.state
        return matchingReceipt && !Task.isCancelled
    }
    private func matchesPendingMutation(_ token: IMConversationRowButtonToken) -> Bool {
        switch (token.operation, actions.state) {
        case (.confirm, .reviewing(let mutation)), (.retryUnchanged, .outcomeUnknown(let mutation)):
            return mutation == token.mutation
                && actions.action?.mutation(conversationID: actions.conversation.id) == token.mutation
        default: return false
        }
    }
    func dismiss() {
        // Invalidate before cancelReview emits a synchronous owner callback.
        appearance = nil; queued = nil; executing = nil; isActionPending = false
        actions.cancelReview(); state = .idle
        // The session owner's outcomeUnknown/submitting journal remains intact.
    }
}

/// Sheet presentation is owned by the list, outside its loading/error subtree.
/// Receipt acknowledgment requests a list read; it never updates badges locally.
@MainActor struct IMConversationRowActionsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @StateObject private var model: IMConversationRowReviewModel
    init(actions: IMConversationRowActions, invalidateList: @escaping () -> Void) {
        _model = StateObject(wrappedValue: IMConversationRowReviewModel(actions: actions,
            invalidateList: invalidateList))
    }
    /// Close this sheet first, then open the root sign-in sheet once the dismissal finished.
    private func signInFromSheet() {
        let signIn = rootSignIn
        model.dismiss()
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }
    var body: some View {
        let appearance = model.appearance
        let titleKey = model.actions.action?.titleKey ?? "im.row.title"
        NavigationStack {
            List {
                if model.actions.isCurrent {
                    Section {
                        Label {
                            MessagingConversationName(conversation: model.actions.conversation)
                                .multilineTextAlignment(.leading)
                        } icon: {
                            Image(systemName: model.actions.action?.symbolName ?? "bubble.left")
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Section {
                        phaseContent(appearance)
                    }
                } else {
                    // MP im/list cy-empty no-permission: 登录后查看消息 + 登录 (same as MessagingIssueView).
                    ContentUnavailableView {
                        Label("messaging.signInRequired", systemImage: "lock")
                    } description: {
                        if !rootSignIn.isAvailable { Text("messaging.signInHint") }
                    } actions: {
                        if rootSignIn.isAvailable {
                            Button("mp.common.signIn") { signInFromSheet() }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .accessibilityIdentifier("messaging.row.signIn")
                        }
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text(LocalizedStringKey(titleKey)))
            .navigationBarTitleDisplayMode(.inline)
            .cyHaptic(.success, trigger: model.state, where: Self.acknowledged)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isReviewing ? LocalizedStringKey("action.cancel") : LocalizedStringKey("action.close")) { model.dismiss(); dismiss() }
                        .accessibilityIdentifier("im.row.close")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .privacySensitive()
        .accessibilityIdentifier("im.row.review")
        .onAppear { model.observe() }
        .onDisappear { model.dismiss() }
        .cyDomainScreen(.player)
    }
    @ViewBuilder private func phaseContent(_ appearance: UUID?) -> some View {
        switch model.state {
        case .reviewing:
            Button {
                guard let token = model.prepare(.confirm, appearance: appearance) else { return }
                Task { _ = await model.perform(token) }
            } label: {
                Label {
                    Text(LocalizedStringKey(model.actions.action?.titleKey ?? "im.full.confirm"))
                } icon: {
                    if let symbol = model.actions.action?.symbolName { Image(systemName: symbol) }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.isActionPending)
            .accessibilityIdentifier("im.row.confirm")
        case .submitting:
            loadingBlock("im.full.submitting").accessibilityIdentifier("im.row.submitting")
        case .outcomeUnknown:
            Text("d7.rowActions.unknown")
                .foregroundStyle(.secondary)
            Button {
                guard let token = model.prepare(.retryUnchanged, appearance: appearance) else { return }
                Task { _ = await model.perform(token) }
            } label: {
                Label("d7.rowActions.retry", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.isActionPending)
            .accessibilityIdentifier("im.row.retrySame")
        case .acknowledged:
            if model.actions.hasMatchingAcknowledgment {
                Label {
                    Text("d7.rowActions.done")
                } icon: {
                    Image(systemName: "checkmark.circle").foregroundStyle(CYColor.successText)
                }
                .accessibilityIdentifier("im.row.acknowledged")
            } else {
                Text("d7.rowActions.mismatch")
                    .foregroundStyle(.secondary)
            }
        case .rejected:
            Label {
                Text("d7.rowActions.rejected")
            } icon: {
                Image(systemName: "xmark.octagon").foregroundStyle(CYColor.dangerText)
            }
        case .closed:
            Text("im.full.closed")
                .foregroundStyle(.secondary)
        case .idle:
            Text("im.full.disabled")
                .foregroundStyle(.secondary)
        }
    }
    private func loadingBlock(_ key: LocalizedStringKey) -> some View {
        HStack {
            Text(key)
                .foregroundStyle(.secondary)
            Spacer()
            ProgressView()
        }
        .accessibilityElement(children: .combine)
    }
    private var isReviewing: Bool {
        if case .reviewing = model.state { return true }
        return false
    }
}

@MainActor struct IMConversationRowActionPresentation: Identifiable {
    let id = UUID()
    let actions: IMConversationRowActions
}

/// Typed haptic condition (design consistency `untyped haptic`): fires when the state lands on `.acknowledged`.
private extension IMConversationRowActionsView {
    static func acknowledged(_ old: IMReviewState, _ new: IMReviewState) -> Bool {
        if case .acknowledged = new { return true }
        return false
    }
}
