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

    /// False only when the read failed.
    @discardableResult
    private func loadLive(quiet: Bool) async -> Bool {
        guard let data = L12Live.data else { return true }
        guard let orderNo, !orderNo.isEmpty else {
            live = "missing-param"
            return true
        }
        guard data.isSignedIn else {
            // Opened from a payment notice or order link after the session expired: show the signed-out state.
            feed = nil
            live = "signed-out"
            return true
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
            return false
        case .loading:
            break
        }
        return true
    }

    /// Pull to refresh (native rule): awaits the real read; what is shown stays while it reads and after a failed
    /// read, which says 刷新失败，请重试 once in the page's toast. No success message.
    private func pull() async {
        guard L12Live.data != nil else { return }
        let read = await loadLive(quiet: true)
        if !read, live != "error" { session.report(L12Copy.refreshFailed, lang: lang, haptic: .error) }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12PaperTitle(text: (live == "refund-form" ? L12Copy.requestRefund : L12Copy.orderTitle).text(lang))
                    if live == "loading" {
                        L12PaperSkeleton(kind: .list)
                    } else if live == "missing-param" {
                        L12Unavailable(
                            symbol: "doc.text",
                            title: L12Copy.missingOrder.text(lang),
                            actionTitle: L12Copy.viewPasses.text(lang)
                        ) { session.open(CheinLink.to("market")) }
                    } else if live == "signed-out" {
                        L12Unavailable(
                            symbol: "person.fill",
                            title: L12Copy.r2SignInTitle.text(lang),
                            actionTitle: L12Copy.r2SignIn.text(lang)
                        ) { session.signIn() }
                    } else if live == "error" {
                        L12Unavailable(
                            symbol: "wifi.slash",
                            title: L12Copy.r2OrderFailed.text(lang),
                            detail: L12Copy.r2CheckNetwork.text(lang),
                            actionTitle: L12Copy.r2TryAgain.text(lang),
                            busy: retrying
                        ) { retryLoad() }
                    } else if live == "refund-form" {
                        refundForm
                    } else {
                        summary
                        rows
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .animation(CheinMotion.push, value: live)
            }
            .refreshable { await pull() }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: L12Metric.none) {
                // QA-150: inside a stack an absent dock takes no height.
                VStack(spacing: 0) { dock }
            }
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
            }
        }
    }

    /// Under 退款进度 when declined: the server's Chinese reason (`L12Live.reason`), else the lane's line.
    /// Without a `rejectReason` (null or blank) the live page reads the lane's own line, never an empty one.
    private var rejectLine: CheinCopy {
        guard let feed else { return L12Copy.alreadyPlayed }
        let reason: String? = feed.rejectReason
        return L12Live.reason(reason, fallback: L12Copy.refundDeclinedLine)
    }

    private var name: String { feed?.name ?? L12Copy.memberName.text(lang) }
    private var sub: String { feed?.sub ?? L12Copy.monthLine.text(lang) }
    private var amount: String { feed?.amount ?? L12Data.priceMonth }

    /// The status word under the amount (dot + word).
    private var statusWord: String {
        if let feed { return feed.stateText }
        return switch live {
        case "pending": L12Copy.duePay.text(lang)
        case "refunding": L12Copy.refundReview.text(lang)
        case "refunded": L12Copy.refunded.text(lang)
        case "refund-rejected": L12Copy.refundRejected.text(lang)
        default: L12Copy.bought.text(lang)
        }
    }

    private var statusTone: CheinStatusDot.Tone {
        switch live {
        case "pending", "refunding": .warn
        case "refunded": .off
        case "refund-rejected": .red
        default: .ok
        }
    }

    /// `.r2ta-sumhead`: the paid amount large, the product line, the state dot.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(amount)
                .font(.cheinNumber(44, relativeTo: .largeTitle))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
            Text("\(name) · \(sub)")
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
            CheinStatusDot(statusWord, tone: statusTone)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L12Paper.side)
        .accessibilityElement(children: .combine)
    }

    private var refundSteps: [L12RefundStep] {
        let review: L12RefundStep
        switch live {
        case "refunding": review = L12RefundStep(symbol: "clock", tint: CheinPaper.leadWell, title: L12Copy.platformReview, time: nil)
        case "refund-rejected": review = L12RefundStep(symbol: "xmark", tint: CheinPaper.leadWell, title: L12Copy.declined, time: nil)
        default: review = L12RefundStep(symbol: "checkmark", tint: CheinPaper.leadWell, title: L12Copy.platformReview, time: nil)
        }
        let back: L12RefundStep
        if live == "refunded" {
            let when: String? = feed == nil ? L12Copy.refundWhen.text(lang) : feed?.refundTime
            back = L12RefundStep(symbol: "checkmark", tint: CheinPaper.leadWell, title: L12Copy.refundBack(feed?.refundAmount ?? amount), time: when)
        } else {
            back = L12RefundStep(symbol: "circle", tint: CheinColor.strong, title: L12Copy.refundBack(feed?.refundAmount ?? amount), time: nil)
        }
        let asked = L12RefundStep(symbol: "checkmark", tint: CheinPaper.leadWell, title: L12Copy.refundAsked, time: feed == nil ? L12Copy.dec10.text(lang) : nil)
        return [asked, review, back]
    }

    @ViewBuilder
    private var rows: some View {
        if live == "pending" {
            L12PaperList {
                CheinPaperA1Row(lead: .icon("clock", tint: CheinPaper.leadWell), title: L12Copy.closesShort.text(lang),
                                sub: L12Copy.reorderAfter.text(lang), chevron: false)
            }
            .padding(.top, 24)
        }
        if ["refunding", "refunded", "refund-rejected"].contains(live) {
            L12PaperSection(title: L12Copy.refundProgress.text(lang))
            L12PaperList {
                ForEach(Array(refundSteps.enumerated()), id: \.offset) { index, step in
                    CheinPaperA1Row(lead: .icon(step.symbol, tint: step.tint), title: step.title.text(lang),
                                    sub: step.time, dense: true, chevron: false, divider: index > 0)
                }
            }
            if live == "refund-rejected" {
                Text(rejectLine.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.horizontal, L12Paper.side + 4)
                    .padding(.top, 8)
            }
        }
        L12PaperSection(title: L12Copy.orderSection.text(lang))
        L12PaperList {
            if live != "pending" {
                if let valid = feed == nil ? L12Copy.validDate.text(lang) : feed?.validTo {
                    L12KVRow(label: L12Copy.validThrough.text(lang), value: valid)
                }
                if let paid = feed == nil ? L12Copy.paidWhen.text(lang) : feed?.paidAt {
                    L12KVRow(label: L12Copy.paidAt.text(lang), value: paid, divider: true)
                }
            }
            L12KVRow(label: L12Copy.renewKey.text(lang), value: L12Copy.renewOff.text(lang), divider: live != "pending")
            L12KVRow(label: L12Copy.orderNo.text(lang), value: feed?.orderNo ?? L12Data.shortOrderNumber, divider: true) {
                session.copy(feed?.orderNo ?? L12Data.orderNumber)
                session.report(L12Copy.orderCopied, lang: lang, haptic: .success)
            }
            if live == "refund-rejected" {
                L12KVRow(label: L12Copy.review.text(lang), value: L12Copy.helper.text(lang), divider: true) {
                    openAssistant()
                }
            }
        }
        if live == "normal" {
            L12PaperNote(text: L12Copy.refundRules.text(lang)) {
                session.report(L12Copy.refundRuleLine, lang: lang, haptic: .selection)
            }
            .padding(.top, 10)
        }
        if live == "pending" && feed == nil {
            L12PaperList {
                CheinPaperA1Row(title: L12Copy.cancelOrder.text(lang), destructive: true, chevron: false, action: { dialog = true })
            }
            .padding(.top, 24)
        }
    }

    /// 城瘾小助手: a live order has no assistant chat, so it opens the live support page (as market-membership does);
    /// the sample states keep the prototype chat.
    private func openAssistant() {
        if feed != nil {
            session.open(CheinLink.to("complaint"))
        } else {
            session.open(CheinLink.to("im-chat"), params: ["name": "城瘾小助手"])
        }
    }

    /// `.r2-cta`: 继续付款 (white) for an unpaid order, the tinted 申请退款 / 联系城瘾小助手 otherwise.
    @ViewBuilder
    private var dock: some View {
        if live == "pending" && feed == nil {
            L12PaperDock {
                Button {
                    continuePay()
                } label: {
                    if busy { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12Copy.continuePay.text(lang)) }
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
                .disabled(busy)
            }
        } else if live == "normal" && feed == nil {
            L12PaperDock {
                Button {
                    withAnimation(CheinMotion.push) { live = "refund-form" }
                } label: {
                    Text(L12Copy.requestRefund.text(lang)).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
            }
        } else if live == "refunding" {
            L12PaperDock {
                Button {
                    openAssistant()
                } label: {
                    Text(L12Copy.assistant.text(lang)).frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(CheinPaperTintedButtonStyle())
            }
        } else if live == "refund-form" {
            L12PaperDock {
                Button {
                    submitRefund()
                } label: {
                    if busy { ProgressView().tint(CheinPaper.onPrimary) } else { Text(L12Copy.submitRequest.text(lang)) }
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
                .disabled(busy)
                CheinButton(L12Copy.cancel.text(lang), kind: .secondary) {
                    reason = ""
                    reasonError = false
                    live = "normal"
                }
            }
        }
    }

    /// `refund-form`: the order row, 退款 facts, the reason field (capsule field kit, 200 characters).
    private var refundForm: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperList {
                CheinPaperA1Row(title: name, sub: sub, chevron: false, action: nil) {
                    Text(amount)
                        .font(.chein(.body, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink)
                }
            }
            L12PaperSection(title: L12Copy.refundSection.text(lang))
            L12PaperList {
                L12KVRow(label: L12Copy.refundMethod.text(lang), value: L12Copy.wholeOriginal.text(lang))
                L12KVRow(label: L12Copy.renewKey.text(lang), value: L12Copy.renewOff.text(lang), divider: true)
            }
            L12PaperSection(title: L12Copy.refundReason.text(lang))
            CheinTextField(
                L12Copy.refundPlaceholder.text(lang),
                text: $reason,
                limit: 200,
                error: reasonError ? L12Copy.refundPlaceholder.text(lang) : nil,
                multiline: true,
                submitLabel: .done
            )
            .padding(.horizontal, L12Paper.side)
            .onChange(of: reason) { _, newValue in
                if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { reasonError = false }
            }
        }
    }

    private func continuePay() {
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            settled += 1
            session.open(CheinLink.to("pass-reveal"), state: "active")
        }
        #endif
    }

    private func submitRefund() {
        // Sample flow: it shows success without asking a server, so it is built in Debug only.
        #if DEBUG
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
        #endif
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

/// One step of `P.c7.timeline` (refund progress).
private struct L12RefundStep {
    let symbol: String
    let tint: Color
    let title: CheinCopy
    let time: String?
}
