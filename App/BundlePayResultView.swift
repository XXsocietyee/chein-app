import SwiftUI

/// What the pay result screen shows. The owner of the real order write maps the server outcome to one of these;
/// the view never decides that money moved on its own.
enum BundlePayResultPresentation: Equatable {
    /// Waiting for the payment provider / receipt read.
    case processing
    case success
    case failed
}

/// Pay result. Native r2: a system list led by a `ContentUnavailableView`-style result (SF Symbol, title, message),
/// then detail rows and one prominent action. Success: `.success` haptic. Failure: `.warning`, server reason verbatim,
/// retry + back. Processing: a system progress row.
@MainActor struct BundlePayResultView: View {
    let presentation: BundlePayResultPresentation
    let bundleName: String
    var amountText: String? = nil
    var orderNumber: String? = nil
    /// Failure reason from the server; nothing is invented when it is nil.
    var reason: String? = nil
    var primaryTitle: String? = nil
    let onPrimary: () -> Void
    var secondaryTitle: String? = nil
    var onSecondary: (() -> Void)? = nil

    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @State private var landed = false
    private func l(_ key: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(key, table: "BundleCommerce", locale: locale))
    }

    private var markSymbol: String {
        switch presentation {
        case .processing: return "clock"
        case .success: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }
    private var tint: Color {
        switch presentation {
        case .processing: return .orange
        case .success: return .green
        case .failed: return .red
        }
    }
    private var title: String {
        switch presentation {
        case .processing: return l("payResult.processing.title")
        case .success: return l("payResult.success.title")
        case .failed: return l("payResult.failed.title")
        }
    }
    private var message: String {
        switch presentation {
        case .processing: return l("payResult.processing.message")
        case .success: return l("payResult.success.message")
        case .failed: return reason.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
            ?? l("payResult.failed.message")
        }
    }
    private var resolvedPrimary: String {
        if let primaryTitle { return primaryTitle }
        switch presentation {
        case .processing: return l("payResult.back")
        case .success: return l("payResult.viewOrder")
        case .failed: return l("payResult.retry")
        }
    }
    private var resolvedSecondary: String? {
        if let secondaryTitle { return secondaryTitle }
        return presentation == .failed && onSecondary != nil ? l("payResult.backToBundle") : nil
    }

    var body: some View {
        List {
            Section {
                ContentUnavailableView {
                    Label {
                        Text(verbatim: title)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("bundle.pay.title")
                    } icon: {
                        Image(systemName: markSymbol)
                            .foregroundStyle(tint)
                            .contentTransition(.symbolEffect(.replace))
                            .accessibilityIdentifier("bundle.pay.mark")
                    }
                } description: {
                    Text(verbatim: message)
                }
                .listRowBackground(Color.clear)
            }
            details
            Section {
                Button(action: onPrimary) {
                    Text(verbatim: resolvedPrimary).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .accessibilityIdentifier("bundle.pay.primary")
                if let resolvedSecondary, let onSecondary {
                    Button(action: onSecondary) {
                        Text(verbatim: resolvedSecondary).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.large)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("bundle.pay.secondary")
                }
            }
        }
        .listStyle(.insetGrouped)
        .cyHeroScreen()
        .themeDomain(.player)
        .cyHaptic(.success, trigger: landed && presentation == .success, where: CYHapticTransition.turnedOn)
        .cyHaptic(.warning, trigger: landed && presentation == .failed, where: CYHapticTransition.turnedOn)
        .onAppear { land() }
        .onChange(of: presentation) { _, _ in landed = false; land() }
    }

    /// Bundle, amount and order number. Processing shows a system progress row instead of blanks.
    @ViewBuilder private var details: some View {
        if presentation == .processing {
            Section {
                CYLoadingState()
            }
        } else {
            Section {
                detailRow(l("payResult.bundle"), value: bundleName, icon: "shippingbox")
                if let amountText {
                    detailRow(l("payResult.amount"), value: amountText, icon: "yensign.circle", numeric: true)
                }
                if let orderNumber, !orderNumber.isEmpty {
                    detailRow(l("payResult.orderNumber"), value: orderNumber, icon: "number", numeric: true)
                }
            }
        }
    }

    private func detailRow(_ title: String, value: String, icon: String, numeric: Bool = false) -> some View {
        LabeledContent {
            Text(verbatim: value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        } label: {
            Label(title, systemImage: icon)
        }
        .accessibilityElement(children: .combine)
    }

    private func land() {
        guard presentation != .processing else { return }
        if reduceMotion {
            landed = true
            return
        }
        Task { @MainActor in
            // A short beat before the result haptic, as before.
            try? await Task.sleep(for: .milliseconds(560))
            landed = true
        }
    }
}
