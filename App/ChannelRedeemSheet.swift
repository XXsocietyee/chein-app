import SwiftUI

/// OTA channel-code sheet. The entry stays visible and says the provider is off until a real receipt arrives.
/// A provider-off answer does not say the code was used. Success does not open a payment or a scan page.

struct ChannelRedeemSheet: View {
    let session: AppSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.locale) private var locale

    @State private var code = ""
    @State private var working = false
    @State private var phase: ChannelRedeemPhase = .idle
    @State private var usingRegistration = false

    var body: some View {
        // std-refs 12-10 Liquid Dark: capsule field + grouped result card on the ambient canvas; the one white
        // primary rides 16 pt above the safe area / keyboard and shows its spinner while redeeming.
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                    CYField(
                        label: appLocalized("channelRedeem.code", locale: locale),
                        text: $code,
                        helperText: appLocalized("channelRedeem.note", locale: locale)
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("channelRedeem.code")
                    CYGroupedCard {
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            result
                        }
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyBottomCTA {
                Button { startRedeem() } label: {
                    Text("channelRedeem.submit").frame(maxWidth: .infinity)
                }
                .buttonStyle(CYDSButtonStyle(kind: .primary, isLoading: working))
                .disabled(working || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("channelRedeem.submit")
            }
            .cyLiquidCanvas()
            .cyTransparentEdgeNav()
            .navigationTitle(Text("channelRedeem.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var result: some View {
        switch phase {
        case .idle:
            ContentUnavailableView {
                Label {
                    Text("channelRedeem.empty").accessibilityIdentifier("channelRedeem.empty")
                } icon: {
                    Image(systemName: "ticket")
                }
            }
        case .loading:
            CYLoadingState(messageIdentifier: "channelRedeem.loading")
        case .unavailable:
            Text("channelRedeem.unavailable").accessibilityIdentifier("channelRedeem.unavailable")
        case .expired:
            Text("channelRedeem.expired")
        case .revoked:
            Text("channelRedeem.revoked")
        case .used:
            Text("channelRedeem.used")
        case .mismatch:
            Text("channelRedeem.mismatch")
        case .invalid:
            Text("channelRedeem.invalid")
        case .unsupported:
            Text("channelRedeem.unsupportedProduct")
        case .currency:
            Text("channelRedeem.currency")
        case .failed:
            ContentUnavailableView {
                Label {
                    Text("channelRedeem.error").accessibilityIdentifier("channelRedeem.error")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } actions: { CYStateActions {
                Button("action.retry") { startRedeem() }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .disabled(working)
            } }
        case .pending:
            Text("channelRedeem.pending")
        case .signedOut:
            ContentUnavailableView {
                Label {
                    Text("hostTip.signedOut").accessibilityIdentifier("channelRedeem.signedOut")
                } icon: {
                    Image(systemName: "lock")
                }
            } actions: { CYStateActions {
                if rootSignIn.isAvailable {
                    Button("mp.common.signIn") { signInFromSheet() }
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .accessibilityIdentifier("channelRedeem.signIn")
                }
            } }
        case .redeemed(let receipt):
            receiptView(receipt)
        }
    }

    @ViewBuilder private func receiptView(_ receipt: ChannelRedeemReceipt) -> some View {
        Text(receipt.replayed ? "channelRedeem.replayed" : "channelRedeem.redeemed")
            .font(.headline)
            .accessibilityIdentifier(receipt.replayed ? "channelRedeem.replayed" : "channelRedeem.redeemed")
        labeled("channelRedeem.product", receipt.productName)
        labeled("channelRedeem.seats", receipt.seatCount)
        labeled("channelRedeem.valid", receipt.validFrom + " – " + receipt.validTo)
        labeled("channelRedeem.registration", receipt.registrationNo)
        Button("channelRedeem.use") { usingRegistration = true }
            .accessibilityIdentifier("channelRedeem.use")
        if usingRegistration {
            Text(verbatim: receipt.registrationNo).accessibilityIdentifier("channelRedeem.use.registration")
        }
    }

    /// mp-states r3: signed out offers 登录 (MP `ensureLoginFor`); the sheet closes first, then the root sign-in sheet opens.
    private func signInFromSheet() {
        let signIn = rootSignIn
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }

    private func labeled(_ title: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent {
            Text(verbatim: value).monospacedDigit()
        } label: {
            Text(title)
        }
    }

    private func startRedeem() {
        guard !working else { return }
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            phase = .idle
            return
        }
        working = true
        phase = .loading
        Task { await redeem(trimmed) }
    }

    private func redeem(_ trimmed: String) async {
        defer { working = false }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base),
              let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            phase = .signedOut
            return
        }
        let source = ChannelRedeemSource(configuration: configuration, transport: session.composition.makeTransport())
        do {
            let envelope = try await source.redeem(code: trimmed, token: token)
            phase = Self.phase(ChannelRedeemSource.presentation(envelope))
        } catch ChannelRedeemRefusal.invalidRequest {
            phase = .invalid
        } catch {
            phase = .pending
        }
    }

    private static func phase(_ presentation: ChannelRedeemPresentation) -> ChannelRedeemPhase {
        switch presentation {
        case .pending: return .pending
        case .unavailable: return .unavailable
        case .expired: return .expired
        case .revoked: return .revoked
        case .usedByOther: return .used
        case .subjectMismatch: return .mismatch
        case .invalid: return .invalid
        case .productUnsupported: return .unsupported
        case .currencyUnsupported: return .currency
        case .failed: return .failed
        case .redeemed(let receipt): return .redeemed(receipt)
        }
    }
}

private enum ChannelRedeemPhase: Equatable {
    case idle
    case loading
    case unavailable
    case expired
    case revoked
    case used
    case mismatch
    case invalid
    case unsupported
    case currency
    case failed
    case pending
    case signedOut
    case redeemed(ChannelRedeemReceipt)
}
