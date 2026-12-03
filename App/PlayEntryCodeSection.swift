import SwiftUI

/// Where the play page can show the ticket entry code (mini-program `openEntryQr`).
/// `registrationID` is only present when play was opened from the ticket wallet.
struct PlayEntryCodeContext {
    let registrationID: Int?
    /// 去票夹; nil hides the button.
    var openTicketWallet: (() -> Void)?
}

/// 入场码 row. Reuses the existing approval-gated `VerificationCodeView` (`api/verify/dyncode/issue`);
/// without a registration it explains 从票夹进入才能出示入场码 instead of guessing a ticket.
@MainActor struct PlayEntryCodeSection: View {
    let context: PlayEntryCodeContext
    @State private var explainMissing = false
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            if let registration = context.registrationID, registration > 0 {
                NavigationLink {
                    PlayEntryCodeDestination(registrationID: registration)
                } label: { Label("playx.entryCode.open", systemImage: "qrcode").cyText(.cardTitle).fixedSize(horizontal: false, vertical: true) }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("playx.entryCode.open")
            } else {
                Button { explainMissing = true } label: { Label("playx.entryCode.open", systemImage: "qrcode") }
                    .cyText(.cardTitle).frame(minHeight: 44)
                    .accessibilityIdentifier("playx.entryCode.open")
            }
        }
        .cyRevolutBottomInfoCard(
            isPresented: $explainMissing,
            title: appLocalized("playx.entryCode.missing.title", locale: locale),
            message: appLocalized("playx.entryCode.missing.body", locale: locale),
            linkTitle: context.openTicketWallet == nil ? nil : appLocalized("playx.entryCode.missing.wallet", locale: locale),
            onLink: context.openTicketWallet.map { open in
                {
                    explainMissing = false
                    open()
                }
            },
            confirmTitle: appLocalized("playx.entryCode.missing.later", locale: locale)
        )
    }
}

/// The pushed 入场码 page (MP `scene-qr-ticket`): the approval-gated dynamic ticket code for one registration,
/// or the disabled state when no verification-code factory is installed. Shared by the page row and the
/// 游玩工具 row.
@MainActor struct PlayEntryCodeDestination: View {
    let registrationID: Int
    @Environment(\.verificationCodeFactory) private var codeFactory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    var body: some View {
        if let codeFactory {
            VerificationCodeView(model: codeFactory(.init(kind: .ticket, id: registrationID)))
        } else {
            disabledState
        }
    }

    /// k60-states #694 (F11): a pushed page with no code factory gets the same not-available layout as
    /// `RouteUnavailableState` (title + reason + 返回), never a bare state with no way back.
    private var disabledState: some View {
        CYStateLayout(kind: .generic, title: Text("verificationCode.ticket.title"),
                      detail: Text("verificationCode.phase.disabled"),
                      primary: isPresented ? (title: "action.back", action: { dismiss() }) : nil,
                      primaryIdentifier: "verificationCode.disabled.back")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.background)
            .accessibilityIdentifier("verificationCode.disabled")
    }
}

#if DEBUG
/// `--play-entry-code-scenario ticket|missing`. The verification-code factory is not injected,
/// so the ticket path shows the disabled state instead of issuing a code.
@MainActor struct PlayEntryCodeFixtureHost: View {
    @State private var walletOpened = false
    private let registrationID: Int?
    init() {
        let args = ProcessInfo.processInfo.arguments
        let index = args.firstIndex(of: "--play-entry-code-scenario")
        let scenario = index.flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } ?? "missing"
        registrationID = scenario == "ticket" ? 501 : nil
    }
    var body: some View {
        NavigationStack {
            List {
                PlayEntryCodeSection(context: .init(registrationID: registrationID, openTicketWallet: { walletOpened = true }))
                if walletOpened { Text("playx.entryCode.fixtureWallet").accessibilityIdentifier("playx.entryCode.fixtureWallet") }
            }.cyGroupedSurface()
        }
        .environment(\.verificationCodeFactory, nil)
    }
}
#endif
