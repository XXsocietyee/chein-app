import SwiftUI

/// Normal owned-license entry. The identity comes from the freshly decoded original license snapshot,
/// not a catalog item or a numeric template ID. The server verifies it again before any report write.
@MainActor struct ModOwnedContentReportLink: View {
    let reference: ModInstallationIdentity
    @Environment(\.locale) private var locale
    private var title: String { appLocalized("modOwnedReport.link", locale: locale) }
    var body: some View {
        NavigationLink { ModOwnedContentReportView(reference: reference) } label: {
            CYListRow(verbatim: title, trailing: .none) { CYRowIcon(systemImage: "flag") }
        }
        .accessibilityIdentifier("workshopCommerce.originalReleaseReport")
        .accessibilityLabel(Text(verbatim: title))
    }
}

@MainActor private struct ModOwnedContentReportView: View {
    let reference: ModInstallationIdentity
    @EnvironmentObject private var session: AppSession
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller: ModOwnedReportController?
    @State private var reason = ""
    @State private var confirming = false
    private func t(_ key: String) -> String { appLocalized(String.LocalizationValue("modOwnedReport." + key), locale: locale) }
    private var reportShown: Bool {
        guard let controller, controller.isCurrent, controller.target != nil else { return false }
        return controller.pending?.receipt == nil || controller.pending?.receipt?.state == "UNKNOWN"
    }
    var body: some View {
        Cloud25Screen(title: t("title"), seed: reference.moduleId, symbol: "flag") {
            CYImageCard(
                verbatim: Cloud25Copy.value(controller?.target?.title ?? reference.moduleId),
                fallback: LocalizedStringKey(stringLiteral: "—"),
                meta: Cloud25Copy.value(reference.releaseId)
            )
            CYInfoCard {
                CYListRow(verbatim: Cloud25Copy.value(reference.moduleId), meta: Cloud25Copy.value(reference.releaseId), trailing: .none) {
                    CYRowIcon(systemImage: "shippingbox")
                }
                #if DEBUG
                Text(verbatim: Cloud25Copy.value(reference.contentHash)).cyText(.meta).monospaced().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                #endif
                Text(verbatim: t("scope"))
                    .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            if let controller, controller.isCurrent {
                if controller.busy { CYSkeleton(label: "cy.state.loading") }
                if let target = controller.target { targetCard(controller, target) }
                if let pending = controller.pending { receiptCard(pending) }
                if !controller.message.isEmpty {
                    CYNoteBanner(text: Text(verbatim: t("unconfirmed")),
                                 symbol: "questionmark.circle", tone: .warning)
                }
                Cloud25Pill(title: t("refresh"), primary: !reportShown, enabled: !controller.busy) {
                    Task { await controller.refresh() }
                }
            } else {
                CYEmptyState(systemImage: "flag.slash", LocalizedStringKey(stringLiteral: t("unavailable")))
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $confirming,
            title: t("confirm.title"),
            message: t("confirm.message"),
            primaryTitle: t("confirm.submit"),
            secondaryTitle: t("confirm.cancel"),
            onPrimary: {
                confirming = false
                if let controller { Task { await controller.submit(reason: reason) } }
            },
            onSecondary: {
                confirming = false
            }
        )
        .task(id: session.modOwnedReportRevision) {
            controller?.invalidate(); reason = ""; confirming = false
            let opened = session.makeModOwnedReportController(reference: reference); controller = opened
            await opened?.refresh()
            if let opened {
                let delay = max(0, opened.expiresAt.timeIntervalSinceNow)
                do { try await Task.sleep(for: .seconds(delay)); guard !Task.isCancelled else { return }; opened.invalidate() }
                catch { } // Navigation/account change already invalidates the captured service.
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, let controller { Task { await controller.refresh() } }
        }
        .onDisappear { confirming = false; controller?.invalidate(); controller = nil; reason = "" }
    }

    private func targetCard(_ controller: ModOwnedReportController, _ target: ModOwnedReportTarget) -> some View {
        let confirmTitle = t(controller.pending == nil ? "submit" : "retry")
        let canSubmit = controller.canWrite && !reason.isEmpty && (controller.pending.map { $0.reasonSHA256 == ModOwnedReportPending.digest(reason) } ?? true)
        return CYInfoCard {
            Text(verbatim: target.title).cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Picker(t("reason"), selection: $reason) {
                Text(verbatim: t("reason.choose")).tag("")
                ForEach(target.reasons) { item in Text(verbatim: item.label).tag(item.code) }
            }
            .frame(minHeight: CYSpacing.minTouchTarget)
            if reportShown {
                Cloud25Pill(title: confirmTitle, primary: true, enabled: canSubmit) { confirming = true }
            }
            Text(verbatim: t("reason.note"))
                .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func receiptCard(_ pending: ModOwnedReportPending) -> some View {
        CYInfoCard {
            Cloud25Header(title: t("receipt.header"))
            #if DEBUG
            Text(verbatim: pending.requestId).cyText(.meta).monospaced().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            #endif
            CYStatusChip(verbatim: stateLabel(pending.receipt?.state), tone: tone(pending.receipt?.state), systemImage: "flag")
                .accessibilityLabel(Text(verbatim: stateLabel(pending.receipt?.state)))
            if let receipt = pending.receipt, receipt.state != "UNKNOWN" {
                Text(verbatim: t("receipt.recorded"))
                    .cyText(.body).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                if receipt.state == "ALREADY_REPORTED" {
                    Text(verbatim: t("receipt.alreadyReported"))
                        .cyText(.body).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                }
                if let task = receipt.auditTaskId {
                    CYFactRow(label: Text(verbatim: t("receipt.reviewTask")), value: String(task))
                }
                if let record = receipt.auditRecordId {
                    CYFactRow(label: Text(verbatim: t("receipt.reviewRecord")), value: String(record))
                }
                if let status = receipt.auditStatus {
                    CYFactRow(label: Text(verbatim: t("receipt.reviewStatus")), value: String(status))
                } else {
                    Text(verbatim: t("receipt.statusUnknown"))
                        .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(verbatim: t("receipt.noResult"))
                    .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func stateLabel(_ state: String?) -> String {
        switch state {
        case "SUBMITTED": return t("state.submitted")
        case "ALREADY_REPORTED": return t("state.alreadyReported")
        case "UNKNOWN", nil, "": return t("state.pending")
        default: return t("state.recorded")
        }
    }

    private func tone(_ state: String?) -> CYStatusTone {
        switch state {
        case "SUBMITTED": return .success
        case "ALREADY_REPORTED": return .info
        case "UNKNOWN", nil, "": return .warning
        default: return .neutral
        }
    }
}
