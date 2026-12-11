import SwiftUI

/// Captures the selected original inputs on the submit tap, before queuing a task.
/// This is not a permission or receipt; the presentation/service still authorize and journal.
struct InvoiceLaunchApplyIntent {
    let titleID: Int64
    let orderIDs: [Int64]
    let identityRevision: UUID
    init(titleID: Int64, selected: Set<Int64>, identityRevision: UUID) {
        self.titleID = titleID; orderIDs = selected.sorted(); self.identityRevision = identityRevision
    }
    @MainActor func submit(currentRevision: UUID,
                           operation: (Int64, [Int64]) async -> Bool) async -> Bool {
        guard !Task.isCancelled, currentRevision == identityRevision else { return false }
        return await operation(titleID, orderIDs)
    }
}

/// One section of 申请开票: an opened issuer (`开票单位 · name`) or the trailing 暂不可申请 group (source render()).
struct InvoiceLaunchApplyGroup: Identifiable {
    let id: String
    let issuerID: Int64?
    let name: String
    let orders: [InvoiceLaunchOrder]
    var blocked: Bool { issuerID == nil }

    /// Opened issuers in source order, then every order without an opened issuer in one last group (FIN-13-6).
    static func make(_ orders: [InvoiceLaunchOrder]) -> [InvoiceLaunchApplyGroup] {
        let grouped = InvoiceIssuerSelectionGuard.group(orders: orders)
        var result: [InvoiceLaunchApplyGroup] = grouped.filter(\.isEnabled).map { group in
            let name = group.orders.lazy.compactMap { $0.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
            return InvoiceLaunchApplyGroup(id: group.id, issuerID: group.issuerID, name: name ?? InvoiceLaunchApplyPage.unknownDisplay, orders: group.orders)
        }
        let blocked = grouped.filter { !$0.isEnabled }.flatMap(\.orders)
        if !blocked.isEmpty { result.append(InvoiceLaunchApplyGroup(id: "blocked", issuerID: nil, name: "", orders: blocked)) }
        return result
    }
}

@MainActor struct InvoiceLaunchApplyView: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    var onSignIn: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var titleID: Int64?
    @State private var selected = Set<Int64>()
    @State private var choosingTitle = false
    @State private var managingTitles = false
    @State private var addingTitle = false
    @State private var overMax = false
    @State private var submitPhase: CYSubmitPhase = .idle
    @State private var toastMessage: LocalizedStringKey?
    @State private var toastTone: CYToastTone = .warning
    private static let maxOrders = 50
    private var title: InvoiceLaunchTitle? { model.overview?.titles.first { $0.id == titleID } }
    /// Host switches only. A missing read stays hidden. Apply stays off unless the existing permit is on.
    private var applyPage: InvoiceLaunchApplyPage {
        let capability = InvoiceLaunchApplyCapability(readsEnabled: model.overview != nil || model.busy, mutationsEnabled: model.allows(.apply))
        guard let overview = model.overview else {
            return model.busy ? .loading(capability: capability) : .hidden()
        }
        return InvoiceLaunchApplyPage.project(titles: overview.titles, orders: overview.eligibleOrders, unresolved: model.unresolved, capability: capability)
    }
    private var canSubmit: Bool {
        model.allows(.apply) && title != nil && !selected.isEmpty && selected.count <= Self.maxOrders && !overMax
            && model.writeNotice == nil
            && selected.isSubset(of: Set(model.overview?.eligibleOrders.map(\.orderId) ?? []))
    }
    /// The issuer the current selection belongs to (source `_issuerId`).
    private var activeIssuer: Int64? {
        model.overview?.eligibleOrders.first { selected.contains($0.orderId) }?.issuerId
    }
    /// Display-only 总计 of the selected orders (source `total`). Never sent: the request carries ids only.
    /// A missing amount adds nothing, the same as money.wxs turning an empty value into 0.
    private var totalText: String {
        let rows = (model.overview?.eligibleOrders ?? []).filter { selected.contains($0.orderId) }
        var sum = Decimal(0)
        for row in rows {
            if let value = InvoiceLaunchApplyAmount.from(row.amount).literal { sum += value }
        }
        return invoiceLaunchLiveAmount(sum, locale: locale)
    }
    var body: some View {
        // MP invoice-apply (baoming settlement layout): flat sections on the page colour, no cards; 提交申请 sits in
        // the solid bottom bar.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                InvoiceLaunchStateSection(model: model, sessionTitle: "u9cde.invoice.login.apply", onSignIn: onSignIn, loadFailedKey: "applyLoadFailed",
                                          skeletonVariant: .card, skeletonCount: 2)
                if let overview = model.overview, !applyPage.hidden {
                    // Source .set row: 发票抬头 and arrow-right open the title sheet.
                    // MP index.wxss:10-12: 36rpx 700 primary, 40rpx arrow in tertiary; 32rpx above, 24rpx below.
                    Button { choosingTitle = true } label: {
                        HStack {
                            invoiceText("titles")
                                .cyText(.sectionTitle, weight: .bold)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: CYDS.Space.x2)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.allows(.apply))
                    .accessibilityLabel(invoiceText("chooseTitleSheet"))
                    .padding(.top, max(0, CYDS.Space.x4 - (CYDS.Size.touch - MemberVF.rpx(40)) / 2))
                    .padding(.bottom, max(0, CYDS.Space.x3 - (CYDS.Size.touch - MemberVF.rpx(40)) / 2))
                    if let title {
                        // MP index.wxss:14-16 .dz_li_left_name: name and line both 28rpx 700 in --cy-color-text-secondary,
                        // 32rpx apart, 12rpx under the row.
                        Button { choosingTitle = true } label: {
                            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x4) {
                                Text(verbatim: title.titleName)
                                    .cyText(.bodyCompact, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .cyWrapText()
                                Text(verbatim: invoiceTitleLine(title))
                                    .cyText(.bodyCompact, weight: .bold)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .cyWrapText()
                                Spacer(minLength: 0)
                            }
                            .padding(.bottom, MemberVF.rpx(12))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!model.allows(.apply))
                        .accessibilityValue(Text(verbatim: title.titleName))
                    } else {
                        // Source cy-inline-error 还没有发票抬头 · 新增抬头 (FIN-13-3).
                        InvoiceVFInlineNotice(title: invoiceText("noTitles")) {
                            if model.allows(.saveTitle) {
                                Button { addingTitle = true } label: { invoiceVFNoticeAction(invoiceText("addTitle")) }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("invoice.apply.addTitle")
                            }
                        }
                    }
                    if overview.eligibleOrders.isEmpty {
                        // MP: only `cy-empty title="暂无可开票订单"`, with no section title.
                        CYEmptyState(systemImage: "tray", "noOrders", tableName: "InvoiceLaunchUI")
                            .padding(.top, CYDS.Space.x6)
                    } else {
                        ForEach(InvoiceLaunchApplyGroup.make(overview.eligibleOrders)) { group in
                            // MP index.wxss:26-29 .setbox: 80rpx above, 36rpx 700 title 32rpx over flat 24rpx-padded rows.
                            VStack(alignment: .leading, spacing: 0) {
                                groupHeader(group, orders: overview.eligibleOrders)
                                    .padding(.bottom, max(0, CYDS.Space.x4 - (CYDS.Size.touch - MemberVF.rpx(64)) / 2))
                                ForEach(group.orders, id: \.orderId) { order in
                                    orderRow(order, in: overview.eligibleOrders, group: group)
                                }
                            }
                            .padding(.top, max(0, MemberVF.rpx(80) - (CYDS.Size.touch - MemberVF.rpx(64)) / 2))
                        }
                        // Source 开票金额: 已选订单 N 笔 + 总计 (FIN-13-1). MP index.wxss:25 .sec-title 80rpx above, 32rpx below.
                        invoiceText("amount")
                            .cyText(.sectionTitle, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, MemberVF.rpx(80))
                            .padding(.bottom, CYDS.Space.x4)
                        HStack(alignment: .center, spacing: CYDS.Space.x3) {
                            invoiceText("selectedCount")
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: CYDS.Space.x2)
                            Text("selectedCountValue \(selected.count)", tableName: "InvoiceLaunchUI")
                                .cyText(.bodyCompact)
                                .monospacedDigit()
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        .padding(.vertical, CYDS.Space.x3)
                        .accessibilityElement(children: .combine)
                        // MP index.wxss:30-33 .setly_li--total: 24rpx label in secondary, the 56rpx 800 total 12rpx under it.
                        VStack(alignment: .leading, spacing: MemberVF.rpx(12)) {
                            invoiceText("total")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                            Text(verbatim: totalText)
                                .cyText(.display, weight: .heavy, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        .padding(.top, CYDS.Space.x4)
                        .padding(.bottom, CYDS.Space.x3)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("invoice.apply.total")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x4)
        }
        // MP index.wxss:7 page { background: var(--cy-color-bg-page) }: flat, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        // MP .bmbottom: a fixed bar in the page colour; inline notice 16rpx / 32rpx in, 提交申请 32rpx under it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.overview != nil, applyPage.showsApplyAction {
                VStack(spacing: CYDS.Space.x2) {
                    if overMax {
                        // Source 一次最多合并 50 笔订单 · 重新选择 (FIN-13-7).
                        InvoiceLaunchWriteNoticeView(notice: InvoiceLaunchWriteNotice(action: .apply, kind: .tooMany, code: nil), onReselect: reselect)
                    } else if let notice = model.writeNotice, notice.action == .apply {
                        // A refused apply keeps the page and the selection (FIN-13-2).
                        InvoiceLaunchWriteNoticeView(notice: notice, onReselect: reselect)
                    }
                    // MP bmbottom: the inline notice and 提交申请 only; 总计 stays in 开票金额 above.
                    CYSubmitButton(LocalizedStringKey(invoiceString("submit")), phase: submitPhase, kind: .primary, fullWidth: true) {
                        submitApply()
                    }
                    .disabled(!canSubmit).accessibilityIdentifier("invoice.submit")
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x4)
                .padding(.bottom, CYDS.Space.x3)
                .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
            }
        }
        .cyPushedChrome(domain: .player)
        .cyPageTitle(verbatim: invoiceString("apply"))
        .onChange(of: model.identityRevision) { _, _ in titleID = nil; selected = []; choosingTitle = false; submitPhase = .idle; dismiss() }
        .onChange(of: model.overview?.titles) { _, _ in preselectTitle() }
        .onAppear { preselectTitle() }
        .cySheet(isPresented: $choosingTitle) {
            titlePicker
                .themeDomain(.player)
                .cySheet(detents: [.medium, .large])
        }
        .navigationDestination(isPresented: $managingTitles) { InvoiceLaunchTitlesView(model: model, onSignIn: onSignIn) }
        .navigationDestination(isPresented: $addingTitle) { InvoiceLaunchTitleEditor(model: model, title: nil, onSignIn: onSignIn) }
        .onChange(of: scenePhase) { _, phase in
            // Source keeps the chosen orders across hide/show for the same account. Only the sheet closes.
            if phase != .active { choosingTitle = false; submitPhase = .idle }
            else { preselectTitle() }
        }
        .cyToast(message: $toastMessage, tone: toastTone)
    }

    private func submitApply() {
        guard let titleID, canSubmit else { return }
        let intent = InvoiceLaunchApplyIntent(titleID: titleID, selected: selected,
                                              identityRevision: model.identityRevision)
        submitPhase = .working
        Task {
            let ok = await intent.submit(currentRevision: model.identityRevision, operation: { title, orders in
                await model.apply(titleID: title, orderIDs: orders)
            })
            if ok {
                submitPhase = .done
                dismiss()
            } else {
                submitPhase = .failed
                keepValidSelection()
            }
        }
    }

    /// Source picks the default title, else the first one, unless an original request is pending (FIN-13-3).
    private func preselectTitle() {
        guard let titles = model.overview?.titles, !model.unresolved else { return }
        if let titleID, titles.contains(where: { $0.id == titleID }) { return }
        titleID = titles.first(where: \.isDefault)?.id ?? titles.first?.id
    }
    /// Source `reselect`: clear the choice and the notice, then re-read eligible orders.
    private func reselect() {
        selected = []; overMax = false; submitPhase = .idle
        model.dismissWriteNotice()
        Task { await model.refresh() }
    }
    /// After a refused submit keep what is still eligible (source `_chosen` filter in loadOrders).
    private func keepValidSelection() {
        let eligible = Set(model.overview?.eligibleOrders.filter { ($0.issuerId ?? 0) > 0 }.map(\.orderId) ?? [])
        selected = selected.intersection(eligible)
    }

    /// MP index.wxss:27 + 43-45: 开票单位 · name / 暂不可申请 in 36rpx 700 primary, 全选本单位 24rpx regular secondary.
    @ViewBuilder private func groupHeader(_ group: InvoiceLaunchApplyGroup, orders: [InvoiceLaunchOrder]) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            Group {
                if group.blocked { invoiceText("blockedGroup") } else {
                    let name = group.name.isEmpty || group.name == InvoiceLaunchApplyPage.unknownDisplay
                        ? appLocalized("invoice.apply.issuerUnconfigured", locale: locale) : group.name
                    Text("issuerGroup \(name)", tableName: "InvoiceLaunchUI")
                }
            }
            .cyText(.sectionTitle, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            // Source 全选本单位: only for an opened issuer that matches the current selection (FIN-13-4).
            if let issuer = group.issuerID, activeIssuer == nil || activeIssuer == issuer, model.allows(.apply) {
                Button { pickAll(issuer: issuer, orders: orders) } label: {
                    invoiceText("pickAll")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("invoice.pickAll.\(issuer)")
            }
        }
        .frame(minHeight: CYDS.Size.touch)
    }

    private func pickAll(issuer: Int64, orders: [InvoiceLaunchOrder]) {
        if let activeIssuer, activeIssuer != issuer {
            toastTone = .warning
            toastMessage = LocalizedStringKey(MemberPopupCopy.text(InvoiceIssuerSelectionGuard.mixedIssuersMessage, "Orders from different issuers must be applied separately", locale: locale))
            return
        }
        let ids = orders.filter { $0.issuerId == issuer }.map(\.orderId)
        if ids.allSatisfy({ selected.contains($0) }) { selected = []; overMax = false }
        else if ids.count > Self.maxOrders { overMax = true }
        else { selected = Set(ids); overMax = false }
        model.dismissWriteNotice()
    }

    /// Checkbox row (source `aria-role="checkbox"`), dimmed when another issuer or an unopened one blocks it (FIN-13-5).
    private func orderRow(_ order: InvoiceLaunchOrder, in all: [InvoiceLaunchOrder], group: InvoiceLaunchApplyGroup) -> some View {
        let isOn = selected.contains(order.orderId)
        let blocked = group.blocked || (activeIssuer != nil && order.issuerId != activeIssuer)
        // a11y-dt r3: name and amount stack under the checkbox at accessibility sizes so neither is squeezed;
        // the empty checkbox ring uses .secondary (3:1 for a control outline; .tertiary did not reach it).
        let texts = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x3))
        // MP index.wxss:29 + 47: flat rows, 24rpx vertical padding, 24rpx gaps; 20px success / circle icon,
        // 28rpx primary name and amount. No card and no rule between rows.
        return Button { toggle(order, in: all) } label: {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn ? AnyShapeStyle(CYDS.Tone.success) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
                texts {
                    Text(verbatim: orderName(order))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: applyAmount(order))
                        .cyText(.bodyCompact)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                }
            }
            .padding(.vertical, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(blocked ? 0.45 : 1)
        // Blocked rows stay tappable so the tap can explain why (source toast).
        .disabled(!model.allows(.apply))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        // The dimming is visual only: VoiceOver hears the same reason the tap's toast gives.
        .accessibilityHint(blocked ? Text(verbatim: blockedReason(group)) : Text(verbatim: ""))
        .accessibilityIdentifier("invoice.select.\(order.orderId)")
    }

    /// Same copy as the toast a blocked tap shows (unopened issuer, or another issuer already selected).
    private func blockedReason(_ group: InvoiceLaunchApplyGroup) -> String {
        if group.blocked {
            return MemberPopupCopy.text(InvoiceIssuerSelectionGuard.unenabledIssuerMessage, "Issuer not enabled for invoicing yet", locale: locale)
        }
        return MemberPopupCopy.text(InvoiceIssuerSelectionGuard.mixedIssuersMessage, "Orders from different issuers must be applied separately", locale: locale)
    }

    private func toggle(_ order: InvoiceLaunchOrder, in all: [InvoiceLaunchOrder]) {
        if !selected.contains(order.orderId), (order.issuerId ?? 0) > 0, activeIssuer == nil || activeIssuer == order.issuerId,
           selected.count >= Self.maxOrders {
            overMax = true; return
        }
        switch InvoiceIssuerSelectionGuard.toggle(order: order, in: all, currentlySelected: selected) {
        case .updated(let next):
            selected = next; overMax = false
            model.dismissWriteNotice()
        case .rejectedUnenabledIssuer(let msg):
            toastTone = .info
            toastMessage = LocalizedStringKey(MemberPopupCopy.text(msg, "Issuer not enabled for invoicing yet", locale: locale))
        case .rejectedMixedIssuers(let msg):
            toastTone = .warning
            toastMessage = LocalizedStringKey(MemberPopupCopy.text(msg, "Orders from different issuers must be applied separately", locale: locale))
        }
    }

    /// Source `orderTitle · ticketName`. An empty title reads 报名订单.
    private func orderName(_ order: InvoiceLaunchOrder) -> String {
        invoiceLaunchOrderName(order, locale: locale)
    }

    /// Single-choice 选择发票抬头 (Liquid Dark tier: CYPickerSheet). Picking closes the sheet; the footer keeps
    /// 管理发票抬头 (FIN-13-8), and an empty list states 还没有发票抬头.
    private var titlePicker: some View {
        let titles = model.overview?.titles ?? []
        let options: [(id: Int64, title: String, detail: String?)] = titles.map { candidate in
            let line = invoiceTitleLine(candidate)
            return (id: candidate.id, title: candidate.titleName, detail: line.isEmpty ? nil : line)
        }
        return CYPickerSheet(
            title: LocalizedStringKey(invoiceString("chooseTitleSheet")),
            options: options,
            selection: Binding<Int64?>(
                get: { titleID },
                set: { picked in
                    guard model.allows(.apply), let picked else { return }
                    titleID = picked
                    choosingTitle = false
                }),
            onClose: { choosingTitle = false }
        )
        .overlay {
            if titles.isEmpty {
                CYEmptyState(systemImage: "tray", "noTitles", tableName: "InvoiceLaunchUI")
                    .allowsHitTesting(false)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Source footer 管理发票抬头 (FIN-13-8).
            Button {
                choosingTitle = false; managingTitles = true
            } label: {
                Text("manageTitles", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity)
            }
            // MP cy-sheet footer: `cy-btn variant="primary"` 管理发票抬头 (the sheet's only primary).
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("invoice.apply.manageTitles")
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x3)
        }
    }
    private func applyAmount(_ order: InvoiceLaunchOrder) -> String {
        let line = applyPage.lines.first { $0.orderID == order.orderId }
        if line?.amount.literal == nil { return invoiceLaunchLiveAmount(nil, locale: locale) }
        return invoiceLaunchLiveAmount(order.amount, locale: locale)
    }
}
