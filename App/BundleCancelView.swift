import SwiftUI

/// Renders `FreeExploreCancelModel` (IWP-1). Unmounted: no route, entry or composition uses it yet.
/// Strings come from the `BundleCommerce` catalog (`bundle.cancel.*`); Retry / Back use the shared `action.*` keys.
@MainActor struct BundleCancelView: View {
    @ObservedObject var model: FreeExploreCancelModel
    let canceler: BundleCancelCanceler
    let service: any FreeExploreLaunchServing
    let registrationID: FreeExploreLaunchID
    let reservationID: String
    /// Free-explore page choice (MP `data-waiver`). Nil keeps the hub waiver toggle and the check step.
    var chosenUseWaiver: Bool? = nil
    /// Manual toggle only when `chosenUseWaiver` is nil (no suggestion until the backend exposes a waiver-status read).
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
            if !reduceMotion {
                switch new {
                case .cancelled: CYHaptics.success.play()
                case .failed: CYHaptics.warning.play()
                default: break
                }
            }
            // A quote-changed confirm returns to idle and must quote again with the same waiver.
            if case .idle = new { Task { await quoteChosenWaiverIfNeeded() } }
        }
        // MP cancelReservation quotes immediately with the button's useWaiver. The hub list still starts idle.
        .task { await quoteChosenWaiverIfNeeded() }
    }

    /// MP modal title (`index.js` cancelReservation). The body under it stays the server quote message.
    private func confirmTitle(useWaiver: Bool) -> String {
        useWaiver
            ? ChannelCopy.text("使用本月豁免取消预约？", "Use this month's waiver to cancel?", locale: locale)
            : ChannelCopy.text("确认取消预约？", "Cancel this reservation?", locale: locale)
    }

    private func quoteChosenWaiverIfNeeded() async {
        guard let waiver = chosenUseWaiver, case .idle = model.state else { return }
        await model.requestQuote(reservationID: reservationID, useWaiver: waiver)
    }

    private var quotedWaiver: Bool { chosenUseWaiver ?? useWaiver }

    @ViewBuilder private var stateBody: some View {
        switch model.state {
        case .idle:
            if chosenUseWaiver != nil {
                quotingSection
            } else {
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
            }
        case .quoting:
            quotingSection
        case .cancelling:
            loading(phrase("bundle.cancel.cancelling"))
        case .awaitingConfirmation(_, let waiver, let quote):
            Section {
                Text(verbatim: confirmTitle(useWaiver: waiver))
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Cloud03Note(text: Text(verbatim: Cloud03Copy.shown(quote.message)), symbol: "text.quote", tone: .neutral)
            }
            Section {
                Button(role: .destructive) { Task { await canceler.confirm(on: model) } } label: {
                    Text(verbatim: confirmTitle(useWaiver: waiver))
                }
                .accessibilityLabel(Text(verbatim: confirmTitle(useWaiver: waiver)))
                if chosenUseWaiver == nil {
                    Button { model.dismiss() } label: {
                        Text("action.back")
                    }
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
                Cloud03Note(text: Text(verbatim: failureText(message)), symbol: "exclamationmark.triangle", tone: .danger)
            }
            Section {
                Button {
                    Task { await model.requestQuote(reservationID: reservationID, useWaiver: quotedWaiver) }
                } label: {
                    Label { Text("action.retry") } icon: { Image(systemName: "arrow.clockwise") }
                }
                .accessibilityIdentifier("bundle.cancel.retry")
                if chosenUseWaiver == nil {
                    Button { model.dismiss() } label: {
                        Text("action.back")
                    }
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

    private var quotingSection: some View {
        Section {
            CYSkeleton(variant: .row, labelText: Text(verbatim: phrase("bundle.cancel.checking")))
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("bundle.cancel.quoting")
        }
    }

    /// A server message is shown unchanged. These two replacements cover only the fallback sentences
    /// this form was given when the quote could not be read, or when the quote says cancel is closed.
    private func failureText(_ message: String) -> String {
        if message == "当前不可取消，请刷新预约状态"
            || message == "This reservation can't be canceled right now. Refresh its status." {
            return ChannelCopy.text("当前不可取消", "This reservation can't be canceled.", locale: locale)
        }
        if message == "取消试算失败，未发送取消"
            || message == "Could not get a cancellation quote. Nothing was canceled." {
            return ChannelCopy.text("取消条件加载失败，请重试", "Couldn't load the cancellation terms. Try again.", locale: locale)
        }
        return Cloud03Copy.shown(message)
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
