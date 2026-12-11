import SwiftUI

/// Native `pages/merchant/decor/perks`: standing perk templates (list, add, delete).
/// Writes run only through the injected coordinator; a gated build says "not available yet".
@MainActor struct MerchantPerkTemplatesView: View {
    @Bindable var model: MerchantPerkTemplatesCoordinator
    /// False when the host has no write executor: add and delete are hidden, the list stays readable.
    var writesEnabled = true
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var draft = MerchantPerkTemplateDraft()
    @State private var showingForm = false
    @State private var confirmingDiscard = false
    @State private var pendingDelete: MerchantPerkTemplateRow?
    @State private var validEndEnabled = false
    @State private var validEndDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    /// MC7-21-3: the row whose delete last ran, so a failed delete can be retried in place.
    @State private var lastDeleteID: Int?

    var body: some View {
        content
            .cyPageTitle("merchant.perks.title")
            // pp5: MP `dp-cta` — the receipt line above one bottom 添加权益 primary (was a toolbar button).
            .safeAreaInset(edge: .bottom) {
                if writesEnabled && model.phase == .ready {
                    PP5PerkBottomBar(receipt: receiptKey, disabled: model.isBusy) { openForm() }
                }
            }
            .task { if model.phase == .idle { await model.load() } }
            .refreshable { await model.load() }
            .cySheet(isPresented: $showingForm) {
                formSheet
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
            .cyModalConfirm(
                isPresented: pendingDelete != nil,
                title: appLocalized("merchant.perks.delete.title", locale: locale),
                message: appLocalized("merchant.perks.delete.message", locale: locale),
                consequences: [
                    CYConfirmConsequence(
                        systemImage: "trash",
                        text: MerchantAreaCopy.text("删除后无法恢复；关联的门店或优惠活动需重新配置。", "Cannot be undone; linked stores or perks will need reconfiguration.", locale)
                    )
                ],
                cancelTitle: appLocalized("action.cancel", locale: locale),
                confirmTitle: appLocalized("merchant.perks.delete.confirm", locale: locale),
                isDestructive: true,
                onCancel: { pendingDelete = nil },
                onConfirm: {
                    if let row = pendingDelete {
                        pendingDelete = nil
                        lastDeleteID = row.id
                        Task { await model.delete(id: row.id) }
                    }
                }
            )
            .cyDomainScreen(.merchant)
            // MC7-21-2: the form stays open while saving and closes only on a confirmed save.
            .onChange(of: model.action) { _, action in
                if action == .saved { showingForm = false }
                if action == .deleted { lastDeleteID = nil }
            }
    }

    private var deleteDialogPresented: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .idle, .loading:
            CYSkeleton(variant: .row)
                .padding(CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .cyDomainPageBackground()
                .themeDomain(.merchant)
                .accessibilityIdentifier("merchant.perks.loading")
        case .signedOut:
            CYEmptyState(systemImage: "person.crop.circle.badge.exclamationmark", "merchant.perks.signedOut")
                .cyDomainPageBackground()
                .themeDomain(.merchant)
        case .permissionDenied:
            // pp5: MP cy-empty kind="no-permission" 当前身份不能编辑权益 + 返回.
            CYStateLayout(kind: .generic, title: Text("merchant.perks.permission.mpTitle"),
                          detail: Text("merchant.perks.permission.detail"),
                          primary: (title: "action.back", action: { dismiss() }))
            .cyDomainPageBackground()
            .themeDomain(.merchant)
            .accessibilityIdentifier("merchant.perks.permission")
        case .failed:
            // MC7-21-4: MP title 权益加载失败 above the reason.
            // MC8-21-1: MP cy-error icon="empty-state" → the shared MP empty art above the title.
            CYStateLayout(kind: .failure, title: Text("merchant.perks.failed.title"), detail: Text("merchant.perks.failed.detail"),
                          primary: (title: "action.retry", action: { Task { await model.load() } }), emptyIllustration: .generic)
            .cyDomainPageBackground()
            .themeDomain(.merchant)
            .accessibilityIdentifier("merchant.perks.failed")
        case .ready:
            List {
                if model.action != .idle && receiptKey == nil { Section { actionBanner } }
                if model.refreshing { Section { ProgressView("merchant.perks.refreshing").cyText(.meta) } }
                if model.rows.isEmpty {
                    Section {
                        // Image parity: MP cy-empty kind="empty" → the shared MP empty art (MPAsset.EmptyState via "tray").
                        CYEmptyState(systemImage: "tray", "merchant.perks.empty")
                            .accessibilityIdentifier("merchant.perks.empty")
                    }
                    .listRowBackground(Color.clear)
                }
                // pp5: MP `dp-card` — facts wrap whole, 删除 is a visible link on each card.
                // vf-merchant2 12-11: each perk is its own white 20pt card on the page, 8pt apart (MP `margin-bottom`).
                ForEach(model.rows) { row in
                    PP5PerkCard(row: row, typeKey: typeKey(row.typeIndex), writesEnabled: writesEnabled,
                                deleteDisabled: model.isBusy) { pendingDelete = row }
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: VFM2BDecor.rpx(16), trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .accessibilityActions {
                            if writesEnabled {
                                Button("merchant.perks.delete") { pendingDelete = row }
                            }
                        }
                }
                    .onDelete(perform: rowDeleteAction)
                    .deleteDisabled(model.isBusy)
            }
            .scrollContentBackground(.hidden)
            .cyDomainScreen(.merchant)
            .accessibilityIdentifier("merchant.perks.list")
        }
    }

    @ViewBuilder private var actionBanner: some View {
        switch model.action {
        case .idle: EmptyView()
        case .saving: ProgressView("merchant.perks.saving")
        case .deleting: ProgressView("merchant.perks.deleting")
        case .saved, .deleted: EmptyView()   // pp5: shown as the MP receipt above the bottom CTA
        case .unconfirmed: bannerText("merchant.perks.unconfirmed", tint: CYColor.warningText)
        case .invalid: bannerText("merchant.perks.invalid", tint: CYColor.dangerText)
        case .notAvailableYet: bannerText("merchant.perks.notAvailable", tint: CYColor.textSecondary)
        case .permissionDenied: bannerText("merchant.perks.permission.detail", tint: CYColor.dangerText)
        case .failed:
            if let id = lastDeleteID, writesEnabled, model.rows.contains(where: { $0.id == id }) {
                // pp5: MP cy-inline-error 常备权益暂未删除 + 重试删除.
                Text("merchant.perks.deleteFailed.title").cyText(.bodyMedium).foregroundStyle(CYColor.dangerText)
                bannerText("merchant.perks.actionFailed", tint: CYColor.dangerText)
                // MC7-21-3: 重试删除 re-runs the same row's delete.
                Button("merchantCoop.perks.retryDelete") { Task { await model.delete(id: id) } }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("merchant.perks.retryDelete")
            } else {
                bannerText("merchant.perks.actionFailed", tint: CYColor.dangerText)
            }
        }
    }

    private var receiptKey: LocalizedStringKey? {
        switch model.action {
        case .saved: return "merchant.perks.saved"
        case .deleted: return "merchant.perks.deleted"
        default: return nil
        }
    }

    private func bannerText(_ key: LocalizedStringKey, tint: Color) -> some View {
        HStack {
            Text(key).cyText(.bodyCompact).foregroundStyle(tint)
            Spacer()
            Button("action.close") { model.dismissAction() }.cyText(.meta).frame(minHeight: CYSpacing.minTouchTarget)
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier("merchant.perks.banner")
    }

    private func typeKey(_ index: Int?) -> LocalizedStringKey {
        switch index {
        case 0?: return "merchant.perks.type.gift"
        case 1?: return "merchant.perks.type.coupon"
        case 2?: return "merchant.perks.type.discount"
        default: return "merchant.perks.type.unknown"
        }
    }

    static func yuan(_ value: Decimal) -> String {
        "¥" + MoneyDisplay.plain(value)  // owner decision #9: the one shared money formatter
    }

    private func openForm() {
        lastDeleteID = nil
        draft = MerchantPerkTemplateDraft(); validEndEnabled = false
        model.dismissAction()
        showingForm = true
    }

    private var formSheet: some View {
        NavigationStack {
            // vf-merchant2 12-11: MP `dp-form` — top-labelled subtle input boxes, 23rpx apart, the money and
            // quota / validity fields paired side by side, then the inline error and 保存权益 at the end.
            ScrollView {
                VStack(alignment: .leading, spacing: VFM2BDecor.rpx(23)) {
                    // pp5: MP form order — 权益类型 · 权益名称 · 零售价/成本价 · 可接待份数/有效期 · status · 保存权益.
                    let invalid = invalidFields
                    PP5PerkFormField(label: "merchant.perks.form.type", required: true) {
                        Picker("merchant.perks.form.type", selection: $draft.typeIndex) {
                            Text("merchant.perks.type.gift").tag(0)
                            Text("merchant.perks.type.coupon").tag(1)
                            Text("merchant.perks.type.discount").tag(2)
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .tint(CYColor.textPrimary)
                        .pp5PerkInput()
                    }
                    // MC7-21-5: each invalid field shows its own hint right under it.
                    PP5PerkFormField(label: "merchant.perks.form.label.name", required: true) {
                        TextField("merchant.perks.form.label.name", text: $draft.name, prompt: Text("merchant.perks.form.placeholder.name"))
                            .pp5PerkInput()
                        fieldHint(.name, invalid)
                    }
                    HStack(alignment: .top, spacing: VFM2BDecor.rpx(23)) {
                        PP5PerkFormField(label: "merchant.perks.form.retail", required: true) {
                            TextField("merchant.perks.form.retail", text: $draft.retailValue, prompt: Text("merchant.perks.form.placeholder.amount"))
                                .keyboardType(.decimalPad)
                                .pp5PerkInput()
                            fieldHint(.retailValue, invalid)
                        }
                        PP5PerkFormField(label: "merchant.perks.form.label.cost") {
                            TextField("merchant.perks.form.label.cost", text: $draft.unitCost, prompt: Text("merchant.perks.form.placeholder.amount"))
                                .keyboardType(.decimalPad)
                                .pp5PerkInput()
                            fieldHint(.unitCost, invalid)
                        }
                    }
                    // A picked date (compact picker + clear) needs the full width, so the pair stacks then.
                    let quotaPair = validEndEnabled
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: VFM2BDecor.rpx(23)))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: VFM2BDecor.rpx(23)))
                    quotaPair {
                        PP5PerkFormField(label: "merchant.perks.form.quota", required: true) {
                            TextField("merchant.perks.form.quota", text: $draft.quota, prompt: Text("merchant.perks.form.placeholder.quota"))
                                .keyboardType(.numberPad)
                                .pp5PerkInput()
                            fieldHint(.quota, invalid)
                        }
                        PP5PerkFormField(label: "merchant.perks.form.label.validity") {
                            // MP cy-date-field: an empty 请选择日期 box until a date is picked; the date can be cleared.
                            if validEndEnabled {
                                HStack(spacing: CYSpacing.xs) {
                                    DatePicker("merchant.perks.form.validEnd", selection: $validEndDate, in: MerchantPerkValidityDraft.minimum(now: Date())..., displayedComponents: .date)
                                        .labelsHidden()
                                        .environment(\.timeZone, MerchantPerkValidityDraft.timeZone).environment(\.calendar, MerchantPerkValidityDraft.calendar)
                                    Spacer(minLength: 0)
                                    Button { validEndEnabled = false } label: {
                                        Image(systemName: "xmark.circle.fill").foregroundStyle(CYColor.textTertiary)
                                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("liquid.field.clear"))
                                }
                                .pp5PerkInput()
                                fieldHint(.validEnd, invalid)
                            } else {
                                Button { validEndEnabled = true } label: {
                                    Text("vfm2.perks.pickDate").foregroundStyle(CYColor.textTertiary).pp5PerkInput()
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(Text("merchant.perks.form.hasValidity"))
                            }
                        }
                    }
                    // MC7-21-2: save progress and failures stay inside the open form.
                    formStatus
                    if !model.canWrite(.deleteTemplate(id: 1)) {
                        Text("merchant.perks.notAvailable").cyText(.bodyCompact).foregroundStyle(.secondary)
                    }
                    // pp5: MP bottom primary 保存权益 (was a toolbar confirmation button); MP keeps it at the form's end.
                    CYPillButton("merchant.perks.form.save", style: .primary) { submit() }
                        .disabled(!formReady || model.isBusy)
                        .accessibilityIdentifier("merchant.perks.form.save")
                }
                .padding(.horizontal, VFM2BDecor.pageX)
                .padding(.vertical, VFM2BDecor.rpx(31))
            }
            .scrollDismissesKeyboard(.interactively)
            .cyPageTitle("merchant.perks.form.title")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") {
                        if MerchantPerkTemplateFormPort.isDirty(draft, validEndEnabled: validEndEnabled) { confirmingDiscard = true } else { showingForm = false }
                    }
                }
            }
        }
        .interactiveDismissDisabled(model.isBusy || MerchantPerkTemplateFormPort.isDirty(draft, validEndEnabled: validEndEnabled))
        .cyModalConfirm(
            isPresented: confirmingDiscard,
            title: appLocalized("merchant.perks.discard.title", locale: locale),
            cancelTitle: appLocalized("merchant.perks.discard.keep", locale: locale),
            confirmTitle: appLocalized("merchant.perks.discard.confirm", locale: locale),
            isDestructive: true,
            onCancel: { confirmingDiscard = false },
            onConfirm: {
                confirmingDiscard = false
                showingForm = false
            }
        )
    }

    /// Every field that fails its MP rule (same rules as `MerchantPerkTemplateFormPort.firstInvalidField`, checked one by one).
    private var invalidFields: Set<MerchantPerkTemplateFormPort.Field> {
        guard MerchantPerkTemplateFormPort.isDirty(draft, validEndEnabled: validEndEnabled) else { return [] }
        let validEnd = validEndEnabled ? Self.wire(validEndDate) : ""
        var result: Set<MerchantPerkTemplateFormPort.Field> = []
        var probe = draft
        // Walk the MP guard order: replace each reported field with a known-good value and ask again.
        var end = validEnd
        for _ in 0..<5 {
            guard let field = MerchantPerkTemplateFormPort.firstInvalidField(probe, validEnd: end, now: Date()) else { break }
            result.insert(field)
            switch field {
            case .name: probe.name = "x"
            case .retailValue: probe.retailValue = "1"
            case .unitCost: probe.unitCost = ""
            case .quota: probe.quota = "1"
            case .validEnd: end = ""
            }
        }
        return result
    }

    @ViewBuilder private func fieldHint(_ field: MerchantPerkTemplateFormPort.Field, _ invalid: Set<MerchantPerkTemplateFormPort.Field>) -> some View {
        if invalid.contains(field) {
            Text(LocalizedStringKey("merchant.perks.form.hint." + field.rawValue)).cyText(.meta).foregroundStyle(CYColor.dangerText)
                .accessibilityIdentifier("merchant.perks.form.hint")
        }
    }

    @ViewBuilder private var formStatus: some View {
        switch model.action {
        case .saving:
            ProgressView("merchant.perks.saving").accessibilityIdentifier("merchant.perks.form.saving")
        case .unconfirmed, .failed, .invalid, .permissionDenied:
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                // pp5: MP inline-error title 常备权益保存状态待确认 / 常备权益没有保存 above the reason.
                Text(formErrorTitleKey)
                    .cyText(.bodyMedium)
                    .foregroundStyle(model.action == .unconfirmed ? CYColor.warningText : CYColor.dangerText)
                Text(formStatusKey)
                    .cyText(.bodyCompact)
                    .foregroundStyle(model.action == .unconfirmed ? CYColor.warningText : CYColor.dangerText)
                if model.action == .unconfirmed {
                    Button("merchantCoop.perks.requery") { Task { await model.load() } }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .accessibilityIdentifier("merchant.perks.form.requery")
                } else if model.action != .permissionDenied {
                    Button("merchant.perks.retry") { submit() }
                        .disabled(!formReady || model.isBusy)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .accessibilityIdentifier("merchant.perks.form.retry")
                }
            }
            .accessibilityIdentifier("merchant.perks.form.status")
        default:
            EmptyView()
        }
    }

    private var formErrorTitleKey: LocalizedStringKey {
        if model.action == .unconfirmed { return "merchant.perks.form.error.pending" }
        return "merchant.perks.form.error.notSaved"
    }

    private var formStatusKey: LocalizedStringKey {
        switch model.action {
        case .unconfirmed: return "merchant.perks.unconfirmed"
        case .invalid: return "merchant.perks.invalid"
        case .permissionDenied: return "merchant.perks.permission.detail"
        default: return "merchant.perks.actionFailed"
        }
    }

    private var rowDeleteAction: ((IndexSet) -> Void)? {
        guard writesEnabled else { return nil }
        return { offsets in
            if let index = offsets.first, model.rows.indices.contains(index) { pendingDelete = model.rows[index] }
        }
    }

    private var formReady: Bool {
        var value = draft
        value.validEnd = validEndEnabled ? Self.wire(validEndDate) : ""
        return value.canSave
    }

    private static func wire(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func submit() {
        var value = draft
        value.validEnd = validEndEnabled ? Self.wire(validEndDate) : ""
        lastDeleteID = nil
        Task { await model.save(value) }
    }
}

/// Factory so the host wires the screen without editing the session or composition root.
@MainActor enum MerchantPerkTemplatesFactory {
    static func makeCoordinator(reader: any CoopFlowReading, executor: (any CoopFlowExecuting)?) -> MerchantPerkTemplatesCoordinator {
        MerchantPerkTemplatesCoordinator(reader: reader, executor: executor)
    }
    static func makeView(coordinator: MerchantPerkTemplatesCoordinator) -> some View {
        MerchantPerkTemplatesView(model: coordinator)
    }
}
