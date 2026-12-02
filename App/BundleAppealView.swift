import SwiftUI

/// Appeal form for a voucher the merchant forgot to scan. Unmounted; no route, no composition wiring.
/// All copy says "submitted for review"; nothing here says refunded or consumed. Evidence references come
/// from the existing own-media upload path via `evidenceRefs` (no uploader is added here).
/// Strings come from the `BundleCommerce` catalog (`bundle.appeal.*`).
@MainActor struct BundleAppealView: View {
    @ObservedObject var model: BundleAppealModel
    let registrationID: FreeExploreLaunchID
    let unitID: FreeExploreLaunchID
    @Binding var evidenceRefs: [String]
    @State private var reason: BundleAppealReason = .merchantForgotScan
    @State private var showsReasonPicker = false
    @State private var note = ""
    @QuestifyReduceMotion private var reduceMotion

    private func phrase(_ key: String) -> String {
        String(localized: String.LocalizationValue(stringLiteral: key), table: "BundleCommerce")
    }
    private func text(_ key: String) -> Text { Text(verbatim: phrase(key)) }

    private var busy: Bool { model.state == .submitting }
    private var locked: Bool {
        switch model.state {
        case .submitting, .awaitingReadback, .readbackNotFound, .submitted: return true
        default: return false
        }
    }
    private var reasonLabel: String {
        switch reason {
        case .merchantForgotScan: return phrase("bundle.appeal.reason.forgotScan")
        case .other: return phrase("bundle.appeal.reason.other")
        }
    }
    private var reasonOptions: [CYRevolutPickerOption<BundleAppealReason>] {
        [
            CYRevolutPickerOption(id: .merchantForgotScan, title: phrase("bundle.appeal.reason.forgotScan")),
            CYRevolutPickerOption(id: .other, title: phrase("bundle.appeal.reason.other"))
        ]
    }
    private var noteError: String? {
        if case .blocked = model.state { return phrase("bundle.appeal.blocked") }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                formSection
                if model.state != .idle {
                    CYGroupedSectionCard {
                        statusBlock
                    }
                }
                recoveryButtons
            }
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg)
        .cyFloatingPrimary {
            submitButton
        }
        .themeDomain(.player)
        .navigationTitle(text("bundle.appeal.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyAnimation(value: model.state)
        .cySheet(isPresented: $showsReasonPicker) {
            CYRevolutPickerSheet(
                searchPrompt: phrase("bundle.appeal.reason"),
                options: reasonOptions,
                selectedID: reason
            ) { picked in
                reason = picked.id
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .task { model.restore() }
        .onChange(of: model.state) { _, new in
            guard !reduceMotion else { return }
            if case .submitted = new { CYHaptics.success.play() }
            if case .blocked = new { CYHaptics.warning.play() }
        }
    }

    private var formSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            CYRevolutPickerRow(
                label: phrase("bundle.appeal.reason"),
                value: reasonLabel
            ) {
                showsReasonPicker = true
            }
            .padding(.horizontal, CYDS.Space.pageX)

            CYRevolutTextArea(
                label: phrase("bundle.appeal.note"),
                text: $note,
                placeholder: phrase("bundle.appeal.note"),
                helper: phrase("bundle.appeal.footer"),
                errorMessage: noteError,
                maxLength: BundleAppealLimits.maxNoteCharacters,
                minHeight: 112
            )
            .accessibilityLabel(text("bundle.appeal.note"))
            .onChange(of: note) { _, value in
                if value.count > BundleAppealLimits.maxNoteCharacters {
                    note = String(value.prefix(BundleAppealLimits.maxNoteCharacters))
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)

            CYGroupedSectionCard {
                Label(
                    String(
                        format: phrase("bundle.appeal.evidence %lld %lld"),
                        Int64(evidenceRefs.count),
                        Int64(BundleAppealLimits.maxEvidenceRefs)
                    ),
                    systemImage: "paperclip"
                )
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityLabel(Text(verbatim: String(
                    format: phrase("bundle.appeal.evidence.a11y %lld %lld"),
                    Int64(evidenceRefs.count),
                    Int64(BundleAppealLimits.maxEvidenceRefs)
                )))
            }
        }
        .disabled(locked)
    }

    @ViewBuilder private var statusBlock: some View {
        switch model.state {
        case .idle:
            EmptyView()
        case .submitting:
            HStack(spacing: CYDS.Space.x2) {
                ProgressView()
                text("bundle.appeal.submitting")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .submitted(let appeal):
            submittedStatus(appeal)
        case .awaitingReadback:
            Cloud03Note(
                text: text("bundle.appeal.awaiting"),
                symbol: "questionmark.circle",
                tone: .warning
            )
        case .readbackNotFound:
            Cloud03Note(
                text: text("bundle.appeal.notFound"),
                symbol: "magnifyingglass",
                tone: .warning
            )
        case .blocked:
            Cloud03Note(
                text: text("bundle.appeal.blocked"),
                symbol: "exclamationmark.triangle",
                tone: .danger
            )
        case .loginRequired:
            // k60-states #413 / F21: the shared signed-out state with 登录 (sheet over this page, else the 我的 tab).
            CYSignInRequiredState(identifier: "bundleAppeal.signIn", title: text("bundle.appeal.signIn"))
        case .storageFailed:
            Cloud03Note(
                text: text("bundle.appeal.storageFailed"),
                symbol: "externaldrive.badge.exclamationmark",
                tone: .danger
            )
        case .unavailable:
            ContentUnavailableView {
                Label { text("bundle.appeal.unavailable") } icon: { Image(systemName: "clock") }
            }
        case .failed:
            Cloud03Note(
                text: text("bundle.appeal.failed"),
                symbol: "exclamationmark.circle",
                tone: .danger
            )
        }
    }

    private func submittedStatus(_ appeal: BundleAppeal) -> some View {
        let shown = model.presentation(for: appeal)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Cloud03Note(text: Text(verbatim: Cloud03Copy.shown(shown.title)), symbol: "clock", tone: .info)
            if let detail = shown.detail {
                Text(verbatim: Cloud03Copy.shown(detail))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var submitButton: some View {
        Button {
            Task {
                await model.submit(
                    registrationID: registrationID,
                    unitID: unitID,
                    reason: reason,
                    note: note,
                    evidenceRefs: evidenceRefs
                )
            }
        } label: {
            Label(phrase("bundle.appeal.submit"), systemImage: "paperplane")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary, fullWidth: true))
        .disabled(locked)
    }

    @ViewBuilder private var recoveryButtons: some View {
        switch model.state {
        case .awaitingReadback:
            Button {
                Task { await model.recover() }
            } label: {
                Label(phrase("bundle.appeal.checkResult"), systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary, fullWidth: true))
            .disabled(busy)
            .padding(.horizontal, CYDS.Space.pageX)
        case .readbackNotFound:
            VStack(spacing: CYDS.Space.x3) {
                Button {
                    Task { await model.recover() }
                } label: {
                    Label(phrase("bundle.appeal.checkAgain"), systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
                Button {
                    Task { await model.retryOriginal() }
                } label: {
                    text("bundle.appeal.resend")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
            }
            .padding(.horizontal, CYDS.Space.pageX)
        default:
            EmptyView()
        }
    }
}
