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
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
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
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            HStack(spacing: 4) {
                                Text(verbatim: invoiceString("titleType"))
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.text)
                                Text(verbatim: "*")
                                    .cyText(.body)
                                    .foregroundStyle(CYDS.Tone.danger)
                                    .accessibilityHidden(true)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(Text(verbatim: invoiceString("titleType")))
                            CYSegmented(
                                [
                                    CYSegment("COMPANY", verbatim: invoiceString("COMPANY")),
                                    CYSegment("PERSONAL", verbatim: invoiceString("PERSONAL"))
                                ],
                                selection: $type
                            )
                        }

                        CYField(
                            label: invoiceString("titleName"),
                            placeholder: appLocalized("invoice.title.namePlaceholder", locale: locale),
                            text: $name,
                            isRequired: true,
                            maxLength: 100
                        )
                        .accessibilityHint(Text("participant.form.required"))
                        .accessibilityIdentifier("invoice.title.name")

                        if type == "COMPANY" {
                            // The label stays 税号. Editing asks again in the placeholder (重新填写完整税号).
                            CYField(
                                label: invoiceString("taxNo"),
                                placeholder: title == nil ? appLocalized("invoice.title.taxPlaceholder", locale: locale) : invoiceString("taxNo.reenter"),
                                text: $tax,
                                isRequired: true,
                                maxLength: 20,
                                errorText: taxError
                            )
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .privacySensitive()
                            .accessibilityIdentifier("invoice.title.tax")
                            .overlay {
                                if taxError != nil {
                                    Color.clear
                                        .allowsHitTesting(false)
                                        .accessibilityIdentifier("invoice.title.taxHint")
                                }
                            }
                        }

                        // MP invoice-title-edit ends the form at 设为默认: no masked-tax line and no 必填 footer.
                        Toggle(isOn: $isDefault) {
                            invoiceText("setDefault")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x3)
                        .frame(minHeight: 58)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    }
                    .disabled(!model.allows(.saveTitle) || saveLocked)
                }

                if saveLocked, !model.unresolved {
                    // MP address-save-state sits after the form (K50 invoice-title-edit). R7-MEM-14-1: shown only when the shared state section is not already stating it.
                    // Source 保存结果未确认 · 确认前请勿重复保存. The request number is never shown (FIN-15-2).
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        invoiceText("write.save.unknown")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                        invoiceText("write.save.unknown.sub")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .accessibilityIdentifier("invoice.title.pendingRequest")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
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
                    .padding(.horizontal, CYDS.Space.x1)
                }

                // A server refusal keeps the form and says why: 发票抬头未保存 · reason · 重试 (FIN-15-3).
                if let notice = model.writeNotice, notice.action == .saveTitle, notice.kind != .unknown {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        InvoiceLaunchWriteNoticeView(notice: notice)
                        Button(action: saveTitle) {
                            Text("retry", tableName: "InvoiceLaunchUI").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .disabled(saveLocked || model.busy || !InvoiceLaunchTitleRules.canSubmit(type: type, name: name, tax: tax))
                        .accessibilityIdentifier("invoice.title.retry")
                    }
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        .cyLiquidCanvas()
        .cyBottomCTA {
            // MP keeps 保存 on screen while a save is unconfirmed and only disables it (`disabled="{{!canSubmit || titlePending}}"`).
            // Liquid Dark: the one white primary rides the keyboard; a write in flight spins in place.
            if formReady, model.allows(.saveTitle) || saveLocked {
                Button(action: saveTitle) {
                    Text("save", tableName: "InvoiceLaunchUI")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, busy: model.busy))
                .disabled(saveLocked || model.busy || !InvoiceLaunchTitleRules.canSubmit(type: type, name: name, tax: tax))
                .accessibilityIdentifier("invoice.title.save")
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

    private func saveTitle() {
        do {
            let draft = try InvoiceLaunchTitleRules.draft(id: title?.id, type: type,
                name: name, tax: tax, isDefault: isDefault)
            invalid = false
            Task { if await model.save(draft) { tax = ""; dismiss() } }
        } catch { invalid = true }
    }
}
