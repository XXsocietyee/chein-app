import SwiftUI

/// Reuses the normal account reader and its original-request recovery.
/// A missing real read approval hides this entry. Invoice writes show only under the G2 player grant.
@MainActor struct SettingsInvoiceEntry: View {
    @ObservedObject var session: AppSession
    /// MP shezhi.js:68 shows 发票 only when `/api/config/features` says `userInvoice === true` (backend switch).
    @State private var invoiceFeatureOn = false
    var body: some View {
        content
            .task(id: session.sessionRevision) {
                invoiceFeatureOn = false
                guard let reader = session.g6FeatureFlagsReader() else { return }
                if case .loaded(let flags) = await reader.load(token: session.token) { invoiceFeatureOn = flags.isOn("userInvoice") }
            }
    }
    @ViewBuilder private var content: some View {
        if invoiceFeatureOn, let invoice = session.makeInvoiceLaunchPresentation() {
            SettingsEntrySection {
                NavigationLink {
                    InvoiceLaunchSessionHistory(session: session, model: invoice)
                } label: {
                    // G8 mine-settings: MP shezhi.wxml:32 names this row 发票 (the pushed page keeps 我的发票).
                    Label { Text("g8.settings.invoice") } icon: {
                        AccountPublishMPGlyph(MPAsset.FeatureIcon.iconAgreement)
                    }
                }
                .accessibilityIdentifier("settings.invoices")
                orderCenterLink
            }
        } else {
            SettingsEntrySection { orderCenterLink }
        }
    }
    /// G2 order center lookup, shown only when the player grant carries `api/order-center/detail`.
    @ViewBuilder private var orderCenterLink: some View {
        if let service = CreatorEditorProduction.orderCenter(session: session) {
            NavigationLink { OrderCenterEntryView(model: OrderCenterEntryModel(service: service)) } label: {
                Label { Text("orderCenter.navigation", tableName: "CreatorEditorUI") } icon: {
                    Image(systemName: "list.bullet.rectangle").accessibilityHidden(true)
                }
            }
            .accessibilityIdentifier("settings.orderCenter")
        }
    }
}

/// FIN-11-7: 我的发票 from 我的 / 设置 keeps a working 登录 when the session lapses on the page
/// (MP invoice/index.wxml:11-12 offers 微信登录).
@MainActor struct InvoiceLaunchSessionHistory: View {
    @ObservedObject var session: AppSession
    let model: InvoiceLaunchPresentation
    @State private var login = false
    var body: some View {
        InvoiceLaunchHistoryView(model: model, onSignIn: { login = true })
            .cyTransparentEdgeNav()
            .cySheet(isPresented: $login) {
                Group { LoginView(intent: .player).environmentObject(session) }
                    .background(CYDS.Tone.bg)
                    .themeDomain(.player)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: session.sessionRevision) { _, _ in login = false }
    }
}
