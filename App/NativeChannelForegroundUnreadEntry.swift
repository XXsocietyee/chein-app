import SwiftUI

/// This is the existing server unread projection, not APNs/FCM delivery telemetry.
@MainActor struct NativeChannelUnreadSummaryContent: View {
    @Environment(\.themeDomain) private var domain
    @Bindable var model: NativeChannelNotificationCoordinator
    /// k60 #358: the failed read offers one Retry (the host's own refresh), P41/P42.
    var onRetry: (() -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s1) {
            if let unread = model.unread {
                LabeledContent { Text(verbatim: String(unread.total)) } label: { Text("d7.channelUnread.total") }
                    .accessibilityIdentifier("notification.foreground.total")
                LabeledContent { Text(verbatim: String(unread.byTab.dm)) } label: { Text("d7.channelUnread.direct") }
                LabeledContent { Text(verbatim: String(unread.byTab.sys)) } label: { Text("d7.channelUnread.system") }
                LabeledContent { Text(verbatim: String(unread.byTab.channel)) } label: { Text("d7.channelUnread.channels") }
                if unread.hasMention == 1 { LabeledContent { Text(verbatim: String(unread.mentionCount)) } label: { Text("d7.channelUnread.mentions") } }
            } else if model.isBusy {
                CYSkeleton(variant: .row, label: "d7.channelUnread.loading")
            } else if model.unreadIssue {
                CYInlineError("d7.channelUnread.failed", retryTitle: "action.retry", onRetry: onRetry)
            } else { LabeledContent { Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil)) } label: { Text("d7.channelUnread.total") } }
        }.cyText(.body)
            .privacySensitive()
        .tint(Theme.Color.accent(in: domain))
    }
}

/// Requests one unread-directory refresh per committed seen-ACK receipt. An unknown or failed
/// outcome never refreshes; the receipt itself is the only evidence of a server-side change.
@MainActor final class NativeChannelSeenAckRefreshGate {
    private var lastReceipt: NativeChannelReadReceipt?
    private let refresh: () -> Void
    init(refresh: @escaping () -> Void) { self.refresh = refresh }
    func seenReceipt(_ receipt: NativeChannelReadReceipt?) {
        guard let receipt, receipt != lastReceipt else { return }
        lastReceipt = receipt
        refresh()
    }
}

/// One retained original coordinator per visible identity. Foreground/re-entry only read.
/// No settings write, ACK, token registration, permission prompt or automatic retry of a write.
@MainActor struct NativeChannelForegroundUnreadEntry: View {
    @Environment(\.themeDomain) private var domain
    let makeFlow: () -> NativeChannelNotificationCoordinator?
    let identity: MessagingReadIdentity?
    let currentIdentity: () -> MessagingReadIdentity?
    let onRecovered: () -> Void
    var onReadModelChanged: ((NativeChannelNotificationCoordinator?) -> Void)? = nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var permission = NativeNotificationPermissionState(provider: NativeNotificationPermissionAdapter())
    @State private var model: NativeChannelNotificationCoordinator?
    @State private var visible = false
    private var current: Bool { visible && identity != nil && currentIdentity() == identity }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if current, let model {
                NativeChannelUnreadSummaryContent(model: model, onRetry: { Task { await refresh() } })
                if let snapshot = permission.snapshot {
                    LabeledContent { Text(permissionKey(snapshot.authorization)) } label: { Text("d7.channelUnread.systemNotifications") }
                }
                Button("d7.channelUnread.refresh") { Task { await refresh() } }
                    .disabled(model.isBusy)
                    .accessibilityIdentifier("notification.foreground.recover")
            }
        }.cyText(.body)
            .privacySensitive()
        .task { visible = true; await refresh() }
        .onDisappear { retire() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, visible { Task { await refresh() } }
            else if phase != .active { onReadModelChanged?(nil); model?.deactivate(); permission.retire() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NativePushAttemptReader.originalReadCommitted)) { _ in
            if current, scenePhase == .active { Task { await refresh() } }
        }
        .onChange(of: currentIdentity()) { _, value in if value != identity { retire() } }
        .tint(Theme.Color.accent(in: domain))
    }
    private func permissionKey(_ authorization: NativeNotificationPermissionAuthorization) -> LocalizedStringKey {
        switch authorization {
        case .notDetermined: return "d7.channelUnread.permission.notDetermined"
        case .denied: return "d7.channelUnread.permission.denied"
        case .authorized: return "d7.channelUnread.permission.authorized"
        case .provisional: return "d7.channelUnread.permission.provisional"
        case .ephemeral: return "d7.channelUnread.permission.ephemeral"
        case .unknown: return "d7.channelUnread.permission.unknown"
        }
    }
    private func refresh() async {
        guard current, scenePhase == .active else { return }
        if model == nil || model?.isCurrent != true {
            model?.deactivate(); model = makeFlow()
        }
        guard let active = model else { onReadModelChanged?(nil); await permission.refresh(); return }
        onReadModelChanged?(active)
        active.onUnreadSummary = { [weak active] summary in
            guard let active, current, model === active, active.isCurrent else { return }
            // Native r2 M4: channel unread rising on this existing scene-active read → message island.
            IslandUnreadBridge.observe(source: "channel", total: Int(summary.byTab.channel), title: { .localized("island.message.channel \($0)") }) {
                MPNotificationTapRouter.shared.open(pagePath: IslandRoutes.messageCenter)
            }
            // Read-only original inbox reload, never ACK or a claim of device delivery.
            onRecovered()
        }
        await active.activateUnreadRecovery()
        guard current, model === active else { return }
        await permission.refresh() // OS read only; no requestFromUserAction/openSettings call here.
    }
    private func retire() {
        onReadModelChanged?(nil)
        visible = false; model?.onUnreadSummary = nil; model?.deactivate(); model = nil; permission.retire()
    }
}

/// The original per-channel cursor state, not a share of global unread/mentions and not an ACK.
@MainActor struct NativeChannelReadStateContent: View {
    let state: NativeChannelNotificationReadState
    @Environment(\.locale) private var locale
    private func text(_ key: String) -> String { NativeChannelNotificationPresentation.localized(key, locale: locale) }
    private func format(_ key: String, _ values: String...) -> String {
        String(format: text(key), locale: locale, arguments: values.map { $0 as CVarArg })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if state.readStateAvailable == 1, let unread = state.unread, let mentions = state.mentionCount {
                Text(verbatim: format("notification.readState.counts", String(unread), String(mentions)))
            } else { Text(verbatim: text("notification.readState.unavailable")) }
        }
        .cyText(.bodyCompact).foregroundStyle(.secondary)
        .privacySensitive()
        .accessibilityIdentifier("notification.readState.\(state.channelID)")
    }
}
