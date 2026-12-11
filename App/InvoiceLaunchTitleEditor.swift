import SwiftUI

@MainActor struct InvoiceLaunchTitleEditor: View {
    @ObservedObject var model: InvoiceLaunchPresentation
    let title: InvoiceLaunchTitle?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var type: String
    @State private var name: String
    @State private var tax = ""
    @State private var isDefault: Bool
    @State private var invalid = false
    var onSignIn: (() -> Void)? = nil
    private var screen: InvoiceLaunchTitleEditorScreen {
        let source: InvoiceLaunchTitleEditorSource
        if model.issue == "session" { source = .login }
        else if model.issue == "unavailable" { source = .unavailable }
        else if model.busy, model.overview == nil { source = .loading }
        else if model.issue != nil, model.overview == nil, title != nil { source = .failed }
        else if let titles = model.overview?.titles { source = .titles(titles) }
        else { source = .loading }
        let saved = model.overview?.pending
        let pending: InvoiceLaunchPending? = saved?.kind == .saveTitle ? saved : nil
        return InvoiceLaunchTitleEditorRead.screen(source: source, editingID: title?.id, pending: pending)
    }
    private var saveLocked: Bool {
        if case .unknown = screen { return true }
        return false
    }
    /// MP `formReady`: the form (and its 保存 bar) shows only once the saved titles were read for this account;
    /// before that the page is the skeleton, the load failure or the signed-out / unavailable state (R11 F-7).
    private var formReady: Bool {
        guard model.overview != nil else { return false }
        switch screen {
        case .ready, .unknown: return true
        case .loading, .empty, .error: return false
        }
    }
    private var taxError: String? {
        if tax.contains("*"), !InvoiceLaunchTitleRules.isValidTax(tax) {
            return invoiceString("taxInvalid")
        }
        return nil
    }

    init(model: InvoiceLaunchPresentation, title: InvoiceLaunchTitle?, onSignIn: (() -> Void)? = nil) {
        self.model = model; self.title = title; self.onSignIn = onSignIn
        _type = State(initialValue: title?.titleType ?? "COMPANY")
        _name = State(initialValue: title?.titleName ?? "")
        _isDefault = State(initialValue: title?.isDefault ?? false)
        // Masked tax projection is display-only and must never enter an editable draft.
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                InvoiceLaunchStateSection(model: model, sessionTitle: "u9cde.invoice.login.titles", onSignIn: onSignIn, loadFailedKey: "titlesLoadFailed",
                                          skeletonVariant: .formSection, skeletonCount: 2)
                // MP `cy-error load-failure` 发票抬头加载失败 · 重试: the edited title is not among the saved titles.
                // The form stays hidden so a save can never turn into a new title.
                if case .error = screen, model.issue == nil, !model.busy {
                    CYEmptyState(systemImage: "exclamationmark.circle", "titlesLoadFailed", tableName: "InvoiceLaunchUI",
                                 actionTitle: "retry", actionIdentifier: "invoice.title.reload",
                                 action: { Task { await model.refresh() } })
                }

                if formReady {
                    // MP index.wxss:4-8 (pages/addressinfo form): 1rpx --cy-border-line rule on top, 32rpx padding plus
                    // 32rpx per row; each row is a 168rpx label column and a 100rpx-tall control with a 1rpx rule below.
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        formRow("titleType", required: true) {
                            // MP index.wxss:13-15 .inv-seg: two 64rpx pills 16rpx apart, 0 32rpx padding, 24rpx text,
                            // --cy-color-bg-surface-subtle / secondary text, on = action-primary.
                            HStack(spacing: CYDS.Space.x2) {
                                typePill("COMPANY")
                                typePill("PERSONAL")
                            }
                        }

                        formRow("titleName", required: true) {
                            TextField(invoiceString("titleName"), text: $name,
                                      prompt: Text(verbatim: appLocalized("invoice.title.namePlaceholder", locale: locale)))
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text2)
                                .accessibilityHint(Text("participant.form.required"))
                                .accessibilityIdentifier("invoice.title.name")
                        }

                        if type == "COMPANY" {
                            // The label stays 税号. Editing asks again in the placeholder (重新填写完整税号).
                            formRow("taxNo", required: true) {
                                TextField(invoiceString("taxNo"), text: $tax,
                                          prompt: Text(verbatim: title == nil ? appLocalized("invoice.title.taxPlaceholder", locale: locale) : invoiceString("taxNo.reenter")))
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled()
                                    .privacySensitive()
                                    .accessibilityHint(Text("participant.form.required"))
                                    .accessibilityIdentifier("invoice.title.tax")
                            }
                            if let taxError {
                                // MP cy-inline-error kind="field": 22rpx danger text under the field.
                                Text(verbatim: taxError)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("invoice.title.taxHint")
                            }
                        }

                        // MP invoice-title-edit ends the form at 设为默认: no masked-tax line and no 必填 footer.
                        formRow("setDefault", required: false) {
                            Toggle(isOn: $isDefault) { invoiceText("setDefault") }
                                .labelsHidden()
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .padding(.top, CYDS.Space.x4 + CYDS.Space.x4)
                    .overlay(alignment: .top) {
                        Rectangle().fill(MemberVF.rgba(255, 255, 255, 0.16)).frame(height: MemberVF.rpx(1))
                    }
                    .disabled(!model.allows(.saveTitle) || saveLocked)
                }

                // MP index.wxss:9 .address-save-state: the inline notices sit after the form, 32rpx above the footer.
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    if saveLocked, !model.unresolved {
                        // MP address-save-state sits after the form (K50 invoice-title-edit). R7-MEM-14-1: shown only when the shared state section is not already stating it.
                        // Source 保存结果未确认 · 确认前请勿重复保存. The request number is never shown (FIN-15-2).
                        InvoiceVFInlineNotice(title: invoiceText("write.save.unknown"), sub: invoiceText("write.save.unknown.sub"))
                            .accessibilityIdentifier("invoice.title.pendingRequest")
                    }

                    if invalid {
                        Label {
                            invoiceText("notSaved")
                        } icon: {
                            Image(systemName: "exclamationmark.circle")
                                .accessibilityHidden(true)
                        }
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                    }

                    // A server refusal keeps the form and says why: 发票抬头未保存 · reason · 重试 (FIN-15-3).
                    // MP cy-inline-error kind="error": danger-soft fill, radius 24rpx, the 重试 action trailing.
                    if let notice = model.writeNotice, notice.action == .saveTitle, notice.kind != .unknown {
                        HStack(alignment: .center, spacing: CYDS.Space.x3) {
                            InvoiceLaunchWriteNoticeView(notice: notice)
                            Button(action: saveTitle) {
                                invoiceVFNoticeAction(Text("retry", tableName: "InvoiceLaunchUI"))
                            }
                            .buttonStyle(.plain)
                            .disabled(saveLocked || model.busy || !InvoiceLaunchTitleRules.canSubmit(type: type, name: name, tax: tax))
                            .accessibilityIdentifier("invoice.title.retry")
                        }
                        .padding(.vertical, CYDS.Space.x2)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CYDS.Tone.danger.opacity(0.14), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    }
                }
                .padding(.top, CYDS.Space.x4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.bottom, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        // MP page: the flat --cy-color-bg-page, no ambient glow.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        // MP cy-footer-bar with the one 保存 primary: solid page-colour bar, 24rpx / page-x padding.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // MP keeps 保存 on screen while a save is unconfirmed and only disables it (`disabled="{{!canSubmit || titlePending}}"`).
            // A write in flight spins in place.
            if formReady, model.allows(.saveTitle) || saveLocked {
                Button(action: saveTitle) {
                    Text("save", tableName: "InvoiceLaunchUI")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, busy: model.busy))
                .disabled(saveLocked || model.busy || !InvoiceLaunchTitleRules.canSubmit(type: type, name: name, tax: tax))
                .accessibilityIdentifier("invoice.title.save")
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
            }
        }
        .cyPushedChrome(domain: .player)
        // MP invoice-title-edit: `cy-page-title title="发票抬头"` for both new and edit.
        .cyPageTitle(verbatim: invoiceString("titles"))
        // A deep link lands here first: read the titles so the form, permits and a pending save are known.
        .task { if model.overview == nil { await model.refresh() } }
        .onChange(of: type) { _, _ in tax = "" }
        // Source limits: 抬头名称 100, 税号 20 (FIN-15-4).
        .onChange(of: name) { _, value in if value.count > 100 { name = String(value.prefix(100)) } }
        .onChange(of: tax) { _, value in if value.count > 20 { tax = String(value.prefix(20)) } }
        // An unconfirmed save clears the tax number (source unknown path). A background trip keeps the draft (L09-038).
        .onChange(of: model.writeNotice) { _, notice in
            if notice?.action == .saveTitle, notice?.kind == .unknown { tax = "" }
        }
        .onChange(of: model.identityRevision) { _, _ in tax = ""; name = ""; dismiss() }
        .onDisappear { tax = ""; name = "" }
    }

    /// One MP `.add_li` row: the label column (168rpx, 28rpx, required star in danger) and the 100rpx control.
    private func formRow<Control: View>(_ key: String, required: Bool, @ViewBuilder control: () -> Control) -> some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(spacing: CYDS.Space.x1) {
                Text(verbatim: invoiceString(key))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                if required {
                    Text(verbatim: "*")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityHidden(true)
                }
            }
            .padding(.trailing, CYDS.Space.x2)
            .frame(minWidth: MemberVF.rpx(168), alignment: .leading)
            // The control carries the field's name for VoiceOver.
            .accessibilityHidden(true)
            control()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: MemberVF.rpx(100))
        .overlay(alignment: .bottom) {
            Rectangle().fill(MemberVF.rgba(255, 255, 255, 0.16)).frame(height: MemberVF.rpx(1))
        }
    }

    /// MP `.inv-seg__item`: 单位 / 个人 radio pill.
    private func typePill(_ value: String) -> some View {
        let isOn = type == value
        return Button { type = value } label: {
            Text(verbatim: invoiceString(value))
                .cyText(.label, weight: .regular)
                .foregroundStyle(isOn ? CYDS.Tone.onAccent : CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: MemberVF.rpx(64))
                .background(isOn ? CYDS.Tone.accent : MemberVF.rgba(20, 20, 22), in: Capsule())
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: invoiceString("titleType") + appLocalized("i18nR3.clauseSeparator", locale: locale) + invoiceString(value)))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func saveTitle() {
        do {
            let draft = try InvoiceLaunchTitleRules.draft(id: title?.id, type: type,
                name: name, tax: tax, isDefault: isDefault)
            invalid = false
            Task { if await model.save(draft) { tax = ""; dismiss() } }
        } catch { invalid = true }
    }
}
