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
                .padding(.top, -12)
                .background { CheinAmbientGround() }
                .modifier(L13Chrome(title: L13Copy.refundTitle, showsHeading: false, clear: true, trailing: nil, inline: false))
                .task { await load() }
        }
    }

    @ViewBuilder
    private var absent: some View {
        VStack(alignment: .leading, spacing: 0) {
            L13LargeTitle(copy: L13Copy.refundTitle)
            switch phase {
            case "error":
                L13StatusBlock(title: L13Copy.refundErrorTitle, detail: L13Copy.refundErrorDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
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
    /// `RF.why`: the first reason is picked when the page opens.
    @State private var reason = 0
    @State private var qty = 1
    @State private var note = ""
    @State private var missing: String?
    @State private var primed = false
    @State private var hasScrolled = false
    @State private var showTitle = false
    @State private var refreshing = false
    @State private var settle: CGFloat = 1

    /// The order refunded: exactly the pushed one (live) or the sample.
    let order: L13Order

    init(state: String, order: L13Order) {
        self.state = state
        self.order = order
        _live = State(initialValue: state)
    }
    private var calc: (gross: Double, points: Int, cash: Double) { L13Fixtures.refund(order: order, qty: qty) }

    var body: some View {
        Group {
            if live == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    L13LargeTitle(copy: L13Copy.refundTitle)
                    L13Skeleton(rows: 5, thumbs: true)
                }
            } else if live == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    L13LargeTitle(copy: L13Copy.refundTitle)
                    L13StatusBlock(title: L13Copy.refundErrorTitle, detail: L13Copy.refundErrorDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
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
                    L13LargeTitle(copy: L13Copy.refundTitle)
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
        .padding(.top, isForm ? 0 : -12)
        .background { CheinAmbientGround() }
        .modifier(L13Chrome(
            title: isForm || live == "unpaid" ? formTitle : L13Copy.refundTitle,
            showsHeading: isForm || live == "unpaid" || showTitle,
            clear: !hasScrolled,
            trailing: nil,
            inline: isForm || live == "unpaid"
        ))
        .onPreferenceChange(L13ScrollMinY.self) { y in
            hasScrolled = y < -1
            let next = y < -56
            if next != showTitle { showTitle = next }
        }
        .onAppear(perform: prime)
        .task { await reloadLive() }
        .task(id: live) {
            guard live == "submitting" else { return }
            if let data = session.data {
                // Live: the reviewed cancel-refund service; the whole order is refunded.
                let id = order.id
                let result = await data.refundOrder(id: id)
                switch result {
                case .done:
                    _ = await session.l13LoadOrder(data, id: id)
                    session.updateOrder(id) { $0.reason = reason >= 0 ? L13Fixtures.reasons[reason] : nil }
                    live = "success"
                    session.pulse(.success)
                case .needsSignIn:
                    live = "normal"
                    session.go("login")
                case .refused(let message):
                    live = "failed"
                    session.toast(CheinCopy(zh: message, en: message), haptic: .error)
                case .unknown:
                    live = "failed"
                    session.toast(L13LiveCopy.writeUnknown, haptic: .warning)
                }
                return
            }
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            session.updateOrder(order.id) {
                $0.status = .refunding
                $0.reason = reason >= 0 ? L13Fixtures.reasons[reason] : nil
            }
            live = "success"
            session.pulse(.success)
        }
    }

    /// Live: show 不可退款 when the server says it can't be refunded. The order is read before this page opens
    /// (`L13RefundView`), so a deep link never shows another order.
    private func reloadLive() async {
        guard session.data != nil else { return }
        if live == "normal", order.canRefund == false { live = "closed" }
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
                    Text(L13Copy.ticketLine(order.ticket.text(lang), order.qty, order.when.text(lang)).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    Text(L13Copy.paidLine(L13Money.exact(order.wechat), order.points).text(lang))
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
    /// 行程有变 · 买错场次或票种 · 天气原因 · 其他 (indices into `L13Fixtures.reasons`).
    private var shownReasons: [Int] { [0, 1, 2, L13Fixtures.reasons.count - 1] }

    /// The list shows the short labels; the stored reason keeps the full sentence.
    private func reasonLabel(_ index: Int) -> CheinCopy {
        if index == 0 { return L13ParityCopy.reasonPlansShort }
        if index == L13Fixtures.reasons.count - 1 { return L13ParityCopy.reasonOtherShort }
        return L13Fixtures.reasons[index]
    }

    private var windowLine: CheinCopy? {
        guard !isFree else { return nil }
        if session.data == nil { return L13ParityCopy.untilDayBefore }
        guard let line = order.facts?.refundDeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
        return CheinCopy(zh: line, en: line)
    }

    /// `R.stats([{ cash, 原路退回微信 }, { points, 积分返还 }], { cols: 2 })`.
    private var backItems: [(value: String, label: String)] {
        var items: [(value: String, label: String)] = [(value: L13Money.compact(calc.cash), label: L13ParityCopy.toWeChat.text(lang))]
        if calc.points > 0 {
            items.append((value: "\(calc.points)", label: L13ParityCopy.pointsBack.text(lang)))
        }
        return items
    }

    private var form: some View {
        let busy = live == "submitting"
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
                            subtitle: order.when.text(lang),
                            lead: .picture(path: L13Pictures.order(order.id), url: order.coverURL),
                            chevron: false
                        ) {
                            L13ValueColumn(amount: (isFree || order.wechat <= 0) ? L13ParityCopy.free.text(lang) : L13Money.compact(order.wechat))
                        }
                    }
                    .buttonStyle(L13RowPressStyle())
                }
                if !isFree {
                    L13SectionHeading(copy: L13ParityCopy.youGetBack)
                    L13StatRow(items: backItems, columns: 2)
                }
                L13SectionHeading(copy: L13ParityCopy.reason)
                L13ListCard {
                    ForEach(Array(shownReasons.enumerated()), id: \.element) { row, index in
                        Button {
                            guard !busy, reason != index else { return }
                            reason = index
                            session.pulse(.selection)
                        } label: {
                            L13RowLabel(title: reasonLabel(index).text(lang), divider: row > 0, chevron: false, stacksTrailing: false) {
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.accent)
                                    .opacity(reason == index ? 1 : 0)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 56)
                        }
                        .buttonStyle(L13RowPressStyle())
                        .disabled(busy)
                        .accessibilityAddTraits(reason == index ? .isSelected : AccessibilityTraits())
                    }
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

    private func askSubmit() {
        guard live != "submitting" else { return }
        session.ask(L13Dialog(
            title: isFree ? L13ParityCopy.cancelSignupAsk : L13ParityCopy.requestRefundAsk,
            message: L13ParityCopy.releaseNote,
            confirm: formTitle,
            cancel: L13ParityCopy.notNow,
            destructive: true,
            onConfirm: {
                guard live != "submitting" else { return }
                session.pulse(.medium)
                live = "submitting"
            }
        ))
    }

    private var success: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.refundTitle)
                    .padding(.horizontal, -CheinSpace.side)
                    .padding(.top, -CheinSpace.side)
                result(symbol: "checkmark", tint: CheinColor.success, title: L13Copy.submitted, detail: L13Copy.refundEstimate(cash: L13Money.exact(calc.cash), points: calc.points))
                L13Timeline(steps: [
                    L13TimelineStep(id: "ask", title: L13Copy.submitRefund, time: L13Copy.justReason(reason >= 0 ? L13Fixtures.reasons[reason].text(lang) : L13Fixtures.reasons[0].text(lang)), phase: .done),
                    L13TimelineStep(id: "review", title: L13Copy.reviewStep, time: L13Copy.withinTwoHours, phase: .current),
                    L13TimelineStep(id: "back", title: L13Copy.backWeChat, time: nil, phase: .todo)
                ])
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
                L13LargeTitle(copy: L13Copy.refundTitle)
                    .padding(.horizontal, -CheinSpace.side)
                    .padding(.top, -CheinSpace.side)
                result(symbol: "xmark", tint: CheinColor.destructive, title: L13Copy.notSubmitted, detail: L13Copy.notSubmittedDetail)
            CheinButton(L13Copy.refreshRetry.text(lang), enabled: !refreshing) {
                guard refreshing == false else { return }
                refreshing = true
                Task {
                    if let data = session.data {
                        let next = await session.l13LoadOrder(data, id: order.id)
                        refreshing = false
                        live = next == "normal" ? (order.canRefund == false ? "closed" : "normal") : "failed"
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

    private var closed: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.refundTitle)
                L13Banner(copy: L13Copy.deadlineBanner)
                summary
                L13StatusBlock(title: L13Copy.cannotSelf, detail: L13Copy.cannotSelfDetail, symbol: "lock", actionTitle: L13Copy.requestManual) {
                    // Live: no after-sale write exists, so the step opens Support at once: no question, no line that
                    // claims a request was sent.
                    if session.data != nil {
                        session.sheet = .customerService
                        return
                    }
                    session.ask(L13Dialog(
                        title: L13Copy.manualTitle,
                        message: L13Copy.manualDetail,
                        confirm: L13Copy.submitRequest,
                        cancel: L13Copy.cancel,
                        destructive: false,
                        onConfirm: { session.toast(L13Copy.manualSent, haptic: .success) }
                    ))
                }
                CheinButton(L13Copy.contact.text(lang), kind: .secondary) { session.sheet = .customerService }
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .coordinateSpace(name: "l13scroll")
    }

    private var half: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.refundTitle)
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
