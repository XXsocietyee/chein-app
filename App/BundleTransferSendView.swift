import SwiftUI

/// IWP-8c sender screen. Unmounted: no route, entry, lease or composition references it.
/// The one-time code is shown from the model's in-memory value only; this view keeps no copy of it
/// (no @State / @SceneStorage / @AppStorage), and leaving the screen asks the model to discard it.
@MainActor struct BundleTransferSendView: View {
    @ObservedObject var model: BundleTransferSendModel
    let registrationID: FreeExploreLaunchID
    @State private var phone = ""
    @State private var channel: BundleTransferChannel = .inApp
    @State private var confirming = false
    @Environment(\.locale) private var locale
    private let table = "BundleCommerce"
    private func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }

    var body: some View {
        // Native r2: an inset-grouped Form with a system inline title; the CTA stays sticky.
        Form {
            phaseBody
                .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .cyTransparentEdgeNav()
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomAction }
        .navigationTitle(Text(verbatim: screenTitle))
        .navigationBarTitleDisplayMode(.inline)
        .themeDomain(.player)
        .cyAnimation(value: model.phase)
        .cyHaptic(.success, trigger: model.phase, where: Self.transferShown)
        .cyDialogSheet(Text(LocalizedStringKey("transfer.confirm.title"), tableName: table),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button(role: .destructive) {
                let number = phone, selected = channel
                Task { await model.confirm(phone: number, channel: selected) }
            } label: { text("transfer.confirm.action") }
        } message: { text("transfer.confirm.message") }
        .task { await model.loadPreview(registrationID: registrationID) }
        .onDisappear { model.leave() }
    }

    /// Page title. Catalog key `ui.cloud05.transfer.title` (docs/release/ui-strings-cloud-05.json).
    /// A missing catalog entry shows the bilingual copy, never the dotted key.
    private var screenTitle: String {
        Cloud05Copy.resolved("ui.cloud05.transfer.title", en: "Transfer a bundle", zh: "转赠套餐", locale: locale)
    }

    @ViewBuilder private var phaseBody: some View {
        switch model.phase {
        case .idle, .loadingPreview:
            Section {
                CYSkeleton(variant: .formSection, labelText: text("transfer.loading"))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("bundleTransfer.loading")
            }
        case .unavailable:
            Section { unavailable("arrow.triangle.2.circlepath", "transfer.unavailable", identifier: "bundleTransfer.unavailable") }
        case .ineligible:
            Section { unavailable("exclamationmark.triangle", "transfer.ineligible", identifier: "bundleTransfer.ineligible") }
        case .ready(let preview):
            readyBody(preview)
        case .sending:
            Section { progressRow("transfer.sending") }
        case .shown:
            codeBody
        case .recovered:
            recoveredBody
        case .revoked:
            if let state = model.display { Section { stateChip(state) } }
        case .outcomeUnknown:
            Section {
                text("transfer.unknown")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .failed(let code):
            Section {
                unavailable("exclamationmark.triangle", "transfer.error", identifier: "bundleTransfer.error")
            } footer: {
                if let message = code.flatMap(Cloud05Copy.readable) { Text(verbatim: message) }
            }
        }
    }

    private func unavailable(_ symbol: String, _ key: String, identifier: String) -> some View {
        ContentUnavailableView {
            Label {
                text(key).accessibilityIdentifier(identifier)
            } icon: {
                Image(systemName: symbol)
            }
        }
    }

    private func progressRow(_ key: String) -> some View {
        HStack(spacing: CYSpacing.sm) {
            ProgressView()
            text(key)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text(key))
    }

    @ViewBuilder private func readyBody(_ preview: BundleTransferPreview) -> some View {
        let impact = preview.impactLines.compactMap(Cloud05Copy.readable)
        if !impact.isEmpty {
            Section {
                ForEach(Array(impact.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                text("transfer.impact")
            }
        }
        Section {
            TextField(text: $phone) { text("transfer.phone") }
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .privacySensitive()
        } header: {
            text("transfer.phone")
        }
        if preview.offersSMS {
            Section {
                Picker(selection: $channel) {
                    text("transfer.channel.inApp").tag(BundleTransferChannel.inApp)
                    text("transfer.channel.sms").tag(BundleTransferChannel.sms)
                } label: { text("transfer.channel") }
                .cyAdaptiveSegmented()
                .accessibilityLabel(text("transfer.channel"))
            } header: {
                text("transfer.channel")
            }
        }
    }

    private var codeBody: some View {
        Section {
            if let code = model.oneTimeCode {
                Text(verbatim: code.reveal())
                    .cyText(.dataXL)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("bundleTransfer.code")
                    .accessibilityLabel(text("transfer.claim.code"))
                    .accessibilityValue(Text(verbatim: code.reveal()))
                    .privacySensitive()
            } else {
                text("transfer.code.unavailable")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("bundleTransfer.code")
            }
            if let state = model.display { stateChip(state) }
        } footer: {
            text("transfer.code.once")
        }
    }

    private var recoveredBody: some View {
        Section {
            text("transfer.code.unavailable")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let state = model.display { stateChip(state) }
        }
    }

    @ViewBuilder private var bottomAction: some View {
        switch model.phase {
        case .ready:
            Button { confirming = true } label: {
                Label { text("transfer.confirm") } icon: { Image(systemName: "paperplane.fill") }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .disabled(phone.isEmpty)
            .accessibilityLabel(text("transfer.confirm"))
            .padding(.horizontal)
            .padding(.vertical, CYSpacing.sm)
            // G11 §6.3: the page primary floats; no bar or background behind it.
        case .shown, .recovered:
            Button(role: .destructive) { Task { await model.revoke() } } label: {
                text("transfer.revoke").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.destructive))
            .accessibilityLabel(text("transfer.revoke"))
            .padding(.horizontal)
            .padding(.vertical, CYSpacing.sm)
            // G11 §6.3: the page primary floats; no bar or background behind it.
        case .outcomeUnknown:
            Button { Task { await model.recover() } } label: {
                Label { text("transfer.recover") } icon: { Image(systemName: "arrow.clockwise") }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityLabel(text("transfer.recover"))
            .padding(.horizontal)
            .padding(.vertical, CYSpacing.sm)
            // G11 §6.3: the page primary floats; no bar or background behind it.
        default:
            EmptyView()
        }
    }

    private func stateChip(_ state: BundleTransferDisplayState) -> some View {
        let key: String
        let tone: CYStatusTone
        let symbol: String
        switch state {
        case .sent: key = "transfer.state.sent"; tone = .info; symbol = "paperplane.fill"
        case .pending: key = "transfer.state.pending"; tone = .warning; symbol = "clock"
        case .claimed: key = "transfer.state.claimed"; tone = .success; symbol = "checkmark"
        case .expired: key = "transfer.state.expired"; tone = .warning; symbol = "clock.badge.exclamationmark"
        case .revoked: key = "transfer.state.revoked"; tone = .danger; symbol = "xmark"
        case .unknown: key = "transfer.state.unknown"; tone = .neutral; symbol = "questionmark"
        }
        return Label {
            Text(verbatim: Cloud05Copy.bundle(key))
        } icon: {
            Image(systemName: symbol).foregroundStyle(Cloud03Note.tint(tone))
        }
        .accessibilityLabel(text(key))
    }
}

/// Presentation copy for this screen. Server text that is a dotted catalog key is never shown raw.
private enum Cloud05Copy {
    static func resolved(_ key: String, en: String, zh: String, locale: Locale) -> String {
        let resolved = String(localized: String.LocalizationValue(stringLiteral: key))
        if resolved == key || resolved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return CYKitCopy(locale: locale)(en, zh)
        }
        return resolved
    }

    static func bundle(_ key: String) -> String {
        let resolved = String(localized: String.LocalizationValue(stringLiteral: key), table: "BundleCommerce")
        if resolved == key || resolved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "—" }
        return resolved
    }

    /// Server text a player can read, or nil: blank text, dotted catalog keys and bare
    /// SCREAMING_CASE outcome codes are dropped instead of printing a dash or the raw code.
    static func readable(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.range(of: #"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$"#, options: .regularExpression) != nil {
            return nil
        }
        if trimmed.range(of: #"^[A-Z0-9_]+$"#, options: .regularExpression) != nil { return nil }
        return trimmed
    }
}

/// Typed haptic condition (design consistency `untyped haptic`): fires when the state lands on `.shown`.
private extension BundleTransferSendView {
    static func transferShown(_ old: BundleTransferSendPhase, _ new: BundleTransferSendPhase) -> Bool {
        if case .shown = new { return true }
        return false
    }
}
