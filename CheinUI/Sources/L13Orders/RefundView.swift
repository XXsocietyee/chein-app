import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

/// `refund` for exactly the pushed order (QA-384). Samples always find one; with live data an order not read yet shows
/// the loading state and one that is not found the 订单不存在 block, so no refund is ever asked for another order.
struct L13RefundView: View {
    let state: String
    /// The pushed item (`ctx.params.id`); nil falls back to the session's current one.
    let ref: String?
    @EnvironmentObject private var session: L13Session
    @State private var phase = "loading"

    init(state: String, ref: String? = nil) {
        self.state = state
        self.ref = ref
    }

    private var wanted: String? {
        let value = ref ?? session.orderID
        return value.isEmpty ? nil : value
    }

    private var found: L13Order? {
        guard session.data != nil else { return session.order(id: ref) }
        guard let wanted else { return nil }
        return session.order(id: wanted)
    }

    var body: some View {
        if let order = found {
            // Live, the picture states never stand in for the server's order: the form opens on it.
            L13RefundPage(state: session.data == nil ? state : "normal", order: order)
        } else {
            absent
                .background { CheinAmbientGround() }
                .modifier(L13Chrome(title: L13ParityCopy.requestRefund, clear: true, trailing: nil, inline: true))
                .task { await load() }
        }
    }

    @ViewBuilder
    private var absent: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch phase {
            case "error":
                L13StatusBlock(title: L13Copy.refundErrorTitle, detail: L13Copy.refundErrorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                    Task { await load() }
                }
            case "signed-out":
                L13StatusBlock(title: L13Copy.refundSignedOutTitle, detail: L13Copy.refundSignedOutDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                    session.go(CheinLink.to("login"))
                }
            case "missing-param":
                L13StatusBlock(title: L13Copy.orderMissingTitle, detail: L13Copy.orderMissingDetail, symbol: "info.circle", actionTitle: L13Copy.viewMyOrders) {
                    session.go(CheinLink.to("order-list"))
                }
            default:
                L13Skeleton(rows: 5, thumbs: true)
            }
        }
    }

    /// Live: reads the pushed order (deep link); once it is in the session the form above shows it.
    private func load() async {
        guard let data = session.data else { return }
        guard let wanted else {
            phase = "missing-param"
            return
        }
        phase = "loading"
        let next = await session.l13LoadOrder(data, id: wanted)
        phase = next == "normal" ? "missing-param" : next
    }
}

/// The refund form and its results for one order the session holds.
struct L13RefundPage: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var live: String
    /// Live: the server's refund facts (`api/registration/info`), read when the page opens and again before the
    /// confirm dialog. Nil: none read (samples, or a provider without them); then no live figure is shown.
    @State private var quote: L13RefundQuote?
    /// The facts the player confirmed; the refund is sent only while the server still states them.
    @State private var confirmed: L13RefundQuote?
    /// Live: the server's answer to the refund (`msg`, `cashRefundAmount`, `cashRefundStatus`).
    @State private var receipt: L13RefundReceipt?
    /// The fresh read before the confirm dialog is running.
    @State private var checking = false
    @State private var qty = 1
    @State private var note = ""
    @State private var missing: String?
    @State private var primed = false
    @State private var hasScrolled = false
    @State private var refreshing = false
    @State private var settle: CGFloat = 1

    /// The order refunded: exactly the pushed one (live) or the sample.
    let order: L13Order

    init(state: String, order: L13Order) {
        self.state = state
        self.order = order
        _live = State(initialValue: state)
    }
    /// Live: the currency of this order as the refund read states it (nil is ¥, also before the read).
    private var currency: String? { session.data == nil ? nil : (quote?.currency ?? confirmed?.currency) }

    /// Samples only: live figures come from the server (`quote`, `receipt`), never from price × quantity.
    private var calc: (gross: Double, points: Int, cash: Double) { L13Fixtures.refund(order: order, qty: qty) }

    var body: some View {
        Group {
            if live == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    L13Skeleton(rows: 5, thumbs: true)
                }
            } else if live == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    L13StatusBlock(title: L13Copy.refundErrorTitle, detail: L13Copy.refundErrorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                        if let data = session.data {
                            Task {
                                let next = await session.l13LoadOrder(data, id: order.id)
                                // A read that fails is 退款信息加载失败 (`error`), not the submit failure (`failed`).
                                live = next == "normal" || next == "signed-out" ? next : "error"
                                await reloadLive()
                            }
                            return
                        }
                        live = "normal"
                        session.pulse(.success)
                    }
                }
            } else if live == "signed-out" {
                VStack(alignment: .leading, spacing: 0) {
                    L13StatusBlock(title: L13Copy.refundSignedOutTitle, detail: L13Copy.refundSignedOutDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                        session.go(CheinLink.to("login"))
                    }
                }
            } else if live == "success" {
                success
            } else if live == "failed" {
                failed
            } else if live == "closed" {
                closed
            } else if live == "half" {
                half
            } else if live == "unpaid" {
                VStack(alignment: .leading, spacing: 0) {
                    L13StatusBlock(title: L13ParityCopy.unpaidTitle, detail: L13ParityCopy.unpaidDetail, symbol: "clock", actionTitle: L13ParityCopy.viewOrder, primary: false) {
                        session.back()
                    }
                }
            } else {
                form
            }
        }
        .background { CheinAmbientGround() }
        // `refund` (zzz-r2-1219f.js) is `large: false`: every state keeps 申请退款 / 取消报名 in the bar.
        .modifier(L13Chrome(title: formTitle, clear: !hasScrolled, trailing: nil, inline: true))
        .onPreferenceChange(L13ScrollMinY.self) { y in
            hasScrolled = y < -1
        }
        .onAppear(perform: prime)
        .task { await reloadLive() }
        .task(id: live) {
            guard live == "submitting" else { return }
            if let data = session.data {
                // Live: the reviewed cancel-refund service; the whole order is refunded.
                let id = order.id
                let result = await data.refundOrder(id: id, expecting: confirmed)
                switch result {
                case .done:
                    receipt = data.refundReceipt(id: id)
                    _ = await session.l13LoadOrder(data, id: id)
                    live = "success"
                    session.pulse(.success)
                case .needsSignIn:
                    live = "normal"
                    session.go("login")
                case .refused(let message):
                    live = "failed"
                    session.toast(CheinCopy(zh: message, en: message), haptic: .error)
                case .unknown:
                    // Sent without an answer: never 退款申请未提交 (it may have gone through). The order is read
                    // again and the page goes back to it; the coordinator keeps it locked, so nothing is sent twice.
                    _ = await session.l13LoadOrder(data, id: id)
                    session.toast(L13LiveCopy.writeUnknown, haptic: .warning)
                    live = "normal"
                    session.back()
                }
                return
            }
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            session.updateOrder(order.id) { $0.status = .refunding }
            live = "success"
            session.pulse(.success)
        }
    }

    /// Live: show 不可退款 when the server says it can't be refunded. The order is read before this page opens
    /// (`L13RefundView`), so a deep link never shows another order.
    /// Then the server's refund facts: manual review or not refundable is 不可退款 with the reason and no button.
    private func reloadLive() async {
        guard let data = session.data else { return }
        if live == "normal", order.canRefund == false { live = "closed" }
        guard live == "normal" else { return }
        let read = await data.refundQuote(id: order.id)
        guard live == "normal" else { return }
        apply(read)
    }

    private func apply(_ read: CheinLoad<L13RefundQuote>) {
        switch read {
        case .loaded(let value):
            quote = value
            if !value.offersRefund { live = "closed" }
        case .failed:
            live = "error"
        case .empty, .loading:
            quote = nil
        }
    }

    private func openOrder() {
        session.orderID = order.id
        session.go("order-detail", zoom: true)
    }

    /// The long-press menu of the order card. Live: share, favourite and 不感兴趣 have no write behind them, so only
    /// the real preview stays.
    @ViewBuilder
    private var summaryMenu: some View {
        if session.data == nil && CheinData.samplesAllowed {
            Button { session.openShare() } label: {
                Label(L13Copy.share.text(lang), systemImage: "square.and.arrow.up")
            }
            Button { session.toast(L13Copy.savedLong, haptic: .success) } label: {
                Label(L13Copy.favorite.text(lang), systemImage: "star")
            }
            Button { session.copyOutcome(order.number, L13Copy.linkCopied) } label: {
                Label(L13Copy.copyLink.text(lang), systemImage: "link")
            }
        }
        Button { openOrder() } label: {
            Label(L13Copy.preview.text(lang), systemImage: "eye")
        }
        if session.data == nil && CheinData.samplesAllowed {
            Button { session.toast(L13Copy.lessLikeThis, haptic: .selection) } label: {
                Label(L13Copy.notInterested.text(lang), systemImage: "xmark")
            }
        }
    }

    private func prime() {
        guard !primed else { return }
        primed = true
        qty = order.qty
    }

    private var summary: some View {
        // A real button (button trait, double-tap) with the system menu on a long press, as the order rows.
        Button {
            openOrder()
        } label: {
            // `.lrow` (+ late override `padding:14px 16px; gap:16px; img radius 16`): 112 × 70 thumb,
            // 17 pt title, 13 pt ticket line, 12 pt paid line, hairline under the text.
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L13Thumb(path: L13Pictures.order(order.id), width: 112, height: 70, radius: CheinRadius.m, url: order.coverURL)
                VStack(alignment: .leading, spacing: 0) {
                    Text(order.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 2)
                    // Largest text: the whole line (type × qty · date and time), as the title above.
                    Text(L13Copy.ticketLine(order.ticket.text(lang), order.qty, order.timeLine.text(lang)).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    Text(L13Copy.paidLine(L13Money.exact(order.wechat, currency: currency), order.points).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CheinRadius.xs - 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinRadius.s - 2)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(CheinColor.textTertiary.opacity(0.4))
                        .frame(height: 0.5)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side - 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(L13RowPressStyle())
        .contextMenu { summaryMenu }
        .scaleEffect(settle)
        .l13Rise()
        .onChange(of: session.settleTick) { _, _ in
            settle = 0.96
            withAnimation(CheinMotion.push) { settle = 1.03 }
            Task {
                try? await Task.sleep(nanoseconds: 180_000_000)
                withAnimation(CheinMotion.push) { settle = 1 }
            }
        }
    }

    /// `refund` (zzz-r2-1219f.js, 申请退款 · S form): 订单 row, 退回 numbers, 原因 radio list, the window line,
    /// ⓘ 退款规则, then one bottom-docked white primary that asks once in a system alert.
    private var isForm: Bool { live == "normal" || live == "submitting" || live == "free" }
    private var isFree: Bool { order.free || state == "free" }
    private var formTitle: CheinCopy { isFree ? L13ParityCopy.cancelSignup : L13ParityCopy.requestRefund }

    private var windowLine: CheinCopy? {
        guard !isFree else { return nil }
        if session.data == nil { return L13ParityCopy.untilDayBefore }
        guard let line = order.facts?.refundDeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
        return CheinCopy(zh: line, en: line)
    }

    /// `R.stats([{ cash, 原路退回微信 }, { points, 积分返还 }], { cols: 2 })`. Live: only the server's
    /// `cancelRefundAmount`; none sent is no figure.
    private var backItems: [(value: String, label: String)] {
        if session.data != nil {
            guard let amount = quote?.amount else { return [] }
            return [(value: L13Money.compact(amount, currency: currency), label: L13ParityCopy.toWeChat.text(lang))]
        }
        var items: [(value: String, label: String)] = [(value: L13Money.compact(calc.cash), label: L13ParityCopy.toWeChat.text(lang))]
        if calc.points > 0 {
            items.append((value: "\(calc.points)", label: L13ParityCopy.pointsBack.text(lang)))
        }
        return items
    }

    /// Live, under the figure: a partial share says its percent (0.5 is 50 %); with no amount only the server's
    /// reason, or our line on an English page.
    private var quoteLine: CheinCopy? {
        guard session.data != nil, !isFree, let quote else { return nil }
        if let percent = quote.percent { return L13Copy.refundShare(percent) }
        guard quote.amount == nil else { return nil }
        guard let reason = quote.reason else { return L13Copy.refundByRules }
        return CheinCopy(zh: reason, en: L13Copy.refundByRules.en)
    }

    private var form: some View {
        let busy = live == "submitting" || checking
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13ScrollProbe()
                L13SectionHeading(copy: L13ParityCopy.order)
                    .padding(.top, CheinSpace.side - CheinSpace.sectionTop)
                L13ListCard {
                    Button {
                        session.orderID = order.id
                        session.go("order-detail", params: ["id": order.id])
                    } label: {
                        L13RowLabel(
                            title: order.title.text(lang),
                            subtitle: order.timeLine.text(lang),
                            lead: .picture(path: L13Pictures.order(order.id), url: order.coverURL),
                            chevron: false
                        ) {
                            L13ValueColumn(amount: (isFree || order.wechat <= 0) ? L13ParityCopy.free.text(lang) : L13Money.compact(order.wechat, currency: currency))
                        }
                    }
                    .buttonStyle(L13RowPressStyle())
                }
                // The refund reason is never sent (`cancel-refund` takes only `id`), so no reason list is drawn.
                if !isFree, !backItems.isEmpty {
                    L13SectionHeading(copy: L13ParityCopy.youGetBack)
                    L13StatRow(items: backItems, columns: 2)
                }
                if let quoteLine {
                    L13Text(copy: quoteLine, style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
                        .padding(.top, CheinRadius.xs)
                }
                if let windowLine {
                    L13Text(copy: windowLine, style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs)
                        .padding(.top, CheinRadius.xs)
                }
                L13NoteButton(copy: L13ParityCopy.refundRules) { session.sheet = .refundRules }
            }
            .padding(.bottom, CheinSpace.side)
        }
        .coordinateSpace(name: "l13scroll")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CheinButton((busy ? L13ParityCopy.submitting : formTitle).text(lang), enabled: !busy, haptic: .selection) {
                askSubmit()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs)
            .cheinBottomFade(overlapping: CheinRadius.s)
        }
    }

    /// Live: the server's facts are read again first; the dialog states the fresh amount, and a change to not
    /// refundable or manual review closes the form instead.
    private func askSubmit() {
        guard live != "submitting", !checking else { return }
        guard let data = session.data else {
            ask(nil)
            return
        }
        checking = true
        Task {
            let read = await data.refundQuote(id: order.id)
            checking = false
            guard live == "normal" else { return }
            apply(read)
            guard live == "normal" else { return }
            ask(quote)
        }
    }

    private func ask(_ fresh: L13RefundQuote?) {
        var message = L13ParityCopy.releaseNote
        if !isFree, let amount = fresh?.amount { message = L13Copy.refundAskAmount(L13Money.exact(amount, currency: fresh?.currency)) }
        session.ask(L13Dialog(
            title: isFree ? L13ParityCopy.cancelSignupAsk : L13ParityCopy.requestRefundAsk,
            message: message,
            confirm: formTitle,
            cancel: L13ParityCopy.notNow,
            destructive: true,
            onConfirm: {
                guard live != "submitting" else { return }
                confirmed = fresh
                session.pulse(.medium)
                live = "submitting"
            }
        ))
    }

    /// Live: the server's `msg`, else our line for manual review, an arrived refund or one on its way.
    private var successTitle: CheinCopy {
        guard session.data != nil else { return L13Copy.submitted }
        if receipt?.noRefund == true { return L13Copy.noRefundTitle }
        return receipt?.manualReview == true ? L13Copy.manualReviewTitle : L13Copy.submitted
    }

    private var successDetail: CheinCopy {
        guard session.data != nil else { return L13Copy.refundEstimate(cash: L13Money.exact(calc.cash), points: calc.points) }
        if let message = receipt?.message { return CheinCopy(zh: message, en: message) }
        if receipt?.noRefund == true { return L13Copy.noRefundDetail }
        if receipt?.manualReview == true { return L13Copy.manualReviewDetail }
        if receipt?.arrived == true { return L13Copy.refundArrived }
        return L13Copy.refundUnderway
    }

    /// Only SUCCESS is money that arrived; the amount is the server's `cashRefundAmount`, else none.
    private var successSteps: [L13TimelineStep] {
        guard session.data != nil else {
            return [
                L13TimelineStep(id: "ask", title: L13Copy.submitRefund, time: nil, phase: .done),
                L13TimelineStep(id: "review", title: L13Copy.reviewStep, time: L13Copy.withinTwoHours, phase: .current),
                L13TimelineStep(id: "back", title: L13Copy.backWeChat, time: nil, phase: .todo)
            ]
        }
        let arrived = receipt?.arrived == true
        let decided = arrived || receipt?.noRefund == true
        let amount: CheinCopy? = receipt?.amount.map { value in
            let text: String = L13Money.exact(value, currency: currency)
            return CheinCopy(zh: text, en: text)
        }
        return [
            L13TimelineStep(id: "ask", title: L13Copy.submitRefund, time: nil, phase: .done),
            L13TimelineStep(id: "review", title: L13Copy.reviewStep, time: nil, phase: decided ? .done : .current),
            L13TimelineStep(id: "back", title: L13Copy.backWeChat, time: amount, phase: arrived ? .done : .todo)
        ]
    }

    private var success: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13ScrollProbe()
                result(symbol: "checkmark", tint: CheinColor.success, title: successTitle, detail: successDetail)
                L13Timeline(steps: successSteps)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.vertical, CheinRadius.xs)
                CheinButton(L13Copy.viewRefund.text(lang)) {
                    session.orderID = order.id
                    session.go("order-detail", state: "refunding")
                }
                CheinButton(L13Copy.backTickets.text(lang), kind: .secondary) { session.go("ticket-wallet") }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .coordinateSpace(name: "l13scroll")
    }

    private var failed: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13ScrollProbe()
                result(symbol: "xmark", tint: CheinColor.destructive, title: L13Copy.notSubmitted, detail: L13Copy.notSubmittedDetail)
            CheinButton(L13Copy.refreshRetry.text(lang), enabled: !refreshing) {
                guard refreshing == false else { return }
                refreshing = true
                Task {
                    if let data = session.data {
                        let next = await session.l13LoadOrder(data, id: order.id)
                        refreshing = false
                        live = next == "normal" ? (order.canRefund == false ? "closed" : "normal") : "failed"
                        await reloadLive()
                        return
                    }
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    refreshing = false
                    live = "normal"
                    session.pulse(.success)
                }
            }
            CheinButton(L13Copy.contact.text(lang), kind: .secondary) { session.sheet = .customerService }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .coordinateSpace(name: "l13scroll")
    }

    /// Why the order can't be refunded: the server's own reason; English pages keep our line.
    private var closedReason: CheinCopy? {
        if session.data == nil { return L13Copy.deadlineBanner }
        if let reason = quote?.reason { return CheinCopy(zh: reason, en: L13Copy.cannotSelfLine.en) }
        guard let line = order.facts?.refundDeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
        return CheinCopy(zh: line, en: L13Copy.cannotSelfLine.en)
    }

    /// No after-sale write exists, so the one step opens Support.
    private var closed: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13ScrollProbe()
                summary
                L13StatusBlock(title: L13Copy.cannotSelf, detail: closedReason, symbol: "lock", actionTitle: L13Copy.contact) {
                    session.sheet = .customerService
                }
            }
        }
        .coordinateSpace(name: "l13scroll")
    }

    private var half: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13ScrollProbe()
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    halfRow(L13Copy.paidShort, L13Copy.halfAmount.text(lang))
                    halfRow(L13Copy.halfRule, L13Copy.halfRefund.text(lang), warning: true)
                    halfRow(L13Copy.feeWord, L13Copy.halfRefund.text(lang))
                }
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.warning.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(L13Copy.refundAmount.text(lang)))
                L13Footnote(copy: L13Copy.halfFoot)
            }
        }
        .coordinateSpace(name: "l13scroll")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: CheinSpace.side) {
                CheinButton(L13Copy.notNow.text(lang), kind: .secondary) { session.back() }
                CheinButton(L13Copy.halfButton.text(lang)) {
                    session.ask(L13Dialog(
                        title: L13Copy.halfConfirmTitle,
                        message: L13Copy.halfConfirmDetail,
                        confirm: L13Copy.confirmRefund,
                        cancel: L13Copy.cancel,
                        destructive: true,
                        onConfirm: { live = "success" }
                    ))
                }
            }
            .padding(CheinSpace.side)
            .cheinBottomFade(overlapping: CheinSpace.side)
        }
    }

    private func halfRow(_ label: CheinCopy, _ value: String, warning: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(label.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(warning ? CheinColor.warning : CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func result(symbol: String, tint: Color, title: CheinCopy, detail: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.s) {
            // `.ticketing-b-result .ring` pops in (`ticketing-b-pop`: scale .4 → 1 on the spring).
            L13ResultRing(symbol: symbol, tint: tint, fill: tint.opacity(0.18))
            L13Text(copy: title, style: .title2, weight: .bold, alignment: .center)
                .frame(maxWidth: live == "failed" ? 270 : .infinity)
            L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: 270)
        }
        .frame(maxWidth: .infinity)
    }
}
