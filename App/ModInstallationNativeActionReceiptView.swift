import SwiftUI

/// Only the signed-in player's original MOD command response. No other player's row or private config is rendered.
/// Embedded in the play list. It does not call `cyHeroScreen()` — that would clear the play screen's title.
@MainActor struct ModInstallationNativeActionReceiptView: View {
    let receipt: PlayAdvancedState
    let requestID: String
    @Environment(\.locale) private var locale
    private var qa: Bool { receipt.modInstallationRuntime["kind"].text == "QA_PICK" }
    private var segment: PlayWireValue { qa ? receipt.playKit["qa"] : receipt.branch }
    private func copy(_ key: String) -> String { installationString("nativeReceipt." + key, locale: locale) }
    /// Nil for a blank server value, so the row is hidden instead of showing a "—" placeholder as data.
    private func shown(_ raw: String?) -> String? {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return raw
    }
    var body: some View {
        Section {
            Text(verbatim: copy("note"))
            .cyText(.meta)
            .foregroundStyle(CYColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            if let request = shown(requestID) { labeled(copy("request"), request) }
            labeled(copy("version"), String(receipt.version))
            if qa {
                if let passed = segment["passed"].bool {
                    verdict(
                        passed,
                        yes: copy("qaCorrect"),
                        no: copy("qaIncorrect"),
                        symbol: passed ? "checkmark.circle" : "xmark.circle"
                    )
                }
                if let finished = segment["finished"].bool {
                    verdict(
                        finished,
                        yes: copy("qaFinished"),
                        no: copy("qaOpen"),
                        symbol: finished ? "flag.checkered" : "hourglass"
                    )
                }
                if let tries = segment["attempts"].integer { labeled(copy("attempts"), String(tries)) }
                if let feedback = shown(segment["lastFeedback"].text ?? segment["feedback"].text) {
                    Text(verbatim: feedback)
                        .cyText(.body)
                        .foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                // The existing publicBranch contract exposes a step, not a fabricated outcomeCode.
                if let step = shown(segment["currentStepId"].text) { labeled(copy("step"), step) }
                if let title = shown(segment["currentStep"]["title"].text) {
                    Text(verbatim: title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let terminal = segment["currentStep"]["terminal"].bool {
                    verdict(
                        terminal,
                        yes: copy("stepFinished"),
                        no: copy("stepOpen"),
                        symbol: terminal ? "flag.checkered" : "arrow.triangle.branch"
                    )
                }
            }
        } header: {
            Text(verbatim: copy("header"))
                .accessibilityAddTraits(.isHeader)
        }
        .privacySensitive()
        .accessibilityIdentifier("modInstallation.native.originalReceipt")
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            Text(verbatim: title)
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: value)
                .cyText(.body, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Icon plus the existing sentence. Colour is never the only signal, and the sentence is not line-limited.
    private func verdict(_ on: Bool, yes: String, no: String, symbol: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(on ? CYColor.successText : CYColor.textSecondary)
                .accessibilityHidden(true)
            Text(verbatim: on ? yes : no)
                .cyText(.body)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
