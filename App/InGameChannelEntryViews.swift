import SwiftUI

/// Coordinates unread summary polling and channel resolution for one in-game channel entry point.
@MainActor final class InGameChannelEntryModel: ObservableObject {
    @Published private(set) var summary: InGameChannelSummary?
    /// A refresh failed. The last summary stays; with no summary the entry shows the offline state.
    @Published private(set) var summaryStale = false
    @Published private(set) var activeChannel: InGameChannelRef?
    @Published private(set) var isOpening = false
    @Published var errorMessage: String?

    var unreadCount: Int? {
        guard let summary, summary.unread > 0 else { return nil }
        return summary.unread
    }

    var isMuted: Bool {
        (summary?.muted ?? activeChannel?.muted ?? 0) == 1
    }

    func refresh(scope: InGameChannelScope, host: InGameChannelHost?) async {
        guard let host, host.reader.isSummaryConfigured, host.reader.identity != nil, case .team = scope, scope.isValid else {
            summary = nil
            summaryStale = false
            return
        }
        do {
            let value = try await host.reader.channelSummary(scope)
            guard !Task.isCancelled else { return }
            summary = value
            summaryStale = false
        } catch is CancellationError {
            return
        } catch {
            summaryStale = true
        }
    }

    func open(scope: InGameChannelScope, host: InGameChannelHost?) async {
        guard !isOpening else { return }
        guard let host, host.reader.isConfigured, host.reader.identity != nil, case .team = scope, scope.isValid else {
            errorMessage = ""
            return
        }
        isOpening = true
        errorMessage = nil
        defer { isOpening = false }
        do {
            let resolved = try await host.reader.resolveChannel(scope)
            guard !Task.isCancelled else { return }
            activeChannel = resolved
        } catch is CancellationError {
            return
        } catch let failure as MessagingReadFailure {
            errorMessage = failure.message ?? ""
        } catch {
            errorMessage = ""
        }
    }

    func dismiss() {
        activeChannel = nil
    }
}

/// Reusable sheet presenting `MessagingHistoryView` in a `.medium`/`.large` detent sheet so
/// play/roam/city canvases remain visible underneath.
@MainActor struct InGameChannelSheetView: View {
    let channel: InGameChannelRef
    let host: InGameChannelHost
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            let conversation = channel.asConversation
            MessagingHistoryView(
                conversationID: channel.conversationId,
                conversation: conversation,
                reader: host.messagingReader,
                sender: host.messageSender(channel.conversationId),
                mediaReader: host.mediaReader,
                expanded: host.expanded
            )
            .id(host.viewIdentity())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        onDismiss()
                    } label: {
                        Text("ingame.channel.close")
                    }
                    .accessibilityIdentifier("ingame.channel.close")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .cyPlayerSheetGlass()
    }
}

/// Attaches summary refresh, channel sheet presentation, and failure alerts to any entry control.
@MainActor private struct InGameChannelPresentationModifier: ViewModifier {
    @ObservedObject var model: InGameChannelEntryModel
    let scope: InGameChannelScope
    let host: InGameChannelHost
    let reloadTrigger: AnyHashable
    @Environment(\.locale) private var locale

    private var resolvedErrorMessage: String {
        if let msg = model.errorMessage, !msg.isEmpty {
            return msg
        }
        return appLocalized("ingame.channel.errorBody", locale: locale)
    }

    func body(content: Content) -> some View {
        content
            .disabled(model.isOpening)
            .task(id: AnyHashable([AnyHashable(scope), AnyHashable(host.reader.identity), reloadTrigger])) {
                await model.refresh(scope: scope, host: host)
            }
            .cySheet(
                item: Binding(get: { model.activeChannel }, set: { if $0 == nil { model.dismiss() } }),
                onDismiss: { Task { await model.refresh(scope: scope, host: host) } }
            ) { channel in
                InGameChannelSheetView(channel: channel, host: host) {
                    model.dismiss()
                }
            }
            .cyRevolutBottomInfoCard(
                isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                ),
                title: appLocalized("ingame.channel.errorTitle", locale: locale),
                message: resolvedErrorMessage,
                confirmTitle: appLocalized("ingame.channel.close", locale: locale),
                onConfirm: { model.errorMessage = nil }
            )
    }
}

/// Compact toolbar button with unread badge overlay for Play, Roam, and City HUDs.
@MainActor struct InGameChannelToolbarButton: View {
    let scope: InGameChannelScope
    let titleKey: LocalizedStringKey
    let accessibilityID: String
    var reloadTrigger: AnyHashable = 0

    @Environment(\.inGameChannelHost) private var host
    @StateObject private var model = InGameChannelEntryModel()

    var body: some View {
        if let host, host.reader.isConfigured, host.reader.identity != nil, case .team = scope, scope.isValid {
            Button {
                Task { await model.open(scope: scope, host: host) }
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: model.summaryStale && model.summary == nil ? "wifi.slash" : (model.isOpening ? "ellipsis.bubble" : "bubble.left.and.bubble.right"))
                        .cyText(.bodyMedium)
                        .frame(minWidth: 32, minHeight: 32)
                    IMUnreadBadge(count: model.unreadCount, muted: model.isMuted)
                        .offset(x: 6, y: -4)
                }
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text(titleKey))
            .accessibilityIdentifier(accessibilityID)
            .modifier(InGameChannelPresentationModifier(model: model, scope: scope, host: host, reloadTrigger: reloadTrigger))
        }
    }
}

/// Inline card/row button with title, last-message preview, and unread badge for detail & board panels.
@MainActor struct InGameChannelRowButton: View {
    let scope: InGameChannelScope
    let titleKey: LocalizedStringKey
    let subtitleKey: LocalizedStringKey
    let accessibilityID: String
    var reloadTrigger: AnyHashable = 0

    @Environment(\.inGameChannelHost) private var host
    @Environment(\.cyPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var model = InGameChannelEntryModel()

    var body: some View {
        if let host, host.reader.isConfigured, host.reader.identity != nil, case .team = scope, scope.isValid {
            Button {
                Task { await model.open(scope: scope, host: host) }
            } label: {
                HStack(spacing: CYSpacing.md) {
                    Image(systemName: model.summaryStale && model.summary == nil ? "wifi.slash" : "bubble.left.and.bubble.right.fill")
                        .cyText(.sectionTitle)
                        .foregroundStyle(palette.brand)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        HStack(spacing: CYSpacing.xs) {
                            Text(titleKey)
                                .cyText(.bodyMedium)
                                .foregroundStyle(palette.textPrimary)
                            if model.isMuted {
                                Image(systemName: "bell.slash")
                                    .cyText(.meta)
                                    .foregroundStyle(palette.textTertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        if model.summaryStale, model.summary == nil {
                            Text("cy.kit.offline.title")
                                .cyText(.meta)
                                .foregroundStyle(palette.textSecondary)
                                .accessibilityIdentifier("ingame.channel.offline")
                        } else if let preview = model.summary?.lastMsgText, !preview.isEmpty {
                            Text(verbatim: preview)
                                .cyText(.meta)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        } else {
                            // i18n r1: the localized hint can run long in English; wrap rather than truncate.
                            Text(subtitleKey)
                                .cyText(.meta)
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: CYSpacing.sm)
                    IMUnreadBadge(count: model.unreadCount, muted: model.isMuted)
                    if model.isOpening {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(palette.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, CYSpacing.xs)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .accessibilityLabel(Text(titleKey))
            .accessibilityIdentifier(accessibilityID)
            .modifier(InGameChannelPresentationModifier(model: model, scope: scope, host: host, reloadTrigger: reloadTrigger))
        }
    }
}
