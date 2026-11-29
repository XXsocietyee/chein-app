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
    @State private var note = ""
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.rootSignIn) private var rootSignIn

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

    var body: some View {
        Cloud03Screen(
            title: phrase("bundle.appeal.title"),
            seed: "bundle-appeal",
            symbol: "exclamationmark.bubble"
        ) {
            formSection
            Section {
                statusBlock
            }
            Section {
                submitButton
                recoveryButtons
            }
        }
        .cyAnimation(value: model.state)
        .task { model.restore() }
        .onChange(of: model.state) { _, new in
            guard !reduceMotion else { return }
            if case .submitted = new { CYHaptics.success.play() }
            if case .blocked = new { CYHaptics.warning.play() }
        }
    }

    private var formSection: some View {
        Section {
            Picker(selection: $reason) {
                text("bundle.appeal.reason.forgotScan").tag(BundleAppealReason.merchantForgotScan)
                text("bundle.appeal.reason.other").tag(BundleAppealReason.other)
            } label: { text("bundle.appeal.reason") }
            TextField(phrase("bundle.appeal.note"), text: $note, axis: .vertical)
                .lineLimit(3...8)
                .accessibilityLabel(text("bundle.appeal.note"))
                .onChange(of: note) { _, value in
                    if value.count > BundleAppealLimits.maxNoteCharacters { note = String(value.prefix(BundleAppealLimits.maxNoteCharacters)) }
                }
            Label(
                String(
                    format: phrase("bundle.appeal.evidence %lld %lld"),
                    Int64(evidenceRefs.count),
                    Int64(BundleAppealLimits.maxEvidenceRefs)
                ),
                systemImage: "paperclip"
            )
        } footer: {
            text("bundle.appeal.footer")
        }
        .disabled(locked)
    }

    @ViewBuilder private var statusBlock: some View {
        switch model.state {
        case .idle:
            EmptyView()
        case .submitting:
            HStack(spacing: CYSpacing.sm) {
                ProgressView()
                text("bundle.appeal.submitting")
                    .foregroundStyle(.secondary)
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
            if rootSignIn.isAvailable {
                // k60-states #413: the signed-out state carries its own 登录 action (sheet over this page).
                CYStateLayout(kind: .generic, title: text("bundle.appeal.signIn"),
                              primary: (title: "mp.common.signIn", action: { rootSignIn() }),
                              primaryIdentifier: "bundleAppeal.signIn")
            } else {
                Cloud03Note(
                    text: text("bundle.appeal.signIn"),
                    symbol: "person.crop.circle.badge.exclamationmark",
                    tone: .warning
                )
            }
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
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Cloud03Note(text: Text(verbatim: Cloud03Copy.shown(shown.title)), symbol: "clock", tone: .info)
            if let detail = shown.detail {
                Text(verbatim: Cloud03Copy.shown(detail))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(locked)
    }

    @ViewBuilder private var recoveryButtons: some View {
        switch model.state {
        case .awaitingReadback:
            Button {
                Task { await model.recover() }
            } label: {
                Label(phrase("bundle.appeal.checkResult"), systemImage: "arrow.clockwise")
            }
            .disabled(busy)
        case .readbackNotFound:
            Group {
                Button {
                    Task { await model.recover() }
                } label: {
                    Label(phrase("bundle.appeal.checkAgain"), systemImage: "arrow.clockwise")
                }
                Button {
                    Task { await model.retryOriginal() }
                } label: {
                    text("bundle.appeal.resend")
                }
            }
        default:
            EmptyView()
        }
    }
}
