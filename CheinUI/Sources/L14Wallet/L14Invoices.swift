import CheinDesign
import CheinRoute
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
                L14StateBox.signedOut(session)
            case "unavailable":
                L14StateBox.invoicesClosed(session)
            case "loading":
                // proto: seg + `.r2-pad` (28) + `R2.skeleton('list')` (8 pt top of its own).
                VStack(alignment: .leading, spacing: CheinRadius.card) {
                    filter(selected: 0, locked: true)
                    L14Skeleton(label: session.t(L14Copy.loadingMore))
                }
            case "error":
                VStack(alignment: .leading, spacing: 0) {
                    filter(selected: 0, locked: true)
                    L14StateBox.failed(session, title: L14Copy.invoicesNotLoaded)
                }
            case "empty":
                L14StateBox(system: "doc.text.fill", title: session.t(L14Copy.r2NoInvoices), detail: session.t(L14Copy.r2NoInvoicesDetail))
            case "filter-empty":
                VStack(alignment: .leading, spacing: 0) {
                    filter(selected: 1, locked: true)
                    L14StateBox(system: "tray", title: session.t(L14Copy.filterEmpty))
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
            L14StateBox(system: "tray", title: session.t(L14Copy.filterEmpty), actionTitle: session.t(L14Copy.viewAll), action: { session.invoiceTab = 0 })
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
        let kind = session.titleKindWord(title) ?? ""
        return L14Row(
            lead: .title(company: company),
            title: session.listTitle(invoice),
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox.signedOut(session)
            case "unavailable":
                L14StateBox.invoicesClosed(session)
            case "loading":
                L14Skeleton(label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox.failed(session, title: L14Copy.applyNotLoaded)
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
                L14StateBox(system: "tray", title: session.t(L14Copy.r2NoEligible))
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

        }
    }

    private var orderText: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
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
                            // Largest text: the amount goes under the order name (as `L14Row`).
                            orderText {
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "missing-param":
                L14StateBox(system: "info.circle", title: session.t(L14Copy.linkExpired), actionTitle: session.t(L14Copy.myInvoices), action: { session.back() })
            case "signed-out":
                L14StateBox.signedOut(session)
            case "unavailable":
                L14StateBox.invoicesClosed(session)
            case "loading":
                L14Skeleton(kind: .detail, label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox.failed(session, title: L14Copy.detailNotLoaded)
            default:
                // Live, only the application this page read: not read yet is its skeleton, never another record.
                if let invoice = session.detailInvoice() {
                    bodyContent(state, invoice: invoice)
                } else {
                    L14Skeleton(kind: .detail, label: session.t(L14Copy.loadingMore))
                }
            }
        } footer: {
            if ["normal", "rejected"].contains(state), let invoice = session.detailInvoice(), session.detailKey(for: invoice) == "rejected" {
                L14Footer(bottomPadding: 0) {
                    CheinButton(session.t(L14Copy.reapply)) { session.go(CheinLink.to("invoice-apply")) }
                }
            }
        }
    }

    private func bodyContent(_ state: String, invoice: L14Invoice) -> some View {
        let key = session.detailKey(for: invoice)
        let title = session.invoiceTitle(invoice)
        let pending = state == "cancel-pending"
        // Rows that are not there draw no rule above the next one (ui-3, 12-24: an application without a title has
        // no 抬头 / 类型 rows).
        let reasonShown = key == "rejected" && !pending && session.rejectReason(invoice) != nil
        let titleName: String? = session.titleName(title)
        let issuerShown = !session.t(invoice.issuer).isEmpty
        let number: String? = session.displayedNumber(for: invoice, key: key)
        let headShown = reasonShown || titleName != nil
        let tone: L14Tone = pending ? .warn : session.invoiceTone(key)
        let word = session.t(pending ? L14Copy.withdrawPending : session.invoiceStatus(key))
        let statusLayout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return VStack(alignment: .leading, spacing: 0) {
            if pending {
                L14Banner(title: session.t(L14Copy.withdrawUnconfirmed), detail: session.t(L14Copy.withdrawPendingDetail), actionTitle: session.t(L14Copy.refresh), busy: session.busyKey == "refresh", compact: true) { session.refreshPending() }
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, CheinRadius.s)
            }

            L14Big(value: L14Money.trim(invoice.total), label: session.t(L14Copy.invoiceAmount))

            // `.tb2-ost`: the status word (dot, 15 pt semibold ink) beside one 15 pt line; under it at AX sizes.
            statusLayout {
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
                if let note = line(key: key, pending: pending) {
                    Text(session.t(note))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)

            L14Heading(session.t(L14Copy.progress))
            L14Timeline(steps: steps(invoice: invoice, key: key, pending: pending))

            L14Heading(session.t(L14Copy.invoiceSection))
            L14Group {
                if key == "rejected", !pending, let reason = session.rejectReason(invoice) {
                    L14InvoiceRow(key: session.t(L14Copy.rejectReason), value: session.t(reason))
                }
                if let titleName {
                    L14InvoiceRow(key: session.t(L14Copy.titlesShort), value: titleName, rule: reasonShown)
                }
                if let kind = session.titleKindWord(title) {
                    L14InvoiceRow(key: session.t(L14Copy.typeShort), value: kind, rule: true)
                }
                if let masked = title?.masked {
                    L14InvoiceRow(key: session.t(L14Copy.taxID), value: masked, rule: true)
                }
                if issuerShown {
                    L14InvoiceRow(key: session.t(L14Copy.issuer), value: session.t(invoice.issuer), rule: headShown)
                }
                if let number {
                    L14InvoiceRow(key: session.t(L14Copy.invoiceNumber), value: number, showsCopy: true, rule: headShown || issuerShown) {
                        session.copyText(number, outcome: L14Copy.numberCopied)
                    }
                }
                if let issued = session.displayedIssued(for: invoice, key: key) {
                    L14InvoiceRow(key: session.t(L14Copy.issuedAt), value: session.t(issued), rule: headShown || issuerShown || number != nil)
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
                    // A chevron only on a row that opens something (ui-3, 12-24): live, an order row without its
                    // order id opens nothing, never the sample order.
                    if let id = session.orderTarget(order) {
                        L14InvoiceRow(key: session.t(order.name), value: L14Money.trim(order.amount), chevron: true, rule: index > 0) {
                            session.go(CheinLink.to("order-detail"), params: ["id": id])
                        }
                    } else {
                        L14InvoiceRow(key: session.t(order.name), value: L14Money.trim(order.amount), rule: index > 0)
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

    /// Live titles hold no email address and the server sends no such fact, so a live issued invoice says only 已开具.
    private func line(key: String, pending: Bool) -> CheinCopy? {
        if pending { return L14Copy.linePending }
        switch key {
        case "paused": return L14Copy.linePaused
        case "issued": return session.live == nil ? L14Copy.lineIssued : nil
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
                L14StateBox.signedOut(session)
            case "unavailable":
                L14StateBox.invoicesClosed(session)
            case "loading":
                L14Skeleton(label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox.failed(session, title: L14Copy.titlesNotLoaded)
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
                L14StateBox(system: "doc.text.fill", title: session.t(L14Copy.r2NoTitles), detail: session.t(L14Copy.titlesEmptyDetail))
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
    @State private var email = ""
    @State private var company = true
    @State private var isDefault = false
    @State private var loaded = false
    /// Shows the tax error before the first blur (proto f-error fixture).
    @State private var taxFlag = false
    /// A longer saved name is never cut by the 50 counter.
    @State private var nameCap = 50
    @FocusState private var nameFocus: Bool
    @FocusState private var taxFocus: Bool
    @FocusState private var emailFocus: Bool

    /// The states that draw the form: the page's own (normal → f-empty, edit → f-filled, submitting → f-loading in the
    /// proto forms-1219g map) and the kit's f-* states.
    static let formStates: Set<String> = ["normal", "edit", "submitting", "failed", "unknown", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]

    var body: some View {
        let state = session.route.state
        L14Page(session: session) {
            switch state {
            case "signed-out":
                L14StateBox.signedOut(session)
            case "unavailable":
                L14StateBox.invoicesClosed(session)
            case "loading":
                L14Skeleton(label: session.t(L14Copy.loadingMore))
            case "error":
                L14StateBox.failed(session, title: L14Copy.titleNotLoaded)
            default:
                form(state)
            }
        } footer: {
            if Self.formStates.contains(state) {
                // FORMS-REVOLUT: the white primary docks at the bottom and rides above the keyboard (bottom inset).
                L14Footer(bottomPadding: 0) {
                    CheinCapsuleButton(session.t(L14Copy.save), isLoading: state == "submitting" || state == "f-loading") {
                        nameFocus = false
                        taxFocus = false
                        emailFocus = false
                        session.beginTitleSave(name: name, tax: tax, company: company, isDefault: isDefault, missing: missing)
                    }
                    .disabled((missing != nil || locked) && state != "f-loading")
                    .accessibilityHint(Text(missing.map { session.t($0) } ?? ""))
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: session.route.state) { _, _ in load() }
    }

    private var missing: CheinCopy? {
        if session.route.state == "unknown" { return L14Copy.dontSaveAgain }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count < 2 || trimmed.count > nameCap { return L14Copy.needName }
        if !taxOK || taxError != nil { return L14Copy.needTax }
        if !email.isEmpty, !CheinFieldRule(required: false, pattern: .email).isValid(email) { return CheinCopy(zh: "邮箱格式有误", en: "Check the email address") }
        return nil
    }

    private var taxOK: Bool {
        if !company { return true }
        if session.route.state == "edit", tax.isEmpty { return true }
        return CheinFieldRule(pattern: .taxID).isValid(tax)
    }

    /// Inline 税号 error before a blur: the f-error fixture, or the server's tax-ID refusal.
    private var taxError: String? {
        guard company, taxFlag || session.titleTaxRejected else { return nil }
        return session.t(L14Copy.taxFormat)
    }

    private var locked: Bool { session.invoiceWriteLocked }

    /// 名称 is the last text field when 税号 is not drawn (个人) and 接收邮箱 is hidden (live): its return key says Done.
    private var nameIsLast: Bool { !company && session.isLive }

    private func form(_ state: String) -> some View {
        // proto forms-1219g: 发票抬头 + 开票时选用，可设一个默认 → 单位 / 个人 → 名称 (2–50) → 税号 (单位) → 接收邮箱（选填）
        // → 设为默认 → 删除 (edit).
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

            VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                CheinTextField(
                    session.t(company ? L14Copy.name : L14Copy.personName),
                    text: Binding(get: { name }, set: { [token = session.route.token] value in
                        name = String(value.prefix(nameCap))
                        if session.route.token == token {
                            session.newTitleDraft?.name = name
                        }
                    }),
                    helper: company ? session.t(L14Copy.companyHintShort) : session.t(L14Copy.personalHint),
                    limit: nameCap,
                    rule: CheinFieldRule(minLength: 2, maxLength: nameCap),
                    submitLabel: nameIsLast ? .done : .next,
                    focus: $nameFocus,
                    onSubmit: {
                        // Return moves on to the next drawn field: 税号 (单位), else 接收邮箱 (samples only).
                        if company {
                            taxFocus = true
                        } else if !session.isLive {
                            emailFocus = true
                        } else {
                            nameFocus = false
                        }
                    }
                )

                if company {
                    CheinTextField(
                        session.t(L14Copy.taxID),
                        text: Binding(get: { tax }, set: { setTax($0) }),
                        helper: session.t(session.editingTitle && tax.isEmpty ? L14Copy.taxPlaceholderEdit : L14Copy.taxHintShort),
                        rule: CheinFieldRule(required: false, pattern: .taxID),
                        error: taxError,
                        keyboard: .capitals,
                        submitLabel: session.isLive ? .done : .next,
                        focus: $taxFocus,
                        onSubmit: {
                            if session.isLive { taxFocus = false } else { emailFocus = true }
                        }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // The title save has no email field yet, so the live app hides 接收邮箱 rather than accept a value it
                // would drop. The sample path (previews / CheinHost) keeps the prototype form.
                if !session.isLive {
                    CheinTextField(
                        session.t(L14Copy.receiveEmail),
                        text: $email,
                        helper: session.t(L14Copy.receiveEmailHint),
                        rule: CheinFieldRule(required: false, pattern: .email),
                        keyboard: .email,
                        submitLabel: .done,
                        focus: $emailFocus
                    )
                }

                CheinToggleField(session.t(L14Copy.setDefault), isOn: Binding(get: { isDefault }, set: { [token = session.route.token] value in
                    isDefault = value
                    if session.route.token == token { session.newTitleDraft?.isDefault = value }
                }))
            }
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

        }
    }

    private func setTax(_ raw: String) {
        let filtered = raw.uppercased().filter { $0.isNumber || ($0.isASCII && $0.isLetter) }
        tax = String(filtered.prefix(20))
        taxFlag = false
        session.titleTaxRejected = false
    }

    private func load() {
        guard !loaded else { return }
        let state = session.route.state
        if state.hasPrefix("f-") {
            loaded = true
            seedFixture(state)
            return
        }
        // Live: wait for the titles before filling the form.
        guard Set(["normal", "edit", "unknown", "failed"]).contains(state) else { return }
        loaded = true
        session.titleTaxRejected = false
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
        nameCap = max(50, name.count)
    }

    /// proto st.v(filled, focused): f-empty all empty; f-focused types 上海城瘾 into 名称; f-filled / f-error / f-loading
    /// are filled (f-error with a short 税号). Prototype values only outside the live app.
    private func seedFixture(_ state: String) {
        company = true
        guard !session.isLive, CheinData.showsSample("invoice-title-edit") else { return }
        switch state {
        case "f-focused":
            name = "上海城瘾"
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.35))
                nameFocus = true
            }
        case "f-empty":
            break
        default:
            name = "上海城瘾文化科技有限公司"
            tax = state == "f-error" ? "9131000" : "91310000MA1K2X3X0Q"
            email = "finance@chein.cn"
            isDefault = true
            taxFlag = state == "f-error"
        }
    }
}
