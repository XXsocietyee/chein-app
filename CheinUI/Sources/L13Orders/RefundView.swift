import SwiftUI
import CheinDesign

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
    @State private var showTitle = false
    @State private var refreshing = false
    @State private var settle: CGFloat = 1

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var order: L13Order { session.order() }
    private var calc: (gross: Double, points: Int, cash: Double) { L13Fixtures.refund(order: order, qty: qty) }

    var body: some View {
        Group {
            if live == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    L13LargeTitle(copy: L13Copy.refundTitle)
                    L13Skeleton(rows: 5, thumbs: true)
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
        .modifier(L13Chrome(title: L13Copy.refundTitle, showsHeading: showTitle, trailing: nil))
        .onPreferenceChange(L13ScrollMinY.self) { y in
            let next = y < -56
            if next != showTitle { showTitle = next }
        }
        .onAppear(perform: prime)
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            session.updateOrder(order.id) {
                $0.status = .refunding
                $0.reason = reason >= 0 ? L13Fixtures.reasons[reason] : nil
            }
            live = "success"
            session.pulse(.success)
        }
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
            HStack(alignment: .top, spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(L13ToneColor.ink(order.modeTone).opacity(0.35))
                    .frame(width: 112, height: 70)
                    .overlay {
                        Image(systemName: "map")
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    Text(order.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L13Copy.ticketLine(order.ticket.text(lang), order.qty, order.when.text(lang)).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L13Copy.paidLine(L13Money.exact(order.wechat), order.points).text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .scaleEffect(settle)
        .l13Rise()
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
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
                if order.qty > 1 {
                    L13SectionTitle(copy: L13Copy.howMany)
                    L13Group {
                        HStack {
                            L13Text(copy: L13Copy.refundCount(qty, order.qty))
                            Spacer()
                            HStack(spacing: CheinSpace.side) {
                                step(false)
                                step(true)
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
                            HStack(spacing: CheinSpace.side) {
                                Image(systemName: reason == index ? "largecircle.fill.circle" : "circle")
                                    .font(.chein(.title3))
                                    .foregroundStyle(reason == index ? CheinColor.success : CheinColor.textTertiary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                L13Text(copy: L13Fixtures.reasons[index])
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reason == index ? .isSelected : [])
                    }
                }
                if reason == L13Fixtures.reasons.count - 1 {
                    ZStack(alignment: .topLeading) {
                        if note.isEmpty {
                            Text(L13Copy.notePlaceholder.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(CheinSpace.side)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $note)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(CheinRadius.s)
                            .frame(minHeight: CheinSpace.fieldHeight)
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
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
                    L13KVRow(label: L13Copy.fee.text(lang), value: L13Copy.noFee.text(lang), valueColor: CheinColor.success)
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
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    consequence("calendar", L13Copy.spotReleased)
                    if order.qty > 1 { consequence("exclamationmark.triangle", L13Copy.companionLoses) }
                    consequence("exclamationmark.triangle", L13Copy.cannotUndo)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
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
        .padding(CheinSpace.side)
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
                .background(CheinColor.secondaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text((up ? L13Copy.moreTickets : L13Copy.fewer).text(lang)))
    }

    private func consequence(_ symbol: String, _ copy: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.warning)
            L13Text(copy: copy, style: .subhead, color: CheinColor.textSecondary)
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
                result(symbol: "checkmark", tint: CheinColor.success, title: L13Copy.submitted, detail: L13Copy.refundEstimate(cash: L13Money.exact(calc.cash), points: calc.points))
                L13Timeline(steps: [
                    L13TimelineStep(id: "ask", title: L13Copy.submitRefund, time: L13Copy.justReason(reason >= 0 ? L13Fixtures.reasons[reason].text(lang) : L13Fixtures.reasons[0].text(lang)), phase: .done),
                    L13TimelineStep(id: "review", title: L13Copy.reviewStep, time: L13Copy.withinTwoHours, phase: .current),
                    L13TimelineStep(id: "back", title: L13Copy.backWeChat, time: nil, phase: .todo)
                ])
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                CheinButton(L13Copy.viewRefund.text(lang)) {
                    session.orderID = order.id
                    session.go("order-detail", state: "refunding")
                }
                CheinButton(L13Copy.backTickets.text(lang), kind: .secondary) { session.go("ticket-wallet") }
            }
            .padding(CheinSpace.side)
        }
        .coordinateSpace(name: "l13scroll")
    }

    private var failed: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.refundTitle)
                result(symbol: "xmark", tint: CheinColor.destructive, title: L13Copy.notSubmitted, detail: L13Copy.notSubmittedDetail)
            CheinButton(L13Copy.refreshRetry.text(lang), enabled: !refreshing) {
                guard refreshing == false else { return }
                refreshing = true
                Task {
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    refreshing = false
                    live = "normal"
                    session.pulse(.success)
                }
            }
            CheinButton(L13Copy.contact.text(lang), kind: .secondary) { session.sheet = .customerService }
            }
            .padding(CheinSpace.side)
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
            Image(systemName: symbol)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 84, height: 84)
                .background(tint.opacity(0.18), in: Circle())
            L13Text(copy: title, style: .title2, weight: .bold, alignment: .center)
            L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
    }
}
