import SwiftUI

/// Card back for one pass (signup flip): the ticket name, the real code, and the expiry line.
/// With a verification code factory the tile is the approval-gated `VerificationCodeView`
/// (it already owns 生成中 / retry). Without one, the registration number is shown for staff to read.
/// Never a decorative or screenshot QR.
@MainActor struct TicketPassPresentView: View {
    let ticket: TicketWalletTicket
    let onClose: () -> Void
    @Environment(\.verificationCodeFactory) private var codeFactory
    @Environment(\.locale) private var locale
    @State private var appeared = false
    @State private var checkedIn = false
    @QuestifyReduceMotion private var reduceMotion
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYSpacing.xl) {
                    summary
                    tile.opacity(checkedIn ? 0.6 : 1)
                    if let expiry = expiryText {
                        Text(verbatim: expiry)
                            .cyText(.caption)
                            .foregroundStyle(CYColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("ticketWallet.present.expiry")
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onClose) {
                        Label("action.close", systemImage: "xmark")
                    }
                    .accessibilityLabel(Text("action.close"))
                    .accessibilityIdentifier("ticketWallet.present.close")
                }
            }
        }
        .cyBrightnessBoost(true)
        .privacySensitive()
        .onAppear { appeared = true }
        .onChange(of: ticket.status) { old, new in
            // The venue scanned this pass while it is on screen: the code tile steps back.
            guard new == .verified, old != .verified else { return }
            withAnimation(CYMotion.resolve(CYMotion.enter, reduceMotion: reduceMotion)) { checkedIn = true }
        }
        .cyHaptic(.impactMedium, trigger: appeared)
        .accessibilityIdentifier("ticketWallet.present")
        .cyDomainScreen(.player)
    }

    /// Signup `wExpiry`: blank when the ticket is cleared or upcoming, otherwise `passExpiryText(usableUntil)`.
    private var expiryText: String? {
        guard ticket.clearedFlag != true, !ticket.isUpcoming else { return nil }
        let text = TicketExpiryAndOrderStatusRules.passExpiryText(validUntil: ticket.usableUntil ?? ticket.endDate)
        return text.isEmpty ? nil : c.tr(text)
    }

    private var summary: some View {
        TicketWalletTitle(title: ticket.title, untitledKey: ticket.untitledKey)
            .cyText(.pageTitle)
            .foregroundStyle(CYColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var tile: some View {
        if let codeFactory, ticket.status == .ready {
            VerificationCodeView(model: codeFactory(.init(kind: .ticket, id: ticket.id)))
                .frame(maxWidth: .infinity)
        } else {
            staffTile
        }
    }

    /// Honest fallback when no code factory is injected: the registration number, so staff can read or key it.
    private var staffTile: some View {
        VStack {
            if let number = ticket.registrationNumber, !number.isEmpty {
                Text(verbatim: number)
                    .cyText(.dataXL)
                    .monospaced()
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .padding(.vertical)
                    .frame(maxWidth: .infinity)
                    .textSelection(.enabled)
                    .accessibilityLabel(Text(verbatim: appLocalized("ticketWallet.present.numberLabel", locale: locale)))
                    .accessibilityValue(Text(verbatim: number))
                    .accessibilityIdentifier("ticketWallet.present.number")
            } else {
                Image(systemName: "ticket")
                    .cyText(.dataXL)
                    .foregroundStyle(CYColor.textSecondary)
                    .frame(maxWidth: .infinity).padding(.vertical)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("ticketWallet.present.staffTile")
    }
}
