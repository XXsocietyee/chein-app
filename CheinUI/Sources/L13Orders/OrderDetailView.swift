import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

struct L13TimelineStep: Identifiable {
    let id: String
    let title: CheinCopy
    let time: CheinCopy?
    let phase: Phase
    /// `c7.timeline` `sub`: a second line under the title (支付确认中 · 在小程序内完成支付).
    var sub: CheinCopy? = nil
    enum Phase { case done, current, todo }
}

/// `order-detail`: the page of exactly the pushed order (QA-384). Samples always find one (the state's sample, as the
/// review pictures show it). With live data an order not read yet shows the loading state and one that is not found
/// the 订单不存在 block; nothing falls back to a sample or to another order.
struct L13OrderDetailView: View {
    let state: String
    /// The pushed item (`ctx.params.id`); nil falls back to the session's current one.
    let ref: String?
    @EnvironmentObject private var session: L13Session
    /// Live, no order in the session yet: the read's outcome (`loading` until it is back).
    @State private var phase = "loading"
    /// Live: this page has read the order itself, so the page below does not read it again.
    @State private var read = false

    init(state: String, ref: String? = nil) {
        self.state = state
        self.ref = ref
    }

    /// Live: the pushed id, else the session's current one; nil when there is none.
    private var wanted: String? {
        let value = ref ?? session.orderID
        return value.isEmpty ? nil : value
    }

    private var found: L13Order? {
        guard session.data != nil else {
            return session.order(id: ref ?? L13Fixtures.sampleOrderID(for: state))
        }
        guard let wanted else { return nil }
        return session.order(id: wanted)
    }

    var body: some View {
        if let order = found {
            // Live, the picture state never stands in for the server's status: the page reads the order first
            // (`loading`), or shows the read this page has just made (`normal`).
            L13OrderDetailPage(state: Self.pageState(state, live: session.data != nil, read: read), order: order, preloaded: read)
        } else {
            L13OrderDetailStates(live: read ? phase : "loading") {
                Task { await load() }
            }
            .modifier(L13Chrome(title: L13Copy.orderDetail, trailing: nil, inline: true))
            .task { await load() }
        }
    }

    /// The state the page opens in. Samples: the picture state. Live, whatever state it was pushed with (`done`,
    /// `refunding`, …): `loading`, so the page reads the order, or `normal` after this page's own read.
    static func pageState(_ state: String, live: Bool, read: Bool) -> String {
        guard live else { return state }
        return read ? "normal" : "loading"
    }

    /// Live: reads the pushed order (`info`); once it is in the session the page above shows it.
    private func load() async {
        guard let data = session.data else { return }
        guard let wanted else {
            phase = "missing-param"
            read = true
            return
        }
        phase = "loading"
        let next = await session.l13LoadOrder(data, id: wanted)
        // `normal` puts the order into the session; should it still be missing, it is 订单不存在.
        phase = next == "normal" ? "missing-param" : next
        read = true
    }
}

/// The order detail's state blocks (`zzz-r2-1219f.js` order-detail: skeleton('detail') under the inline bar, then the
/// R2 state blocks, top-aligned like the scrolling pages).
struct L13OrderDetailStates: View {
    let live: String
    let recover: () -> Void
    @EnvironmentObject private var session: L13Session

    static func covers(_ live: String) -> Bool {
        ["loading", "error", "signed-out", "denied", "failed", "missing-param"].contains(live)
    }

    var body: some View {
        Group {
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
            } else {
                L13StatusBlock(title: L13Copy.orderMissingTitle, detail: L13Copy.orderMissingDetail, symbol: "info.circle", actionTitle: L13Copy.viewMyOrders) {
                    session.go(CheinLink.to("order-list"))
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }
}

/// The order detail for one order the session holds.
struct L13OrderDetailPage: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var retrying = false
    /// `cancelling`: the cancel request is running (取消报名 confirmed).
    @State private var cancelling = false
    /// `paying`: back from paying in the mini-program, the order is re-read until the server confirms it.
    @State private var confirmingPay = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The order shown: exactly the pushed one (live) or the state's sample.
    let order: L13Order
    /// Live: `L13OrderDetailView` has just read this order, so the page's first appearance does not read it again.
    let preloaded: Bool
    /// Set from `preloaded` and cleared by the first `.task`; every later appearance (back from refund, payment,
    /// 取消) reads the order again.
    @State private var skipsFirstRead: Bool
    /// Live: the server's stamps, rewards and next edition of this explore order; nil shows no such block.
    @State private var completion: L13Completion?

    init(state: String, order: L13Order, preloaded: Bool = false) {
        self.state = state
        self.order = order
        self.preloaded = preloaded
        _live = State(initialValue: state)
        _skipsFirstRead = State(initialValue: preloaded)
    }

    private var status: L13OrderStatus { Self.shownStatus(live, order: order, hasData: session.data != nil) }

    /// The picture states seed a status for the samples only; live, the server's status always shows (QA-384).
    static func shownStatus(_ live: String, order: L13Order, hasData: Bool) -> L13OrderStatus {
        hasData ? order.status : L13Fixtures.status(for: live, order: order)
    }
    private var paid: Bool { status != .pendingPayment && status != .cancelled }
    private var showsOrder: Bool { !["loading", "error", "signed-out", "missing-param", "denied", "failed"].contains(live) }
    /// `paying`: an unpaid order whose payment result is being confirmed.
    private var isPaying: Bool { status == .pendingPayment && (live == "paying" || confirmingPay) }
    private var isCancelling: Bool { live == "cancelling" || cancelling }
    /// `wallet-expired`: a finished order whose ticket the wallet no longer holds (`已过期，票夹不再显示`).
    private var walletExpired: Bool {
        guard status == .completed else { return false }
        if live == "wallet-expired" { return true }
        guard session.data != nil, session.liveTickets != nil else { return false }
        return entryTicket == nil
    }

    var body: some View {
        Group {
            if L13OrderDetailStates.covers(live) {
                L13OrderDetailStates(live: live) { recover() }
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
        .task {
            if skipsFirstRead {
                skipsFirstRead = false
            } else {
                await reloadLive()
            }
            await loadCompletion()
        }
        .onAppear {
            // `consent-failed` seeds the failed save (CheinHost / previews); live it comes from the save result.
            if state == "consent-failed" { session.consent = .failed }
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from the mini-program's payment: confirm it with a fresh read.
            guard phase == .active, status == .pendingPayment, live == "normal" else { return }
            confirmPayment()
        }
    }

    /// Live: re-reads an unpaid order while `支付确认中` shows; a paid result gets the 支付成功 toast.
    private func confirmPayment() {
        guard let data = session.data, confirmingPay == false else { return }
        let id = order.id
        confirmingPay = true
        Task {
            let next = await session.l13LoadOrder(data, id: id)
            confirmingPay = false
            if next == "signed-out" || next == "missing-param" {
                live = next
            } else if next == "normal", let fresh = session.order(id: id), fresh.status != .pendingPayment {
                session.toast(L13Copy.paymentReceived, haptic: .success)
            }
        }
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

    /// Live: a fresh read of this order (`info`) in every state (QA-384: `done`, `refunding` and the other picture
    /// states read it too), so deep links and post-write states are the server's.
    /// Coming back to an order that is already shown keeps it while the read runs (no skeleton); a failed read
    /// over it keeps it too and says 刷新失败 once.
    private func reloadLive() async {
        guard let data = session.data else { return }
        let shown: Bool = !L13OrderDetailStates.covers(live)
        if !shown { live = "loading" }
        let next: String = await session.l13LoadOrder(data, id: order.id)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        if next == "error" && shown {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        live = next
    }

    /// Live pull-to-refresh: the same read as coming back, without the skeleton; a failed pull keeps the order and
    /// says 刷新失败 once.
    private func pullRefresh() async {
        guard let data = session.data else { return }
        let next: String = await session.l13LoadOrder(data, id: order.id)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        if next == "error" {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
        } else {
            live = next
            await loadCompletion()
            guard !Task.isCancelled else { return }
        }
    }

    /// MP `loadCompletion`: read for a paid order only (the app's reader also checks that it is an explore order);
    /// a failed read keeps what is shown, leaving the page keeps nothing.
    private func loadCompletion() async {
        guard let data = session.data, paid else { return }
        let id = order.id
        let next: L13Completion? = await data.completion(id: id)
        guard !Task.isCancelled, id == order.id else { return }
        if let next { completion = next }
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
                    // A pass that has left the wallet shows its 可玩至 in the header instead (`m.pass`).
                    if !walletExpired, !order.when.zh.isEmpty {
                        kv(L13ParityCopy.time, whenCopy.text(lang))
                    }
                    if let address = order.address {
                        kv(L13Copy.meeting, address.text(lang)) {
                            session.openMap(address)
                        }
                        .cheinMenuSource()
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
                // batch 28, live: 管理席位 opens the buyer's native lobby (journey-seats) for this registration.
                if session.data != nil, let registration = order.seatsRegistration {
                    section(L13Copy.seats) {
                        kv(L13Copy.manageSeats, L13Copy.peopleTicket(order.qty).text(lang), first: true) {
                            session.go("journey-seats", params: ["registrationId": registration])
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
                        // Live the order holds the participant's own name, so a plain row (the address list edits
                        // nothing on the order). Samples keep the picture's row.
                        if let registrant {
                            kv(L13Copy.name, registrant, first: true, action: session.data == nil ? { session.go("address-list") } : nil)
                        }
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
                } else if let completion {
                    L13LiveCompletionBlocks(completion: completion)
                }
                nextBlock
                // `R.note(RULE, 退款规则)`.
                L13NoteButton(copy: L13ParityCopy.refundRules) { session.sheet = .refundRules }
                Color.clear.frame(height: hasFooter ? CheinSpace.side : CheinSpace.sectionTop)
            }
        }
        .coordinateSpace(name: "l13scroll")
        .refreshable { await pullRefresh() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack a state without a footer takes no height.
            VStack(spacing: 0) { footer }
        }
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
                    kickerText
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(order.title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !headerWhen.isEmpty {
                        Text(headerWhen)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                L13StatusDot(title: (session.data != nil ? order.statusText : status.text).text(lang), color: tone.color, live: tone.live, style: .subhead, emphasized: true)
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

    /// `.tb2-kick`: mode · organiser, the organiser underlined as in the prototype.
    private var kickerText: Text {
        let org = order.org.text(lang)
        guard !org.isEmpty else { return Text(order.mode.text(lang)) }
        return Text(order.mode.text(lang) + " · ") + Text(org).underline()
    }

    /// The order's time in the page's one day form (`L13PageDate`).
    private var whenCopy: CheinCopy { L13PageDate.copy(order.timeLine) }

    /// The header's time line: the order time, or `可玩至 …` once the pass has left the wallet.
    private var headerWhen: String {
        guard walletExpired else { return whenCopy.text(lang) }
        let until: CheinCopy
        if session.data == nil {
            until = L13Copy.untilDec26
        } else if let value = order.facts?.validUntil?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
            until = CheinCopy(zh: value, en: value)
        } else {
            return whenCopy.text(lang)
        }
        return CheinCopy(zh: "\(L13Copy.playUntil.zh) \(until.zh)", en: "\(L13Copy.playUntil.en)\(until.en)").text(lang)
    }

    /// The server stated a scan of this order: its first successful scan or the staff redemption.
    private var hasScan: Bool {
        let first: String = order.facts?.firstScanAt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let redeemed: String = order.facts?.redeemedAt?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !first.isEmpty || !redeemed.isEmpty
    }

    /// The prototype's one-line status (`line` in zzz-r2-1219f.js order-detail).
    private var statusLine: CheinCopy? {
        switch status {
        case .pendingPayment:
            if isPaying { return L13Copy.payConfirmingLine }
            // Live: `/api/registration/pay` and `/pay/app` are closed in 1.0 (`ChinaReviewedRouteCapability.forcedOff`,
            // `ReleaseMoneyWriteSwitch.paymentEnabled` false), so there is no 去支付: one line says so. Samples: 待支付 alone.
            if session.data != nil { return L13LiveCopy.payUnavailable }
            return nil
        case .notStarted:
            // A pass that can be used has no start to wait for; no 可取消 where the server rules it out (QA-493).
            if order.free, order.statusTag != nil || order.canRefund == false { return nil }
            if order.free { return CheinCopy(zh: "免费报名 · 开场前可取消", en: "Free · cancel before the start") }
            if session.data == nil { return CheinCopy(zh: "可申请退款至 12月11日 19:30", en: "Refundable until Dec 11, 19:30") }
            guard let line = order.facts?.refundDeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
            return CheinCopy(zh: line, en: line)
        case .inProgress:
            // QA-584: live, only after a scan the server states; a pass started with one tap says nothing here.
            if session.data != nil, !hasScan { return nil }
            return CheinCopy(zh: "已首次扫码", en: "First check-in done")
        case .completed:
            if walletExpired { return L13Copy.expiredWallet }
            if order.statusTag != nil { return nil }
            return CheinCopy(zh: "本次路线已结束", en: "This route has ended")
        case .refunding:
            if order.statusTag != nil { return CheinCopy(zh: "1–3 个工作日", en: "1–3 days") }
            return CheinCopy(zh: "退款审核中 · 1–3 个工作日", en: "Refund under review · 1–3 days")
        case .refunded:
            return CheinCopy(zh: "已原路退回微信", en: "Refunded to WeChat")
        case .cancelled:
            return CheinCopy(zh: "订单已关闭", en: "Order closed")
        case .nonRefundable:
            return CheinCopy(zh: "开场前 24 小时内，不可自助退款", en: "Within 24 h of start — no self refund")
        case .manualRefund:
            return CheinCopy(zh: "客服核对中，结果发到站内消息", en: "Support is reviewing")
        case .unknown:
            return L13Copy.statusUnknownLine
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
        entryTicket != nil && !walletExpired && (status == .notStarted || status == .inProgress || status == .nonRefundable || status == .completed)
    }

    private func openEntry() {
        if let ticket = entryTicket {
            session.ticketID = ticket.id
            session.go(CheinLink.to("ticket-detail"), params: ["id": ticket.id])
        } else if session.data != nil, session.liveTickets == nil {
            // QA-470: this page never reads the wallet. ticket-detail reads it and shows this order's own ticket, so
            // nobody holds up the first card of the deck at the door.
            session.ticketID = order.id
            session.go(CheinLink.to("ticket-detail"), params: ["id": order.id])
        } else {
            // The wallet was read before this order's ticket was in it: it reads again and turns to this ticket.
            session.go(CheinLink.to("ticket-wallet"), params: ["focusId": order.id])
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
                        .toggleStyle(CheinToggleStyle())
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                kv(L13Copy.inviteTeammates, "", labelColor: CheinColor.textPrimary, chevron: true) { session.sheet = .team }
            }
        }
    }

    /// `R.sec(消息)`: one toggle row 接收活动消息 · organiser, then `foot()` — 正在保存… / 已开启，可在设置里退订, or
    /// `consent-failed`'s red 没有保存成功 with 重试. Paid orders that still run (not refunding, refunded or closed).
    @ViewBuilder
    private var consentBlock: some View {
        // #607: live has no merchant-message consent read or write in the contract (the default
        // `setEventMessages` returns nil, which `saveConsent` shows as saved), so the opt-in stays out live.
        if session.data == nil && paid && status != .refunding && status != .refunded && status != .cancelled {
            VStack(alignment: .leading, spacing: 0) {
                L13ODSectionTitle(copy: L13Copy.messagesSection)
                L13ODCard {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        VStack(alignment: .leading, spacing: 2) {
                            L13Text(copy: L13Copy.eventMessages, style: .body, weight: .semibold)
                            if order.org.text(lang).isEmpty == false {
                                L13Text(copy: order.org, style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                        Toggle("", isOn: Binding(
                            get: { session.consent != .idle },
                            set: { _ in session.toggleConsent(orderID: order.id) }
                        ))
                        .labelsHidden()
                        .toggleStyle(CheinToggleStyle())
                        .disabled(session.consent == .saving)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .accessibilityLabel(Text(L13Copy.eventMessages.text(lang)))
                    }
                    .padding(.vertical, 10)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                consentFoot
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var consentFoot: some View {
        switch session.consent {
        case .saving:
            foot(L13Copy.saving)
        case .saved:
            foot(L13Copy.consentOn)
        case .failed:
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                L13Text(copy: L13Copy.consentNotSaved, style: .footnote, color: CheinColor.destructive)
                Button { session.saveConsent(orderID: order.id) } label: {
                    L13Text(copy: L13Copy.retry, style: .footnote, weight: .semibold, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressButtonStyle())
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side / 2)
            .padding(.top, -CheinRadius.s)
        case .idle:
            EmptyView()
        }
    }

    /// `.tb2-foot`: 13 pt ink3, 8 pt under the card, 8 pt further in than the card.
    private func foot(_ copy: CheinCopy) -> some View {
        L13Text(copy: copy, style: .footnote, color: CheinColor.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side / 2)
            .padding(.top, -4)
            .padding(.bottom, CheinRadius.s)
    }

    /// The invoice status (`inv`): the seeded state, then the server's own status, then the order status.
    private var invoiceMode: L13InvoiceStatus? {
        if status == .refunded || status == .cancelled || status == .pendingPayment || order.free { return nil }
        if live == "invoice-ing" { return .issuing }
        if live == "invoice-blocked" { return .blocked }
        if let server = order.invoice { return server }
        // With a live provider and no server status, a paid order keeps its 申请发票 · 去申请 row (applying for an
        // order works) but claims no status (`statusKnown`), and only where invoices are open for this player
        // (`invoicesOpen`; else the row would lead to 发票功能暂未开放). The fallbacks below are the sample path's
        // (previews / CheinHost), which would otherwise show a sample invoice on a real order.
        if let data = session.data { return Self.liveApplyMode(status: status, invoicesOpen: data.invoicesOpen) }
        if status == .refunding { return .paused }
        if status == .completed { return .issued }
        return .can
    }

    /// Live, without a server invoice status: 去申请 for a paid order that is not refunding, only while invoices are
    /// open for this player; nil means no invoice block.
    static func liveApplyMode(status: L13OrderStatus, invoicesOpen: Bool) -> L13InvoiceStatus? {
        guard invoicesOpen, status != .refunding else { return nil }
        return .can
    }

    @ViewBuilder
    private var invoiceBlock: some View {
        if let mode = invoiceMode {
            VStack(alignment: .leading, spacing: 0) {
                L13ODSectionTitle(copy: L13Copy.invoice)
                L13ODCard {
                    let label: CheinCopy = {
                        switch mode {
                        case .can: return L13Copy.notRequested
                        case .issuing: return L13Copy.invoiceIssuing
                        case .issued: return L13Copy.issued
                        case .paused: return L13Copy.verifying
                        case .blocked: return L13Copy.invoiceBlocked
                        }
                    }()
                    // `IV` tones: idle grey, issuing / on hold warning, issued ok.
                    let tone: Color = {
                        switch mode {
                        case .issuing, .paused: return CheinColor.warning
                        case .issued: return CheinColor.success
                        case .can, .blocked: return CheinColor.textTertiary
                        }
                    }()
                    // A live order without a server invoice status shows only the apply row, not 未申请.
                    let statusKnown = session.data == nil || order.invoice != nil || live == "invoice-ing" || live == "invoice-blocked"
                    if statusKnown {
                        kv(L13Copy.invoiceStatus, label.text(lang), first: true, dot: tone)
                    }
                    // Samples point at sample invoices (i1 / i2 / i5). Live, the rows come from the order read
                    // (`invoiceApplicationId`, `invoiceNo`), as the MP order detail: 发票号 when issued, 查看申请 while
                    // issuing or issued, none while on hold.
                    let sampleRows = session.data == nil
                    switch mode {
                    case .issued:
                        if sampleRows {
                            kv(L13Copy.invoiceNo, L13Copy.invoiceSample.text(lang)) {
                                session.copyOutcome(L13Copy.invoiceSample.zh, L13Copy.invoiceCopied)
                            }
                            kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                                session.go("invoice-detail", params: ["id": "i2"])
                            }
                        } else {
                            if let number = order.invoiceNo {
                                kv(L13Copy.invoiceNo, number) {
                                    session.copyOutcome(number, L13Copy.invoiceCopied)
                                }
                            }
                            liveRequestRow
                        }
                    case .can:
                        kv(L13Copy.requestInvoice, L13Copy.goApply.text(lang), valueColor: CheinColor.accent, first: !statusKnown) {
                            session.orderID = order.id
                            session.go("invoice-apply", params: ["order": order.id])
                        }
                    case .issuing:
                        if sampleRows {
                            kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                                session.go("invoice-detail", params: ["id": "i1"])
                            }
                        } else {
                            liveRequestRow
                        }
                    case .paused:
                        if sampleRows {
                            kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                                session.go("invoice-detail", params: ["id": "i5"])
                            }
                        }
                    case .blocked:
                        EmptyView()
                    }
                }
                if mode == .blocked {
                    foot(L13Copy.invoiceBlockedNote)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// Live 查看申请: the order's own invoice request (`invoiceApplicationId`), only when the read named one.
    @ViewBuilder
    private var liveRequestRow: some View {
        if let application = order.invoiceApplicationID {
            kv(L13Copy.invoiceRequest, L13Copy.viewRequest.text(lang), valueColor: CheinColor.accent) {
                session.go("invoice-detail", params: ["id": application])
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
                    let tickets = live == "expired" || walletExpired ? L13Copy.expiredWallet : L13Copy.walletRecord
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

    /// Live: 加入俱乐部 opens the organiser's club page, only when the order names that club by id.
    private var liveClubID: String? {
        guard let club = order.clubID, CheinRoute.canOpen("club-detail") else { return nil }
        return club
    }

    /// Live without the organiser's club there is nothing to do here (the organiser is in the header), so no section.
    @ViewBuilder
    private var nextBlock: some View {
        if status == .completed, session.data == nil || liveClubID != nil || completion != nil {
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
                        if session.data == nil {
                            CheinButton(L13Copy.joinClub.text(lang), kind: .secondary) { session.go("club-apply", params: ["club": order.org.zh]) }
                        } else if let club = liveClubID {
                            CheinButton(L13Copy.joinClub.text(lang), kind: .secondary) { session.go("club-detail", params: ["id": club]) }
                        }
                    }
                }
                .padding(.vertical, CheinSpace.side)
                if session.data == nil {
                    kv(L13Copy.nextSession, L13Copy.takeALook.text(lang), valueColor: CheinColor.accent) { session.go("activity-detail", params: ["id": "a1"]) }
                } else if let completion {
                    // MP `goNextEdition`: the next edition's theme; without one the row only says it will show here.
                    if let topic = completion.nextTopicID, CheinRoute.canOpen("topic-detail") {
                        kv(L13LiveCompletionCopy.next(completion), L13Copy.takeALook.text(lang), valueColor: CheinColor.accent) {
                            session.go("topic-detail", params: ["id": topic])
                        }
                    } else {
                        kv(L13LiveCompletionCopy.noNextEdition, "")
                    }
                }
            }
        }
    }

    /// `R.cta`: one primary per state (owner 12-19 #4: read-only plus 申请退款).
    @ViewBuilder
    private var footer: some View {
        switch status {
        // MP `canRequestOrderRefund`: a play that is running keeps 申请退款 / 取消报名 while the server says refundable.
        case .notStarted,
             .inProgress where order.canRefund == true:
            // `R.cta(entry, glass)`: the glass 申请退款 / 取消报名 hugs its label on the leading side, 入场码 fills.
            bar {
                // AX sizes: 申请退款 / 取消报名 above 入场码, so neither label breaks mid-word.
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: CheinRadius.s))
                    : AnyLayout(HStackLayout(spacing: CheinRadius.s))
                layout {
                    if isCancelling {
                        L13Pill(title: (order.free ? L13Copy.processingShort : L13Copy.refundProcessing).text(lang), role: .secondary, dimmed: true, fills: false) {}
                            .disabled(true)
                            .accessibilityAddTraits(.updatesFrequently)
                    } else if order.canRefund == false, order.free {
                        // QA-493: the server lets no player cancel this sign-up (a route open at any time), support can.
                        L13Pill(title: L13Copy.contact.text(lang), role: .secondary, fills: false) { session.sheet = .customerService }
                    } else if order.free {
                        L13Pill(title: L13ParityCopy.cancelSignup.text(lang), role: .secondary, fills: false) { cancelFree() }
                    } else if order.canRefund != false {
                        L13Pill(title: L13ParityCopy.requestRefund.text(lang), role: .secondary, fills: false) {
                            session.orderID = order.id
                            session.go("refund", params: ["id": order.id])
                        }
                    }
                    entryButton
                }
            }
        case .pendingPayment:
            // MP order-detail `cancelOrder` (wxml:343, `api/registration/cancel`): live only, never while the
            // payment result is being confirmed; one request per tap (处理中 while it runs).
            if canCancelUnpaid {
                bar {
                    if isCancelling {
                        L13Pill(title: L13Copy.processingShort.text(lang), role: .secondary, dimmed: true, fills: false) {}
                            .disabled(true)
                            .accessibilityAddTraits(.updatesFrequently)
                    } else {
                        L13Pill(title: L13Copy.cancelOrder.text(lang), role: .secondary, fills: false) { cancelUnpaid() }
                    }
                }
            }
        case .inProgress, .nonRefundable:
            bar { entryButton }
        case .completed:
            if let record = recordParams {
                bar { CheinButton(L13Copy.viewRecord.text(lang)) { openRecord(record) } }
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
        case .completed: recordParams != nil
        case .pendingPayment: canCancelUnpaid
        default: false
        }
    }

    /// QA-385: 查看记录 opens this order's play (`play-session`, as 票夹 starts it; MP scene-member-order-detail
    /// `startPlay`); `L13Session.recordParams(for:walletExpired:)` decides when there is one.
    private var recordParams: [String: String]? { session.recordParams(for: order, walletExpired: walletExpired) }

    private func openRecord(_ params: [String: String]) {
        session.orderID = order.id
        session.go(CheinLink.to("play-session"), params: params)
    }

    private func bar<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content()
            .padding(CheinSpace.side)
            .cheinBottomFade(overlapping: CheinSpace.side)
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
            steps.append(L13TimelineStep(id: "paid", title: order.free ? L13Copy.stepSignedUp : L13Copy.paidOk, time: time(facts?.paidAt), phase: .done))
        }
        switch status {
        case .pendingPayment:
            steps.append(isPaying
                ? L13TimelineStep(id: "wait", title: L13Copy.payConfirming, time: nil, phase: .current)
                : L13TimelineStep(id: "wait", title: L13Copy.waitingPay, time: nil, phase: .current))
        case .cancelled:
            steps.append(L13TimelineStep(id: "cancelled", title: L13Copy.orderCancelled, time: nil, phase: .done))
        case .refunding:
            steps.append(L13TimelineStep(id: "back", title: L13Copy.refundingNow, time: nil, phase: .current))
        case .refunded:
            steps.append(L13TimelineStep(id: "back", title: L13Copy.refunded, time: nil, phase: .done))
        case .manualRefund:
            steps.append(L13TimelineStep(id: "check", title: L13Copy.supportChecking, time: nil, phase: .current))
        case .inProgress, .completed:
            // QA-584: 首次扫码 only when the server states a scan (first scan, else the staff redemption); a pass
            // started with one tap has neither.
            if let scanned = time(facts?.firstScanAt) ?? time(facts?.redeemedAt) {
                steps.append(L13TimelineStep(id: "scan", title: L13Copy.stepFirstScan, time: scanned, phase: .done))
            }
            // Live: plain 游玩中; the sample step's 已核销 1/3 is no server fact.
            steps.append(L13TimelineStep(id: "done", title: status == .completed ? L13Copy.stepCompleted : L13Copy.stepPlayingLive, time: nil, phase: status == .completed ? .done : .current))
        case .notStarted, .nonRefundable:
            if facts?.playStarted == true {
                // QA-584: started with one tap; `playStartedAt` is the newest run's start, so no time.
                steps.append(L13TimelineStep(id: "play", title: L13Copy.stepPlayingLive, time: nil, phase: .current))
            } else {
                steps.append(L13TimelineStep(id: "show", title: L13Copy.stepMeetUp, time: nil, phase: .todo))
            }
        case .unknown:
            // No step the server has not stated.
            break
        }
        return steps
    }

    /// Samples: `odSteps` (zzz-r2-1219f.js order-detail) — times from the order number (`createdOf`), the meeting
    /// day from the order time, the fixed prototype moments for refunds and completion.
    private var timeline: [L13TimelineStep] {
        let created = L13Fixtures.createdOf(order)
        var steps: [L13TimelineStep] = [
            L13TimelineStep(id: "created", title: L13Copy.created, time: created, phase: .done)
        ]
        if !paid {
            if status == .cancelled {
                steps.append(L13TimelineStep(id: "closed", title: L13Copy.stepClosed, time: L13Fixtures.createdOf(order, plus: 15), phase: .done))
            } else {
                steps.append(L13TimelineStep(id: "wait", title: isPaying ? L13Copy.payConfirming : L13Copy.waitingPay, time: nil, phase: .current))
            }
            return steps
        }
        steps.append(L13TimelineStep(id: "paid", title: order.free ? L13Copy.stepSignedUp : L13Copy.paidOk, time: L13Fixtures.createdOf(order, plus: 1), phase: .done))
        // Each language from its own half of `whenCopy` (ui-3: no Chinese date in English).
        let startsWithDigit = L13PageDate.start(whenCopy.zh).first?.isNumber == true
        if live == "in-progress" || live == "done" || walletExpired {
            let scanned = startsWithDigit ? L13PageDate.stepStart(whenCopy) : CheinCopy(zh: "12月12日 19:31", en: "Dec 12, 19:31")
            steps.append(L13TimelineStep(id: "scan", title: L13Copy.stepFirstScan, time: scanned, phase: .done))
        }
        switch status {
        case .refunding:
            steps.append(L13TimelineStep(id: "ask", title: L13Copy.stepRefundAsked, time: L13Copy.dec11_0920, phase: .done))
            steps.append(L13TimelineStep(id: "review", title: L13Copy.stepUnderReview, time: nil, phase: .current, sub: L13Copy.stepReviewDays))
            steps.append(L13TimelineStep(id: "back", title: L13Copy.stepBackToWeChat, time: nil, phase: .todo))
        case .refunded:
            steps.append(L13TimelineStep(id: "ask", title: L13Copy.stepRefundAsked, time: CheinCopy(zh: "11月19日 10:02", en: "Nov 19, 10:02"), phase: .done))
            steps.append(L13TimelineStep(id: "back", title: L13Copy.stepBackedToWeChat, time: CheinCopy(zh: "11月20日 15:02", en: "Nov 20, 15:02"), phase: .done))
        case .manualRefund:
            steps.append(L13TimelineStep(id: "check", title: L13Copy.supportChecking, time: nil, phase: .current, sub: L13Copy.stepMessageLater))
        case .completed:
            if live == "done" {
                let stamp = startsWithDigit ? L13PageDate.stepEnd(whenCopy) : CheinCopy(zh: "12月12日 21:02", en: "Dec 12, 21:02")
                steps.append(L13TimelineStep(id: "all", title: L13Copy.stepAllChecked, time: stamp, phase: .done))
            } else {
                steps.append(L13TimelineStep(id: "done", title: L13Copy.stepCompleted, time: CheinCopy(zh: "12月17日 23:40", en: "Dec 17, 23:40"), phase: .done))
            }
        case .inProgress:
            steps.append(L13TimelineStep(id: "play", title: L13Copy.stepPlaying, time: nil, phase: .current))
        default:
            let day = L13PageDate.stepDay(whenCopy)
            steps.append(L13TimelineStep(id: "show", title: L13Copy.stepMeetUp, time: day.zh.isEmpty ? nil : day, phase: .todo))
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
        dot: Color? = nil,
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
            dot: dot,
            action: action
        )
    }

    /// Live only: the samples draw no 取消订单 (the approved pictures have none on this state).
    private var canCancelUnpaid: Bool {
        session.data != nil && status == .pendingPayment && !isPaying
    }

    /// 取消订单 of an unpaid order: the confirm dialog of the approved `orders.js` (`cancelDialog`), then one
    /// `cancelOrder`; done re-reads the order, a refusal keeps the server's sentence, no answer is 结果未知.
    private func cancelUnpaid() {
        guard let data = session.data, !isCancelling else { return }
        session.ask(L13Dialog(
            title: L13Copy.cancelOrderTitle,
            message: L13Copy.cancelOrderMessage,
            confirm: L13Copy.cancelOrder,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                guard !cancelling else { return }
                let id = order.id
                cancelling = true
                Task {
                    _ = await session.l13Finish(await data.cancelOrder(id: id), orderID: id, success: L13Copy.cancelledToast, data: data)
                    cancelling = false
                }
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
                // `cancelling` while the request runs: the glass button dims to 处理中.
                let id = order.id
                cancelling = true
                if let data = session.data {
                    Task {
                        _ = await session.l13Finish(await data.refundOrder(id: id), orderID: id, success: L13Copy.signupCancelled, data: data)
                        cancelling = false
                    }
                    return
                }
                Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    cancelling = false
                    session.updateOrder(id) { $0.status = .cancelled }
                    session.toast(L13Copy.signupCancelled, haptic: .success)
                }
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

#Preview("order-detail · paying") {
    L13OrdersRoot(pageID: "order-detail", state: "paying")
}

#Preview("order-detail · free") {
    L13OrdersRoot(pageID: "order-detail", state: "free")
}

#Preview("order-detail · wallet-expired") {
    L13OrdersRoot(pageID: "order-detail", state: "wallet-expired")
}

#Preview("order-detail · cancelling") {
    L13OrdersRoot(pageID: "order-detail", state: "cancelling")
}

#Preview("order-detail · invoice-ing") {
    L13OrdersRoot(pageID: "order-detail", state: "invoice-ing")
}

#Preview("order-detail · invoice-blocked") {
    L13OrdersRoot(pageID: "order-detail", state: "invoice-blocked")
}

#Preview("order-detail · consent-failed") {
    L13OrdersRoot(pageID: "order-detail", state: "consent-failed")
}
