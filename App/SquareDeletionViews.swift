import SwiftUI

private struct SquareDeletionKey: EnvironmentKey { static let defaultValue: SquareDeletionCoordinator? = nil }
extension EnvironmentValues {
    /// Nil keeps delete hidden. `SquarePlayerDeletionHost` supplies the coordinator on the player tabs.
    var squareDeletion: SquareDeletionCoordinator? {
        get { self[SquareDeletionKey.self] }
        set { self[SquareDeletionKey.self] = newValue }
    }
}

/// Source danger-confirm sheets `club.post.delete` / `club.comment.delete`.
struct SquareDeletionConfirmView: View {
    let target: SquareDeletionTarget
    let excerpt: String?
    let coordinator: SquareDeletionCoordinator
    @Environment(\.locale) private var locale

    private var titleText: String {
        switch target {
        case .post:
            if let excerpt {
                return locale.pick("删除这条动态「\(excerpt)」？", "Delete the post “\(excerpt)”?")
            }
            return locale.pick("删除这条动态「(仅图片动态)」？", "Delete this post (images only)?")
        case .comment:
            return locale.pick("删除这条评论？", "Delete this comment?")
        }
    }

    private var confirmText: String {
        switch target {
        case .post:
            return appLocalized("square.xcx.delete.postConfirm", locale: locale)
        case .comment:
            return appLocalized("square.xcx.delete.commentConfirm", locale: locale)
        }
    }

    private var consequences: [(systemImage: String, text: String)] {
        switch target {
        case .post:
            return [
                (systemImage: "bubble.left.and.exclamationmark.bubble.right", text: appLocalized("square.xcx.delete.postCascade", locale: locale)),
                (systemImage: "exclamationmark.triangle", text: appLocalized("square.xcx.delete.postIrreversible", locale: locale))
            ]
        case .comment:
            return [
                (systemImage: "exclamationmark.triangle", text: appLocalized("square.xcx.delete.commentIrreversible", locale: locale))
            ]
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(consequences.enumerated()), id: \.offset) { _, item in
                        Label { Text(verbatim: item.text) } icon: { Image(systemName: item.systemImage).foregroundStyle(CYColor.dangerText) }
                    }
                } header: {
                    Text(verbatim: titleText)
                }
                Section {
                    Button(role: .destructive) { Task { await coordinator.confirm() } } label: {
                        HStack {
                            Text(verbatim: confirmText)
                            if coordinator.isBusy {
                                Spacer(minLength: 0)
                                ProgressView()
                            }
                        }
                    }
                    .disabled(coordinator.isBusy)
                    .accessibilityIdentifier("square.delete.confirm")
                }
            }
            .socialLiquidCanvas()
            .navigationTitle(Text(verbatim: confirmText))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { coordinator.cancel() } label: { Text(verbatim: appLocalized("action.cancel", locale: locale)) }
                }
            }
        }
        .accessibilityIdentifier("square.delete.sheet")
        .presentationDetents([.medium, .large])
        .cyDomainScreen(.player)
    }
    /// `postExcerpt`: collapse whitespace, then the first 12 characters plus "…". Nil when blank so the title can fill 「(仅图片动态)」.
    static func excerpt(_ contents: String?) -> String? {
        let flat = (contents ?? "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !flat.isEmpty else { return nil }
        return flat.count > 12 ? String(flat.prefix(12)) + "…" : flat
    }
}

/// Inline status for terminal and unknown deletion results.
struct SquareDeletionStatusView: View {
    let coordinator: SquareDeletionCoordinator
    let verify: () -> Void
    @Environment(\.locale) private var locale
    var body: some View {
        switch coordinator.phase {
        case .done(let target):
            if case .post = target {
                VStack(alignment: .leading, spacing: 4) {
                    Label { Text(verbatim: locale.pick("已删除", "Deleted")) } icon: { Image(systemName: "checkmark.circle").foregroundStyle(CYColor.successText) }
                        .accessibilityIdentifier("square.delete.done")
                    Text(verbatim: locale.pick("你的推文已被删除", "Your post has been removed."))
                }
            } else {
                Label { Text("square.xcx.delete.commentDone") } icon: { Image(systemName: "checkmark.circle").foregroundStyle(CYColor.successText) }
                    .accessibilityIdentifier("square.delete.done")
            }
        case .rejected(_, let message):
            VStack(alignment: .leading, spacing: 4) {
                Label { Text("square.xcx.delete.failed") } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.dangerText) }
                    .accessibilityIdentifier("square.delete.failed")
                if let message, !message.isEmpty { Text(verbatim: message).font(.caption).foregroundStyle(.secondary) }
            }
        case .unknown:
            VStack(alignment: .leading, spacing: 6) {
                Text("square.xcx.delete.unknown").accessibilityIdentifier("square.delete.unknown")
                Button("square.xcx.delete.verify", action: verify)
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("square.delete.verify")
            }
        case .disabled:
            Text("square.xcx.delete.unavailable").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("square.delete.unavailable")
        default: EmptyView()
        }
    }
}

/// K40 M-01d: one deletion coordinator per signed-in player or club. Merchant, US, and signed-out stay `.disabled()`,
/// so the v1 删除 row stays hidden (`isAllowed` is false). The cache keeps the confirm sheet's phase across redraws.
@MainActor enum SquarePlayerDeletionHost {
    private final class Slot {
        weak var session: AppSession?
        var key: String
        var coordinator: SquareDeletionCoordinator
        init(session: AppSession, key: String, coordinator: SquareDeletionCoordinator) {
            self.session = session
            self.key = key
            self.coordinator = coordinator
        }
    }
    private static var slots: [Slot] = []

    static func coordinator(_ session: AppSession) -> SquareDeletionCoordinator {
        slots.removeAll { $0.session == nil }
        let key = identity(session)
        if let slot = slots.first(where: { $0.session === session && $0.key == key }) { return slot.coordinator }
        slots.removeAll { $0.session === session }
        let coordinator = make(session, key: key)
        slots.append(Slot(session: session, key: key, coordinator: coordinator))
        return coordinator
    }

    private static func identity(_ session: AppSession) -> String {
        guard let context = session.currentRuntimeDependencyContext,
              MPFirstSocialApprovals.deletionApproval(session.composition, context) != nil else { return "off" }
        return "\(context.session.accountID)|\(context.session.epoch)|\(context.session.namespace)"
    }

    private static func make(_ session: AppSession, key: String) -> SquareDeletionCoordinator {
        guard key != "off", let context = session.currentRuntimeDependencyContext,
              let approval = MPFirstSocialApprovals.deletionApproval(session.composition, context),
              let api = session.regionalConfiguration?.apiConfiguration else { return .disabled() }
        return SquareDeletionCoordinator(
            service: SquareDeletionService(configuration: api, transport: session.runtimeHTTPTransport),
            configuration: api, approval: approval, current: { [weak session] in
                guard let session, let live = session.currentRuntimeDependencyContext, let token = session.token,
                      live.session.accountID == approval.accountID, live.session.namespace == approval.namespace else { return nil }
                return (namespace: live.session.namespace, accountID: live.session.accountID, token: token)
            })
    }
}
