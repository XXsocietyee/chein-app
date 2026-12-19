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
        // MP invoice-detail: flat page, .ocard groups on the page colour, the secondary actions inline under them.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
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
                    // MP index.wxss:19-26 .state-notice: 28rpx / 32rpx padding, 32rpx above; head gap 24rpx,
                    // headline 28rpx 600 primary, tag 22rpx 600; 驳回原因 22rpx tertiary 16rpx below.
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        HStack(alignment: .center, spacing: CYDS.Space.x3) {
                            Text(verbatim: noticeHeadline(row))
                                .cyText(.bodyCompact, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            CYStatusChip(verbatim: noticeTag(row), tone: noticeTagTone(row), isSelected: true)
                        }
                        if row.status == .rejected, !cancelPending, let reason = row.rejectReason, !reason.isEmpty {
                            Text(verbatim: appLocalized("g6a11y.labelValue \(invoiceString("rejectReason")) \(reason)", locale: locale))
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, MemberVF.rpx(28))
                    .padding(.horizontal, CYDS.Space.x4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MemberVF.rgba(10, 10, 11), in: RoundedRectangle(cornerRadius: MemberVF.rpx(40), style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("invoice.detail.notice")
                    .padding(.top, CYDS.Space.x4)

                    sectionHeader("information")
                    detailCard {
                        let rows = informationRows(row)
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                            detailRow(isLast: index == rows.count - 1) {
                                Text(verbatim: invoiceString(item.key))
                            } value: {
                                if item.selectable {
                                    Text(verbatim: item.value).speechSpellsOutCharacters().textSelection(.enabled)
                                } else if item.spells {
                                    Text(verbatim: item.value).speechSpellsOutCharacters()
                                } else {
                                    Text(verbatim: item.value)
                                }
                            }
                        }
                    }

                    sectionHeader("includedOrders")
                    detailCard {
                        ForEach(row.orders, id: \.orderId) { order in
                            detailRow(isLast: false) {
                                Text(verbatim: invoiceLaunchOrderName(order, locale: locale))
                            } value: {
                                Text(verbatim: invoiceLaunchLiveAmount(order.amount, locale: locale)).monospacedDigit()
                            }
                        }
                        // MP index.wxss:17-18 .orow--total: 24rpx 600 primary key, 34rpx 600 amount.
                        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
                            invoiceText("invoiceAmount")
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)
                            Text(verbatim: invoiceLaunchLiveAmount(row.totalAmount, locale: locale))
                                .cyText(.cardTitle, weight: .semibold, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(.vertical, MemberVF.rpx(28))
                        .accessibilityElement(children: .combine)
                    }

                    // MP index.wxss:5 .secondary-actions: one full-width action per line, 16rpx apart, 32rpx above.
                    VStack(spacing: CYDS.Space.x2) {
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
                        // Source 联系客服 (FIN-12-2): the app's read-only support page.
                        NavigationLink { ParticipationSupportView() } label: {
                            invoiceText("contactSupport").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("invoice.detail.support")
                    }
                    .padding(.top, CYDS.Space.x4)
                    .padding(.bottom, CYDS.Space.x3)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            // MP index.wxss:3 .detail padding-bottom 48rpx + the safe area.
            .padding(.bottom, CYDS.Space.x6)
        }
        // MP index.wxss:2 page { background: var(--cy-color-bg-page) }: flat, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPageTitle(verbatim: invoiceString("detail"))
        .task(id: applicationID) {
            // A deep link lands here first: read the overview so permits and the pending state are known.
            if model.overview == nil { await model.refresh() }
            await model.loadDetail(applicationID)
        }
        .refreshable { await model.loadDetail(applicationID) }
        .memberConfirmAlert(isPresented: $confirmsCancel) {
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
    /// MP index.wxss:11 .sec-title: 34rpx 600 primary, 48rpx above and 24rpx below.
    private func sectionHeader(_ key: String) -> some View {
        invoiceText(key)
            .cyText(.cardTitle, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.top, CYDS.Space.x6)
            .padding(.bottom, CYDS.Space.x3)
            .accessibilityAddTraits(.isHeader)
    }

    /// MP index.wxss:12 .ocard: 0 32rpx padding, radius 40rpx (--cy-radius-xl), --cy-color-bg-surface (rgb 10, 10, 11).
    private func detailCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MemberVF.rgba(10, 10, 11), in: RoundedRectangle(cornerRadius: MemberVF.rpx(40), style: .continuous))
    }

    /// MP index.wxss:13-16 .orow: 28rpx vertical padding, 24rpx gap, 22rpx 500 tertiary key, 24rpx 500 primary value
    /// right-aligned, 1rpx --cy-color-border-subtle rule except under the last row.
    private func detailRow<Key: View, Value: View>(isLast: Bool, @ViewBuilder key: () -> Key, @ViewBuilder value: () -> Value) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
            key()
                .cyText(.caption, weight: .medium)
                .foregroundStyle(CYDS.Tone.text3)
            value()
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, MemberVF.rpx(28))
        .overlay(alignment: .bottom) {
            if !isLast {
                Rectangle().fill(CYDS.Tone.hairline).frame(height: MemberVF.rpx(1))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Source 发票信息 rows in order: 发票抬头, 抬头类型 (non-empty), 税号, 开票单位, then 发票号 / 开具时间 once issued.
    private func informationRows(_ row: InvoiceLaunchApplication) -> [InvoiceVFDetailInfoRow] {
        var rows: [InvoiceVFDetailInfoRow] = [
            InvoiceVFDetailInfoRow(key: "titleName", value: row.titleName)
        ]
        // MP: 抬头类型 hides when empty; anything but COMPANY reads 个人.
        if !row.titleType.isEmpty {
            rows.append(InvoiceVFDetailInfoRow(key: "titleType", value: invoiceString(row.titleType == "COMPANY" ? "COMPANY" : "PERSONAL")))
        }
        if let tax = row.taxNoMasked, !tax.isEmpty {
            rows.append(InvoiceVFDetailInfoRow(key: "taxNo", value: tax, spells: true))
        }
        // Source 开票单位: the application issuer, hidden when the server sends none.
        if let issuer = row.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines), !issuer.isEmpty {
            rows.append(InvoiceVFDetailInfoRow(key: "issuer", value: issuer))
        }
        if row.status == .issued {
            if let number = row.invoiceNo, !number.isEmpty {
                rows.append(InvoiceVFDetailInfoRow(key: "invoiceNo", value: number, spells: true, selectable: true))
            }
            // Source hides 开具时间 when timeText is empty.
            let issued = invoiceLaunchLiveTime(row.issuedAt, locale: locale)
            if !issued.isEmpty {
                rows.append(InvoiceVFDetailInfoRow(key: "issuedAt", value: issued))
            }
        }
        return rows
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

/// One 发票信息 row: the label key, the shown value, and whether it is spelled out / selectable (发票号).
struct InvoiceVFDetailInfoRow {
    let key: String
    let value: String
    var spells = false
    var selectable = false
}
