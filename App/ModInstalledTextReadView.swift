import SwiftUI

/// An installed native text/choice receipt is only a reference; the factory needs a separate read grant.
@MainActor struct ModInstalledTextReadEntry: View {
    let makeReader: @MainActor () -> ModInstalledTextReader?
    @State private var reader: ModInstalledTextReader?
    @State private var visible = false
    @State private var unavailable = false
    @Environment(\.locale) private var locale
    private var entryTitle: String { appLocalized("modInstalledText.entry", locale: locale) }
    private var unavailableCopy: String { appLocalized("modInstalledText.entryUnavailable", locale: locale) }
    private var presented: Binding<ModInstalledTextReader?> {
        let expected = reader?.id
        return Binding(get: { reader?.id == expected ? reader : nil }, set: { replacement in
            guard reader?.id == expected else { return }
            if reader?.id != replacement?.id { reader?.retire() }
            reader = replacement
        })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            CYPillButton(verbatim: entryTitle, style: .secondary, systemImage: "text.book.closed") {
                guard visible, reader == nil else { return }
                guard let captured = makeReader() else { unavailable = true; return }
                unavailable = false; reader = captured
            }
            .accessibilityIdentifier("modInstalledText.entry")
            .accessibilityLabel(Text(verbatim: entryTitle))
            if unavailable {
                CYNoteBanner(text: Text(verbatim: unavailableCopy), symbol: "lock.slash", tone: .warning)
            }
        }
        .onAppear { visible = true }
        .onDisappear { visible = false; reader?.retire(); reader = nil }
        .cySheet(item: presented) { captured in
            Group {
                ModInstalledTextReadView(reader: captured) {
                    captured.retire(); guard reader === captured else { return }; presented.wrappedValue = nil
                }.id(captured.id)
            }
            .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }
}

@MainActor private struct ModInstalledTextReadView: View {
    let reader: ModInstalledTextReader
    let onClose: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @State private var installed = true
    @State private var retry: Task<Void, Never>?
    private func t(_ key: String) -> String { appLocalized(String.LocalizationValue("modInstalledText." + key), locale: locale) }
    var body: some View {
        NavigationStack {
            Cloud25Screen(title: t("title"), seed: reader.installation.requestId, symbol: "text.book.closed") {
                CYInfoCard {
                    Text(verbatim: t("scope"))
                        .cyText(.body).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                }
                if phase != .active {
                    CYEmptyState(systemImage: "lock", LocalizedStringKey(stringLiteral: t("hidden")))
                } else if reader.loading {
                    CYSkeleton(label: "cy.state.loading")
                } else if let value = reader.content, reader.available {
                    identity(value)
                    protected(value)
                    terms(value)
                } else {
                    CYEmptyState(
                        systemImage: "exclamationmark.triangle",
                        LocalizedStringKey(stringLiteral: t("failed")),
                        actionTitle: LocalizedStringKey(stringLiteral: t("retry")),
                        actionStyle: .primary,
                        kind: .failure,
                        action: {
                            retry?.cancel()
                            retry = Task { await reader.reload() }
                        }
                    )
                    .disabled(!reader.available)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button(t("close")) { reader.retire(); retry?.cancel(); onClose() }
                    .accessibilityLabel(Text(verbatim: t("close")))
            } }
        }
        .privacySensitive()
        .task(id: phase) {
            guard phase == .active else { reader.suspend(); return }
            await reader.reload()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard !Task.isCancelled, reader.refreshVisiblePermission() else { return }
            }
        }
        .onChange(of: phase) { _, next in if next != .active { reader.suspend(); retry?.cancel() } }
        .onDisappear { reader.retire(); retry?.cancel() }
    }

    private func identity(_ value: ModInstalledTextRead) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            CYImageCard(
                verbatim: Cloud25Copy.value(value.moduleId),
                fallback: LocalizedStringKey(stringLiteral: "—"),
                meta: Cloud25Copy.value(value.releaseId)
            )
            CYInfoCard {
            Cloud25Header(title: t("identity.header"))
            CYFactRow(label: Text(verbatim: t("identity.version")), value: Cloud25Copy.value(value.releaseId))
            #if DEBUG
            CYFactRow(label: Text(verbatim: "requestId"), value: Cloud25Copy.value(value.requestId))
            CYFactRow(label: Text(verbatim: "licenseId"), value: Cloud25Copy.value(value.licenseId))
            CYFactRow(label: Text(verbatim: "draftId"), value: String(value.draftId))
            Text(verbatim: Cloud25Copy.value(value.contentHash)).cyText(.meta).monospaced().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Text(verbatim: Cloud25Copy.value(value.bindingHash)).cyText(.meta).monospaced().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            #endif
            }
        }
    }

    private func protected(_ value: ModInstalledTextRead) -> some View {
        CYInfoCard {
            Cloud25Header(title: t("text.header"))
            Picker(t("text.picker"), selection: $installed) {
                Text(verbatim: t("text.installed")).tag(true)
                Text(verbatim: t("text.purchased")).tag(false)
            }
            .cyAdaptiveSegmented()
            .frame(minHeight: CYSpacing.minTouchTarget)
            if let fields = try? value.fields(installed: installed) {
                ForEach(ModInstalledTextRead.fieldNames, id: \.self) { name in
                    if let text = fields[name] {
                        DisclosureGroup {
                            Text(verbatim: text).cyText(.body).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                        } label: {
                            Text(LocalizedStringKey("modInstallation.field." + name), tableName: "ModInstallation")
                                .cyText(.cardTitle)
                        }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                    }
                }
            }
        }
    }

    private func terms(_ value: ModInstalledTextRead) -> some View {
        CYInfoCard {
            Cloud25Header(title: t("terms.header"))
            CYFactRow(label: Text(verbatim: t("terms.version")), value: Cloud25Copy.value(value.termsVersion))
            #if DEBUG
            Text(verbatim: Cloud25Copy.value(value.termsHash)).cyText(.meta).monospaced().textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            #endif
            CYFactRow(label: Text(verbatim: t("terms.duration")), value: Cloud25Copy.value(value.useDuration))
            CYFactRow(label: Text(verbatim: t("terms.updates")), value: Cloud25Copy.value(value.updatePolicy))
            CYFactRow(label: Text(verbatim: t("terms.redistribution")), value: Cloud25Copy.value(value.redistribution))
            ForEach(value.allowedRegions, id: \.self) { region in
                CYStatusChip(verbatim: Cloud25Copy.value(region), tone: .neutral, systemImage: "globe")
                    .accessibilityLabel(Text(verbatim: Cloud25Copy.value(region)))
            }
            Text(verbatim: t("terms.note"))
                .cyText(.meta).foregroundStyle(CYColor.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
