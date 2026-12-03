import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Refund progress (IWP-R). Unmounted. "Refunded" is shown only when the presentation says the server state is REFUNDED.
/// Processing, an unknown outcome, and a manual payout stay in progress.
struct BundleRefundProgressView: View {
    let presentation: BundleRefundProgressPresentation
    @Environment(\.locale) private var locale

    private func phrase(_ zh: String, _ en: String) -> String { W8Text.t(zh, en) }

    var body: some View {
        Cloud03Screen(
            title: phrase(presentation.titleZh, presentation.titleEn),
            seed: presentation.serverState.isEmpty ? "bundle-refund-progress" : presentation.serverState,
            symbol: presentation.showsRefunded ? "checkmark.circle" : "clock"
        ) {
            Section {
                LabeledContent {
                    CYSemanticStatusBadge(refundStatusKind, title: phrase(presentation.titleZh, presentation.titleEn))
                } label: {
                    Label(appLocalized("bundleRefund.progress.status", locale: locale), systemImage: "info.circle")
                }
                .accessibilityIdentifier("bundleRefund.progress.state")
                if let refundNo = presentation.refundNo {
                    LabeledContent {
                        Text(verbatim: Cloud03Copy.shown(refundNo))
                    } label: {
                        Label(appLocalized("bundleRefund.progress.refundNumber", locale: locale), systemImage: "number")
                    }
                    .accessibilityIdentifier("bundleRefund.progress.number")
                }
            } footer: {
                if !presentation.showsRefunded {
                    Cloud03Note(
                        text: Text(verbatim: appLocalized("bundleRefund.progress.notRefunded", locale: locale)),
                        symbol: "clock",
                        tone: .info
                    )
                    .accessibilityIdentifier("bundleRefund.progress.notRefunded")
                }
            }
            .listRowBackground(CYDS.Tone.card)
        }
    }

    private var refundStatusKind: CYStatusKind {
        if presentation.showsRefunded { return .canceled }
        switch presentation.serverState {
        case "REJECTED": return .canceled
        case "UNKNOWN": return .neutral
        default: return .completed
        }
    }
}
