import SwiftUI
import CheinDesign
import CheinAssets

struct L13RefundView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var reason = -1
    @State private var qty = 1
    @State private var note = ""
    @State private var missing: String?
    @State private var primed = false
    @State private var hasScrolled = false
    @State private var showTitle = false
    @State private var refreshing = false
    @State private var settle: CGFloat = 1

    /// The pushed item (`ctx.params.id`); nil falls back to the session's current one.
    let ref: String?

    init(state: String, ref: String? = nil) {
        self.state = state
        self.ref = ref
        _live = State(initialValue: state)
    }

    private var order: L13Order { session.order(id: ref) }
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
                        if session.data != nil {
                            Task { await reloadLive() }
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
            } else {
                form
            }
        }
        .padding(.top, -12)
        .background { CheinAmbientGround() }
        .modifier(L13Chrome(title: L13Copy.refundTitle, showsHeading: showTitle, clear: !hasScrolled, trailing: nil))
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

    /// Live: make sure this order is read (deep link), and show 不可退款 when the server says it can't be refunded.
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        let id = ref ?? session.orderID
        if !session.orders.contains(where: { $0.id == id }) {
            live = "loading"
            let next = await session.l13LoadOrder(data, id: id)
            // A read that fails is 退款信息加载失败 (`error`), not the submit failure (`failed`).
            live = next == "normal" || next == "signed-out" ? next : "error"
            primed = false
            prime()
        }
        if live == "normal", order.canRefund == false { live = "closed" }
    }

    private func prime() {
        guard !primed else { return }
        primed = true
        qty = order.qty
    }

    private var summary: some View {
        L13Hold(onTap: {
            session.orderID = order.id
            session.go("order-detail", zoom: true)
        }, onHold: {
            session.openHold([
                L13HoldAction(title: L13Copy.share, symbol: "square.and.arrow.up") { session.openShare() },
                L13HoldAction(title: L13Copy.favorite, symbol: "star") { session.toast(L13Copy.savedLong, haptic: .success) },
                L13HoldAction(title: L13Copy.copyLink, symbol: "link") { session.copyOutcome(order.number, L13Copy.linkCopied) },
                L13HoldAction(title: L13Copy.preview, symbol: "eye") {
                    session.orderID = order.id
                    session.go("order-detail", zoom: true)
                },
                L13HoldAction(title: L13Copy.notInterested, symbol: "xmark") { session.toast(L13Copy.lessLikeThis, haptic: .selection) }
            ])
        }) {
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
                    Text(L13Copy.ticketLine(order.ticket.text(lang), order.qty, order.when.text(lang)).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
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

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.refundTitle)
                summary
                    .padding(.top, CheinSpace.side)
                // Live refunds cover the whole order (cancel-refund has no seat count), so no seat stepper.
                if order.qty > 1 && session.data == nil {
                    L13SectionTitle(copy: L13Copy.howMany)
                    L13Group {
                        HStack {
                            L13Text(copy: L13Copy.refundCount(qty, order.qty))
                            Spacer()
                            HStack(spacing: 0) {
                                step(false)
                                step(true)
                            }
                            .background {
                                CheinRadius.continuous(8)
                                    .fill(CheinColor.secondaryFill)
                                    .frame(height: 32)
                                    .overlay {
                                        Rectangle()
                                            .fill(CheinColor.textTertiary)
                                            .frame(width: 0.5, height: 32)
                                    }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    L13Footnote(copy: L13Copy.partialNote)
                }
                L13SectionTitle(copy: L13Copy.reasonHeading)
                L13Group {
                    ForEach(L13Fixtures.reasons.indices, id: \.self) { index in
                        Button {
                            reason = index
                            missing = nil
                            session.pulse(.selection)
                        } label: {
                            // `.ticketing-b-radio`: 22 pt ring / filled check, 15 pt label, 48 pt row, hairline from 50 pt.
                            HStack(spacing: CheinRadius.s) {
                                Image(systemName: reason == index ? "checkmark.circle.fill" : "circle")
                                    .font(.chein(.title3))
                                    .foregroundStyle(reason == index ? CheinColor.success : CheinColor.textTertiary)
                                    .frame(width: 22, height: 22)
                                    .contentTransition(.symbolEffect(.replace))
                                L13Text(copy: L13Fixtures.reasons[index], style: .subhead)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.s)
                            .frame(minHeight: CheinHit.minimum + 4)
                            .contentShape(Rectangle())
                            .overlay(alignment: .top) {
                                if index > 0 {
                                    Rectangle()
                                        .fill(CheinColor.textTertiary.opacity(0.4))
                                        .frame(height: 0.5)
                                        .padding(.leading, CheinSpace.side + 22 + CheinRadius.s)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(L13RowPressStyle())
                        .accessibilityAddTraits(reason == index ? .isSelected : [])
                    }
                }
                if reason == L13Fixtures.reasons.count - 1 {
                    ZStack(alignment: .topLeading) {
                        if note.isEmpty {
                            Text(L13Copy.notePlaceholder.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(CheinSpace.side)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $note)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(CheinRadius.s)
                            .frame(minHeight: CheinSpace.fieldHeight)
                    }
                    .frame(minHeight: 90)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s - 2)
                    .accessibilityLabel(Text(L13Copy.noteLabel.text(lang)))
                    .onChange(of: note) { _, new in
                        if new.count > 200 { note = String(new.prefix(200)) }
                    }
                    L13Text(copy: L13Copy.noteCount(note.count), style: .caption, color: CheinColor.textTertiary, alignment: .trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, CheinSpace.side)
                }
                L13SectionTitle(copy: L13Copy.refundAmount)
                L13Group {
                    L13KVRow(label: L13Copy.ticketRefund.text(lang), value: L13Money.exact(calc.gross))
                    // Live: the service decides the fee; the no-fee line is the sample rule.
                    if session.data == nil {
                        L13KVRow(label: L13Copy.fee.text(lang), value: L13Copy.noFee.text(lang), valueColor: CheinColor.success)
                    }
                    if order.points > 0 {
                        L13KVRow(label: L13Copy.pointsBack.text(lang), value: L13Copy.pointsValue(calc.points).text(lang))
                    }
                    L13KVRow(label: L13Copy.cashBack.text(lang), value: L13Money.exact(calc.cash), emphasize: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    L13Text(copy: L13Copy.cashNote, style: .footnote, color: CheinColor.textTertiary)
                    Button { session.sheet = .refundRules } label: {
                        L13Text(copy: L13Copy.refundRules, style: .footnote, weight: .semibold, color: CheinColor.accent)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.horizontal, CheinSpace.side)
                L13SectionTitle(copy: L13Copy.afterCancel)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    consequence("calendar", L13Copy.spotReleased)
                    if order.qty > 1 { consequence("exclamationmark.triangle", L13Copy.companionLoses) }
                    consequence("exclamationmark.triangle", L13Copy.cannotUndo)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .coordinateSpace(name: "l13scroll")
        .safeAreaInset(edge: .bottom) { submitBar }
    }

    private var submitBar: some View {
        VStack(spacing: CheinSpace.side) {
            if live == "submitting" {
                ProgressView()
                    .tint(CheinColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                    .accessibilityLabel(Text(L13Copy.submitRefund.text(lang)))
            } else {
                L13Pill(title: L13Copy.submitRefund.text(lang), role: .destructive, dimmed: reason < 0) {
                    submit()
                }
            }
            if let missing {
                Text(missing)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func step(_ up: Bool) -> some View {
        Button {
            let next = qty + (up ? 1 : -1)
            if next < 1 {
                session.toast(L13Copy.atLeastOne, haptic: .warning)
            } else if next > order.qty {
                session.toast(L13Copy.atMost(order.qty), haptic: .warning)
            } else {
                qty = next
                session.pulse(.selection)
            }
        } label: {
            Image(systemName: up ? "plus" : "minus")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text((up ? L13Copy.moreTickets : L13Copy.fewer).text(lang)))
    }

    private func consequence(_ symbol: String, _ copy: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.warning)
            L13Text(copy: copy, style: .footnote, color: CheinColor.textSecondary)
        }
    }

    private func submit() {
        guard reason >= 0 else {
            missing = L13Copy.chooseReason.text(lang)
            session.toast(L13Copy.chooseReason, haptic: .warning)
            return
        }
        missing = nil
        let quote = calc
        session.ask(L13Dialog(
            title: L13Copy.cancelSignupTitle,
            message: L13Copy.confirmCancel(cash: L13Money.exact(quote.cash), points: quote.points),
            confirm: L13Copy.confirmRefund,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: { live = "submitting" }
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
                    session.ask(L13Dialog(
                        title: L13Copy.manualTitle,
                        message: L13Copy.manualDetail,
                        confirm: L13Copy.submitRequest,
                        cancel: L13Copy.cancel,
                        destructive: false,
                        onConfirm: {
                            // Live: no manual after-sale write is wired here; the request goes through Support.
                            if session.data != nil { session.sheet = .customerService } else { session.toast(L13Copy.manualSent, haptic: .success) }
                        }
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
        .safeAreaInset(edge: .bottom) {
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
            .background(CheinColor.ground)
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
