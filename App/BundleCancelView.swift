import SwiftUI

/// Renders `FreeExploreCancelModel` (IWP-1). Unmounted: no route, entry or composition uses it yet.
/// Strings come from the `BundleCommerce` catalog (`bundle.cancel.*`); Retry / Back use the shared `action.*` keys.
@MainActor struct BundleCancelView: View {
    @ObservedObject var model: FreeExploreCancelModel
    let canceler: BundleCancelCanceler
    let service: any FreeExploreLaunchServing
    let registrationID: FreeExploreLaunchID
    let reservationID: String
    /// Manual toggle only (no suggestion until the backend exposes a waiver-status read).
    @State private var useWaiver = false
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    private func phrase(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "BundleCommerce", locale: locale))
    }

    var body: some View {
        Cloud03Screen(
            title: phrase("bundle.cancel.title"),
            seed: reservationID.isEmpty ? "bundle-cancel" : reservationID,
            symbol: "calendar.badge.minus"
        ) {
            stateBody
        }
        .cyAnimation(value: model.state)
        .onChange(of: model.state) { _, new in
            guard !reduceMotion else { return }
            switch new {
            case .cancelled: CYHaptics.success.play()
            case .failed: CYHaptics.warning.play()
            default: break
            }
        }
    }

    @ViewBuilder private var stateBody: some View {
        switch model.state {
        case .idle:
            Section {
                Toggle(isOn: $useWaiver) { Text(verbatim: phrase("bundle.cancel.useWaiver")) }
            }
            Section {
                Button {
                    Task { await model.requestQuote(reservationID: reservationID, useWaiver: useWaiver) }
                } label: {
                    Label(phrase("bundle.cancel.check"), systemImage: "doc.text.magnifyingglass")
                }
                .accessibilityLabel(Text(verbatim: phrase("bundle.cancel.check")))
            }
        case .quoting:
            Section {
                CYSkeleton(variant: .row, labelText: Text(verbatim: phrase("bundle.cancel.checking")))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("bundle.cancel.quoting")
            }
        case .cancelling:
            loading(phrase("bundle.cancel.cancelling"))
        case .awaitingConfirmation(_, _, let quote):
            Section {
                Cloud03Note(text: Text(verbatim: Cloud03Copy.shown(quote.message)), symbol: "text.quote", tone: .neutral)
            }
            Section {
                Button(role: .destructive) { Task { await canceler.confirm(on: model) } } label: {
                    Text(verbatim: phrase("bundle.cancel.confirm"))
                }
                .accessibilityLabel(Text(verbatim: phrase("bundle.cancel.confirm")))
                Button { model.dismiss() } label: {
                    Text("action.back")
                }
            }
        case .cancelled(let status):
            Section {
                Cloud03Note(
                    text: Text(verbatim: String(format: phrase("bundle.cancel.done %@"), Cloud03Copy.shown(status))),
                    symbol: "checkmark.circle",
                    tone: .success
                )
            }
        case .failed(let message):
            Section {
                Cloud03Note(text: Text(verbatim: Cloud03Copy.shown(message)), symbol: "exclamationmark.triangle", tone: .danger)
            }
            Section {
                Button {
                    Task { await model.requestQuote(reservationID: reservationID, useWaiver: useWaiver) }
                } label: {
                    Label { Text("action.retry") } icon: { Image(systemName: "arrow.clockwise") }
                }
                .accessibilityIdentifier("bundle.cancel.retry")
                Button { model.dismiss() } label: {
                    Text("action.back")
                }
            }
        case .awaitingServerConfirmation:
            Section {
                Cloud03Note(
                    text: Text(verbatim: phrase("bundle.cancel.confirming")),
                    symbol: "clock",
                    tone: .warning
                )
                Button {
                    Task {
                        await canceler.readBack(
                            model: model,
                            service: service,
                            registrationID: registrationID,
                            reservationID: reservationID
                        )
                    }
                } label: {
                    Label(phrase("bundle.cancel.refresh"), systemImage: "arrow.clockwise")
                }
                .accessibilityLabel(Text(verbatim: phrase("bundle.cancel.refresh")))
            }
        case .unavailable:
            ContentUnavailableView(phrase("bundle.cancel.unavailable"), systemImage: "exclamationmark.circle")
                .listRowBackground(Color.clear)
        }
    }

    private func loading(_ label: String) -> some View {
        Section {
            HStack(spacing: CYSpacing.sm) {
                ProgressView()
                Text(verbatim: label)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
