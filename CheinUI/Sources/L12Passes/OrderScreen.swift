import CheinDesign
import CheinRoute
import SwiftUI

struct MarketPassOrderScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var reason = ""
    @State private var reasonError = false
    @State private var busy = false
    @State private var dialog = false
    @State private var retrying = false
    @State private var warnTick = 0
    @State private var settled = 0
    let orderNo: String?
    /// Live order; nil keeps the sample order (previews, CheinHost, tests).
    @State private var feed: L12LivePassOrder?

    init(state: String, showsBack: Bool, orderNo: String? = nil) {
        self.state = state
        self.showsBack = showsBack
        self.orderNo = orderNo
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private func loadLive(quiet: Bool) async {
        guard let data = L12Live.data else { return }
        guard let orderNo, !orderNo.isEmpty else {
            live = "missing-param"
            return
        }
        guard data.isSignedIn else {
            // Opened from a payment notice or order link after the session expired: show the signed-out state.
            feed = nil
            live = "signed-out"
            return
        }
        if !quiet && feed == nil { live = "loading" }
        let result = await data.passOrder(orderNo: orderNo)
        switch result {
        case .loaded(let value):
            feed = value
            live = value.pageState
        case .empty:
            live = "missing-param"
        case .failed:
            // Keep an order already on screen; only a first load turns into the error state.
            if feed == nil { live = "error" }
        case .loading:
            break
        }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.orderTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    if live == "loading" {
                        L12Skeleton(list: true)
                    } else if live == "missing-param" {
                        L12Status(symbol: "exclamationmark.triangle", title: L12Copy.missingOrder.text(lang), actionTitle: L12Copy.back.text(lang)) {
                            session.back()
                        }
                    } else if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: L12Copy.orderSignedOutTitle.text(lang),
                            detail: L12Copy.orderSignedOutDetail.text(lang),
                            actionTitle: L12Copy.login.text(lang)
                        ) { session.signIn() }
                    } else if live == "error" {
                        L12Status(
                            symbol: "exclamationmark.triangle",
                            title: L12Copy.loadFailed.text(lang),
                            detail: L12Copy.networkBlip.text(lang),
                            actionTitle: L12Copy.retry.text(lang),
                            busy: retrying
                        ) { retryLoad() }
                    } else {
                        rows
                        actions
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .animation(CheinMotion.push, value: live)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .cheinHaptic(.warning, trigger: warnTick)
        .cheinHaptic(.success, trigger: settled)
        .task { await loadLive(quiet: false) }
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
                .transition(.scale(scale: 1.08).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: dialog)
    }

    private var statusLine: CheinCopy {
        if let feed { return L12Live.copy(feed.stateText) }
        return switch live {
        case "pending": L12Copy.duePay
        case "refunded": L12Copy.refunded
        case "normal": L12Copy.purchasedNote
        default: L12Copy.bought
        }
    }

    private var refundLine: CheinCopy? {
        if let feed { return feed.refundText.map(L12Live.copy) }
        return switch live {
        case "refunding": L12Copy.refundReview
        case "refunded": L12Copy.refunded
        case "refund-rejected": L12Copy.refundRejected
        default: nil
        }
    }

    private var rows: some View {
        L12Group(radius: CheinRadius.m) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: L12Metric.hair) {
                    Text(feed.map { L12Live.copy($0.name) }?.text(lang) ?? L12Copy.memberName.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(feed.map { L12Live.copy($0.sub) }?.text(lang) ?? L12Copy.monthLine.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                Text(feed?.amount ?? L12Data.priceMonth)
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            line(L12Copy.orderState, statusLine)
            if let refundLine {
                line(L12Copy.refundProgress, refundLine)
            }
            if live == "refunded" {
                line(L12Copy.refundAmount, L12Live.copy(feed.map { $0.refundAmount ?? "—" } ?? L12Data.priceMonth))
                line(L12Copy.refundTime, feed.map { L12Live.copy($0.refundTime ?? "—") } ?? L12Copy.refundWhen)
            }
            if live == "refund-rejected" {
                line(L12Copy.rejectReason, feed.map { L12Live.copy($0.rejectReason ?? "—") } ?? L12Copy.alreadyPlayed)
                Divider().padding(.leading, CheinSpace.side)
                Button {
                    session.open(CheinLink.to("im-chat"), params: ["name": "城瘾小助手"])
                } label: {
                    HStack {
                        Text(L12Copy.review.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Text(L12Copy.assistant.text(lang))
                            .font(.chein(.subhead))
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
                .buttonStyle(L12PressStyle())
            }
            if live != "pending" {
                line(L12Copy.validThrough, feed.map { L12Live.copy($0.validTo ?? "—") } ?? L12Copy.validDate)
                line(L12Copy.paidAt, feed.map { L12Live.copy($0.paidAt ?? "—") } ?? L12Copy.paidWhen)
            }
            Divider().padding(.leading, CheinSpace.side)
            Button {
                session.clipboard = feed?.orderNo ?? L12Data.orderNumber
                session.report(L12Copy.orderCopied, lang: lang, haptic: .success)
            } label: {
                HStack {
                    Text(L12Copy.orderNo.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    Text(L12Copy.copyOrder.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L12PressStyle())
        }
    }

    private func line(_ key: CheinCopy, _ value: CheinCopy, rule: Bool = true) -> some View {
        VStack(spacing: L12Metric.none) {
            if rule {
                Divider().padding(.leading, CheinSpace.side)
            }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Text(key.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(value.text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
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
        if feed != nil {
            liveActions
        } else {
            sampleActions
        }
    }

    /// Live: the pass order is read only in this release (pay, cancel and refund have no app write; money stays off).
    @ViewBuilder
    private var liveActions: some View {
        if live == "refunding" {
            CheinButton(L12Copy.assistant.text(lang), kind: .secondary) {
                session.open(CheinLink.to("im-chat"), params: ["name": "城瘾小助手"])
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var sampleActions: some View {
        if live == "pending" {
            VStack(spacing: CheinSpace.side) {
                L12Banner(text: L12Copy.closes.text(lang))
                if busy {
                    L12BusyButton()
                } else {
                    CheinButton(L12Copy.continuePay.text(lang)) { continuePay() }
                }
                CheinButton(L12Copy.cancelOrder.text(lang), kind: .secondary) { dialog = true }
            }
            .padding(.horizontal, CheinSpace.side)
        } else if live == "normal" {
            CheinButton(L12Copy.requestRefund.text(lang), kind: .secondary) {
                withAnimation(CheinMotion.push) { live = "refund-form" }
            }
                .padding(.horizontal, CheinSpace.side)
        } else if live == "refund-form" {
            refundForm
        } else if live == "refunding" {
            CheinButton(L12Copy.assistant.text(lang), kind: .secondary) {
                session.open(CheinLink.to("im-chat"), params: ["name": "城瘾小助手"])
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var refundForm: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L12Group(radius: CheinRadius.m) {
                line(L12Copy.renewKey, L12Copy.renewOff, rule: false)
                line(L12Copy.refundRules, L12Copy.wholeRefund)
            }
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                // .field > label sits above the textarea (13 px, secondary ink), not inside it
                // .field label: 13 pt medium, ink3, 4 pt inset; the error shows only in the hint row (.field.err .hint)
                Text(L12Copy.refundReason.text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, L12Metric.hair)
                    .fixedSize(horizontal: false, vertical: true)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $reason)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: CheinSpace.rowHeight * 2)
                        // textarea padding 18: TextEditor adds ~5 pt of its own inset
                        .padding(.vertical, L12PassMetric.gap - L12Metric.hair / 2)
                        .padding(.horizontal, L12PassMetric.gap)
                    if reason.isEmpty {
                        Text(L12Copy.refundPlaceholder.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, CheinSpace.side + L12Metric.hair / 2)
                            .padding(.leading, CheinSpace.side + L12Metric.hair / 2)
                            .allowsHitTesting(false)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .overlay {
                    CheinRadius.continuous(CheinRadius.card)
                        .stroke(reasonError ? CheinColor.destructive.opacity(0.5) : CheinColor.surface, lineWidth: 1)
                }
                .animation(CheinMotion.glass, value: reasonError)
                    .accessibilityLabel(L12Copy.refundReason.text(lang))
                    .onChange(of: reason) { _, newValue in
                        if newValue.count > 200 {
                            reason = String(newValue.prefix(200))
                        }
                        if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            reasonError = false
                        }
                    }
                HStack {
                    Text(reasonError ? L12Copy.refundPlaceholder.text(lang) : "")
                        .padding(.leading, L12Metric.hair)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    Text(L12Copy.count(reason.count).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(reasonError ? CheinColor.destructive : CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if busy {
                L12BusyButton().padding(.horizontal, CheinSpace.side)
            } else {
                CheinButton(L12Copy.submitRequest.text(lang)) { submitRefund() }
                    .padding(.horizontal, CheinSpace.side)
            }
            CheinButton(L12Copy.cancel.text(lang), kind: .secondary) {
                reason = ""
                reasonError = false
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
            settled += 1
            session.open(CheinLink.to("pass-reveal"), state: "active")
        }
    }

    private func submitRefund() {
        guard !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            reasonError = true
            warnTick += 1
            return
        }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            live = "refunding"
            session.report(L12Copy.refundSent, lang: lang, haptic: .success)
        }
    }

    private func retryLoad() {
        guard !retrying else { return }
        if L12Live.data != nil {
            retrying = true
            Task { @MainActor in
                await loadLive(quiet: true)
                retrying = false
                if live != "error" { settled += 1 }
            }
            return
        }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            live = "normal"
            settled += 1
        }
    }
}
