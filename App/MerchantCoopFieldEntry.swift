import SwiftUI

/// Mounted only by the existing three coopField calls. No reader or writer is installed here.
@MainActor struct MerchantCoopFieldEntry: View {
    @ObservedObject var document: MerchantOperationsViewModel
    @Binding var route: MerchantCoopFieldSession?
    let fieldID: String
    /// pq-merchant 12-10: MP coop-setting rows are read-only (no arrow, no tap) until 编辑.
    var readOnly: Bool = false
    @Environment(\.scenePhase) private var scenePhase
    private var editable: Bool { MerchantCoopFieldSession.canOpen(document) }
    var body: some View {
        Group {
            if let field = MerchantCoopField(rawValue: fieldID) {
                Button {
                    guard scenePhase == .active, route == nil else { return }
                    route = .init(document: document, field: field)
                } label: {
                    if field == .demand { demandBox(field) } else { cell(field) }
                }.buttonStyle(.plain).disabled(!editable || readOnly)
                    .accessibilityIdentifier("merchant.coopField.open." + field.rawValue)
            }
        }
    }
    /// vf-merchant2 12-11: MP coop-setting `dc-fields` cy-cell — 13pt label in a 192rpx column, 12pt tertiary value
    /// right-aligned, chevron only while editing, 54pt tall with the 16pt card inset.
    private func cell(_ field: MerchantCoopField) -> some View {
        HStack(alignment: .center, spacing: VFM2BDecor.cellGap) {
            Text(LocalizedStringKey(field.titleKey))
                .font(.footnote)
                .foregroundStyle(CYColor.textPrimary)
                .frame(minWidth: VFM2BDecor.rpx(192), alignment: .leading)
            Spacer(minLength: 0)
            if editable, case .cooperation(let settings) = document.coordinator.draft {
                let value = field.value(in: settings)
                // pq-merchant 12-10: MP coop-setting row values — 「N 人」 and the per-field 填写… placeholders.
                Group {
                    if value.isEmpty { Text(LocalizedStringKey(Self.placeholderKey(field))) }
                    else if field == .capacity { Text("pqm.coop.capacityValue \(value)") }
                    else { Text(verbatim: value).lineLimit(2) }
                }
                .font(.caption)
                .foregroundStyle(CYColor.textTertiary)
                .multilineTextAlignment(.trailing)
            }
            if !readOnly {
                Image(systemName: "chevron.right").font(.footnote.weight(.medium))
                    .foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, VFM2BDecor.cellPadX)
        .frame(minHeight: VFM2BDecor.cellHeight)
        .contentShape(Rectangle())
    }
    /// MP `.dc-textarea.cs-demand`: the 合作诉求 text (or 想要什么样的合作) in a 200rpx subtle box, 23rpx radius and
    /// padding, 13pt type; tappable only while editing.
    private func demandBox(_ field: MerchantCoopField) -> some View {
        Group {
            if editable, case .cooperation(let settings) = document.coordinator.draft, !field.value(in: settings).isEmpty {
                Text(verbatim: field.value(in: settings))
            } else {
                Text(LocalizedStringKey(Self.placeholderKey(field)))
            }
        }
        .font(.footnote)
        .foregroundStyle(CYColor.textPrimary)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(VFM2BDecor.rpx(23))
        .frame(minHeight: VFM2BDecor.rpx(200), alignment: .topLeading)
        .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2BDecor.rpx(23), style: .continuous))
        .contentShape(Rectangle())
    }
    static func placeholderKey(_ field: MerchantCoopField) -> String {
        switch field {
        case .capacity: return "pqm.coop.capacityPlaceholder"
        case .availableTime: return "pqm.coop.availableTimePlaceholder"
        case .demand: return "pqm.coop.demandPlaceholder"
        }
    }
}

/// Stable editor presentation boundary; lazy rows never retire this route.
@MainActor struct MerchantCoopFieldStablePresentation: ViewModifier {
    @ObservedObject var document: MerchantOperationsViewModel
    @Binding var route: MerchantCoopFieldSession?
    @Environment(\.scenePhase) private var scenePhase
    private var editable: Bool { MerchantCoopFieldSession.canOpen(document) }
    func body(content: Content) -> some View {
        let shownID = route?.id
        content.background {
            Color.clear.frame(width: 0, height: 0)
        .cySheet(item: Binding(get: { route }, set: { value in
            if value == nil, let shownID { close(shownID) }
        })) { selected in
            MerchantCoopFieldSheet(session: selected) { close(selected.id) }
                .cyDomainSheet(detents: [.half, .full])
        }
                .id(route?.id)
        }
        .onChange(of: document.revision) { _, _ in if route?.isCurrent == false { retire() } }
        .onChange(of: document.coordinator.draftIdentity) { _, _ in retire() }
        .onChange(of: document.coordinator.reader.scope) { _, _ in retire() }
        .onChange(of: editable) { _, value in if !value { retire() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { retire() } }
        .onDisappear { retire() }
    }
    private func close(_ id: UUID) { guard route?.id == id else { return }; retire() }
    private func retire() { route?.cancel(); route = nil }
}

@MainActor private struct MerchantCoopFieldSheet: View {
    @ObservedObject var session: MerchantCoopFieldSession
    let close: () -> Void
    @Environment(\.locale) private var locale
    private var text: Binding<String> { .init(get: { session.buffer.value }, set: { _ = session.update($0) }) }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if session.buffer.field == .demand {
                        TextEditor(text: text).frame(minHeight: 160)
                            .accessibilityLabel(Text(LocalizedStringKey(session.buffer.field.titleKey)))
                            .accessibilityIdentifier("merchant.coopField.input")
                    } else {
                        TextField(LocalizedStringKey(session.buffer.field.titleKey), text: text)
                            .keyboardType(session.buffer.field == .capacity ? .numberPad : .default)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityIdentifier("merchant.coopField.input")
                    }
                    Text("\(session.buffer.value.utf16.count) / \(session.buffer.field.limit)")
                        .cyText(.meta).monospacedDigit().foregroundStyle(.secondary)
                    if let key = session.buffer.issueKey {
                        Text(LocalizedStringKey(key)).foregroundStyle(.secondary).accessibilityIdentifier("merchant.coopField.issue")
                    }
                }
                Section {
                    // pq-merchant 12-10: MP field sheet button 完成 (applies to the page form, not saved yet).
                    Button("merchant.done") { if session.apply() { close() } }
                        .disabled(!session.canApply).accessibilityIdentifier("merchant.coopField.apply")
                }
            }.disabled(!session.isCurrent || session.asksDiscard)
                .appNavigationTitle(key: session.buffer.field.titleKey).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { if session.requestClose() { close() } }
                        .accessibilityIdentifier("merchant.coopField.cancel")
                } }
        }
        .privacySensitive()
        .interactiveDismissDisabled(session.buffer.isDirty || session.asksDiscard)
        // Explicit buttons settle the decision; framework dismissal cannot consume it before its button callback.
        .cyModalConfirm(
            isPresented: session.asksDiscard,
            title: appLocalized("merchant.coopField.discardTitle", locale: locale),
            message: appLocalized("merchant.coopField.discardBody", locale: locale),
            cancelTitle: appLocalized("merchant.coopField.keepEditing", locale: locale),
            confirmTitle: appLocalized("merchant.coopField.discard", locale: locale),
            isDestructive: true,
            cancelIdentifier: "merchant.coopField.keepEditing",
            confirmIdentifier: "merchant.coopField.discard",
            onCancel: { session.keepEditing() },
            onConfirm: { if session.discard() { close() } }
        )
    }
}
