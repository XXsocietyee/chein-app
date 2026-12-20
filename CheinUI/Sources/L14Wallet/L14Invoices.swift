import CheinDesign
import SwiftUI

/// proto r2 invoice-list: segmented filter, one inset list of rows (title tile · 抬头 · 单位 · date · amount + status
/// dot), the docked 申请开票 primary. 抬头 is the glass nav capsule; 撤回申请 is in the row's context menu and in 详情.
struct L14InvoiceList: View {
    @ObservedObject var session: L14Session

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
                VStack(alignment: .leading, spacing: 0) {
                    filter(selected: 0, locked: true)
                    L14StateBox(system: "exclamationmark.triangle", title: session.t(L14Copy.invoicesLoadFailed), detail: session.t(L14Copy.invoicesLoadDetail), primaryTitle: session.t(L14Copy.retry), primaryAction: { session.retryPage() }, framed: true, busy: session.busyKey == "retry")
                }
            case "empty":
                L14StateBox(system: "doc.text", title: session.t(L14Copy.noInvoices), detail: session.t(L14Copy.noInvoicesDetail), framed: true)
            case "filter-empty":
                VStack(alignment: .leading, spacing: 0) {
                    filter(selected: 1, locked: true)
                    L14StateBox(system: "tray", title: session.t(L14Copy.filterEmpty), detail: nil, framed: true)
                }
            case "normal", "unknown", "notfound":
                populated(state)
            default:
                populated(state)
            }
        } footer: {
            if ["normal", "unknown", "notfound", "empty", "filter-empty"].contains(state) {
                L14Footer(bottomPadding: 0) {
                    CheinButton(session.t(L14Copy.requestInvoice)) { session.go(CheinLink.to("invoice-apply")) }
                }
            }
        }
    }

    private func populated(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            filter(selected: session.invoiceTab, locked: false)
            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.unconfirmedLast), detail: session.t(L14Copy.dontSubmitAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "list-query", compact: true, action: { session.confirmList() })
                    .padding(.top, CheinRadius.s)
            }
            if state == "notfound" {
                L14Banner(title: session.t(L14Copy.requestNotFound), detail: session.t(L14Copy.requestNotFoundDetail), actionTitle: session.t(L14Copy.checkAgain), busy: session.busyKey == "notfound", compact: true, action: { session.recheckMissingInvoice() })
                    .padding(.top, CheinRadius.s)
            }
            list
                .padding(.top, 4)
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
        .padding(.top, CheinSpace.side)
    }

    @ViewBuilder
    private var list: some View {
        let rows = session.filteredInvoices()
        if rows.isEmpty {
            L14StateBox(system: "tray", title: session.t(L14Copy.filterEmpty), detail: nil, secondaryTitle: session.t(L14Copy.viewAll), secondaryAction: { session.invoiceTab = 0 }, framed: true)
        } else {
            L14Group {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, invoice in
                    row(invoice, divider: index > 0)
                        .transition(.l14Rise)
                }
            }
            .animation(CheinMotion.glass, value: session.invoiceTab)
        }
    }

    private func row(_ invoice: L14Invoice, divider: Bool) -> some View {
        let title = session.invoiceTitle(invoice)
        let company = title?.kind == .company
        let kind = session.t(company ? L14Copy.company : L14Copy.personal)
        return L14Row(
            lead: .title(company: company),
            title: title?.name(session.lang) ?? session.t(L14Copy.personalTitle),
            sub: [kind, session.t(invoice.created)].filter { !$0.isEmpty }.joined(separator: " · "),
            divider: divider,
            action: { session.go(CheinLink.to("invoice-detail"), invoiceID: invoice.id) },
            value: {
                L14ValueColumn(amount: L14Money.trim(invoice.total), word: session.t(session.invoiceStatus(invoice.key)), tone: session.invoiceTone(invoice.key))
            }
        )
        .contextMenu {
            Button {
                session.go(CheinLink.to("invoice-detail"), invoiceID: invoice.id)
            } label: {
                Label(session.t(L14Copy.viewDetails), systemImage: "doc.text")
            }
            if invoice.status == "SUBMITTED" {
                Button(role: .destructive) {
                    session.ask(.withdrawInvoice(invoice.id))
                } label: {
                    Label(session.t(L14Copy.withdrawRequest), systemImage: "arrow.uturn.backward")
                }
            }
        }
    }
}

/// proto r2 invoice-apply: inline title; 抬头 row; one section per issuer (22 pt name + 全选) with check rows;
/// 暂不可申请 dimmed with its foot; 开票金额 summary; docked 提交申请. Write outcomes show a banner on top.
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
                L14Skeleton(list: true)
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
            if showsSubmit(state) {
                submitBar(state)
            }
        }
    }

    private func submitBar(_ state: String) -> some View {
        L14Footer(bottomPadding: 0) {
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
            if state == "max" || state == "failed" || state == "unknown" {
                banner(state)
                    .padding(.top, CheinRadius.xs)
            }

            L14Heading(session.t(L14Copy.titlesShort), top: CheinRadius.xs)
            if let title = session.activeTitle() {
                L14Group {
                    L14Row(
                        lead: .title(company: title.kind == .company),
                        title: title.name(session.lang),
                        sub: session.titleLine(title),
                        action: { session.present(.pickTitle) }
                    )
                    .disabled(session.invoiceWriteLocked)
                }
            } else {
                L14Group {
                    L14Row(
                        lead: L14Lead(symbol: "plus", tint: CheinColor.textPrimary),
                        title: session.t(L14Copy.addTitle),
                        action: { session.go(CheinLink.to("invoice-title-edit")) }
                    )
                    .disabled(session.invoiceWriteLocked)
                }
                L14ListFoot(text: session.t(L14Copy.addTitleFirst), error: true)
            }

            if state == "empty" {
                L14Heading(session.t(L14Copy.ordersSection))
                L14StateBox(system: "tray", title: session.t(L14Copy.noEligible), detail: session.t(L14Copy.noEligibleDetail), framed: true, detailMaxWidth: emptyDetailWidth)
                    .lineSpacing(3)
                    .padding(.top, -CheinSpace.sectionTop)
            } else {
                ForEach(session.applyGroups) { group in
                    groupBlock(group)
                        .disabled(session.invoiceWriteLocked)
                }
                L14Heading(session.t(L14Copy.invoiceAmount))
                L14Group {
                    L14KV(key: session.t(L14Copy.selectedOrders), value: session.ordersPhrase(session.applyCount), rolls: true)
                    L14KV(key: session.t(L14Copy.total), value: L14Money.full(session.applyTotal), strong: true, rolls: true, rule: true)
                }
                .animation(CheinMotion.pop, value: session.applyCount)
                L14ListFoot(text: session.t(L14Copy.combineFoot))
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
                .padding(.top, CheinSpace.side)
            }
        }
    }

    private func groupBlock(_ group: L14ApplyGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L14Heading(text: group.blocked ? session.t(L14Copy.cannotApplyYet) : session.t(group.name ?? L14Copy.issuer)) {
                selectAll(group)
            }
            L14Group {
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                    let on = session.selectedOrders.contains(row.id)
                    // `.r2-row + .r2-row::before`: hairline from 16 pt.
                    if index > 0 { L14Rule() }
                    Button {
                        session.toggleOrder(row.id, group: group.id, blocked: group.blocked)
                    } label: {
                        HStack(alignment: .center, spacing: 14) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.chein(.title2))
                                .symbolRenderingMode(.monochrome)
                                .contentTransition(.symbolEffect(.replace))
                                .foregroundStyle(on ? CheinColor.success : CheinColor.textTertiary)
                            Text(session.t(row.name))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(L14Money.trim(row.amount))
                                .font(.chein(.body, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: true, vertical: true)
                        }
                        .opacity(group.blocked ? 0.45 : 1)
                        .padding(.vertical, CheinRadius.s)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CheinPaperA1RowPress())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if group.blocked {
                L14ListFoot(text: session.t(L14Copy.issuerLater))
            }
        }
    }

    /// proto `all`: shown for an open issuer while nothing is picked, or for the issuer already picked.
    @ViewBuilder
    private func selectAll(_ group: L14ApplyGroup) -> some View {
        if !group.blocked, session.selectedOrders.isEmpty || session.issuerID == group.id {
            L14HeadingLink(title: session.t(L14Copy.selectAll)) { session.toggleGroup(group) }
        }
    }

    private func banner(_ state: String) -> some View {
        switch state {
        case "max":
            L14Banner(title: session.t(L14Copy.maxMerge), actionTitle: session.t(L14Copy.chooseAgain), tone: .err, compact: true) { session.setState("normal") }
        case "failed":
            L14Banner(title: session.t(L14Copy.notSubmitted), detail: session.t(L14Copy.orderChanged), actionTitle: session.t(L14Copy.chooseAgain), tone: .err, compact: true) { session.resetApplySelection() }
        default:
            L14Banner(title: session.t(L14Copy.applyUnconfirmed), detail: session.t(L14Copy.dontSubmitAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "apply-query", compact: true) { session.confirmApply() }
        }
    }
}

/// `R.kv` row (`.r2-kvr`): 52 pt, 17 pt key in ink, 17 pt value in ink2 trailing, optional copy glyph or chevron.
private struct L14InvoiceRow: View {
    let key: String
    let value: String
    var strong = false
    var showsCopy = false
    var chevron = false
    var rule = false
    var action: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if rule { L14Rule() }
        if let action {
            Button(action: action) { label }.buttonStyle(CheinPaperA1RowPress())
        } else {
            label
        }
    }

    private var label: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        return layout {
            Text(key)
                .font(.chein(.body, weight: strong ? .semibold : .regular))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            HStack(spacing: 6) {
                Text(value)
                    .font(.chein(.body, weight: strong ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                if showsCopy {
                    Image(systemName: "doc.on.doc")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// proto r2 invoice-detail: inline title; big amount; status dot + line; 进度 timeline; 发票 key–values;
/// 订单 with a count; 撤回申请 (destructive row) and 联系客服 rows; 重新申请 docked when rejected.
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
            if ["normal", "rejected"].contains(state), session.detailKey(for: session.detailInvoice()) == "rejected" {
                L14Footer(bottomPadding: 0) {
                    CheinButton(session.t(L14Copy.reapply)) { session.go(CheinLink.to("invoice-apply")) }
                }
            }
        }
    }

    private func bodyContent(_ state: String) -> some View {
        let invoice = session.detailInvoice()
        let key = session.detailKey(for: invoice)
        let title = session.invoiceTitle(invoice)
        let pending = state == "cancel-pending"
        let tone: L14Tone = pending ? .warn : session.invoiceTone(key)
        let word = session.t(pending ? L14Copy.withdrawPending : session.invoiceStatus(key))
        return VStack(alignment: .leading, spacing: 0) {
            if pending {
                L14Banner(title: session.t(L14Copy.withdrawUnconfirmed), detail: session.t(L14Copy.withdrawPendingDetail), actionTitle: session.t(L14Copy.refresh), busy: session.busyKey == "refresh", compact: true) { session.refreshPending() }
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinRadius.s)
            }

            L14Big(value: L14Money.trim(invoice.total), label: session.t(L14Copy.invoiceAmount))

            // `.tb2-ost`: the status word (dot, 15 pt semibold ink) beside one 15 pt line.
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(dotColor(tone))
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(word)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: true, vertical: true)
                }
                Text(session.t(line(key: key, pending: pending)))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)

            L14Heading(session.t(L14Copy.progress))
            L14Timeline(steps: steps(invoice: invoice, key: key, pending: pending))

            L14Heading(session.t(L14Copy.invoiceSection))
            L14Group {
                if key == "rejected", !pending {
                    L14InvoiceRow(key: session.t(L14Copy.rejectReason), value: session.t(invoice.reason ?? L14Copy.fallbackReason))
                }
                L14InvoiceRow(key: session.t(L14Copy.titlesShort), value: title?.name(session.lang) ?? session.t(L14Copy.personalTitle), rule: key == "rejected" && !pending)
                L14InvoiceRow(key: session.t(L14Copy.typeShort), value: title?.kind == .company ? session.t(L14Copy.company) : session.t(L14Copy.personal), rule: true)
                if let masked = title?.masked {
                    L14InvoiceRow(key: session.t(L14Copy.taxID), value: masked, rule: true)
                }
                if !session.t(invoice.issuer).isEmpty {
                    L14InvoiceRow(key: session.t(L14Copy.issuer), value: session.t(invoice.issuer), rule: true)
                }
                if let number = session.displayedNumber(for: invoice, key: key) {
                    L14InvoiceRow(key: session.t(L14Copy.invoiceNumber), value: number, showsCopy: true, rule: true) {
                        session.copyText(number, outcome: L14Copy.numberCopied)
                    }
                }
                if let issued = session.displayedIssued(for: invoice, key: key) {
                    L14InvoiceRow(key: session.t(L14Copy.issuedAt), value: session.t(issued), rule: true)
                }
            }

            L14Heading(text: session.t(L14Copy.ordersSection)) {
                Text(verbatim: "\(invoice.orderCount ?? invoice.orders.count)")
                    .font(.chein(.subhead, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.accent)
            }
            L14Group {
                ForEach(Array(invoice.orders.enumerated()), id: \.offset) { index, order in
                    L14InvoiceRow(key: session.t(order.name), value: L14Money.trim(order.amount), chevron: true, rule: index > 0) {
                        session.go(CheinLink.to("order-detail"), params: ["id": order.orderID ?? "o1"])
                    }
                }
            }

            if key == "ing", invoice.status == "SUBMITTED", !pending {
                L14Group {
                    L14Row(title: session.t(L14Copy.withdrawRequest), titleColor: CheinColor.destructive, chevron: false,
                           action: { session.ask(.withdrawInvoice(invoice.id)) })
                }
                .padding(.top, CheinSpace.side)
            }
            L14Group {
                L14Row(lead: L14Lead(symbol: "bubble.left.fill", tint: CheinColor.textPrimary), title: session.t(L14Copy.contactSupport),
                       action: { session.present(.support) })
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private func dotColor(_ tone: L14Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.accent
        case .mute: CheinColor.textTertiary
        }
    }

    private func line(key: String, pending: Bool) -> CheinCopy {
        if pending { return L14Copy.linePending }
        switch key {
        case "paused": return L14Copy.linePaused
        case "issued": return L14Copy.lineIssued
        case "rejected": return L14Copy.lineRejected
        case "cancelled": return L14Copy.lineCancelled
        default: return L14Copy.lineIssuing
        }
    }

    /// proto `steps`: 提交申请 done, then the branch for the invoice's state.
    private func steps(invoice: L14Invoice, key: String, pending: Bool) -> [L14Step] {
        var steps = [L14Step(state: .done, title: session.t(L14Copy.stepRequested), meta: session.t(invoice.created))]
        if key == "cancelled" || pending {
            steps.append(L14Step(state: pending ? .run : .done, title: session.t(L14Copy.withdrawRequest)))
        } else if key == "rejected" {
            steps.append(L14Step(state: .fail, title: session.t(L14Copy.rejected)))
        } else if key == "paused" {
            steps.append(L14Step(state: .warn, title: session.t(L14Copy.refundCheck)))
            steps.append(L14Step(state: .todo, title: session.t(L14Copy.stepIssued)))
        } else if key == "issued" {
            steps.append(L14Step(state: .done, title: session.t(L14Copy.stepIssued), meta: session.displayedIssued(for: invoice, key: key).map { session.t($0) }))
        } else {
            steps.append(L14Step(state: .run, title: session.t(L14Copy.issuing)))
            steps.append(L14Step(state: .todo, title: session.t(L14Copy.stepIssued)))
        }
        return steps
    }
}

/// proto r2 invoice-titles: one inset list (tile · name · 单位 · 税号 · 默认 tag), foot 轻点编辑或删除, docked
/// ＋ 新增抬头. Rows open the editor (which carries 删除); a long press offers 编辑 / 删除.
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
            if ["normal", "empty", "unknown"].contains(state) {
                L14Footer(bottomPadding: 0) {
                    CheinCapsuleButton(session.t(L14Copy.addTitleShort), systemImage: "plus") {
                        session.go(CheinLink.to("invoice-title-edit"))
                    }
                    .disabled(state == "unknown")
                    .accessibilityHint(Text(state == "unknown" ? session.t(L14Copy.dontEditTitle) : ""))
                }
            }
        }
    }

    private func titlesBody(_ state: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.saveUnconfirmed), detail: session.t(L14Copy.dontEditTitle), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "titles-query", compact: true) { session.confirmTitles() }
                    .padding(.bottom, CheinRadius.s)
            }
            if state == "empty" || session.titles.isEmpty {
                L14StateBox(system: "doc.text", title: session.t(L14Copy.noTitles), detail: session.t(L14Copy.titlesEmptyDetail), framed: true)
            } else {
                L14Group {
                    ForEach(Array(session.titles.enumerated()), id: \.element.id) { index, title in
                        row(title, divider: index > 0, locked: state == "unknown")
                            .transition(.l14Row)
                    }
                }
                .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
                .animation(CheinMotion.push, value: session.titles.map(\.id))
                L14ListFoot(text: session.t(L14Copy.tapToEdit))
            }
        }
    }

    private func row(_ title: L14Title, divider: Bool, locked: Bool) -> some View {
        let edit = { session.go(CheinLink.to("invoice-title-edit"), state: "edit", titleID: title.id) }
        let kind = session.t(title.kind == .company ? L14Copy.company : L14Copy.personal)
        return L14Row(
            lead: .title(company: title.kind == .company),
            title: title.name(session.lang),
            sub: ([kind] + [title.masked].compactMap { $0 }).joined(separator: " · "),
            divider: divider,
            action: locked ? nil : edit,
            value: {
                if title.isDefault {
                    Text(session.t(L14Copy.defaultMark))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .fixedSize(horizontal: true, vertical: true)
                }
            }
        )
        .contextMenu {
            if !locked {
                Button(action: edit) {
                    Label(session.t(L14Copy.edit), systemImage: "pencil")
                }
                Button(role: .destructive) {
                    session.ask(.deleteTitle(title.id))
                } label: {
                    Label(session.t(L14Copy.delete), systemImage: "trash")
                }
            }
        }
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
            if ["normal", "edit", "submitting", "failed", "unknown"].contains(state) {
                // FORMS-REVOLUT: the white primary docks at the bottom and rides above the keyboard (bottom inset).
                L14Footer(bottomPadding: 0) {
                    CheinCapsuleButton(session.t(L14Copy.save), isLoading: state == "submitting") {
                        session.beginTitleSave(name: name, tax: tax, company: company, isDefault: isDefault, missing: missing)
                    }
                    .disabled(missing != nil || locked)
                    .accessibilityHint(Text(missing.map { session.t($0) } ?? ""))
                }
            }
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
        // Ref r2: large 发票抬头 + subtitle → 单位 / 个人 segment → capsule fields (名称, 税号 for 单位) → 设为默认 → 删除 (edit).
        VStack(alignment: .leading, spacing: 0) {
            Text(session.t(L14Copy.titleEditSubtitle))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinFormMetrics.titleToFirstField)
            L14Choice(
                titles: [session.t(L14Copy.company), session.t(L14Copy.personal)],
                selected: company ? 0 : 1,
                locked: locked,
                compact: true,
                quiet: true
            ) { [token = session.route.token] index in
                let value = index == 0
                withAnimation(CheinMotion.pop) { company = value }
                if session.route.token == token { session.newTitleDraft?.company = value }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(session.t(L14Copy.titleType)))

            L14FieldBlock(
                title: session.t(company ? L14Copy.name : L14Copy.personName),
                required: true,
                text: Binding(get: { name }, set: { [token = session.route.token] value in
                    name = String(value.prefix(100))
                    if session.route.token == token {
                        session.newTitleDraft?.name = name
                    }
                }),
                placeholder: session.t(L14Copy.namePlaceholder),
                hint: company ? session.t(L14Copy.companyHintShort) : session.t(L14Copy.personalHint),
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
                    hint: tax.isEmpty || taxOK ? session.t(session.editingTitle ? L14Copy.taxPlaceholderEdit : L14Copy.taxHintShort) : session.t(L14Copy.taxBad),
                    // Ref: no counter under 税号 (setTax still caps it at 20).
                    counter: "",
                    bad: !tax.isEmpty && !taxOK,
                    locked: locked,
                    capital: true,
                    invoiceField: true
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            CheinToggleField(session.t(L14Copy.setDefault), isOn: Binding(get: { isDefault }, set: { [token = session.route.token] value in
                isDefault = value
                if session.route.token == token { session.newTitleDraft?.isDefault = value }
            }))
            .disabled(locked)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.fieldGap)

            if state == "unknown" {
                L14Banner(title: session.t(L14Copy.saveResultUnconfirmed), detail: session.t(L14Copy.dontSaveAgain), actionTitle: session.t(L14Copy.queryResult), busy: session.busyKey == "edit-query", compact: true) { session.confirmEdit() }
                    .padding(.top, CheinRadius.s)
            } else if state == "failed" {
                L14Banner(title: session.t(L14Copy.titleNotSaved), detail: session.t(L14Copy.networkRetry), actionTitle: session.t(L14Copy.retry), tone: .err, compact: true) {
                    session.beginTitleSave(name: name, tax: tax, company: company, isDefault: isDefault, missing: missing)
                }
                .padding(.top, CheinRadius.s)
            }

            // proto r2: editing an existing title carries a destructive 删除抬头 row (no nav-bar trash).
            if session.editingTitle, !locked, let id = session.route.titleID ?? (session.isLive ? nil : "h1") {
                L14Group {
                    L14Row(title: session.t(L14Copy.deleteTitle), titleColor: CheinColor.destructive, chevron: false,
                           action: { session.ask(.deleteTitle(id)) })
                }
                .padding(.top, CheinSpace.side)
            }

            if !session.isLive {
                L14DevButton(title: session.t(L14Copy.simSaveFailed)) { session.setState("failed") }
                    .disabled(session.invoiceWriteLocked)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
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
