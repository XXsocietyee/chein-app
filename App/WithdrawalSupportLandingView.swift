import SwiftUI

/// One order handed to the existing withdrawal support page.
/// The page calls SupportLookupEntry. It does not own an audit store.
struct WithdrawalOrderLookupRequest {
    var orderId: Int64
    var entry: SupportLookupEntry
    var currentProjection: SupportCurrentProjection?
    var withdrawal: WithdrawalSupportSnapshot?
    var orderRead: OwnedOrderReadRoute?
}

@MainActor struct WithdrawalSupportLandingView: View {
    let reader: WalletCommerceReader
    var orderLookup: WithdrawalOrderLookupRequest? = nil
    @Environment(\.bankWithdrawalDestination) private var bankDestination
    @Environment(\.locale) private var locale
    @State private var balance: WithdrawalBalance?
    @State private var stages: WalletFundsStages?
    @State private var balanceFailed = false
    @State private var stagesFailed = false
    @State private var loading = false
    @State private var showContact = false
    /// pp10 (12-10): MP utils/withdraw-cs `showWithdrawCsPopup` — 提现 opens 联系平台客服提现 (tip + 联系客服 + 知道了)
    /// first; the contact page opens only from that popup. Nothing is sent from either.
    @State private var showsWithdrawCs = false
    @State private var generation = 0
    @State private var loadedScope: WalletCommerceScope?
    @State private var orderEntry: SupportLookupEntry?
    @State private var lookedUpOrderID: Int64?
    /// R11-PC-D-1: owner decision; MP removed the bank withdrawal form.
    static let offersBankForm = false
    var body: some View {
        List {
            Section { CYHeroHeader("withdrawal.support.title").listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
            // Revolut-style balance card: one prominent figure, with loading / error-retry inside the card.
            Section {
                CYCard(variant: .elevated) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("withdrawal.support.balanceCard").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        if loading { CYSkeleton(variant: .merchantMetric, label: "wallet.loading") }
                        else if let balance, loadedScope == reader.scope {
                            Text(verbatim: amount(balance.balance, currency: balance.currency))
                                .cyText(.data2XL).monospacedDigit()
                                .minimumScaleFactor(0.6).lineLimit(2)
                                .accessibilityIdentifier("withdrawal.support.balanceValue")
                        } else if balanceFailed {
                            // mp-states r3: the kit section failure (MP cy-inline-error 加载失败 · 重试), retry beside the message.
                            CYSectionFailure {
                                Text("wallet.failed")
                            } actions: {
                                Button("wallet.retry") { Task { await load() } }
                                    .disabled(!reader.isConfigured || reader.scope == nil)
                            }
                        } else {
                            Text("wallet.unavailable")
                            CYPillButton("wallet.retry", style: .secondary, fullWidth: false) { Task { await load() } }
                                .disabled(!reader.isConfigured || reader.scope == nil)
                        }
                    }
                }
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                .accessibilityElement(children: .contain).accessibilityIdentifier("withdrawal.support.balanceCard")
            }
            Section("withdrawal.support.notReceived") {
                if loading && stages == nil {
                    // mp-mine r3 continue 101: first read is the row skeleton (P42), not the "unavailable" line.
                    CYSkeleton(variant: .row, label: "wallet.loading")
                        .listRowBackground(Color.clear)
                } else if let stages, loadedScope == reader.scope {
                    if !stages.amountsKnown { Text("wallet.amountsUnknown") }
                    else if stages.pendingSettlement.value <= 0, stages.complaintPeriod.isEmpty, stages.disputed.value <= 0 {
                        Text("wallet.earnings.stages.empty", tableName: "WalletEarningsOverview")
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("withdrawal.support.notReceived.empty")
                    }
                    if stages.pendingSettlement.value > 0 { LabeledContent("wallet.pendingSettlement", value: amount(stages.pendingSettlement, currency: stages.currency)) }
                    ForEach(Array(stages.complaintPeriod.enumerated()), id: \.offset) { _, item in
                        LabeledContent { Text(verbatim: amount(item.amount, currency: stages.currency)) } label: { Text("wallet.complaintPeriod"); Text(verbatim: WalletCivilDateLocalization.text(item.availableDate, locale: locale)) }
                    }
                    if stages.disputed.value > 0 { LabeledContent("wallet.disputed", value: amount(stages.disputed, currency: stages.currency)) }
                } else { Text(LocalizedStringKey(stagesFailed ? "wallet.failed" : "wallet.unavailable")) }
            }
            WithdrawalApplyParitySection(showContact: $showsWithdrawCs)
            // Only an order the user opened from support is shown; no placeholder row otherwise.
            if let lookedUpOrderID {
                Section {
                    LabeledContent("profile.orders.number") { Text(verbatim: String(lookedUpOrderID)) }
                        .accessibilityIdentifier("withdrawal.support.orderLookup")
                }
            }
            Section {
                // R11-PC-D-1: MP has no bank form (PG-033, subpackageA/pages/assetcenter/earnings/index.js:61-62); hidden
                // unless the owner opts into it as an app-only extra.
                if Self.offersBankForm {
                NavigationLink("bank.withdrawal.title") { if let bankDestination { bankDestination() } else { BankWithdrawalView(reader: reader) } }
                    .accessibilityIdentifier("bank.withdrawal.entry")
                }
                NavigationLink("wallet.withdrawals") { WithdrawalHistoryView(reader: reader) }
                    .accessibilityIdentifier("withdrawal.apply.history")
            }
        }.cyGroupedSurface()
            // pp10: Liquid Dark ground (black canvas + one glow) behind the grouped sections on player pages.
            .scrollContentBackground(.hidden)
            .walletLiquidCanvas()
            .cyHeroScreen()
            .task(id: reader.scope) {
                balance = nil; stages = nil; loadedScope = nil; showContact = false; showsWithdrawCs = false
                orderEntry = nil; lookedUpOrderID = nil
                appearOrderLookup()
                await load()
            }
            .onAppear { appearOrderLookup() }
            .refreshable { await load() }
            .onDisappear { generation += 1; loading = false }
            .cyRevolutBottomInfoCard(
                isPresented: $showsWithdrawCs,
                title: appLocalized("pp10.withdraw.cs.title", locale: locale),
                message: appLocalized("pp10.withdraw.cs.tip", locale: locale),
                linkTitle: appLocalized("pp10.withdraw.cs.contact", locale: locale),
                onLink: { showsWithdrawCs = false; showContact = true },
                confirmTitle: appLocalized("pp10.withdraw.cs.gotIt", locale: locale)
            )
            .cySheet(isPresented: $showContact) { WithdrawalSupportContactView() }
            .accessibilityIdentifier("withdrawal.support.landing")
    }
    /// mp-mine r3 continue 101: the shared money label (¥12.50, padded, locale grouping) like the wallet asset rows,
    /// not the raw "12.5 CNY"; a currency without a drawn symbol keeps the code suffix.
    private func amount(_ value: WalletAmount, currency: String?) -> String {
        let format = WalletFormatting(locale: locale)
        let money = WalletNumberLocalization.money(value.text, locale: locale)
        let resolvedCurrency = (currency?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? currency : "CNY"
        return format.symbolMoney(money, currency: resolvedCurrency) ?? format.amount(value, currency: resolvedCurrency)
    }
    /// Appearance records the entry only. It does not look up and does not send.
    private func appearOrderLookup() {
        guard orderEntry == nil, var entry = orderLookup?.entry else { return }
        entry.appear()
        orderEntry = entry
    }
    /// The request's first ORDER id must equal the requested id.
    /// A different id is original-missing and is not shown as this order.
    private func lookupThisOrder() {
        guard var entry = orderEntry, let requested = orderLookup?.orderId else {
            lookedUpOrderID = nil
            return
        }
        do {
            let composition = try entry.lookupByOrderId(
                requested,
                currentProjection: orderLookup?.currentProjection,
                withdrawal: orderLookup?.withdrawal,
                orderRead: orderLookup?.orderRead)
            orderEntry = entry
            guard let composition, composition.located.orderId == requested,
                  Self.firstOrderID(composition.located.originalEvents) == requested else {
                lookedUpOrderID = nil
                return
            }
            lookedUpOrderID = requested
        } catch {
            orderEntry = entry
            lookedUpOrderID = nil
        }
    }
    private static func firstOrderID(_ events: [OriginalAuditEvent]) -> Int64? {
        for event in events {
            guard event.targetType == "ORDER" else { continue }
            return event.targetId
        }
        return nil
    }
    private func load() async {
        generation += 1; let ticket = generation; let scope = reader.scope
        balance = nil; stages = nil; balanceFailed = false; stagesFailed = false; loading = true
        lookedUpOrderID = nil
        appearOrderLookup()
        lookupThisOrder()
        defer { if ticket == generation { loading = false } }
        guard let scope else { return }
        do {
            let result = try await reader.read { try await $0.withdrawalBalance(memberID: scope.accountID, token: $1) }
            guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }
            balance = result; loadedScope = scope
        } catch { guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }; balanceFailed = true }
        do {
            let result = try await reader.read { try await $0.stages(token: $1) }
            guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }
            stages = result; loadedScope = scope
        } catch { guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }; stagesFailed = true }
    }
}
