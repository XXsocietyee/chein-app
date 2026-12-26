import SwiftUI

@MainActor struct SquareReportContext {
    let coordinator: SquareReportCoordinator
    let access: any SquareReportAccess
}
private struct SquareReportContextKey: EnvironmentKey { static let defaultValue: SquareReportContext? = nil }
extension EnvironmentValues {
    var squareReportContext: SquareReportContext? {
        get { self[SquareReportContextKey.self] }
        set { self[SquareReportContextKey.self] = newValue }
    }
}

@MainActor struct SquareReportView: View {
    let target: SquareReportTarget
    let context: SquareReportContext?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var step: Step = .confirm
    @State private var showsConfirm = true
    @State private var accepted = false
    @State private var snapshot: SquareReportSnapshot?
    @State private var picked: String?
    @State private var busy = false
    @State private var submitting = false
    @State private var toast: String?
    @State private var generation = 0
    @State private var actionTask: Task<Void, Never>?
    private var isComment: Bool { target.type == "COMMENT" }
    private var confirmTitle: String {
        isComment
            ? appLocalized("club.community.reportComment", locale: locale)
            : appLocalized("squareReport.title", locale: locale)
    }
    private var confirmBody: String {
        isComment
            ? ChannelCopy.text("确认举报这条评论？举报后将提交平台审核。", "Report this comment? It will be sent for platform review.", locale: locale)
            : ChannelCopy.text("确认举报这条内容？举报后将提交平台审核。", "Report this content? It will be sent for platform review.", locale: locale)
    }
    var body: some View {
        Group {
            if step == .reasons, let snapshot {
                List {
                    ForEach(snapshot.policy.reasons) { reason in
                        Button {
                            picked = reason.id
                        } label: {
                            HStack {
                                Text(verbatim: reason.label)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                if picked == reason.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(CYColor.brand)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                        .accessibilityAddTraits(picked == reason.id ? .isSelected : [])
                        .accessibilityIdentifier("squareReport.reason." + reason.id)
                        .listRowBackground(PlayerPaperRow())
                    }
                    Section {
                        Button { submitPicked(snapshot) } label: {
                            Text(verbatim: appLocalized("im.reportPeer.submit", locale: locale))
                        }
                        .disabled(busy || picked == nil)
                        .accessibilityIdentifier("squareReport.confirm")
                        .listRowBackground(PlayerPaperRow())
                    }
                }
                .listStyle(.insetGrouped)
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .playerPaperCanvas()
        .cyPageTitle(verbatim: step == .reasons ? appLocalized("im.reportPeer.pickHeader", locale: locale) : "")
        .privacySensitive()
        .toolbar {
            if step != .confirm {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        generation += 1
                        actionTask?.cancel()
                        dismiss()
                    } label: { Text(verbatim: appLocalized("action.cancel", locale: locale)) }
                        .disabled(submitting)
                        .accessibilityIdentifier("squareReport.reasonCancel")
                }
            }
        }
        .interactiveDismissDisabled(submitting)
        .cyDialogSheet(Text(verbatim: confirmTitle), isPresented: $showsConfirm, titleVisibility: .visible) {
            Button {
                accepted = true
            } label: {
                Text(verbatim: appLocalized("square.report", locale: locale))
            }
            .accessibilityIdentifier("squareReport.report")
            Button(role: .cancel) { } label: {
                Text(verbatim: appLocalized("action.cancel", locale: locale))
            }
            .accessibilityIdentifier("squareReport.close")
        } message: {
            Text(verbatim: confirmBody)
        }
        .onChange(of: showsConfirm) { _, open in
            guard !open else { return }
            if accepted {
                accepted = false
                guard step == .confirm else { return }
                step = .waiting
                actionTask = Task { await load() }
            } else if step == .confirm {
                dismiss()
            }
        }
        .cyToast(verbatimMessage: $toast)
        .onChange(of: scenePhase) { _, next in
            if next != .active { generation += 1; actionTask?.cancel() }
        }
        .onChange(of: context?.access.identity) { _, _ in
            generation += 1
            actionTask?.cancel()
            guard step != .confirm else { return }
            snapshot = nil
            picked = nil
            step = .waiting
            toast = line("登录身份已变化，请重试", "Your sign-in changed. Please try again.")
        }
        .onDisappear { generation += 1; actionTask?.cancel() }
        .accessibilityIdentifier("squareReport.editor")
        .cyDomainScreen(.player)
    }
    private func load() async {
        generation += 1
        let ticket = generation
        busy = true
        defer { if ticket == generation { busy = false } }
        guard let context else {
            toast = line("举报原因暂不可用", "Report reasons aren't available.")
            return
        }
        do {
            let value = try await context.coordinator.reload(target: target, access: context.access)
            guard ticket == generation, !Task.isCancelled else { return }
            guard !value.policy.reasons.isEmpty else {
                toast = line("举报原因暂不可用", "Report reasons aren't available.")
                return
            }
            snapshot = value
            step = .reasons
        } catch {
            guard ticket == generation, !Task.isCancelled, !(error is CancellationError) else { return }
            toast = failureLine(error)
        }
    }
    private func submitPicked(_ snapshot: SquareReportSnapshot) {
        guard !busy, let context, let picked,
              let reason = snapshot.policy.reasons.first(where: { $0.id == picked }) else { return }
        let review: SquareReportReview
        do {
            review = try context.coordinator.prepare(
                snapshot: snapshot,
                reasonCode: reason.id,
                description: reason.label,
                access: context.access)
        } catch {
            if error is CancellationError { return }
            toast = failureLine(error)
            return
        }
        actionTask = Task { await send(review) }
    }
    private func send(_ review: SquareReportReview) async {
        guard !submitting, let context else { return }
        let ticket = generation
        submitting = true
        step = .waiting
        snapshot = nil
        defer { if ticket == generation { submitting = false } }
        do {
            _ = try await context.coordinator.confirm(review, access: context.access)
            guard ticket == generation, !Task.isCancelled else { return }
            toast = line("已提交举报", "Report submitted")
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard ticket == generation, !Task.isCancelled else { return }
            dismiss()
        } catch {
            guard ticket == generation, !Task.isCancelled, !(error is CancellationError) else { return }
            toast = failureLine(error)
            guard case .rejected = error as? SquareReportFailure,
                  !context.coordinator.isLocked(target: target, identity: review.snapshot.identity) else { return }
            // The server refused and stored nothing: say why, then offer fresh reasons for a new report.
            let sentence: String? = context.coordinator.refusal(target: target, identity: review.snapshot.identity)
            if let sentence, ChannelCopy.isChinese(locale) { toast = sentence }
            submitting = false
            await load()
        }
    }
    private func failureLine(_ error: Error) -> String {
        switch error as? SquareReportFailure {
        case .disabled:
            return line("举报原因暂不可用", "Report reasons aren't available.")
        case .signedOut:
            return line("登录身份已变化，请重试", "Your sign-in changed. Please try again.")
        case .busy:
            return line("举报正在处理中", "A report is already being submitted")
        case .unknown:
            return line("举报结果未确认", "We couldn't confirm the report.")
        case .locked:
            return line("已提交过举报", "You already reported this.")
        case .rejected, .stale, .invalid, .malformed:
            return line("举报失败", "Report failed")
        case nil:
            return error is URLError
                ? line("网络异常，请重试", "Network error. Please try again.")
                : line("举报失败", "Report failed")
        }
    }
    private func line(_ zh: String, _ en: String) -> String {
        ChannelCopy.text(zh, en, locale: locale)
    }
    private enum Step { case confirm, waiting, reasons }
}
