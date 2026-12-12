import CheinDesign
import SwiftUI

struct MarketPassOrderScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var reason = ""
    @State private var busy = false
    @State private var dialog = false

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.orderTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    if live == "loading" {
                        L12Skeleton()
                    } else if live == "missing-param" {
                        L12Status(symbol: "exclamationmark.triangle", title: L12Copy.missingOrder.text(lang), actionTitle: L12Copy.back.text(lang)) {
                            session.back()
                        }
                    } else if live == "error" {
                        L12Status(symbol: "exclamationmark.triangle", title: L12Copy.loadFailed.text(lang), detail: L12Copy.networkBlip.text(lang), actionTitle: L12Copy.retry.text(lang)) {
                            live = "normal"
                        }
                    } else {
                        rows
                        actions
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .overlay {
            if dialog {
                L12DialogCover(
                    title: L12Copy.cancelOrderTitle.text(lang),
                    confirm: L12Copy.cancelOrder.text(lang),
                    cancel: L12Copy.thinkAgain.text(lang),
                    danger: true,
                    onConfirm: {
                        dialog = false
                        session.back()
                    },
                    onCancel: { dialog = false }
                )
            }
        }
    }

    private var statusLine: CheinCopy {
        switch live {
        case "pending": L12Copy.duePay
        case "refunded": L12Copy.refunded
        case "normal": L12Copy.purchasedNote
        default: L12Copy.bought
        }
    }

    private var refundLine: CheinCopy? {
        switch live {
        case "refunding": L12Copy.refundReview
        case "refunded": L12Copy.refunded
        case "refund-rejected": L12Copy.refundRejected
        default: nil
        }
    }

    private var rows: some View {
        L12Group {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: L12Metric.hair) {
                    Text(L12Copy.memberName.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L12Copy.monthLine.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                Text(L12Data.priceMonth)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            line(L12Copy.orderState, statusLine)
            if let refundLine {
                line(L12Copy.refundProgress, refundLine)
            }
            if live == "refunded" {
                line(L12Copy.refundAmount, CheinCopy(zh: L12Data.priceMonth, en: L12Data.priceMonth))
                line(L12Copy.refundTime, L12Copy.refundWhen)
            }
            if live == "refund-rejected" {
                line(L12Copy.rejectReason, L12Copy.alreadyPlayed)
                Button {
                    session.open("im-chat", params: ["name": "城瘾小助手"])
                } label: {
                    HStack {
                        Text(L12Copy.review.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Text(L12Copy.assistant.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            if live != "pending" {
                line(L12Copy.validThrough, L12Copy.validDate)
                line(L12Copy.paidAt, L12Copy.paidWhen)
            }
            Button {
                session.clipboard = L12Data.orderNumber
                session.report(L12Copy.orderCopied, lang: lang, haptic: .success)
            } label: {
                HStack {
                    Text(L12Copy.orderNo.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    Text(L12Copy.copyOrder.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(.plain)
        }
    }

    private func line(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        VStack(spacing: L12Metric.none) {
            Divider().padding(.leading, CheinSpace.side)
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Text(key.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(value.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
    }

    @ViewBuilder
    private var actions: some View {
        if live == "pending" {
            VStack(spacing: CheinSpace.side) {
                HStack(spacing: L12Metric.tight) {
                    Image(systemName: "clock")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.warning)
                    Text(L12Copy.closes.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                if busy {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.continuePay.text(lang)) { continuePay() }
                }
                CheinButton(L12Copy.cancelOrder.text(lang), kind: .secondary) { dialog = true }
            }
            .padding(.horizontal, CheinSpace.side)
        } else if live == "normal" {
            CheinButton(L12Copy.requestRefund.text(lang), kind: .secondary) { live = "refund-form" }
                .padding(.horizontal, CheinSpace.side)
        } else if live == "refund-form" {
            refundForm
        } else if live == "refunding" {
            CheinButton(L12Copy.assistant.text(lang), kind: .secondary) {
                session.open("im-chat", params: ["name": "城瘾小助手"])
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var refundReady: Bool {
        !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var refundForm: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L12Group {
                line(L12Copy.renewKey, L12Copy.renewOff)
                line(L12Copy.refundRules, L12Copy.wholeRefund)
            }
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Text(L12Copy.refundReason.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                TextEditor(text: $reason)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: CheinSpace.fieldHeight * 2)
                    .padding(L12Metric.tight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .overlay(alignment: .topLeading) {
                        if reason.isEmpty {
                            Text(L12Copy.refundPlaceholder.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textTertiary)
                                .padding(L12Metric.tight)
                                .padding(L12Metric.tight)
                                .allowsHitTesting(false)
                        }
                    }
                    .onChange(of: reason) { _, newValue in
                        if newValue.count > 200 {
                            reason = String(newValue.prefix(200))
                        }
                    }
                HStack {
                    Spacer()
                    Text(L12Copy.count(reason.count).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if busy {
                L12BusyButton().padding(.horizontal, CheinSpace.side)
            } else {
                L12GateButton(
                    title: L12Copy.submitRequest.text(lang),
                    isComplete: refundReady,
                    missing: L12Copy.refundPlaceholder.text(lang)
                ) { submitRefund() }
                .padding(.horizontal, CheinSpace.side)
            }
            CheinButton(L12Copy.cancel.text(lang), kind: .secondary) {
                reason = ""
                live = "normal"
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func continuePay() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            session.open("pass-reveal", state: "active")
        }
    }

    private func submitRefund() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            live = "refunding"
            session.report(L12Copy.refundSent, lang: lang, haptic: .success)
        }
    }
}
