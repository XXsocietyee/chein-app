import SwiftUI

@MainActor struct InvoiceLaunchDetailView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    let applicationID: Int64
    var onSignIn: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    @State private var confirmsCancel = false
    @State private var reapplying = false
    @State private var toast: String?
    /// Source `cancelPending`: an unconfirmed withdraw of this application (FIN-12-4).
    private var cancelPending: Bool {
        guard let pending = model.overview?.pending else { return false }
        return pending.kind == .cancel && pending.targetID == applicationID
    }
    var body: some View {
        // Liquid Dark: grouped cards on the canvas; the one action rides the bottom CTA.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                InvoiceLaunchStateSection(model: model, retry: { await model.loadDetail(applicationID) },
                                          onSignIn: onSignIn, loadFailedKey: "detailLoadFailed")
                // MP invoice-detail `cy-skeleton type="form-section" count="2"` while the detail loads
                // (the shared state section already shows its spinner when the overview is missing too).
                if model.detail?.id != applicationID, model.issue == nil, !(model.busy && model.overview == nil) {
                    VStack(spacing: CYDS.Space.x3) {
                        CYSkeleton(variant: .formSection, labelText: invoiceText("loading"))
                        CYSkeleton(variant: .formSection, labelText: invoiceText("loading"))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(invoiceText("loading"))
                    .accessibilityIdentifier("invoice.detail.skeleton")
                }
                if let row = model.detail, row.id == applicationID {
                    CYGroupedCard {
                        // MP state-notice: headline leading, tag trailing. 驳回原因 sits under that row.
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(verbatim: noticeHeadline(row))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                CYStatusChip(verbatim: noticeTag(row), tone: noticeTagTone(row))
                            }
                            if row.status == .rejected, !cancelPending, let reason = row.rejectReason, !reason.isEmpty {
                                Text(verbatim: appLocalized("g6a11y.labelValue \(invoiceString("rejectReason")) \(reason)", locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("invoice.detail.notice")
                    }
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        sectionHeader("information")
                        CYGroupedCard {
                            LabeledContent { Text(verbatim: row.titleName) } label: { invoiceText("titleName") }
                            // MP: 抬头类型 hides when empty; anything but COMPANY reads 个人.
                            if !row.titleType.isEmpty {
                                LabeledContent { invoiceText(row.titleType == "COMPANY" ? "COMPANY" : "PERSONAL") } label: { invoiceText("titleType") }
                            }
                            if let tax = row.taxNoMasked, !tax.isEmpty {
                                LabeledContent { Text(verbatim: tax).speechSpellsOutCharacters() } label: { invoiceText("taxNo") }
                            }
                            // Source 开票单位: the application issuer, hidden when the server sends none.
                            if let issuer = row.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines), !issuer.isEmpty {
                                LabeledContent { Text(verbatim: issuer) } label: { invoiceText("issuer") }
                            }
                            if row.status == .issued {
                                if let number = row.invoiceNo, !number.isEmpty {
                                    LabeledContent { Text(verbatim: number).speechSpellsOutCharacters().textSelection(.enabled) } label: { invoiceText("invoiceNo") }
                                }
                                // Source hides 开具时间 when timeText is empty.
                                let issued = invoiceLaunchLiveTime(row.issuedAt, locale: locale)
                                if !issued.isEmpty {
                                    LabeledContent { Text(verbatim: issued) } label: { invoiceText("issuedAt") }
                                }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        sectionHeader("includedOrders")
                        CYGroupedCard {
                            ForEach(row.orders, id: \.orderId) { order in
                                LabeledContent {
                                    Text(verbatim: invoiceLaunchLiveAmount(order.amount, locale: locale)).monospacedDigit()
                                } label: { Text(verbatim: invoiceLaunchOrderName(order, locale: locale)) }
                            }
                            LabeledContent {
                                Text(verbatim: invoiceLaunchLiveAmount(row.totalAmount, locale: locale)).monospacedDigit()
                            } label: { invoiceText("invoiceAmount") }
                        }
                    }
                    // Source 联系客服 (FIN-12-2): the app's read-only support page.
                    CYGroupedCard {
                        NavigationLink { ParticipationSupportView() } label: {
                            CYCardRow(systemImage: "message", title: LocalizedStringKey(invoiceString("contactSupport")), action: nil) {
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("invoice.detail.support")
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cyLiquidCanvas()
        .cyBottomCTA {
            if let row = model.detail, row.id == applicationID {
                if row.status == .submitted && !cancelPending && model.allows(.cancel) {
                    Button(role: .destructive) { confirmsCancel = true } label: { invoiceText("withdraw").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.destructive))
                        .accessibilityIdentifier("invoice.cancel")
                }
                // The one white primary (v3 §5): 刷新 while a withdraw is unconfirmed, else source 重新申请 on a
                // rejected application (FIN-12-1; apply stays behind the existing permit).
                if cancelPending || (row.status == .rejected && model.allows(.apply)) {
                    Button {
                        if cancelPending {
                            Task { await model.refresh(manual: true); await model.loadDetail(applicationID) }
                        } else {
                            reapplying = true
                        }
                    } label: { invoiceText(cancelPending ? "refresh" : "reapply").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.primary, busy: cancelPending && model.busy))
                        .disabled(cancelPending && model.busy)
                        .accessibilityIdentifier(cancelPending ? "invoice.detail.refresh" : "invoice.reapply")
                }
            }
        }
        .cyPageTitle(verbatim: invoiceString("detail"))
        .task(id: applicationID) {
            // A deep link lands here first: read the overview so permits and the pending state are known.
            if model.overview == nil { await model.refresh() }
            await model.loadDetail(applicationID)
        }
        .refreshable { await model.loadDetail(applicationID) }
        .cySheet(isPresented: $confirmsCancel) {
            MemberInvoiceWithdrawConfirmSheet(confirmIdentifier: "invoice.withdraw.confirm") {
                confirmsCancel = false
                Task { if await model.cancel(applicationID) { await model.loadDetail(applicationID) } }
            }
        }
        .navigationDestination(isPresented: $reapplying) { InvoiceLaunchApplyView(model: model, onSignIn: onSignIn) }
        // A refused withdraw toasts 撤回未完成. An unconfirmed one stays on the state card (source cancelPending).
        .onChange(of: model.writeNotice) { _, notice in
            guard let notice, notice.action == .cancel, notice.kind != .unknown else { return }
            toast = invoiceString("write.cancel.failed")
        }
        .cyToast(verbatimMessage: $toast, tone: .warning)
        .cyPushedChrome(domain: .player)
        .cyDomainScreen(.player)
    }
    /// Group caption above a card (13 pt medium text2, the inset-grouped header it replaces).
    private func sectionHeader(_ key: String) -> some View {
        invoiceText(key)
            .cyText(.meta, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.horizontal, CYDS.Space.x1)
            .accessibilityAddTraits(.isHeader)
    }
    /// Source state-notice headline. A pending withdraw replaces the status line.
    private func noticeHeadline(_ row: InvoiceLaunchApplication) -> String {
        cancelPending ? invoiceString("write.cancel.unknown") : invoiceString(row.status.noticeKey)
    }
    /// Source state-notice tag. Issuing reads 开具中; the list chip keeps 处理中.
    private func noticeTag(_ row: InvoiceLaunchApplication) -> String {
        if cancelPending { return invoiceString("pendingTag") }
        return invoiceString(row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey)
    }
    /// Detail tag tone (invoice-detail/index.wxss: 待确认 / 退款核对中 warning, 开具中 info, 已开具 success,
    /// 已驳回 / 已撤回 untinted) through the v3 status chip.
    private func noticeTagTone(_ row: InvoiceLaunchApplication) -> CYStatusTone {
        if cancelPending { return .warning }
        switch row.status.playerState {
        case .issuing: return .info
        case .paused: return .warning
        case .issued: return .success
        case .rejected, .cancelled: return .neutral
        }
    }
}
