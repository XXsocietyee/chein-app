import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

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
    @State private var paying = false
    @State private var showTitle = false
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
    private var showsOrder: Bool { live != "loading" && live != "error" && live != "signed-out" && live != "missing-param" }

    var body: some View {
        Group {
            if live == "loading" {
                L13Skeleton(detail: true)
                    .ignoresSafeArea(edges: .top)
            } else if live == "error" {
                L13StatusBlock(title: L13Copy.unavailableTitle, detail: L13Copy.unavailableDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                    recover()
                }
            } else if live == "signed-out" {
                L13StatusBlock(title: L13Copy.unavailableTitle, detail: L13Copy.signInOrder, symbol: "person", actionTitle: L13Copy.logIn) {
                    session.go("login")
                }
            } else if live == "missing-param" {
                L13StatusBlock(title: L13Copy.orderMissingTitle, detail: L13Copy.orderMissingDetail, symbol: "magnifyingglass", actionTitle: L13Copy.viewMyOrders) {
                    session.go(CheinLink.to("order-list"))
                }
            } else {
                detail
            }
        }
        .modifier(L13Chrome(
            title: order.title,
            showsHeading: showTitle && showsOrder,
            clear: true,
            glassBack: showsOrder,
            trailing: .orderDetailMenu
        ))
        .onPreferenceChange(L13ScrollMinY.self) { y in
            let next = y < -120
            if next != showTitle { showTitle = next }
        }
        .task { await reloadLive() }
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
                hero
                notice
                section(L13Copy.breakdown) {
                    kv(L13Copy.orderNumber, order.number) {
                        session.copyOutcome(order.number, L13Copy.orderCopied)
                    }
                    kv(L13Copy.ticketType, L13Copy.times(order.qty, order.ticket.text(lang)).text(lang))
                    kv(L13Copy.when, order.when.text(lang))
                    if let address = order.address {
                        kv(L13Copy.meeting, address.text(lang), tail: "· \(L13Copy.view.text(lang))") {
                            session.openMap(address)
                        }
                    }
                }
                section(order.free ? L13Copy.priceDetails : L13Copy.paymentDetails) {
                    kv(L13Copy.ticketPrice, L13Copy.priceTimes(L13Money.exact(order.price), order.qty).text(lang))
                    if order.pointYuan > 0 {
                        kv(L13Copy.pointsDeduction(order.points), L13Copy.minus(L13Money.exact(order.pointYuan)).text(lang)) {
                            session.go("points-history")
                        }
                    }
                    if !order.free {
                        // Live orders are not always WeChat (Alipay / Apple Pay); only samples name the channel.
                        let cashLabel = session.data == nil ? (paid ? L13Copy.wechatPaid : L13Copy.wechatDue) : (paid ? L13Copy.cashPaid : L13Copy.cashDue)
                        kv(cashLabel, L13Money.exact(order.wechat))
                    }
                    kv(L13Copy.total, L13Money.exact(order.wechat), emphasize: true)
                    if status == .refunded {
                        kv(L13Copy.refundWord, L13Money.exact(order.wechat))
                    }
                }
                refundBlock
                teamBlock
                section(L13Copy.orderProgress) {
                    L13Timeline(steps: session.data == nil ? timeline : liveTimeline)
                }
                consentBlock
                if paid {
                    section(order.free ? L13Copy.signupInfo : L13Copy.paymentInfo) {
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
                if paid && order.qty > 1 && (status == .notStarted || status == .inProgress) {
                    section(L13Copy.seats) {
                        kv(L13Copy.manageSeats, L13Copy.peopleTicket(order.qty).text(lang), valueColor: CheinColor.accent) {
                            session.sheet = .seats
                        }
                    }
                }
                invoiceBlock
                section(L13Copy.registrant) {
                    kv(L13Copy.name, fact(order.facts?.registrant, L13Copy.explorer)) { session.go("address-list") }
                    kv(L13Copy.phone, fact(order.facts?.phone, L13Copy.maskedPhone))
                    kv(L13Copy.signupDate, fact(order.facts?.signupDate, L13Copy.dec10))
                }
                voucherBlock
                // Chapter benefits, stamps and rewards have no source in the order read: samples only.
                if session.data == nil {
                    benefitBlock
                    stampBlock
                    rewardBlock
                }
                nextBlock
                policy
                danger
                if hasFooter == false {
                    Color.clear.frame(height: CheinSpace.sectionTop)
                }
            }
        }
        .coordinateSpace(name: "l13scroll")
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) { footer }
    }

    private var hero: some View {
        // `.tx`: amount 700 34px · title 600 17px (margin-top 2) · when 12px (margin 3 0 8) · pill.
        VStack(alignment: .leading, spacing: 0) {
            Text(L13Money.exact(order.wechat))
                .font(.chein(.largeTitle, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Text(order.title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            Text(order.when.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 3)
            // `.ticketing-b-pill` (+ tone): a muted status keeps the plain white-on-glass pill.
            Text(status.text.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(status.tone == .mute ? CheinColor.textPrimary : L13ToneColor.ink(status.tone))
                .padding(.horizontal, CheinRadius.s - 2)
                .frame(minHeight: 24)
                .background(
                    status.tone == .mute ? CheinColor.textPrimary.opacity(0.14) : L13ToneColor.ink(status.tone).opacity(0.2),
                    in: Capsule()
                )
                .padding(.top, CheinRadius.xs)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: 300, alignment: .bottomLeading)
        .background {
            ZStack {
                L13CoverPicture(path: L13Pictures.order(order.id), url: order.coverURL)
                    .background(CheinColor.surface)
                // `.ticketing-b-hero::after` scrim: .35 → .1 (35%) → .85 (88%) → ground.
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: CheinColor.ground.opacity(0.35), location: 0),
                        Gradient.Stop(color: CheinColor.ground.opacity(0.1), location: 0.35),
                        Gradient.Stop(color: CheinColor.ground.opacity(0.85), location: 0.88),
                        Gradient.Stop(color: CheinColor.ground, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .accessibilityHidden(true)
        }
        .clipped()
    }

    private var notice: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline) {
                L13Text(copy: status.headline, style: .subhead, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                L13Text(copy: status.text, style: .caption, color: L13ToneColor.ink(status.tone))
            }
            L13Text(copy: status.detail, style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side - 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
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
                    .padding(CheinSpace.side)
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
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                kv(L13Copy.inviteTeammates, "", labelColor: CheinColor.textPrimary, chevron: true) { session.sheet = .team }
            }
        }
    }

    @ViewBuilder
    private var consentBlock: some View {
        if status == .completed || status == .inProgress {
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
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L13RowPressStyle())
                .accessibilityAddTraits(session.consent == .saved ? .isSelected : [])
                if session.consent == .saving {
                    L13Text(copy: L13Copy.saving, style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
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
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
    }

    /// v4 review 12-19: the five mini-program states. Live reads the order's own invoice fields (an absent or
    /// unknown status hides the block, as the mini-program does); samples follow the prototype states
    /// `invoice-ing` / `invoice-blocked`.
    private var v4InvoiceState: L13OrderInvoiceState? {
        if status == .refunded || status == .cancelled || status == .pendingPayment || order.free { return nil }
        if session.data != nil { return order.facts?.invoice?.state }
        if live == "invoice-ing" { return .issuing }
        if live == "invoice-blocked" { return .blocked }
        if status == .refunding { return .paused }
        if status == .completed { return .issued }
        return .notApplied
    }

    @ViewBuilder
    private var invoiceBlock: some View {
        if CheinFeature.v4Review1219 {
            v4InvoiceBlock
        } else {
            legacyInvoiceBlock
        }
    }

    @ViewBuilder
    private var v4InvoiceBlock: some View {
        if let mode = v4InvoiceState {
            let invoice = order.facts?.invoice
            section(L13Copy.invoice) {
                let label: CheinCopy = {
                    switch mode {
                    case .notApplied: return L13Copy.notRequested
                    case .issuing: return L13Copy.invoiceIssuing
                    case .issued: return L13Copy.issued
                    case .paused: return L13Copy.verifying
                    case .blocked: return L13Copy.invoiceBlocked
                    }
                }()
                kv(L13Copy.invoiceStatus, label.text(lang))
                if mode == .issued {
                    let number: String? = session.data == nil ? Optional(L13Copy.invoiceSample.zh) : invoice?.number
                    if let number, !number.isEmpty {
                        kv(L13Copy.invoiceNo, number) {
                            session.copyOutcome(number, L13Copy.invoiceCopied)
                        }
                    }
                }
                if mode == .notApplied {
                    kv(L13Copy.requestInvoice, L13Copy.goApply.text(lang), valueColor: CheinColor.accent) {
                        session.orderID = order.id
                        session.go("invoice-apply", params: ["order": order.id])
                    }
                } else if mode == .issuing || mode == .issued {
                    let application: String? = session.data == nil ? Optional(mode == .issued ? "i2" : "i1") : invoice?.applicationID
                    if let application {
                        kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                            session.go("invoice-detail", params: ["id": application])
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var legacyInvoiceBlock: some View {
        let mode: String? = {
            if status == .refunded || status == .cancelled || status == .pendingPayment || order.free { return nil }
            if status == .refunding { return "paused" }
            if status == .completed { return "issued" }
            return "can"
        }()
        if let mode {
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
            L13SectionTitle(copy: L13Copy.stamps)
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
                        CheinButton(
                            (session.following ? L13Copy.following : L13Copy.follow).text(lang),
                            kind: session.following ? .secondary : .primary
                        ) { session.toggleFollow() }
                        CheinButton(L13Copy.joinClub.text(lang), kind: .secondary) { session.go("club-apply", params: ["club": order.org.zh]) }
                    }
                }
                .padding(CheinSpace.side)
                if session.data == nil {
                    kv(L13Copy.nextSession, L13Copy.takeALook.text(lang), valueColor: CheinColor.accent) { session.go("activity-detail", params: ["id": "a1"]) }
                }
            }
        }
    }

    private var policy: some View {
        section(order.free ? L13Copy.signupSupport : L13Copy.refundSupport) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L13Text(copy: policyCopy, style: .footnote, color: CheinColor.textPrimary)
                L13Text(copy: L13Copy.host(order.org.text(lang)), style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
        }
    }

    private var policyCopy: CheinCopy {
        if status == .nonRefundable { return L13Copy.pastDeadline }
        if order.free { return L13Copy.freeSupport }
        return session.data == nil ? L13Copy.refundPolicy : L13Copy.refundPolicyLive
    }

    @ViewBuilder
    private var danger: some View {
        VStack(spacing: CheinSpace.side) {
            if status == .pendingPayment {
                L13Pill(title: L13Copy.cancelOrder.text(lang), role: .destructive) { cancelUnpaid() }
            } else if status == .notStarted {
                if order.free {
                    L13Pill(title: L13Copy.cancelSignup.text(lang), role: .destructive) { cancelFree() }
                } else {
                    L13Pill(title: L13Copy.refundTitle.text(lang), role: .destructive) {
                        session.orderID = order.id
                        session.go("refund")
                    }
                }
            } else if status == .nonRefundable {
                L13Pill(title: L13Copy.requestManual.text(lang), role: .secondary) {
                    session.orderID = order.id
                    session.go("refund", state: "closed")
                }
            }
            HStack(spacing: CheinSpace.side) {
                CheinButton(L13Copy.contact.text(lang), kind: .secondary) { session.sheet = .customerService }
                CheinButton(L13Copy.copyOrder.text(lang), kind: .secondary) {
                    session.copyOutcome(order.number, L13Copy.orderCopied)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    @ViewBuilder
    private var footer: some View {
        if status == .pendingPayment, session.data == nil {
            bar {
                CheinButton(
                    (paying ? L13Copy.paying : L13Copy.payAmount(L13Money.exact(order.wechat))).text(lang),
                    enabled: !paying
                ) { pay() }
            }
        } else if status == .completed {
            bar { CheinButton(L13Copy.viewRecord.text(lang)) { session.go("roam-history", params: ["order": order.id]) } }
        } else if status == .notStarted || status == .inProgress {
            bar {
                L13Pill(title: L13Copy.viewTickets.text(lang), symbol: "ticket") { session.go("ticket-wallet") }
            }
        } else if offersSignUpAgain {
            bar { CheinButton(L13Copy.signUpAgain.text(lang), kind: .secondary) { session.go("activity-detail", params: ["id": "a1"]) } }
        }
    }

    /// Prototype only: a live order carries neither its activity id nor whether the session is still open,
    /// so 再次报名 could only reopen the sample activity or a session that already ended.
    private var offersSignUpAgain: Bool {
        session.data == nil && (status == .refunding || status == .refunded || status == .cancelled)
    }

    private var hasFooter: Bool {
        switch status {
        case .pendingPayment, .refunding, .refunded, .cancelled:
            session.data == nil
        case .completed, .notStarted, .inProgress:
            true
        case .refunding, .refunded, .cancelled:
            offersSignUpAgain
        default:
            false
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
            L13SectionTitle(copy: title)
            VStack(spacing: 0) {
                content()
            }
            .modifier(L13RowGroup())
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
        }
    }

    private func kv(
        _ label: CheinCopy,
        _ value: String,
        emphasize: Bool = false,
        valueColor: Color = CheinColor.textPrimary,
        labelColor: Color? = nil,
        symbol: String? = nil,
        tail: String? = nil,
        chevron: Bool = false,
        action: (() -> Void)? = nil
    ) -> some View {
        L13KVRow(
            label: label.text(lang),
            value: value,
            emphasize: emphasize,
            valueColor: valueColor,
            labelColor: labelColor,
            symbol: symbol,
            tail: tail,
            showsChevron: chevron,
            action: action
        )
    }

    private func cancelUnpaid() {
        session.ask(L13Dialog(
            title: L13Copy.cancelOrderTitle,
            message: L13Copy.cancelOrderMessage,
            confirm: L13Copy.cancelOrder,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                if let data = session.data {
                    let id = order.id
                    Task { _ = await session.l13Finish(await data.cancelOrder(id: id), orderID: id, success: L13Copy.cancelledToast, data: data) }
                    return
                }
                session.updateOrder(order.id) { $0.status = .cancelled }
                session.toast(L13Copy.cancelledToast, haptic: .success)
            }
        ))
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

    private func pay() {
        guard !paying else { return }
        if session.data != nil {
            // The pay bar is not built for a live order. Never mark one paid here.
            return
        }
        paying = true
        session.pulse(.medium)
        Task {
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            paying = false
            session.updateOrder(order.id) { $0.status = .notStarted }
            session.dialog = L13Dialog(
                title: L13Copy.paySuccess,
                message: L13Copy.paySuccessDetail,
                confirm: L13Copy.goTickets,
                cancel: L13Copy.stay,
                destructive: false,
                onConfirm: { session.go("ticket-wallet") }
            )
            session.pulse(.success)
        }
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
