import SwiftUI
import L11Checkout

/// Host cancel-and-refund panel and confirmation sheet for `pages/activity/detail`
/// (`subpackageMember/components/cy/scene-play-activity-detail` + `utils/danger-actions.js`).
@MainActor final class ActivityHostCancelModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case blocked(String?)
        case unknownCount
        case networkError
        case ready(paidPlayers: Int)
        case cancelled(String?)
    }

    let activityID: Int
    private let access: any ActivityHostCancelAccess
    @Published var phase: Phase = .loading
    @Published var reason: String = ""
    @Published var busy: Bool = false
    @Published var submitError: String? = nil

    init(activityID: Int, access: any ActivityHostCancelAccess) {
        self.activityID = activityID
        self.access = access
    }

    var paidPlayers: Int? {
        if case .ready(let count) = phase { return count }
        return nil
    }

    var canSubmit: Bool {
        !busy && ActivityHostCancelRules.canSubmit(reason: reason, paidPlayers: paidPlayers)
    }

    func loadPreview() async {
        guard !busy else { return }
        phase = .loading
        submitError = nil
        do {
            let preview = try await access.preview(activityID: activityID)
            switch preview {
            case .paidPlayers(let count):
                phase = .ready(paidPlayers: count)
            case .blocked(let msg):
                phase = .blocked(msg)
            case .unknownCount:
                phase = .unknownCount
            }
        } catch is CancellationError {
        } catch {
            phase = .networkError
        }
    }

    func submit() async -> Bool {
        guard canSubmit else { return false }
        busy = true
        submitError = nil
        defer { busy = false }
        do {
            let outcome = try await access.cancel(activityID: activityID, reason: reason)
            switch outcome {
            case .cancelled(let msg):
                phase = .cancelled(msg)
                return true
            case .rejected(let msg):
                // The server's sentence only on the Chinese page and only when L11ServerSentence allows it.
                let chinese: Bool = Locale.current.language.languageCode?.identifier == "zh"
                let sentence: String? = chinese ? L11ServerSentence.usable(msg) : nil
                submitError = sentence ?? appLocalized("i18nR3.cancelFailed", locale: .current)
                return false
            }
        } catch is CancellationError {
            return false
        } catch ActivityHostCancelFailure.busy {
            // Nothing was sent: an earlier cancel of this event has not answered yet.
            submitError = PlayCloseCopy.text("上一次取消还在处理，请稍候", "An earlier cancel is still on its way. Please wait", .current)
            return false
        } catch {
            submitError = appLocalized("i18nR3.cancelFailed", locale: .current)
            return false
        }
    }
}

@MainActor struct ActivityHostCancelSection: View {
    let detail: ActivityDetail
    let access: any ActivityHostCancelAccess
    var onCancelled: () async -> Void
    @Environment(\.locale) private var locale
    @State private var showingSheet = false
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    /// Copy from `Localizable` (`activity.hostCancel.*`, k60-states #422), MP `scene-play-activity-detail` wording.
    private func s(_ key: String) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }

    var body: some View {
        if !detail.isCancelled,
           ActivityHostCancelRules.isHost(hostMemberID: detail.hostMemberID, accountID: access.accountID) {
            Section {
                Button(role: .destructive) {
                    showingSheet = true
                } label: {
                    Label { Text(verbatim: s("activity.hostCancel.title")) } icon: { Image(systemName: "xmark.octagon") }
                }
                .disabled(!access.enabled)
                .accessibilityIdentifier("activity.hostCancel.open")
                .accessibilityLabel(Text(verbatim: s("activity.hostCancel.title")))
            } header: {
                Text(s("activity.hostCancel.header"))
            } footer: {
                if ActivityHostCancelRefundGate.open {
                    Text(s("activity.hostCancel.footerPaid"))
                } else {
                    Text(s("activity.hostCancel.footerUnpaid"))
                }
            }
            .cySheet(isPresented: $showingSheet) {
                ActivityHostCancelSheet(detail: detail, access: access) {
                    showingSheet = false
                    await onCancelled()
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}

@MainActor struct ActivityHostCancelSheet: View {
    let detail: ActivityDetail
    @StateObject private var model: ActivityHostCancelModel
    var onCompleted: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var confirming = false
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    /// Copy from `Localizable` (`activity.hostCancel.*`, k60-states #422), MP `scene-play-activity-detail` wording.
    private func s(_ key: String) -> String {
        appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)
    }

    /// A server sentence as this page may show it: Chinese page only, short Chinese, no "exception"/"error".
    private func serverSentence(_ server: String?) -> String? {
        c.isChinese ? L11ServerSentence.usable(server) : nil
    }

    init(detail: ActivityDetail, access: any ActivityHostCancelAccess, onCompleted: @escaping () async -> Void) {
        self.detail = detail
        self.onCompleted = onCompleted
        _model = StateObject(wrappedValue: ActivityHostCancelModel(activityID: detail.summary.id, access: access))
    }

    var body: some View {
        NavigationStack {
            List {
                switch model.phase {
                case .loading:
                    Section {
                        CYSkeleton(variant: .formSection, label: "activity.hostCancel.loading")
                            .accessibilityIdentifier("activity.hostCancel.loading")
                            .listRowBackground(Color.clear)
                    }
                case .blocked(let msg):
                    Section {
                        let shown = serverSentence(msg) ?? s("activity.hostCancel.blockedFallback")
                        // MP scene-play-activity-detail/index.wxml:124: cy-error 暂不能取消这场活动 · sub cancelError · 重新检查.
                        ContentUnavailableView {
                            Label {
                                Text(verbatim: s("activity.hostCancel.blockedTitle"))
                            } icon: { Image(systemName: "exclamationmark.triangle") }
                        } description: {
                            Text(verbatim: shown)
                        } actions: { CYStateActions {
                            Button {
                                Task { await model.loadPreview() }
                            } label: { Text(verbatim: s("activity.hostCancel.recheck")) }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("activity.hostCancel.recheck")
                            .accessibilityLabel(Text(verbatim: s("activity.hostCancel.recheck")))
                        } }
                        .accessibilityIdentifier("activity.hostCancel.blocked")
                    }
                case .unknownCount, .networkError:
                    Section {
                        ContentUnavailableView {
                            Label {
                                Text(verbatim: s("activity.hostCancel.countUnknownTitle"))
                            } icon: { Image(systemName: "exclamationmark.triangle") }
                        } description: {
                            Text(verbatim: s("activity.hostCancel.countUnknownDetail"))
                        } actions: { CYStateActions {
                            Button {
                                Task { await model.loadPreview() }
                            } label: { Text(verbatim: s("activity.hostCancel.recheck")) }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityLabel(Text(verbatim: s("activity.hostCancel.recheck")))
                        } }
                        .accessibilityIdentifier("activity.hostCancel.error")
                    }
                case .ready(let paidCount):
                    readyContent(paidCount: paidCount)
                case .cancelled(let serverMsg):
                    Section {
                        Label { Text(verbatim: s("activity.hostCancel.cancelledTitle")) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText) }
                            .font(.headline)
                        Text(verbatim: serverSentence(ActivityHostCancelRules.completionNotice(serverMessage: serverMsg))
                                ?? s("activity.hostCancel.cancelledNotice"))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("activity.hostCancel.notice")

                        Button {
                            Task { await onCompleted() }
                        } label: { Text(verbatim: s("action.done")) }
                        .accessibilityIdentifier("activity.hostCancel.done")
                        .accessibilityLabel(Text(verbatim: s("action.done")))
                    }
                    .accessibilityIdentifier("activity.hostCancel.cancelled")
                }
            }
            .listStyle(.insetGrouped)
            .cyPageTitle(verbatim: s("activity.hostCancel.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(s("action.close")) {
                        // After a successful cancel, closing is the acknowledgement: refresh the parent as "Done" does.
                        if case .cancelled = model.phase { Task { await onCompleted() } } else { dismiss() }
                    }
                        .disabled(model.busy)
                        .accessibilityIdentifier("activity.hostCancel.close")
                        .accessibilityLabel(Text(verbatim: s("action.close")))
                }
            }
            .task { await model.loadPreview() }
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { confirming && ActivityHostCancelRefundGate.open }, set: { if !$0 { confirming = false } }),
                title: s("activity.hostCancel.alertTitle"),
                message: confirmMessage,
                primaryTitle: s("activity.hostCancel.alertConfirm"),
                secondaryTitle: s("activity.hostCancel.alertKeep"),
                isBusy: model.busy,
                onPrimary: {
                    confirming = false
                    Task { _ = await model.submit() }
                },
                onSecondary: {
                    confirming = false
                }
            )
        }
        .accessibilityIdentifier("activity.hostCancel.sheet")
    }

    /// Same copy as the MP danger-action dialog (`PlayAreaHostCancelModal`).
    private var confirmMessage: String {
        guard let count = model.paidPlayers else {
            return appLocalized("activity.hostCancel.countUnknownMessage", locale: locale)
        }
        return appLocalized("activity.hostCancel.refundAll \(count)", locale: locale)
    }

    @ViewBuilder
    private func readyContent(paidCount: Int) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: detail.summary.name.isEmpty ? s("activity.hostCancel.untitled") : detail.summary.name)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: ActivityHostCancelRefundGate.open
                    ? appLocalized("activity.hostCancel.refundAll \(paidCount)", locale: locale)
                    : s("activity.hostCancel.summaryUnpaid"))
                    .foregroundStyle(ActivityHostCancelRefundGate.open ? CYColor.dangerText : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("activity.hostCancel.summary")

            if ActivityHostCancelRefundGate.open {
                Label { Text(verbatim: s("activity.hostCancel.notifyAttendees")) } icon: { Image(systemName: "bell.badge") }
                Label { Text(verbatim: s("activity.hostCancel.refundOriginal")) } icon: { Image(systemName: "arrow.uturn.backward.circle") }
                Label { Text(verbatim: s("activity.hostCancel.unlistedFinal")) } icon: { Image(systemName: "xmark.bin") }
            } else {
                Label { Text(verbatim: s("activity.hostCancel.notifyAttendees")) } icon: { Image(systemName: "bell.badge") }
                    .accessibilityIdentifier("activity.hostCancel.moneyClosed")
            }
        } header: {
            Text(verbatim: s("activity.hostCancel.consequencesHeader"))
        }

        Section {
            TextField(
                s("activity.hostCancel.reasonPlaceholder"),
                text: $model.reason,
                axis: .vertical
            )
            .lineLimit(2...5)
            .disabled(model.busy)
            .accessibilityLabel(Text(verbatim: s("activity.hostCancel.reasonHeader")))
            .accessibilityIdentifier("activity.hostCancel.reason")

            if let err = model.submitError {
                // MP scene-play-activity-detail/index.wxml:128: cy-error 活动取消失败 · sub cancelError · 重试 (submitCancel → confirm again).
                ContentUnavailableView {
                    Label {
                        Text(verbatim: s("activity.hostCancel.submitFailedTitle"))
                    } icon: { Image(systemName: "exclamationmark.triangle") }
                } description: {
                    Text(verbatim: c.tr(err))
                } actions: { CYStateActions {
                    Button {
                        guard ActivityHostCancelRefundGate.open else { return }
                        confirming = true
                    } label: { Text(verbatim: s("action.retry")) }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .disabled(!model.canSubmit || !ActivityHostCancelRefundGate.open)
                    .accessibilityIdentifier("activity.hostCancel.retry")
                    .accessibilityLabel(Text(verbatim: s("action.retry")))
                } }
                .accessibilityIdentifier("activity.hostCancel.submitError")
            }
        } header: {
            Text(verbatim: s("activity.hostCancel.reasonHeader"))
        } footer: {
            // Validation sits in the section footer, as the system draws it.
            let trimmed = ActivityHostCancelRules.trimmedReason(model.reason)
            HStack(alignment: .firstTextBaseline) {
                if trimmed.count > ActivityHostCancelRules.reasonLimit {
                    Text(verbatim: s("activity.hostCancel.reasonTooLong"))
                        .foregroundStyle(CYColor.dangerText)
                } else if trimmed.isEmpty {
                    Text(verbatim: s("activity.hostCancel.reasonRequired"))
                }
                Spacer(minLength: 8)
                Text(verbatim: "\(trimmed.count)/\(ActivityHostCancelRules.reasonLimit)")
                    .monospacedDigit().accessibilityLabel(Text("a11y.value.characters \(Int(trimmed.count)) \(Int(ActivityHostCancelRules.reasonLimit))"))
                    .foregroundStyle(trimmed.count > ActivityHostCancelRules.reasonLimit ? CYColor.dangerText : Color.secondary)
            }
        }

        Section {
            Button(role: .destructive) {
                guard ActivityHostCancelRefundGate.open else { return }
                confirming = true
            } label: {
                Text(verbatim: s("activity.hostCancel.confirmButton"))
                    .frame(maxWidth: .infinity)
            }
            .disabled(!model.canSubmit || !ActivityHostCancelRefundGate.open)
            .accessibilityIdentifier("activity.hostCancel.confirm")
            .accessibilityLabel(Text(verbatim: s("activity.hostCancel.confirmButton")))
        }
    }
}

/// Owner 2026-12-01 (v1 without IAP): the host's cancel-and-refund is a refund, not a purchase. It follows the Core
/// host-cancel-refund switch (on for an installed host), not the payment switch that v1 closes.
enum ActivityHostCancelRefundGate {
    static var open: Bool { ReleaseMoneyWriteSwitch.hostCancelRefundEnabled }
}
