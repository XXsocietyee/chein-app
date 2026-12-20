import CheinDesign
import SwiftUI

struct L14InvoiceList: View {
    @ObservedObject var session: L14Session
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInInvoices), detail: session.t(L14Copy.syncInvoices), primaryTitle: session.t(L14Copy.wechatSignIn), primaryAction: { session.go(CheinLink.to("login")) }, framed: true)
            case "unavailable":
                L14StateBox(system: "lock", title: session.t(L14Copy.invoicesClosed), detail: session.t(L14Copy.invoicesClosedDetail), secondaryTitle: session.t(L14Copy.contactSupport), secondaryAction: { session.present(.support) }, framed: true)
            case "loading":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    filter(selected: 0, locked: true)
                    L14Skeleton(list: true)
                }
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.invoicesLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
            case "empty":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L14StateBox(system: "doc.text", title: session.t(L14Copy.noInvoices), detail: session.t(L14Copy.noInvoicesDetail), primaryTitle: session.t(L14Copy.requestInvoice), primaryAction: { session.go(CheinLink.to("invoice-apply")) }, framed: true)
                    CheinButton(session.t(L14Copy.manageTitlesShort), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
                        .padding(.horizontal, CheinSpace.side)
                }
            case "normal", "unknown", "notfound":
                populated(state)
            default:
                populated(state)
            }
        } footer: {
            if state == "normal" || state == "unknown" || state == "notfound" {
                L14Footer(bottomPadding: 0) {
                    HStack(alignment: .top, spacing: 10) {
                        CheinButton(session.t(L14Copy.manageTitlesShort), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
                        CheinButton(session.t(L14Copy.requestInvoice)) { session.go(CheinLink.to("invoice-apply")) }
                    }
                }
            }
        }
    }

    private func populated(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            filter(selected: session.invoiceTab, locked: false)
            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.unconfirmedLast), detail: session.t(L14Copy.dontSubmitAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "list-query", compact: true, action: { session.confirmList() })
                    .padding(.bottom, CheinSpace.side)
            }
            if state == "notfound" {
                L14Banner(title: session.t(L14Copy.requestNotFound), detail: session.t(L14Copy.requestNotFoundDetail), actionTitle: session.t(L14Copy.checkAgain), busy: session.busyKey == "notfound", compact: true, action: { session.recheckMissingInvoice() })
                    .padding(.bottom, CheinSpace.side)
            }
            list
        }
    }

    private func filter(selected: Int, locked: Bool) -> some View {
        let titles = [L14Copy.all, L14Copy.processing, L14Copy.issued, L14Copy.rejected, L14Copy.withdrawn].map { session.t($0) }
        return ViewThatFits(in: .horizontal) {
            L14Choice(titles: titles, selected: selected, locked: locked, compact: true, shortLabels: session.lang == .en) { session.invoiceTab = $0 }
            ScrollView(.horizontal) {
                L14Choice(titles: titles, selected: selected, locked: locked, sharesWidth: false, compact: true, shortLabels: session.lang == .en) { session.invoiceTab = $0 }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var list: some View {
        let rows = session.filteredInvoices()
        if rows.isEmpty {
            L14StateBox(system: "tray", title: session.t(L14Copy.filterEmpty), detail: nil, secondaryTitle: session.t(L14Copy.viewAll), secondaryAction: { session.invoiceTab = 0 }, framed: true)
        } else {
            // `.xm-iv-card { margin: 0 0 24px }`.
            VStack(spacing: CheinSpace.titleToContent) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, invoice in
                    card(invoice)
                        .l14Arrive(index)
                        .transition(.l14Rise)
                }
            }
            .animation(CheinMotion.glass, value: session.invoiceTab)
        }
    }

    private func card(_ invoice: L14Invoice) -> some View {
        let title = session.invoiceTitle(invoice)
        let open = { session.go(CheinLink.to("invoice-detail"), invoiceID: invoice.id) }
        let company = title?.kind == .company
        // `.xm-iv-card`: 12 pt padding, 16 pt radius, #1C1C1E, 1 px white 8 % border, 24 pt below.
        return VStack(alignment: .leading, spacing: 0) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 0) {
                    // `.xm-iv-top`: 40 pt, 发票申请 500 12 #C7C7C7, status chip (24 pt, #0A0A0B, 700 12), rule, 12 below.
                    HStack(spacing: 10) {
                        Text(session.t(L14Copy.invoiceRequest))
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(L14InvoiceCard.key)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(session.t(session.invoiceStatus(invoice.key)))
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(L14InvoiceCard.statusInk(invoice.key))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(minHeight: 24)
                            .background(CheinColor.ground, in: Capsule())
                    }
                    .frame(minHeight: 40)
                    L14Rule(inset: 0)
                        .padding(.bottom, CheinRadius.s)
                    // `.xm-iv-mode`: 17 pt tag (800 12, #2A2A2C, blue 单位 / green 个人) + masked number.
                    HStack(spacing: 5) {
                        Text(company ? session.t(L14Copy.company) : session.t(L14Copy.personal))
                            .font(.chein(.caption, weight: .heavy))
                            .foregroundStyle(company ? CheinColor.accent : CheinColor.success)
                            .fixedSize(horizontal: true, vertical: true)
                            .padding(.horizontal, 6)
                            .frame(minHeight: 17)
                            .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
                        Text(title?.masked ?? session.t(L14Copy.personalTitle))
                            .font(.chein(.caption))
                            .monospacedDigit()
                            .foregroundStyle(L14InvoiceCard.key)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text(title?.name(session.lang) ?? session.t(L14Copy.personalTitle))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                    meta("clock", session.t(L14Copy.appliedOn) + " " + session.t(invoice.created))
                        .padding(.top, 6)
                    meta("doc.text.fill", session.t(invoice.issuer) + " · " + session.ordersLong(invoice.orderCount ?? invoice.orders.count))
                        .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(L14Press())

            // `.xm-iv-bot`: 16 pt down, rule, 12 pt padding-top.
            L14Rule(inset: 0)
                .padding(.top, CheinSpace.side)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    amountButton(invoice, open: open)
                        .frame(idealWidth: typeSize.isAccessibilitySize ? nil : 108, maxWidth: .infinity, alignment: .leading)
                    cardActions(invoice, open: open)
                        .frame(idealWidth: typeSize.isAccessibilitySize ? nil : 218)
                }
                VStack(alignment: .leading, spacing: 4) {
                    amountButton(invoice, open: open)
                    cardActions(invoice, open: open)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, 0)
        .padding(.bottom, 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 1)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func amountButton(_ invoice: L14Invoice, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            (Text(session.t(L14Copy.invoiceAmountColon))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            + Text(L14Money.trim(invoice.total))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }

    private func cardActions(_ invoice: L14Invoice, open: @escaping () -> Void) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            if invoice.status == "SUBMITTED" {
                L14MiniButton(title: session.t(L14Copy.withdrawRequest), compact: true) {
                    session.ask(.withdrawInvoice(invoice.id))
                }
            }
            L14MiniButton(title: session.t(L14Copy.viewDetails), compact: true, action: open)
        }
    }

    private func meta(_ system: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: system)
                .font(.chein(.caption))
                .frame(minHeight: 17)
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(L14InvoiceCard.key)
            Text(text)
                .font(.chein(.caption))
                .foregroundStyle(L14InvoiceCard.key)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct L14InvoiceApply: View {
    @ObservedObject var session: L14Session
    // v36 .state-box p: 28ch, about 9 pt per zero at the default 15 pt size.
    @ScaledMetric(relativeTo: .subheadline) private var emptyDetailWidth: CGFloat = 28 * 9

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInApply), detail: session.t(L14Copy.syncInvoices), primaryTitle: session.t(L14Copy.wechatSignIn), primaryAction: { session.go(CheinLink.to("login")) }, framed: true)
            case "unavailable":
                L14StateBox(system: "lock", title: session.t(L14Copy.invoicesClosed), detail: session.t(L14Copy.invoicesClosedDetail), secondaryTitle: session.t(L14Copy.contactSupport), secondaryAction: { session.present(.support) }, framed: true)
            case "loading":
                L14Skeleton(blocks: [84, 200])
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.applyLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
            case "success":
                VStack(spacing: CheinSpace.side) {
                    L14Result(system: "checkmark", tone: .ok, title: session.t(L14Copy.submitted), message: session.successMessage())
                    VStack(spacing: CheinRadius.s) {
                        CheinButton(session.t(L14Copy.viewRequest)) { session.openAppliedRequest() }
                        CheinButton(session.t(L14Copy.backToInvoices), kind: .secondary) { session.go(CheinLink.to("invoice-list")) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            case "normal", "no-title", "empty", "submitting", "failed", "max", "unknown":
                form(state)
            default:
                form(state)
            }
        } footer: {
            if showsSubmit(state) && state != "empty" {
                submitBar(state)
            }
        }
    }

    private func submitBar(_ state: String) -> some View {
        L14Footer(bottomPadding: state == "empty" ? CheinSpace.sectionTop : 0) {
            L14PrimaryButton(
                title: session.t(L14Copy.submitRequest),
                busy: state == "submitting",
                enabled: session.applyBlock() == nil,
                missing: session.t(session.applyBlock() ?? L14Copy.pickOrders),
                action: { session.beginApplySubmit() }
            )
        }
    }

    private func showsSubmit(_ state: String) -> Bool {
        switch state {
        case "signed-out", "unavailable", "loading", "error", "success": false
        default: true
        }
    }

    @ViewBuilder
    private func form(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L14SectionTitle(text: session.t(L14Copy.invoiceTitles), compact: true)
            if let title = session.activeTitle() {
                L14Group {
                    Button { session.present(.pickTitle) } label: {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                Text(title.name(session.lang))
                                    .font(.chein(.body, weight: .medium))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(session.titleLine(title))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textTertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Spacer(minLength: CheinRadius.xs)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .symbolRenderingMode(.monochrome)
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.vertical, CheinRadius.s)
                        .frame(minHeight: 65)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L14Press())
                    .disabled(session.invoiceWriteLocked)
                }
            } else {
                L14Banner(title: session.t(L14Copy.noTitles), actionTitle: session.t(L14Copy.addTitleShort)) {
                    session.go(CheinLink.to("invoice-title-edit"))
                }
                .disabled(session.invoiceWriteLocked)
                .padding(.top, CheinRadius.xs)
            }

            if state == "empty" {
                L14StateBox(system: "tray", title: session.t(L14Copy.noEligible), detail: session.t(L14Copy.noEligibleDetail), framed: true, detailMaxWidth: emptyDetailWidth)
                    .lineSpacing(3)
                    .padding(.horizontal, -CheinRadius.xs)
                    .padding(.top, -6)
            } else {
                ForEach(session.applyGroups) { group in
                    groupBlock(group)
                        .disabled(session.invoiceWriteLocked)
                }
                L14SectionTitle(text: session.t(L14Copy.invoiceAmount))
                L14Group {
                    L14KV(key: session.t(L14Copy.selectedOrders), value: session.ordersPhrase(session.applyCount), rolls: true)
                    L14KV(key: session.t(L14Copy.total), value: L14Money.full(session.applyTotal), strong: true, rolls: true, rule: true)
                }
                .animation(CheinMotion.pop, value: session.applyCount)
            }

            if state == "max" || state == "failed" || state == "unknown" {
                banner(state)
                    .padding(.top, CheinSpace.side)
            }

            if state == "empty" {
                submitBar(state)
            }
            // Prototype-only simulation; live data reaches these states from the server.
            if !session.isLive {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    L14DevButton(title: session.t(L14Copy.simSubmitFailed)) { session.setState("failed") }
                    L14DevButton(title: session.t(L14Copy.simOverMax)) { session.setState("max") }
                }
                .disabled(session.invoiceWriteLocked)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, state == "empty" ? 0 : CheinSpace.side)
            }
        }
    }

    private func groupBlock(_ group: L14ApplyGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    groupHeading(group)
                    Spacer(minLength: CheinRadius.xs)
                    selectAll(group)
                }
                VStack(alignment: .leading, spacing: 0) {
                    groupHeading(group)
                    selectAll(group)
                }
            }
            .padding(.top, group.rows.count > 1 ? 0 : CheinSpace.side)
            .padding(.horizontal, CheinSpace.sectionTop)
            .padding(.bottom, group.rows.count > 1 ? 0 : 7)

            L14Group {
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                    let on = session.selectedOrders.contains(row.id)
                    // `.ticketing-b-pick + .ticketing-b-pick::before`: hairline from 50pt (past the radio).
                    if index > 0 { L14Rule(inset: CheinSpace.side + CheinRadius.s + 22) }
                    Button {
                        session.toggleOrder(row.id, group: group.id, blocked: group.blocked)
                    } label: {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.chein(.title3))
                                .symbolRenderingMode(.monochrome)
                                .contentTransition(.symbolEffect(.replace))
                                .foregroundStyle(on ? CheinColor.success : CheinColor.textTertiary)
                            Text(session.t(row.name))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(L14Money.trim(row.amount))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: true, vertical: true)
                        }
                        .opacity(group.blocked ? 0.45 : 1)
                        .frame(minHeight: CheinSpace.cta)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L14Press())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private func groupHeading(_ group: L14ApplyGroup) -> some View {
        Text(group.blocked ? session.t(L14Copy.cannotApplyYet) : session.t(L14Copy.issuerGroup) + session.t(group.name ?? L14Copy.issuer))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func selectAll(_ group: L14ApplyGroup) -> some View {
        if !group.blocked, group.rows.count > 1 {
            Button { session.toggleGroup(group) } label: {
                Text(session.t(L14Copy.selectAllIssuer))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L14Press())
        }
    }

    private func banner(_ state: String) -> some View {
        switch state {
        case "max":
            L14Banner(title: session.t(L14Copy.maxMerge), actionTitle: session.t(L14Copy.chooseAgain), tone: .err) { session.setState("normal") }
        case "failed":
            L14Banner(title: session.t(L14Copy.notSubmitted), detail: session.t(L14Copy.orderChanged), actionTitle: session.t(L14Copy.chooseAgain), tone: .err) { session.resetApplySelection() }
        default:
            L14Banner(title: session.t(L14Copy.applyUnconfirmed), detail: session.t(L14Copy.dontSubmitAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "apply-query") { session.confirmApply() }
        }
    }
}

private struct L14InvoiceRow: View {
    let key: String
    let value: String
    var strong = false
    var showsCopy = false
    var rule = false
    var action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if rule { L14Rule() }
        if let action {
            Button(action: action) { label }.buttonStyle(L14Press())
        } else {
            label
        }
    }

    private var label: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            Text(key)
                .font(.chein(.subhead, weight: strong ? .bold : .regular))
                .foregroundStyle(CheinColor.textPrimary.opacity(strong ? 1 : 0.8))
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            HStack(spacing: 5) {
                Text(value)
                    .font(.chein(strong ? .body : .subhead, weight: strong ? .bold : .regular))
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                if showsCopy { Image(systemName: "doc.on.doc").font(.chein(.caption)) }
            }
            .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .frame(maxWidth: .infinity, minHeight: strong ? 23 : 21, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

struct L14InvoiceDetail: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "missing-param":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.missingInfo), detail: session.t(L14Copy.missingInfoDetail), primaryTitle: session.t(L14Copy.back), primaryAction: { session.back() }, framed: true)
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInInvoices), detail: session.t(L14Copy.syncInvoices), primaryTitle: session.t(L14Copy.wechatSignIn), primaryAction: { session.go(CheinLink.to("login")) }, framed: true)
            case "unavailable":
                L14StateBox(system: "lock", title: session.t(L14Copy.invoicesClosed), detail: session.t(L14Copy.invoicesClosedDetail), secondaryTitle: session.t(L14Copy.contactSupport), secondaryAction: { session.present(.support) }, framed: true)
            case "loading":
                L14Skeleton(blocks: [70, 180, 120])
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.detailLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
            case "normal", "issued", "rejected", "paused", "cancelled", "cancel-pending":
                bodyContent(state)
            default:
                bodyContent(state)
            }
        } footer: {
            EmptyView()
        }
    }

    private func bodyContent(_ state: String) -> some View {
        let invoice = session.detailInvoice()
        let key = session.detailKey(for: invoice)
        let title = session.invoiceTitle(invoice)
        let pending = state == "cancel-pending"
        return VStack(alignment: .leading, spacing: 0) {
            notice(key: key, pending: pending, invoice: invoice)

            heading(session.t(L14Copy.invoiceInfo))
            L14Group(radius: CheinRadius.m) {
                L14InvoiceRow(key: session.t(L14Copy.invoiceTitles), value: title?.name(session.lang) ?? session.t(L14Copy.personalTitle)) { session.go(CheinLink.to("invoice-titles")) }
                L14InvoiceRow(key: session.t(L14Copy.titleType), value: title?.kind == .company ? session.t(L14Copy.company) : session.t(L14Copy.personal), rule: true)
                if let masked = title?.masked {
                    L14InvoiceRow(key: session.t(L14Copy.taxID), value: masked, rule: true)
                }
                L14InvoiceRow(key: session.t(L14Copy.issuer), value: session.t(invoice.issuer), rule: true)
                if let number = session.displayedNumber(for: invoice, key: key) {
                    L14InvoiceRow(key: session.t(L14Copy.invoiceNumber), value: number, showsCopy: true, rule: true) {
                        session.copyText(number, outcome: L14Copy.numberCopied)
                    }
                }
                if let issued = session.displayedIssued(for: invoice, key: key) {
                    L14InvoiceRow(key: session.t(L14Copy.issuedAt), value: session.t(issued), rule: true)
                }
            }
            heading(session.t(L14Copy.includedOrders))
            L14Group(radius: CheinRadius.m) {
                ForEach(Array(invoice.orders.enumerated()), id: \.offset) { index, order in
                    L14InvoiceRow(key: session.t(order.name), value: L14Money.trim(order.amount), rule: index > 0) { session.go(CheinLink.to("order-detail"), params: ["id": order.orderID ?? "o1"]) }
                }
                L14InvoiceRow(key: session.t(L14Copy.invoiceAmount), value: L14Money.trim(invoice.total), strong: true, rule: true)
            }
            VStack(spacing: 10) {
                // Live: no invoice file service yet (Core `documentStatus` is unknown), so no PDF / email actions.
                if key == "issued", !session.isLive {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 10) {
                            pdfButton
                            CheinButton(session.t(L14Copy.sendEmail), kind: .secondary) { session.present(.send) }
                        }
                        VStack(spacing: 10) {
                            pdfButton
                            CheinButton(session.t(L14Copy.sendEmail), kind: .secondary) { session.present(.send) }
                        }
                    }
                }
                if key == "ing", invoice.status == "SUBMITTED", !pending {
                    L14DangerButton(title: session.t(L14Copy.withdrawRequest)) {
                        session.ask(.withdrawInvoice(invoice.id))
                    }
                }
                if key == "rejected", !pending {
                    CheinButton(session.t(L14Copy.reapply)) { session.go(CheinLink.to("invoice-apply")) }
                }
                if pending {
                    L14MarkButton(title: session.t(L14Copy.refresh), busy: session.busyKey == "refresh") { session.refreshPending() }
                }
                CheinButton(session.t(L14Copy.contactSupport), kind: .secondary) { session.present(.support) }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 24)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textPrimary.opacity(0.65))
            .frame(minHeight: 18)
            .padding(.horizontal, 32)
            .padding(.top, 22)
            .padding(.bottom, 7)
    }

    private var pdfButton: some View {
        L14MarkButton(title: session.t(L14Copy.downloadPDF), system: "doc.text") { session.savePDF() }
    }

    private func notice(key: String, pending: Bool, invoice: L14Invoice) -> some View {
        let title: String
        let pill: String
        let tone: L14Tone
        let detail: String?
        if pending {
            title = session.t(L14Copy.withdrawUnconfirmed)
            pill = session.t(L14Copy.pending)
            tone = .warn
            detail = session.t(L14Copy.withdrawPendingDetail)
        } else {
            switch key {
            case "issued":
                title = session.t(L14Copy.invoiceIssued)
                pill = session.t(L14Copy.issued)
                tone = .ok
                detail = nil
            case "rejected":
                title = session.t(L14Copy.applicationRejected)
                pill = session.t(L14Copy.rejected)
                tone = .err
                detail = session.t(L14Copy.rejectionPrefix) + session.t(invoice.reason ?? L14Copy.fallbackReason)
            case "paused":
                title = session.t(L14Copy.invoicingPaused)
                pill = session.t(L14Copy.refundCheck)
                tone = .warn
                detail = session.t(L14Copy.pausedDetail)
            case "cancelled":
                title = session.t(L14Copy.applicationWithdrawn)
                pill = session.t(L14Copy.withdrawn)
                tone = .mute
                detail = nil
            default:
                title = session.t(L14Copy.issuingInvoice)
                pill = session.t(L14Copy.issuing)
                tone = .warn
                detail = nil
            }
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                L14Pill(text: pill, tone: tone)
            }
            if let detail {
                Text(detail)
                    .font(.chein(.footnote))
                    .lineSpacing(3)
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .frame(minHeight: 18)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L14InvoiceTitles: View {
    @ObservedObject var session: L14Session

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInTitles), detail: session.t(L14Copy.syncInvoices), primaryTitle: session.t(L14Copy.wechatSignIn), primaryAction: { session.go(CheinLink.to("login")) }, framed: true)
            case "unavailable":
                L14StateBox(system: "lock", title: session.t(L14Copy.invoicesClosed), detail: session.t(L14Copy.invoicesClosedDetail), secondaryTitle: session.t(L14Copy.contactSupport), secondaryAction: { session.present(.support) }, framed: true)
            case "loading":
                L14Skeleton(list: true)
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.titlesLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
            case "normal", "empty", "unknown":
                titlesBody(state)
            default:
                titlesBody(state)
            }
        } footer: {
            EmptyView()
        }
    }

    private func titlesBody(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.saveUnconfirmed), detail: session.t(L14Copy.dontEditTitle), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "titles-query", compact: true) { session.confirmTitles() }
                    .padding(.bottom, CheinSpace.side)
            }
            if state == "empty" || session.titles.isEmpty {
                L14StateBox(system: "doc.text", title: session.t(L14Copy.noTitles), detail: session.t(L14Copy.noTitlesDetail), framed: true)
            } else {
                L14Group {
                    ForEach(Array(session.titles.enumerated()), id: \.element.id) { index, title in
                        VStack(spacing: 0) {
                            if index > 0 { L14Rule() }
                            row(title)
                                .disabled(state == "unknown")
                        }
                        .transition(.l14Row)
                    }
                }
                .animation(CheinMotion.push, value: session.titles.map(\.id))
                L14FootNote(text: session.t(L14Copy.defaultFoot), faint: true)
            }
            CheinButton(session.t(L14Copy.addTitle), enabled: state != "unknown") {
                session.go(CheinLink.to("invoice-title-edit"))
            }
            .accessibilityHint(Text(state == "unknown" ? session.t(L14Copy.dontEditTitle) : ""))
            .opacity(state == "unknown" ? 0.35 : 1)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
    }

    private func row(_ title: L14Title) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Button { session.go(CheinLink.to("invoice-title-edit"), state: "edit", titleID: title.id) } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title.name(session.lang))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(session.titleLine(title))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, CheinRadius.s)
                .frame(maxWidth: .infinity, minHeight: 65, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L14Press())
            L14MiniButton(title: session.t(L14Copy.edit), compact: true) {
                session.go(CheinLink.to("invoice-title-edit"), state: "edit", titleID: title.id)
            }
            L14IconButton(system: "xmark", label: L14Copy.deleteNamed(title.name(session.lang), lang: session.lang), tint: CheinColor.textTertiary) {
                session.ask(.deleteTitle(title.id))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L14InvoiceTitleEdit: View {
    @ObservedObject var session: L14Session
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var name = ""
    @State private var tax = ""
    @State private var company = true
    @State private var isDefault = false
    @State private var loaded = false

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox(system: "person", title: session.t(L14Copy.signInTitles), detail: session.t(L14Copy.syncInvoices), primaryTitle: session.t(L14Copy.wechatSignIn), primaryAction: { session.go(CheinLink.to("login")) }, framed: true)
            case "unavailable":
                L14StateBox(system: "lock", title: session.t(L14Copy.invoicesClosed), detail: session.t(L14Copy.invoicesClosedDetail), secondaryTitle: session.t(L14Copy.contactSupport), secondaryAction: { session.present(.support) }, framed: true)
            case "loading":
                L14Skeleton(blocks: [60, 60, 60])
            case "error":
                L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.titlesLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
            case "normal", "edit", "submitting", "failed", "unknown":
                form(state)
            default:
                form(state)
            }
        } footer: {
            EmptyView()
        }
        .onAppear(perform: load)
        .onChange(of: session.route.state) { _, _ in load() }
    }

    private var missing: CheinCopy? {
        if session.route.state == "unknown" { return L14Copy.dontSaveAgain }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return L14Copy.needName }
        if !taxOK { return L14Copy.needTax }
        return nil
    }

    private var taxOK: Bool {
        if !company { return true }
        if session.route.state == "edit", tax.isEmpty { return true }
        let value = tax.uppercased()
        let charsOK = value.allSatisfy { $0.isNumber || ($0.isASCII && $0.isLetter) }
        return charsOK && (value.count == 15 || value.count == 18 || value.count == 20)
    }

    private var locked: Bool { session.invoiceWriteLocked }

    private func form(_ state: String) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 6))
        return VStack(alignment: .leading, spacing: 0) {
            layout {
                (Text(session.t(L14Copy.titleType)).foregroundStyle(CheinColor.textPrimary.opacity(0.68)) + Text(" *").foregroundStyle(CheinColor.destructive))
                    .font(.chein(.caption, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinRadius.xs)
                L14Choice(titles: [session.t(L14Copy.company), session.t(L14Copy.personal)], selected: company ? 0 : 1, locked: locked, compact: true) { [token = session.route.token] index in
                    withAnimation(CheinMotion.pop) { company = index == 0 }
                    if session.route.token == token { session.newTitleDraft?.company = company }
                }
            }
            .padding(.horizontal, CheinSpace.side)

            L14FieldBlock(
                title: session.t(L14Copy.titleName),
                required: true,
                text: Binding(get: { name }, set: { [token = session.route.token] value in
                    name = String(value.prefix(100))
                    if session.route.token == token {
                        session.newTitleDraft?.name = name
                    }
                }),
                placeholder: session.t(L14Copy.namePlaceholder),
                hint: company ? session.t(L14Copy.companyHint) : session.t(L14Copy.personalHint),
                counter: "\(name.count)/100",
                locked: locked,
                invoiceField: true
            )

            if company {
                L14FieldBlock(
                    title: session.t(L14Copy.taxID),
                    required: true,
                    text: Binding(get: { tax }, set: { setTax($0) }),
                    placeholder: session.editingTitle ? session.t(L14Copy.taxPlaceholderEdit) : session.t(L14Copy.taxPlaceholderNew),
                    hint: tax.isEmpty || taxOK ? session.t(L14Copy.taxHint) : session.t(L14Copy.taxBad),
                    counter: "\(tax.count)/20",
                    bad: !tax.isEmpty && !taxOK,
                    locked: locked,
                    capital: true,
                    invoiceField: true
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            L14Group(radius: CheinRadius.m) {
                Toggle(isOn: Binding(get: { isDefault }, set: { [token = session.route.token] value in
                    isDefault = value
                    if session.route.token == token { session.newTitleDraft?.isDefault = value }
                })) {
                    Text(session.t(L14Copy.setDefault))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(CheinColor.success)
                .disabled(locked)
                .cheinHaptic(.selection, trigger: isDefault)
                .frame(minHeight: 57)
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinSpace.side)

            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.saveResultUnconfirmed), detail: session.t(L14Copy.dontSaveAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "edit-query", compact: true) { session.confirmEdit() }
                    .padding(.vertical, 12)
            } else if state == "failed" {
                L14Banner(title: session.t(L14Copy.titleNotSaved), detail: session.t(L14Copy.networkRetry), actionTitle: session.t(L14Copy.retry), tone: .err, compact: true) {
                    session.beginTitleSave(name: name, tax: tax, company: company, isDefault: isDefault, missing: missing)
                }
                .padding(.vertical, 12)
            } else {
                Color.clear.frame(height: 12)
            }

            L14Footer {
                L14PrimaryButton(
                    title: session.t(L14Copy.save),
                    busy: state == "submitting",
                    compact: true,
                    enabled: missing == nil,
                    missing: session.t(missing ?? L14Copy.needName),
                    action: {
                        session.beginTitleSave(name: name, tax: tax, company: company, isDefault: isDefault, missing: missing)
                    }
                )
            }
            if !session.isLive {
                L14DevButton(title: session.t(L14Copy.simSaveFailed)) { session.setState("failed") }
                    .disabled(session.invoiceWriteLocked)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
        }
    }

    private func setTax(_ raw: String) {
        let filtered = raw.uppercased().filter { $0.isNumber || ($0.isASCII && $0.isLetter) }
        tax = String(filtered.prefix(20))
    }

    private func load() {
        guard !loaded else { return }
        // Live: wait for the titles before filling the form.
        guard Set(["normal", "edit", "unknown", "failed"]).contains(session.route.state) else { return }
        loaded = true
        if session.editingTitle, let title = session.titles.first(where: { $0.id == (session.route.titleID ?? "h1") }) ?? (session.isLive ? nil : session.titles.first) {
            company = title.kind == .company
            name = title.name(session.lang)
            tax = ""
            isDefault = title.isDefault
        } else {
            company = session.newTitleDraft?.company ?? true
            name = session.newTitleDraft?.name ?? ""
            tax = ""
            isDefault = session.newTitleDraft?.isDefault ?? session.titles.isEmpty
        }
    }
}

/// `.xm-iv-*` colours: #C7C7C7 secondary; status ink 开具中 blue, 退款核验中 amber, 已开具 / 已驳回 / 已撤回 #C7C7C7.
enum L14InvoiceCard {
    static let key = CheinColor.textPrimary.opacity(0.78)

    static func statusInk(_ key: String) -> Color {
        switch key {
        case "issued", "rejected", "cancelled": Self.key
        case "paused": CheinColor.warning
        default: CheinColor.accent
        }
    }
}
