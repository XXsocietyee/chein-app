import SwiftUI
import CheinDesign
import CheinAssets

struct L13TimelineStep: Identifiable {
    let id: String
    let title: CheinCopy
    let time: CheinCopy?
    let phase: Phase
    enum Phase { case done, current, todo }
}

struct L13OrderDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var retrying = false

    /// The pushed item (`ctx.params.id`); nil falls back to the session's current one.
    let ref: String?

    init(state: String, ref: String? = nil) {
        self.state = state
        self.ref = ref
        _live = State(initialValue: state)
    }

    private var order: L13Order { session.order(id: ref) }
    private var status: L13OrderStatus { L13Fixtures.status(for: live, order: order) }
    private var paid: Bool { status != .pendingPayment && status != .cancelled }
    private var showsOrder: Bool { !["loading", "error", "signed-out", "missing-param", "denied", "failed"].contains(live) }

    var body: some View {
        Group {
            // `zzz-r2-1219f.js` order-detail: skeleton('detail') under the inline bar, then the R2 state blocks,
            // top-aligned like the scrolling pages.
            if live == "loading" {
                L13Skeleton(detail: true)
            } else if live == "error" {
                L13StatusBlock(title: L13StateCopy.orderError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                    recover()
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else if live == "signed-out" {
                L13StatusBlock(title: L13StateCopy.signedOutTitle, symbol: "person.fill", actionTitle: L13StateCopy.signIn) {
                    session.go("login")
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else if live == "denied" {
                L13StatusBlock(title: L13ParityCopy.deniedTitle, detail: L13ParityCopy.deniedDetail, symbol: "lock.fill", actionTitle: L13ParityCopy.switchAccount) {
                    session.go("login")
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else if live == "failed" {
                L13StatusBlock(title: L13ParityCopy.failedTitle, detail: L13ParityCopy.failedDetail, symbol: "clock", actionTitle: L13StateCopy.tryAgain) {
                    recover()
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else if live == "missing-param" {
                L13StatusBlock(title: L13Copy.orderMissingTitle, detail: L13Copy.orderMissingDetail, symbol: "info.circle", actionTitle: L13Copy.viewMyOrders) {
                    session.go(CheinLink.to("order-list"))
                }
                .frame(maxHeight: .infinity, alignment: .top)
            } else {
                detail
            }
        }
        // `order-detail` is `large: false`: 订单详情 sits inline in the system bar, ··· trailing.
        .modifier(L13Chrome(
            title: L13Copy.orderDetail,
            trailing: showsOrder ? .orderDetailMenu : nil,
            inline: true
        ))
        .task { await reloadLive() }
    }

    /// Live: the server's text, nil when missing (the row is hidden). Samples: the prototype line, or nil when the
    /// prototype has no honest sample for it (a phone number).
    private func shownFact(_ value: String?, _ sample: CheinCopy?) -> String? {
        guard session.data != nil else { return sample?.text(lang) }
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }

    /// Live: the server's text (a dash when missing). Samples: the prototype line.
    private func fact(_ value: String?, _ sample: CheinCopy) -> String {
        guard session.data != nil else { return sample.text(lang) }
        guard let value, !value.isEmpty else { return "—" }
        return value
    }

    /// Live: a fresh read of this order (`info`), so deep links and post-write states are the server's.
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        guard let id = ref ?? (session.orderID.isEmpty ? nil : session.orderID) else {
            live = "missing-param"
            return
        }
        live = "loading"
        live = await session.l13LoadOrder(data, id: id)
    }

    private func recover() {
        guard retrying == false else { return }
        retrying = true
        if session.data != nil {
            Task {
                await reloadLive()
                retrying = false
                if live == "normal" { session.pulse(.success) }
            }
            return
        }
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            live = "normal"
            session.pulse(.success)
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13ScrollProbe()
                if live == "stale" {
                    L13Banner(copy: L13ParityCopy.staleBanner, tone: .warn, actionTitle: L13Copy.retry) {
                        recover()
                    }
                    .padding(.bottom, CheinRadius.s)
                }
                header
                // `R.sec(进度) + c7.timeline`.
                L13ODSectionTitle(copy: L13ParityCopy.progress)
                    .padding(.horizontal, CheinSpace.side)
                L13ODTimeline(steps: session.data == nil ? timeline : liveTimeline)
                    .padding(.horizontal, CheinSpace.side)
                section(L13ParityCopy.order) {
                    kv(L13Copy.orderNumber, order.number, first: true) {
                        session.copyOutcome(order.number, L13Copy.orderCopied)
                    }
                    if let ticketLine = order.ticketTypeLine(lang) {
                        kv(L13Copy.ticketType, ticketLine)
                    }
                    kv(L13ParityCopy.time, order.when.text(lang))
                    if let address = order.address {
                        kv(L13Copy.meeting, address.text(lang)) {
                            session.openMap(address)
                        }
                    }
                    if order.org.text(lang).isEmpty == false {
                        kv(L13ParityCopy.host, order.org.text(lang))
                    }
                    if showsEntryRow {
                        kv(L13ParityCopy.ticketRow, L13ParityCopy.entryCode.text(lang)) { openEntry() }
                    }
                }
                if paid || status == .pendingPayment {
                    section(order.free ? L13ParityCopy.signup : L13ParityCopy.payment) {
                        if order.free {
                            kv(L13Copy.ticketPrice, "¥0", first: true)
                        } else {
                            kv(L13Copy.ticketPrice, L13Copy.priceTimes(L13Money.exact(order.price), order.qty).text(lang), first: true)
                            if order.pointYuan > 0 {
                                kv(L13Copy.pointsDeduction(order.points), L13Copy.minus(L13Money.exact(order.pointYuan)).text(lang)) {
                                    session.go("points-history")
                                }
                            }
                            // Live orders are not always WeChat (Alipay / Apple Pay); only samples name the channel.
                            let cashLabel = session.data == nil ? (paid ? L13Copy.wechatPaid : L13Copy.wechatDue) : (paid ? L13Copy.cashPaid : L13Copy.cashDue)
                            kv(cashLabel, L13Money.exact(order.wechat), emphasize: true)
                        }
                        if paid {
                            kv(order.free ? L13Copy.signupTime : L13Copy.payTime, fact(order.facts?.paidAt, L13Copy.payStamp))
                            if !order.free {
                                if session.data == nil {
                                    kv(L13Copy.payMethod, (order.pointYuan > 0 ? L13Copy.wechatPoints : L13Copy.wechat).text(lang))
                                } else if let method = order.paymentLabel {
                                    kv(L13Copy.payMethod, method)
                                }
                                let sampleTxn: String? = L13Fixtures.transaction(for: order.id)
                                if let txn = session.data == nil ? sampleTxn : order.transactionID {
                                    kv(session.data == nil ? L13Copy.txn : L13Copy.txnNeutral, txn) { session.copyOutcome(txn, L13Copy.txnCopied) }
                                }
                            }
                        }
                    }
                }
                refundBlock
                teamBlock
                // Live: the order read has no seat holders and no seat-send write, so the sample seat sheet stays out.
                if session.data == nil && paid && order.qty > 1 && (status == .notStarted || status == .inProgress) {
                    section(L13Copy.seats) {
                        kv(L13Copy.manageSeats, L13Copy.peopleTicket(order.qty).text(lang), first: true) {
                            session.sheet = .seats
                        }
                    }
                }
                consentBlock
                invoiceBlock
                // QA-132: the phone is the order's own masked value or hidden; never a fixed sample number.
                let registrant = shownFact(order.facts?.registrant, L13Copy.explorer)
                let phone = shownFact(order.facts?.phone, nil)
                let signupDate = shownFact(order.facts?.signupDate, L13Copy.dec10)
                if registrant != nil || phone != nil || signupDate != nil {
                    section(L13Copy.registrant) {
                        if let registrant { kv(L13Copy.name, registrant, first: true) { session.go("address-list") } }
                        if let phone { kv(L13Copy.phone, phone, first: registrant == nil) }
                        if let signupDate { kv(L13Copy.signupDate, signupDate, first: registrant == nil && phone == nil) }
                    }
                }
                voucherBlock
                // Chapter benefits, stamps and rewards have no source in the order read: samples only.
                if session.data == nil {
                    benefitBlock
                    stampBlock
                    rewardBlock
                }
                nextBlock
                // `R.note(RULE, 退款规则)`.
                L13NoteButton(copy: L13ParityCopy.refundRules) { session.sheet = .refundRules }
                Color.clear.frame(height: hasFooter ? CheinSpace.side : CheinSpace.sectionTop)
            }
        }
        .coordinateSpace(name: "l13scroll")
        .safeAreaInset(edge: .bottom) { footer }
    }

    /// `.tb2-oh`: 84 pt cover, kicker (mode · host), 700 24 title, when; then `.tb2-ost` (dot + word, one line) and
    /// `.tb2-stats` (one focal number, tickets, points).
    private var header: some View {
        let tone = L13DotTone.order(status)
        let kicker: String = order.org.text(lang).isEmpty ? order.mode.text(lang) : "\(order.mode.text(lang)) · \(order.org.text(lang))"
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                L13Thumb(path: L13Pictures.order(order.id), width: 84, height: 84, radius: CheinRadius.m, url: order.coverURL)
                VStack(alignment: .leading, spacing: 4) {
                    Text(kicker)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(order.title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(order.when.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                L13StatusDot(title: status.text.text(lang), color: tone.color, live: tone.live, style: .subhead, emphasized: true)
                if let line = statusLine {
                    Text(line.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 18)
            .accessibilityElement(children: .combine)
            L13StatRow(items: statItems)
                .padding(.top, 22)
        }
    }

    /// The prototype's one-line status (`line` in zzz-r2-1219f.js order-detail).
    private var statusLine: CheinCopy? {
        switch status {
        case .pendingPayment:
            return CheinCopy(zh: "请在小程序内完成支付", en: "Pay in the mini-program")
        case .notStarted:
            if order.free { return CheinCopy(zh: "免费报名 · 开场前可取消", en: "Free · cancel before the start") }
            if session.data == nil { return CheinCopy(zh: "可申请退款至 12月11日 19:30", en: "Refundable until Dec 11, 19:30") }
            guard let line = order.facts?.refundDeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
            return CheinCopy(zh: line, en: line)
        case .inProgress:
            return CheinCopy(zh: "已首次扫码", en: "First check-in done")
        case .completed:
            return CheinCopy(zh: "本次路线已结束", en: "This route has ended")
        case .refunding:
            return CheinCopy(zh: "退款审核中 · 1–3 个工作日", en: "Refund under review · 1–3 days")
        case .refunded:
            return CheinCopy(zh: "已原路退回微信", en: "Refunded to WeChat")
        case .cancelled:
            return CheinCopy(zh: "订单已关闭", en: "Order closed")
        case .nonRefundable:
            return CheinCopy(zh: "开场前 24 小时内，不可自助退款", en: "Within 24 h of start — no self refund")
        case .manualRefund:
            return CheinCopy(zh: "客服核对中，结果发到站内消息", en: "Support is reviewing")
        }
    }

    private var statItems: [(value: String, label: String)] {
        let focal: (value: String, label: String)
        if order.free {
            focal = (value: "¥0", label: L13ParityCopy.freeSignup.text(lang))
        } else if status == .pendingPayment {
            focal = (value: L13Money.compact(order.wechat), label: L13ParityCopy.toPay.text(lang))
        } else if status == .cancelled {
            focal = (value: L13Money.compact(order.wechat), label: L13ParityCopy.orderTotal.text(lang))
        } else if status == .refunded {
            focal = (value: L13Money.compact(order.wechat), label: L13ParityCopy.refundedBack.text(lang))
        } else {
            focal = (value: L13Money.compact(order.wechat), label: L13ParityCopy.paid.text(lang))
        }
        var items: [(value: String, label: String)] = [focal, (value: "\(order.qty)", label: L13ParityCopy.tickets.text(lang))]
        if order.points > 0 && !order.free {
            items.append((value: "\(order.points)", label: (status == .refunded ? L13ParityCopy.pointsBack : L13ParityCopy.pointsUsed).text(lang)))
        }
        return items
    }

    /// The wallet ticket of this order (`ticketFor(o)`), when it holds one.
    private var entryTicket: L13Ticket? {
        session.tickets.first { $0.orderID == order.id }
    }

    private var showsEntryRow: Bool {
        entryTicket != nil && (status == .notStarted || status == .inProgress || status == .nonRefundable || status == .completed)
    }

    private func openEntry() {
        if let ticket = entryTicket {
            session.ticketID = ticket.id
            session.go(CheinLink.to("ticket-detail"), params: ["id": ticket.id])
        } else {
            session.go(CheinLink.to("ticket-wallet"))
        }
    }

    @ViewBuilder
    private var refundBlock: some View {
        if status == .refunding || status == .refunded || status == .manualRefund {
            let stage: (CheinCopy, L13Tone) = status == .refunded
                ? (L13Copy.received, .ok)
                : status == .manualRefund ? (L13Copy.supportChecking, .mute) : (L13Copy.platformReview, .warn)
            section(status == .manualRefund ? L13Copy.afterSales : L13Copy.refundProgress) {
                kv(L13Copy.progress, stage.0.text(lang), valueColor: L13ToneColor.ink(stage.1))
                // Live: the order read has no refund request time or return channel.
                if session.data == nil {
                    kv(L13Copy.appliedAt, (status == .manualRefund ? L13Copy.nov29 : L13Copy.dec11_0920).text(lang))
                    kv(L13Copy.reason, (order.reason ?? L13Copy.sessionCancel).text(lang))
                } else if let reason = order.reason {
                    kv(L13Copy.reason, reason.text(lang))
                }
                kv(L13Copy.amount, L13Copy.cashAndPoints(L13Money.exact(order.wechat), order.points).text(lang))
                if session.data == nil {
                    kv(L13Copy.returnMethod, L13Copy.backToWeChat.text(lang))
                }
            }
        }
    }

    @ViewBuilder
    private var teamBlock: some View {
        if paid && order.team && (status == .notStarted || status == .inProgress) {
            section(L13Copy.withTeam) {
                Text(L13Copy.teamNote.text(lang) + (status == .inProgress ? "\n" + L13Copy.teamStarted.text(lang) : ""))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, CheinSpace.side)
                if status != .inProgress {
                    HStack {
                        L13Text(copy: L13Copy.inviteOnly)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { session.inviteOnly },
                            set: { _ in session.toggleInvite() }
                        ))
                        .labelsHidden()
                        .tint(CheinColor.success)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                kv(L13Copy.inviteTeammates, "", labelColor: CheinColor.textPrimary, chevron: true) { session.sheet = .team }
            }
        }
    }

    @ViewBuilder
    private var consentBlock: some View {
        // Live: no merchant-message consent read or write in the contract, so the local opt-in stays out.
        if session.data == nil && (status == .completed || status == .inProgress) {
            section(L13Copy.merchantMessages) {
                Button(action: session.toggleConsent) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        let on = session.consent != .idle
                        ZStack {
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .fill(on ? CheinColor.success : Color.clear)
                            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                                .strokeBorder(on ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1.5)
                            if on {
                                Image(systemName: "checkmark")
                                    .font(.chein(.footnote, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                            }
                        }
                        .frame(width: 22, height: 22)
                        .animation(CheinMotion.pop, value: on)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L13Text(copy: L13Copy.merchantOptIn(order.org.text(lang)), style: .footnote, color: CheinColor.textSecondary)
                            .padding(.top, CheinRadius.s)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L13RowPressStyle())
                .accessibilityAddTraits(session.consent == .saved ? .isSelected : [])
                if session.consent == .saving {
                    L13Text(copy: L13Copy.saving, style: .footnote, color: CheinColor.textSecondary)
                        .padding(.bottom, CheinSpace.side)
                } else if session.consent == .saved {
                    HStack {
                        L13Text(copy: L13Copy.consentSaved, style: .footnote, color: CheinColor.success)
                        Spacer()
                        Button { session.go("settings") } label: {
                            L13Text(copy: L13Copy.settings, style: .footnote, weight: .semibold)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                                    }
            }
        }
    }

    @ViewBuilder
    private var invoiceBlock: some View {
        let mode: String? = {
            if status == .refunded || status == .cancelled || status == .pendingPayment || order.free { return nil }
            if status == .refunding { return "paused" }
            if status == .completed { return "issued" }
            return "can"
        }()
        if session.data != nil, let mode, mode != "paused" {
            // Live: the order read has no invoice status or number; only the real apply flow for this order.
            section(L13Copy.invoice) {
                kv(L13Copy.requestInvoice, L13Copy.goApply.text(lang), valueColor: CheinColor.accent) {
                    session.orderID = order.id
                    session.go("invoice-apply", params: ["order": order.id])
                }
            }
        } else if session.data == nil, let mode {
            section(L13Copy.invoice) {
                let label = mode == "issued" ? L13Copy.issued : mode == "paused" ? L13Copy.verifying : L13Copy.notRequested
                kv(L13Copy.invoiceStatus, label.text(lang))
                if mode == "issued" {
                    kv(L13Copy.invoiceNo, L13Copy.invoiceSample.text(lang)) {
                        session.copyOutcome(L13Copy.invoiceSample.zh, L13Copy.invoiceCopied)
                    }
                }
                if mode == "can" {
                    kv(L13Copy.requestInvoice, L13Copy.goApply.text(lang), valueColor: CheinColor.accent) {
                        session.orderID = order.id
                        session.go("invoice-apply", params: ["order": order.id])
                    }
                } else {
                    kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                        session.go("invoice-detail", params: ["id": mode == "issued" ? "i2" : "i5"])
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var voucherBlock: some View {
        if paid || status == .nonRefundable {
            section(L13Copy.voucher) {
                if order.qty > 1 && order.family {
                    kv(L13Copy.family, L13Copy.familyShare.text(lang))
                }
                if status == .inProgress || status == .completed {
                    kv(L13Copy.redeemedAt, fact(order.facts?.redeemedAt, L13Copy.dec12Evening))
                }
                kv(order.explore ? L13Copy.playUntil : L13Copy.benefitUntil, fact(order.facts?.validUntil, order.explore ? L13Copy.untilDec26 : L13Copy.untilDec12))
                if status == .completed {
                    let tickets = live == "expired" ? L13Copy.expiredWallet : L13Copy.walletRecord
                    kv(L13Copy.tickets, tickets.text(lang))
                }
            }
        }
    }

    @ViewBuilder
    private var benefitBlock: some View {
        if status == .completed || status == .inProgress {
            section(L13Copy.benefits) {
                benefit(L13Copy.chapter1, done: true)
                benefit(L13Copy.chapter2, done: status == .completed)
                benefit(L13Copy.chapter3, done: status == .completed)
            }
        }
    }

    private func benefit(_ title: CheinCopy, done: Bool) -> some View {
        kv(title, (done ? L13Copy.redeemed : L13Copy.notStartedYet).text(lang), valueColor: done ? CheinColor.success : CheinColor.textTertiary) {
            session.go("poi-detail", params: ["name": title.zh])
        }
    }

    @ViewBuilder
    private var stampBlock: some View {
        if status == .completed {
            L13ODSectionTitle(copy: L13Copy.stamps)
                .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.side) {
                ForEach(L13Fixtures.stamps, id: \.0.zh) { stamp in
                    Button { session.sheet = .stamp } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: stamp.1 ? "star" : "lock")
                                .font(.chein(.body))
                                .foregroundStyle(stamp.1 ? CheinColor.warning : CheinColor.textTertiary)
                            Text(stamp.0.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text((stamp.1 ? L13Copy.collected : L13Copy.notCollected).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(stamp.1 ? CheinColor.warning : CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .aspectRatio(1, contentMode: .fit)
                        .padding(CheinRadius.s)
                        .background(
                            stamp.1 ? CheinColor.warning.opacity(0.08) : CheinColor.surface,
                            in: CheinRadius.continuous(CheinRadius.s)
                        )
                        .contentShape(CheinRadius.continuous(CheinRadius.s))
                        .overlay {
                            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                .stroke(
                                    stamp.1 ? CheinColor.warning.opacity(0.5) : CheinColor.textTertiary.opacity(0.35),
                                    style: StrokeStyle(lineWidth: 0.5, dash: stamp.1 ? [] : [4, 3])
                                )
                        }
                    }
                    .buttonStyle(L13PressButtonStyle())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            L13Text(copy: L13Copy.collectedCount, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var rewardBlock: some View {
        if status == .completed {
            section(L13Copy.rewards) {
                kv(L13Copy.pointsReward, L13Copy.pointsPlus.text(lang), valueColor: CheinColor.success, symbol: "circle.circle") { session.go("points-history") }
                kv(L13Copy.nightBadge, L13Copy.issuedWord.text(lang), symbol: "medal") { session.go("badges") }
                kv(L13Copy.coffeeReward, L13Copy.inCoupons.text(lang), symbol: "gift") { session.go("coupon-wallet") }
            }
        }
    }

    @ViewBuilder
    private var nextBlock: some View {
        if status == .completed {
            section(L13Copy.nextTime) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L13Text(copy: order.org, style: .body, weight: .semibold)
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        // Live: no follow write here; the local toggle would claim 已关注 without the server.
                        if session.data == nil {
                            CheinButton(
                                (session.following ? L13Copy.following : L13Copy.follow).text(lang),
                                kind: session.following ? .secondary : .primary
                            ) { session.toggleFollow() }
                        }
                        CheinButton(L13Copy.joinClub.text(lang), kind: .secondary) { session.go("club-apply", params: ["club": order.org.zh]) }
                    }
                }
                .padding(.vertical, CheinSpace.side)
                if session.data == nil {
                    kv(L13Copy.nextSession, L13Copy.takeALook.text(lang), valueColor: CheinColor.accent) { session.go("activity-detail", params: ["id": "a1"]) }
                }
            }
        }
    }

    /// `R.cta`: one primary per state (owner 12-19 #4: read-only plus 申请退款).
    @ViewBuilder
    private var footer: some View {
        switch status {
        case .notStarted:
            bar {
                HStack(spacing: CheinRadius.s) {
                    entryButton
                    if order.free {
                        CheinButton(L13ParityCopy.cancelSignup.text(lang), kind: .secondary) { cancelFree() }
                    } else if order.canRefund != false {
                        CheinButton(L13ParityCopy.requestRefund.text(lang), kind: .secondary) {
                            session.orderID = order.id
                            session.go("refund", params: ["id": order.id])
                        }
                    }
                }
            }
        case .inProgress, .nonRefundable:
            bar { entryButton }
        case .completed:
            if live != "wallet-expired" {
                bar { CheinButton(L13Copy.viewRecord.text(lang)) { session.go("roam-history", params: ["order": order.id]) } }
            }
        case .manualRefund:
            bar { CheinButton(L13Copy.contact.text(lang)) { session.sheet = .customerService } }
        default:
            EmptyView()
        }
    }

    private var entryButton: some View {
        L13Pill(title: L13ParityCopy.entryCode.text(lang), symbol: "qrcode") { openEntry() }
    }

    private var hasFooter: Bool {
        switch status {
        case .notStarted, .inProgress, .nonRefundable, .manualRefund: true
        case .completed: live != "wallet-expired"
        default: false
        }
    }

    private func bar<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content()
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
    }

    /// Live: only the moments the order read carries (created, paid / signed up, first scan); the read has no
    /// event log, so cancel and refund steps show without a time.
    private var liveTimeline: [L13TimelineStep] {
        let facts = order.facts
        func time(_ raw: String?) -> CheinCopy? {
            guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
            let shown = String(raw.prefix(16))
            return CheinCopy(zh: shown, en: shown)
        }
        var steps: [L13TimelineStep] = [
            L13TimelineStep(id: "created", title: L13Copy.created, time: time(facts?.signupDate), phase: .done)
        ]
        if paid || facts?.paidAt != nil {
            steps.append(L13TimelineStep(id: "paid", title: order.free ? L13Copy.freeJoined : L13Copy.paidOk, time: time(facts?.paidAt), phase: .done))
        }
        switch status {
        case .pendingPayment:
            steps.append(L13TimelineStep(id: "wait", title: L13Copy.waitingPay, time: nil, phase: .current))
        case .cancelled:
            steps.append(L13TimelineStep(id: "cancelled", title: L13Copy.orderCancelled, time: nil, phase: .done))
        case .refunding:
            steps.append(L13TimelineStep(id: "back", title: L13Copy.refundingNow, time: nil, phase: .current))
        case .refunded:
            steps.append(L13TimelineStep(id: "back", title: L13Copy.refunded, time: nil, phase: .done))
        case .manualRefund:
            steps.append(L13TimelineStep(id: "check", title: L13Copy.supportChecking, time: nil, phase: .current))
        case .inProgress, .completed:
            steps.append(L13TimelineStep(id: "scan", title: L13Copy.firstScan, time: time(facts?.redeemedAt), phase: .done))
            steps.append(L13TimelineStep(id: "done", title: L13Copy.finishRoute, time: nil, phase: status == .completed ? .done : .todo))
        case .notStarted, .nonRefundable:
            steps.append(L13TimelineStep(id: "show", title: L13Copy.showAtStart, time: nil, phase: .todo))
        }
        return steps
    }

    private var timeline: [L13TimelineStep] {
        var steps: [L13TimelineStep] = [
            L13TimelineStep(id: "created", title: L13Copy.created, time: L13Copy.dec10_1900, phase: .done)
        ]
        if !paid {
            if status == .cancelled {
                steps.append(L13TimelineStep(id: "cancelled", title: L13Copy.orderCancelled, time: L13Copy.dec10_1912, phase: .done))
            } else {
                steps.append(L13TimelineStep(id: "wait", title: L13Copy.waitingPay, time: L13Copy.timeLeft, phase: .current))
            }
            return steps
        }
        steps.append(L13TimelineStep(id: "paid", title: order.free ? L13Copy.freeJoined : L13Copy.paidOk, time: L13Copy.dec10_1901, phase: .done))
        if status == .inProgress || status == .completed {
            steps.append(L13TimelineStep(id: "scan", title: L13Copy.firstScan, time: L13Copy.dec12_1931, phase: .done))
        }
        if status == .refunding || status == .refunded {
            steps.append(L13TimelineStep(id: "ask", title: L13Copy.submitRefund, time: L13Copy.dec11_0920, phase: .done))
            steps.append(L13TimelineStep(
                id: "back",
                title: status == .refunded ? L13Copy.refunded : L13Copy.refundingNow,
                time: status == .refunded ? L13Copy.dec11_1502 : L13Copy.etaDays,
                phase: status == .refunded ? .done : .current
            ))
            return steps
        }
        if status == .manualRefund {
            steps.append(L13TimelineStep(id: "manual", title: L13Copy.requestManual, time: L13Copy.nov29, phase: .done))
            steps.append(L13TimelineStep(id: "check", title: L13Copy.supportChecking, time: nil, phase: .current))
            return steps
        }
        if status == .completed {
            steps.append(L13TimelineStep(id: "done", title: L13Copy.finishRoute, time: L13Copy.dec12_2118, phase: .done))
        } else if status == .inProgress {
            steps.append(L13TimelineStep(id: "todo", title: L13Copy.finishRoute, time: nil, phase: .todo))
        } else {
            steps.append(L13TimelineStep(id: "show", title: L13Copy.showAtStart, time: L13Copy.dec12_1930, phase: .todo))
        }
        return steps
    }

    private func section<V: View>(_ title: CheinCopy, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L13ODSectionTitle(copy: title)
            L13ODCard { content() }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func kv(
        _ label: CheinCopy,
        _ value: String,
        emphasize: Bool = false,
        valueColor: Color = CheinColor.textSecondary,
        labelColor: Color? = nil,
        symbol: String? = nil,
        tail: String? = nil,
        chevron: Bool = false,
        first: Bool = false,
        action: (() -> Void)? = nil
    ) -> some View {
        // `R.kv`: rows with an action carry the chevron.
        L13ODRow(
            label: label.text(lang),
            value: value,
            total: emphasize,
            valueColor: valueColor,
            tail: tail,
            chevron: chevron || action != nil,
            first: first,
            action: action
        )
    }

    private func cancelFree() {
        session.ask(L13Dialog(
            title: L13Copy.cancelSignupTitle,
            message: L13Copy.cancelSignupMessage,
            confirm: L13Copy.cancelSignup,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                if let data = session.data {
                    let id = order.id
                    Task { _ = await session.l13Finish(await data.refundOrder(id: id), orderID: id, success: L13Copy.signupCancelled, data: data) }
                    return
                }
                session.updateOrder(order.id) { $0.status = .cancelled }
                session.toast(L13Copy.signupCancelled, haptic: .success)
            }
        ))
    }

}

struct L13Timeline: View {
    let steps: [L13TimelineStep]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    L13TimelineDot(phase: step.phase)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(step.title.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(step.phase == .todo ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let time = step.time {
                            Text(time.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.bottom, index == steps.count - 1 ? 0 : CheinSpace.side)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                .background(alignment: .topLeading) {
                    if index < steps.count - 1 {
                        Rectangle()
                            .fill(CheinColor.textPrimary.opacity(0.14))
                            .frame(width: 1.5)
                            .padding(.leading, CheinSpace.side + (CheinRadius.s - 1.5) / 2)
                            .padding(.top, CheinSpace.side)
                    }
                }
            }
        }
        .padding(.vertical, CheinSpace.side)
    }

}

private struct L13TimelineDot: View {
    let phase: L13TimelineStep.Phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    /// `.st.current .dot`: a 4 pt orange halo at 22 % that breathes out to 7 pt and fades (`ticketing-b-pulse`, 1.6 s).
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: CheinRadius.s, height: CheinRadius.s)
            .background {
                if phase == .current {
                    Circle()
                        .fill(CheinColor.warning.opacity(breathe ? 0 : 0.22))
                        .frame(
                            width: CheinRadius.s + (breathe ? 14 : CheinRadius.xs),
                            height: CheinRadius.s + (breathe ? 14 : CheinRadius.xs)
                        )
                }
            }
            .padding(.top, CheinRadius.xs / 2)
            .onAppear {
                guard phase == .current, !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.4).repeatForever(autoreverses: true)) {
                    breathe = true
                }
            }
            .accessibilityHidden(true)
    }

    private var color: Color {
        switch phase {
        case .done: CheinColor.success
        case .current: CheinColor.warning
        case .todo: CheinColor.textTertiary
        }
    }
}
