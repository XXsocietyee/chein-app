import SwiftUI

/// Mount only from a reviewed normal account entry, retaining the same model across child pages.
@MainActor struct InvoiceLaunchHistoryView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    /// Source 微信登录 on the signed-out state. Nil hides the button.
    var onSignIn: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @QuestifyReduceMotion private var reduceMotion
    @State private var filter = "all"
    @State private var withdraw = InvoiceLaunchWithdrawFlow()
    @State private var toast: String?
    @ScaledMetric(relativeTo: .caption) private var metaIconSize: CGFloat = 12
    @State private var openTitles = false
    @State private var openApply = false
    private var rows: [InvoiceLaunchApplication] {
        InvoiceLaunchHistoryRules.rows(model.overview?.applications ?? [], filter: filter)
    }
    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                // mp-mine r3: MP invoice/index draws the chip tabs first, then the state / recovery banners
                // (「上次的开票申请结果未确认」). Before the first load there are no tabs, so the state section still leads.
                if let overview = model.overview, !overview.applications.isEmpty {
                    // Source cy-tabs variant="chip": 全部 / 处理中 / 已开具 / 已驳回 / 已撤回 (FIN-11-8).
                    // Native r2: a segmented Picker replaces the chip tabs (same keys, same selection).
                    Picker(selection: $filter) {
                        ForEach(InvoiceLaunchHistoryRules.filterKeys, id: \.self) { key in
                            Text(verbatim: invoiceString(key)).tag(key)
                        }
                    } label: {
                        invoiceText("history")
                    }
                    .cyAdaptiveSegmented()
                    .labelsHidden()
                    .sensoryFeedback(.selection, trigger: filter)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("invoice.history.filter")
                }
                InvoiceLaunchStateSection(model: model, onSignIn: onSignIn, loadFailedKey: "historyLoadFailed")
                    .padding(.horizontal, CYDS.Space.pageX)
                if let overview = model.overview {
                    if withdraw.succeeded != nil {
                        CYGroupedSectionCard {
                            Label { invoiceText("withdrawn") } icon: { Image(systemName: "checkmark.circle") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityIdentifier("invoice.history.withdrawn")
                        }
                    }
                    if rows.isEmpty {
                        ContentUnavailableView {
                            Label {
                                Text(LocalizedStringKey(InvoiceLaunchHistoryRules.emptyKey(total: overview.applications.count, filter: filter)),
                                     tableName: "InvoiceLaunchUI")
                            } icon: {
                                Image(systemName: "tray")
                            }
                        }
                        .padding(.top, CYDS.Space.x6)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        LazyVStack(spacing: CYDS.Space.x3) {
                            ForEach(rows, id: \.id) { row in
                                CYGroupedSectionCard {
                                    NavigationLink {
                                        InvoiceLaunchDetailView(model: model, applicationID: row.id, onSignIn: onSignIn)
                                    } label: {
                                        HStack(alignment: .center, spacing: CYDS.Space.x2) {
                                            historyRow(row)
                                            Image(systemName: "chevron.right")
                                                .cyText(.caption, weight: .semibold)
                                                .foregroundStyle(CYDS.Tone.text3)
                                                .accessibilityHidden(true)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("invoice.history.row.\(row.id)")
                                    .contextMenu {
                                        if canWithdraw(row) {
                                            Button(role: .destructive) { withdraw.ask(row.id) } label: { invoiceText("withdraw") }
                                                .accessibilityIdentifier("invoice.history.withdraw.\(row.id)")
                                        }
                                    }
                                    .accessibilityAction(named: Text("withdraw", tableName: "InvoiceLaunchUI")) {
                                        if canWithdraw(row) { withdraw.ask(row.id) }
                                    }
                                    // Source orderbut1 撤回申请 on SUBMITTED cards: a visible action (FIN-11-3).
                                    if canWithdraw(row) {
                                        Divider().overlay(CYDS.Tone.hairline)
                                        Button(role: .destructive) { withdraw.ask(row.id) } label: {
                                            invoiceText("withdraw").frame(maxWidth: .infinity)
                                        }
                                        .buttonStyle(.cy(.destructive))
                                        .accessibilityIdentifier("invoice.history.withdrawButton.\(row.id)")
                                    }
                                }
                            }
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: filter)
        .cyMotion(.smooth, value: rows.map(\.id))
        // Source cy-footer-bar 管理抬头 + 申请开票 stays visible above the list (FIN-11-9).
        // Native r2: the system bottom toolbar carries the two actions.
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                if model.overview != nil {
                    Button { openTitles = true } label: { Text("manageTitlesShort", tableName: "InvoiceLaunchUI") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("invoice.titles.entry")
                    Spacer()
                    if model.allows(.apply) {
                        Button { openApply = true } label: { Text("apply", tableName: "InvoiceLaunchUI") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("invoice.apply.entry")
                    }
                }
            }
        }
        .navigationDestination(isPresented: $openTitles) { InvoiceLaunchTitlesView(model: model, onSignIn: onSignIn) }
        .navigationDestination(isPresented: $openApply) { InvoiceLaunchApplyView(model: model, onSignIn: onSignIn) }
        .cyPageTitle(verbatim: invoiceString("history"))
        .task { await model.refresh() }.refreshable { await model.refresh() }
        .cySheet(isPresented: Binding(
            get: { withdraw.confirming != nil }, set: { if !$0 { withdraw.cancelAsk() } })) {
            MemberInvoiceWithdrawConfirmSheet(confirmIdentifier: "invoice.history.withdraw.confirm") {
                // Success is announced only after the service returns success.
                if let id = withdraw.confirm() {
                    Task { let ok = await model.cancel(id); withdraw.finish(id: id, success: ok) }
                }
            }
        }
        // A refused or unconfirmed withdraw keeps the list and says so (source toast 撤回未完成 / 撤回结果未确认，请刷新查看, FIN-11-2).
        .onChange(of: model.writeNotice) { _, notice in
            guard let notice, notice.action == .cancel else { return }
            toast = invoiceString(notice.kind == .unknown ? "toast.cancelUnknown" : "write.cancel.failed")
        }
        .cyToast(verbatimMessage: $toast, tone: .warning)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.invalidate() }
            else { Task { await model.refresh() } }
        }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyDomainScreen(.player)
    }
    private func canWithdraw(_ row: InvoiceLaunchApplication) -> Bool {
        InvoiceLaunchHistoryRules.canWithdraw(row.status) && model.allows(.cancel)
    }
    /// Source card: status, title, 单位/个人 tag + masked tax, 申请于 time, issuer · N 笔订单, 开票金额 (FIN-11-5).
    private func historyRow(_ row: InvoiceLaunchApplication) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // K50 invoice/index card head: 发票申请 leading, the status trailing (orderbox_li_top).
            HStack(alignment: .firstTextBaseline) {
                invoiceText("historyCardKind").font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Label {
                    // MP invoice/base.js:18-20: SUBMITTED/CLAIMED/PROCESSING/ISSUE_UNKNOWN read 开具中 on the row; the tab chip keeps 处理中.
                    Text(verbatim: invoiceString(row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey))
                } icon: {
                    Image(systemName: row.status.chipSymbol).foregroundStyle(row.status.chipTint)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            // MP order-mode-line comes before the title name and only when the title has a type.
            if !row.titleType.isEmpty {
                HStack {
                    Text(verbatim: invoiceString(row.titleType == "COMPANY" ? "COMPANY" : "PERSONAL"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(verbatim: row.taxNoMasked.flatMap { $0.isEmpty ? nil : $0 } ?? invoiceString("personalTitle"))
                        .font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Group {
                if row.titleName.isEmpty {
                    // a11y-dt r3: a missing title shows "—" but is spoken "Unknown" / "未知".
                    Text(verbatim: "—").accessibilityLabel(Text("topic.countUnknown"))
                } else {
                    Text(verbatim: row.titleName)
                }
            }
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            // MP `moh-ico`: d_orderIcon (申请于) and d_orderIcon2 (issuer · N 笔订单), 12 pt at the meta size.
            if row.createTime != nil {
                HStack(alignment: .firstTextBaseline) {
                    metaIcon(MPAsset.FeatureIcon.dOrderIcon)
                    Text(verbatim: invoiceString("appliedAt") + " " + invoiceTime(row.createTime, locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                metaIcon(MPAsset.FeatureIcon.dOrderIcon2)
                Text(verbatim: issuerLine(row))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                invoiceText("invoiceAmount").font(.subheadline).foregroundStyle(.secondary)
                Text(verbatim: invoiceLaunchDisplayedAmount(row.totalAmount, locale: locale))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
        }
        .accessibilityElement(children: .combine)
    }
    private func metaIcon(_ image: Image) -> some View {
        image.resizable().scaledToFit()
            .frame(width: metaIconSize, height: metaIconSize)
            .accessibilityHidden(true)
    }
    /// Source `{issuerName · }N 笔订单`.
    private func issuerLine(_ row: InvoiceLaunchApplication) -> String {
        let issuer = row.orders.lazy.compactMap { $0.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
        let count = String(format: invoiceString("orderCountFormat"), locale: locale, max(row.orderCount, row.orders.count))
        return issuer.map { $0 + " · " + count } ?? count
    }
}
