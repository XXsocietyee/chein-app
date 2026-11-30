import SwiftUI

/// OWN-U02-04. The source line stays visible. Continue-current is local. Diff and save-as-new are not offered without a server action.
struct SourceLineageSection: View {
    let revisionID: String?
    @State private var continued = false
    @Environment(\.locale) private var locale

    private var facts: SourceLineagePresentation { SourceLineagePresentation(sourceContentRevisionId: revisionID) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("order.afterSale.source.title").cyText(.meta)
            Text(verbatim: facts.historyLine(chinese: W8Text.isChinese))
                .cyText(.bodyCompact)
                .accessibilityIdentifier("sourceLineage.identity")
            labeled("order.afterSale.source.continueCurrent", continueValue)
            labeled("order.afterSale.source.viewDiff", WP09Copy.unknown)
            labeled("order.afterSale.source.saveAsNew", WP09Copy.unknown)
            if facts.continueCurrent {
                Button {
                    continued = true
                } label: { Text("order.afterSale.source.continueCurrent") }
                .accessibilityIdentifier("sourceLineage.continue")
            }
        }
        .accessibilityIdentifier("sourceLineage.section")
    }

    private var continueValue: String {
        guard facts.continueCurrent else { return WP09Copy.unknown }
        if continued {
            return appLocalized("order.afterSale.source.staying", locale: locale)
        }
        return appLocalized("order.afterSale.source.available", locale: locale)
    }

    private func labeled(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).cyText(.meta)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: value).cyText(.meta)
        }
    }
}

/// OWN-U06-02 and OWN-U06-04 on the team page. Missing facts are an em dash. Club headcount is not this session's participant count.
struct TeamRoleAndSharedSection: View {
    let role: TeamPlayRoleFacts?
    let shared: TeamSharedOutcome?

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(verbatim: W8Text.t("我的角色与私密线索", "My role and private clues")).cyText(.cardTitle)
                .accessibilityIdentifier("team.role.section")
            labeled(W8Text.t("我的角色", "My role"), role?.myRoleLabel)
            labeled(W8Text.t("我的任务", "My task"), role?.myTask)
            labeled(W8Text.t("我能贡献的证据", "Evidence I can contribute"), role?.myEvidence.joined(separator: "\n"))
            labeled(W8Text.t("当前等谁", "Who is waited on"), role?.waitingOn)
            labeled(W8Text.t("只属于我的线索", "Clues that are only mine"), role?.myPrivateClues.joined(separator: "\n"))
            Text(verbatim: W8Text.t("组织者与共同成果", "Organizer and shared results")).cyText(.cardTitle)
                .accessibilityIdentifier("team.shared.section")
            labeled(W8Text.t("当前谁需要处理", "Who needs to act"), shared?.whoMustAct)
            labeled(W8Text.t("章节放行", "Chapter release"), shared?.chapterRelease)
            Text(verbatim: shared?.pausedLine(chinese: W8Text.isChinese) ?? WP09Copy.unknown).cyText(.meta)
                .accessibilityIdentifier("team.shared.paused")
            labeled(W8Text.t("共同成果", "Shared result"), shared?.summary)
            labeled(W8Text.t("统计范围", "Population"), shared?.population)
            labeled(W8Text.t("时间窗", "Time window"), shared?.timeWindow)
            labeled(W8Text.t("俱乐部人数", "Club headcount"), shared?.countLine(shared?.clubHeadcount))
            labeled(W8Text.t("本局参与人数", "People in this session"), shared?.countLine(shared?.sessionParticipants))
        }
        .accessibilityIdentifier("team.roleAndShared")
    }

    private func labeled(_ title: String, _ value: String?) -> some View {
        let shown = value?.isEmpty == false ? value! : WP09Copy.unknown
        return HStack(alignment: .firstTextBaseline) {
            Text(verbatim: title).cyText(.meta)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: shown).cyText(.bodyCompact).multilineTextAlignment(.trailing)
        }
    }
}

/// OWN-U07-01. Amounts come from the server. Mixed tickets do not borrow one ticket's terms.
struct OrderDeliverySection: View {
    let delivery: OrderDeliveryFacts?
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("order.afterSale.delivery.title").cyText(.cardTitle)
            if let delivery {
                Text(verbatim: delivery.headline(chinese: W8Text.isChinese))
                    .accessibilityIdentifier("order.delivery.headline")
                if !delivery.mixedTickets {
                    labeled("order.afterSale.delivery.beneficiary", delivery.beneficiaryKind)
                    labeled("order.afterSale.delivery.serviceStarts", delivery.serviceStartAt)
                    labeled("order.afterSale.delivery.serviceEnds", delivery.serviceEndAt)
                }
                if let refund = delivery.refundLine(chinese: W8Text.isChinese) {
                    labeled("order.afterSale.delivery.refundRule", refund)
                }
                labeled("order.afterSale.delivery.amount", delivery.amountLine)
            } else {
                Text(verbatim: WP09Copy.unknown).accessibilityIdentifier("order.delivery.unknown")
            }
        }
        .accessibilityIdentifier("order.delivery.section")
    }

    private func labeled(_ title: LocalizedStringKey, _ value: String?) -> some View {
        HStack {
            Text(title).cyText(.meta)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: value?.isEmpty == false ? value! : WP09Copy.unknown).cyText(.meta)
        }
    }
}

/// OWN-U07-02. Checking, received, pending, cancelled, failed and unknown stay separate. SDK success does not unlock a pending order.
struct OrderPaymentReturnSection: View {
    let loading: Bool
    let payment: Int?
    let registration: Int?
    let channels: [String]?
    private var phase: PaymentReturnPhase { PaymentReturnPhase(loading: loading, payment: payment, registration: registration) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("order.afterSale.paymentReturn.title").cyText(.cardTitle)
            Text(verbatim: phase.title(chinese: W8Text.isChinese))
                .accessibilityIdentifier("order.paymentReturn.phase")
            Text(verbatim: PaymentChannelNote(channels: channels, chinese: W8Text.isChinese).text)
                .cyText(.meta)
            Text(phase.unlocksEntitlement
                 ? LocalizedStringKey("order.afterSale.paymentReturn.received")
                 : LocalizedStringKey("order.afterSale.paymentReturn.pendingLocked"))
                .cyText(.meta)
                .accessibilityIdentifier("order.paymentReturn.entitlement")
        }
        .accessibilityIdentifier("order.paymentReturn.section")
    }
}

/// OWN-U07-04. Pending, processing and completed amounts are the server's. An incomplete set does not show a definite total.
struct OrderPartialRefundSection: View {
    let settlement: OrderSettlementFacts?
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("order.afterSale.refund.title").cyText(.cardTitle)
            let facts = settlement
            labeled("order.afterSale.refund.stage", facts?.stageLine ?? WP09Copy.unknown)
            labeled("order.afterSale.refund.refundable", facts?.pendingLine ?? WP09Copy.unknown)
            labeled("order.afterSale.refund.inProgress", facts?.processingLine ?? WP09Copy.unknown)
            labeled("order.afterSale.refund.completed", facts?.completedLine ?? WP09Copy.unknown)
            labeled("order.afterSale.refund.total", facts?.totalLine(chinese: W8Text.isChinese) ?? appLocalized("order.afterSale.refund.totalIncomplete", locale: locale))
        }
        .accessibilityIdentifier("order.refundImpact.section")
    }

    private func labeled(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title).cyText(.meta)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: value).cyText(.meta).accessibilityIdentifier("order.refundImpact.value")
        }
    }
}

/// OWN-U07-05. Accrual is not the marketing allocation and it is not a withdrawable balance. Unknown shows no amount.
struct CreatorAccrualSection: View {
    let projection: CreatorAccrualProjection
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("order.afterSale.accrual.title").cyText(.cardTitle)
            ForEach(Array(projection.lines(chinese: W8Text.isChinese).enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: line.title).cyText(.meta)
                    Spacer(minLength: CYSpacing.sm)
                    Text(verbatim: line.value).cyText(.bodyCompact).multilineTextAlignment(.trailing)
                }
            }
            if !projection.showsAmounts {
                Text("order.afterSale.accrual.retryLater").cyText(.meta)
            }
        }
        .accessibilityIdentifier("wallet.accrual.section")
    }
}

/// OWN-U07-03. The reason stays on screen. The confirm write follows ReviewedAreaSwitch and stays closed on www.chengyinhub.com.
private struct WP09APIHostKey: EnvironmentKey { static let defaultValue: String? = nil }

extension EnvironmentValues {
    var wp09APIHost: String? {
        get { self[WP09APIHostKey.self] }
        set { self[WP09APIHostKey.self] = newValue }
    }
}

enum WorkshopPaidInstallAuthority {
    static let reason = "PAID_INSTALL_AUTHORITY_UNAVAILABLE"
    static func confirmSends(host: String?) -> Bool { ReviewedAreaSwitch.moneyPayments(apiHost: host) }
    static func notice(chinese: Bool) -> String {
        WP09Copy.text("付费安装权限不可用（\(reason)）。不会在这台设备上假装安装已经完成。",
                      "Paid install authority is unavailable (\(reason)). This device will not pretend an install finished.",
                      chinese: chinese)
    }
}
