import SwiftUI

// WP-01. Ports mini-program pages/club/payout-receiver, pages/club/settlement (mine list and personal summary)
// and components/cy/club-direct-ledger. Every page stays visible; the payout area is open on any installed host in
// every build (owner 11-26); without a host it shows one sentence and sends nothing.

enum PayoutPageState<Value: Equatable>: Equatable {
    case loading
    case failed(PayoutReceiverIssue)
    case empty
    case ready(Value)
}

/// 「个人收款」: status, bind (consent), rebind when paused, unbind with a destructive confirm.
@MainActor struct ClubPayoutReceiverView: View {
    @Environment(\.locale) private var locale
    @EnvironmentObject private var session: AppSession
    /// nil with `mine` resolves the owner's first club from `/api/club/settlement/mine`.
    let clubID: Int?
    var mine = false
    @State private var resolvedClubID: Int?
    @State private var state: PayoutPageState<ClubPayoutReceiverStatus> = .loading
    @State private var busy = false
    @State private var confirmingBind = false
    @State private var confirmingUnbind = false
    @State private var notice: PayoutReceiverIssue?
    /// Round 4 copy: MP 绑定失败，请重试 / 解除失败，请重试 (payout-receiver index.js) name the action that failed.
    @State private var noticeFromUnbind = false
    @State private var bound = false
    @State private var mpPathCopied = false
    @State private var generation = 0
    /// CLB-r7-D-03 (fix-r3-club-b): no club id and no `mine` — retrying can never succeed, so 返回 only.
    @State private var missingClub = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            // Owner 2026-11-14: the status is a read and always shows; bind and unbind need the payout area.
            if !PayoutReceiverBridge.payoutOpen(session) { PayoutAreaClosedNote() }
            content
        }
        .socialLiquidCanvas()
        .navigationTitle(Text("payoutReceiver.title", tableName: "PayoutReceiver")).navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .cyDialogSheet(String(localized: LocalizedStringResource("payoutReceiver.bind.confirmTitle", table: "PayoutReceiver", locale: locale)),
               isPresented: $confirmingBind) {
            Button(String(localized: LocalizedStringResource("payoutReceiver.bind", table: "PayoutReceiver", locale: locale))) {
                confirmingBind = false
                Task { await bind() }
            }
            .accessibilityIdentifier("payoutReceiver.bind.confirm")
            Button(appLocalized("action.cancel", locale: locale), role: .cancel) { confirmingBind = false }
        } message: {
            Text(verbatim: String(localized: LocalizedStringResource("payoutReceiver.bind.consent", table: "PayoutReceiver", locale: locale)))
        }
        // CLB-payout-receiver-02 (fix-r3-club-b): MP danger-actions `club.personal-receiver.unbind` copy.
        .cyDialogSheet(String(localized: LocalizedStringResource("clubR3b.payout.unbindTitle", locale: locale)),
                            isPresented: $confirmingUnbind, titleVisibility: .visible) {
            Button(String(localized: LocalizedStringResource("payoutReceiver.unbind", table: "PayoutReceiver", locale: locale)), role: .destructive) {
                confirmingUnbind = false
                Task { await unbind() }
            }
            .accessibilityIdentifier("payoutReceiver.unbind.confirm")
            Button(appLocalized("action.cancel", locale: locale), role: .cancel) { confirmingUnbind = false }
        } message: {
            Text(verbatim: String(localized: LocalizedStringResource("clubR3b.payout.unbindDetail", locale: locale)))
        }
        .appSwitcherPrivacyShield()
        .themeDomain(.player) // CLB-r10-nat-settlement-01: List draws the system background.
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            Section { CYSkeleton(variant: .row, label: "wallet.loading").listRowBackground(Color.clear) }.accessibilityIdentifier("payoutReceiver.loading")
        case .empty:
            // CLB-r7-D-04 (fix-r3-club-b): MP 还没有自己的俱乐部 offers 创建俱乐部.
            Section {
                // Round 2 MP asset: cy-empty kind="empty" carries the MP two-layer illustration.
                ClubMPEmptyState(title: Text("payoutReceiver.noClub", tableName: "PayoutReceiver"), messageIdentifier: "payoutReceiver.noClub")
                ClubCreateMyClubLink(identity: session.clubIdentity, titleKey: "clubR3b.payout.createClub")
            }
        case .failed where missingClub:
            Section {
                ContentUnavailableView {
                    Label { Text("clubR3b.payout.clubMissing").accessibilityIdentifier("payoutReceiver.clubMissing") } icon: { Image(systemName: "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    Button { dismiss() } label: { Text("clubR3b.checkin.back") }
                        .buttonStyle(.cy(.primary))
                } }
            }
        case .failed(let issue):
            // CLB-r9-native-03: the read failure is a system ContentUnavailableView (title, the reason, 重新加载).
            Section {
                ContentUnavailableView {
                    Label { Text("payoutReceiver.loadFailed", tableName: "PayoutReceiver") } icon: { Image(systemName: "exclamationmark.triangle") }
                } description: {
                    PayoutReceiverIssueText(issue: issue, fallbackKey: "payoutReceiver.statusUnavailable")
                } actions: { CYStateActions {
                    Button { Task { await load() } } label: { Text("payoutReceiver.reload", tableName: "PayoutReceiver") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("payoutReceiver.reload")
                } }
            }
        case .ready(let status):
            Section {
                LabeledContent {
                    Text(verbatim: payoutText(status.stateKey, locale))
                        .foregroundStyle(tone(status.tone))
                } label: { Text("payoutReceiver.row.state", tableName: "PayoutReceiver") }
                    .accessibilityIdentifier("payoutReceiver.state." + status.pageState.rawValue)
                if status.paused {
                    LabeledContent { Text("payoutReceiver.pause.bindingRequired", tableName: "PayoutReceiver") }
                        label: { Text("payoutReceiver.row.reason", tableName: "PayoutReceiver") }
                }
                if status.payoutPending {
                    LabeledContent { Text("payoutReceiver.payoutPending", tableName: "PayoutReceiver") }
                        label: { Text("payoutReceiver.row.payout", tableName: "PayoutReceiver") }
                        .accessibilityIdentifier("payoutReceiver.payoutPending")
                }
            }
            // OWN-D-05.a: bind needs the MP-only wx.login code (MP payout-receiver/index.js:95-121). Without it the page
            // hands off to the mini-program. The hand-off sends nothing, so it shows whether or not the payout area is open.
            // Owner 2026-12-01 (v1 without IAP): with payouts off there is no mini-program hand-off either.
            if PayoutReceiverBridge.payoutOpen(session), status.bindKey != nil, PayoutReceiverBridge.weChatCode == nil { Section {
                // CLB-r9-payout-receiver-02: a row that points to the mini-program instead of a button that always fails.
                Label("payoutReceiver.bind.mpOnly", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("payoutReceiver.bind.mpOnly")
                // CLB-payout-receiver-01 interim (blocked on WeChat Open Platform + backend): copy the MP page path for this club.
                if let club = resolvedClubID ?? clubID {
                    Button {
                        LocalPasteboard.copy("\(OwnerDecisionReceiverCopy.miniProgramPath)?clubId=\(club)", lifetime: 600)
                        mpPathCopied = true
                    } label: { Label("payoutReceiver.bind.copyMPPath", systemImage: "doc.on.doc") }
                        .accessibilityIdentifier("payoutReceiver.bind.copyMPPath")
                    if mpPathCopied {
                        Text("payoutReceiver.bind.mpPathCopied").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            } }
            if PayoutReceiverBridge.payoutOpen(session) { Section {
                if let key = status.bindKey, PayoutReceiverBridge.weChatCode != nil {
                    Button { if !busy { confirmingBind = true } } label: { Text(LocalizedStringKey(key), tableName: "PayoutReceiver") }
                        .disabled(busy).accessibilityIdentifier("payoutReceiver.bind")
                }
                if status.pageState != .unbound, status.canUnbind {
                    Button(role: .destructive) { if !busy { confirmingUnbind = true } } label: { Text("payoutReceiver.unbind", tableName: "PayoutReceiver") }
                        .disabled(busy).accessibilityIdentifier("payoutReceiver.unbind")
                }
                if busy { ProgressView() }
                if bound { Label(payoutText("payoutReceiver.bound", locale), systemImage: "checkmark").foregroundStyle(CYColor.successText) }
                if let notice {
                    PayoutReceiverIssueText(issue: notice, fallbackKey: noticeFromUnbind ? "payoutReceiver.unbindFailed" : "payoutReceiver.bindFailed")
                        .font(.footnote).foregroundStyle(CYColor.warningText)
                        .accessibilityIdentifier("payoutReceiver.notice")
                }
            } }
        }
    }

    private func tone(_ raw: String) -> Color {
        switch raw { case "success": return .green; case "warning": return .orange; default: return .secondary }
    }

    private func load() async {
        generation += 1
        let mine = generation
        state = .loading
        do {
            var club = resolvedClubID ?? clubID
            if club == nil {
                guard self.mine else { missingClub = true; state = .failed(.rejected(code: "CLUB_REQUIRED", message: nil)); return }
                let clubs = try await PayoutReceiverBridge.call(session) { try await $0.settlementClubs(token: $1) }
                guard mine == generation else { return }
                guard let first = clubs.first else { state = .empty; return }
                club = first.id; resolvedClubID = first.id
            }
            guard let club else { return }
            let status = try await PayoutReceiverBridge.call(session) { try await $0.receiverStatus(clubID: club, token: $1) }
            guard mine == generation else { return }
            state = .ready(status)
        } catch {
            guard mine == generation else { return }
            state = .failed(error as? PayoutReceiverIssue ?? .network)
        }
    }

    private func bind() async {
        guard !busy, let club = resolvedClubID ?? clubID else { return }
        busy = true; notice = nil; noticeFromUnbind = false; bound = false
        defer { busy = false }
        guard let code = await PayoutReceiverBridge.weChatCode?(), !code.isEmpty else {
            notice = .rejected(code: "WECHAT_MINI_IDENTITY_REQUIRED", message: nil); return
        }
        do {
            try await PayoutReceiverBridge.call(session) { try await $0.bind(clubID: club, jsCode: code, token: $1) }
            bound = true
            await load()
        } catch { notice = error as? PayoutReceiverIssue ?? .network }
    }

    private func unbind() async {
        guard !busy, let club = resolvedClubID ?? clubID else { return }
        busy = true; notice = nil; noticeFromUnbind = true; bound = false
        defer { busy = false }
        do {
            try await PayoutReceiverBridge.call(session) { try await $0.unbind(clubID: club, token: $1) }
            await load()
        } catch { notice = error as? PayoutReceiverIssue ?? .network }
    }
}

/// Mini-program `pages/club/settlement?mine=1`: the owner's clubs; each opens that club's personal settlement.
@MainActor struct ClubSettlementMineView: View {
    @Environment(\.locale) private var locale
    @EnvironmentObject private var session: AppSession
    @State private var state: PayoutPageState<[PayoutSettlementClub]> = .loading
    // G2-wp-money: same quiet foreground re-read and account-switch reset as the club view (MP settlement?mine=1).
    @Environment(\.scenePhase) private var scenePhase
    @State private var reads = ClubSettlementReadEpoch()
    @State private var toastMessage: String?
    var body: some View {
        List {
            if !PayoutReceiverBridge.readsOpen(session) {
                PayoutAreaClosedNote()
            } else {
                switch state {
                case .loading: Section { CYLoadingState() }
                case .empty:
                    Section { ClubMPEmptyState(title: Text("clubSettlement.empty", tableName: "PayoutReceiver"), messageIdentifier: "clubSettlement.mine.empty") }
                case .failed(let issue):
                    Section { ClubSettlementLoadFailure(issue: issue) { await load() } }
                case .ready(let clubs):
                    Section {
                        ForEach(clubs) { club in
                            NavigationLink { ClubPersonalSettlementView(clubID: club.id, personal: true) } label: { Text(verbatim: club.name) }
                                .accessibilityIdentifier("clubSettlement.mine.club.\(club.id)")
                        }
                    }
                }
            }
        }
        .socialLiquidCanvas()
        .navigationTitle(Text("clubSettlement.title", tableName: "PayoutReceiver"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task(id: session.sessionRevision) { await load() }
        .onChange(of: scenePhase) { old, phase in
            if old == .background, phase == .active { Task { await load(background: true) } }
        }
        .cyToast(verbatimMessage: $toastMessage)
        .themeDomain(.player) // CLB-r10-nat-settlement-01: List draws the system background.
    }
    private func load(background: Bool = false) async {
        guard PayoutReceiverBridge.readsOpen(session) else { return }
        let hasData: Bool
        switch state { case .ready, .empty: hasData = true; default: hasData = false }
        let ticket = reads.begin(revision: session.sessionRevision, background: background, hasData: hasData)
        if !ticket.quiet { state = .loading }
        do {
            let clubs = try await PayoutReceiverBridge.call(session) { try await $0.settlementClubs(token: $1) }
            guard reads.accepts(ticket, revision: session.sessionRevision) else { return }
            state = clubs.isEmpty ? .empty : .ready(clubs)
        } catch {
            guard reads.accepts(ticket, revision: session.sessionRevision) else { return }
            if ticket.quiet { toastMessage = clubSettlementQuietRefreshNotice(error, locale: locale) }
            else { state = .failed(error as? PayoutReceiverIssue ?? .network) }
        }
    }
}

/// Mini-program `pages/club/settlement?clubId=&personal=1`: sessions (F-16), topics, and the owner direct ledger.
/// 提现 and 个人收款 stay off while those switches are closed. Withdrawal is never a bank form.
@MainActor struct ClubPersonalSettlementView: View {
    @Environment(\.locale) private var locale
    @EnvironmentObject private var session: AppSession
    let clubID: Int
    var personal = false
    @State private var state: PayoutPageState<ClubSettlementSummaryView> = .loading
    @State private var fundsAvailability: ClubOwnerFundsAvailability = .unknown
    @State private var complaintWaiting = false
    // G2-wp-money (MP settlement/index.js:131-139, 158-175): back from the background the page re-reads quietly and
    // keeps what it shows; a failed quiet read only toasts 结算数据没刷新成功. Another account drops the old rows.
    @Environment(\.scenePhase) private var scenePhase
    @State private var reads = ClubSettlementReadEpoch()
    @State private var toastMessage: String?
    var body: some View {
        // CLB-settlement-03 (fix-r3-club-b): the club view (`?clubId=` without personal=1) is the same page as
        // 管理 → 俱乐部结算, so it renders that one implementation (summary card, sessions, ledger, funds, topic rows).
        if !personal, let g = session.clubManagementContext.governance {
            ClubGovernanceReadView(operation: .settlement, scope: .init(clubID: clubID), identity: session.clubIdentity,
                                   access: g.access, coordinator: g.coordinator)
                .environment(\.clubOwnerRefundCoordinator, g.ownerRefund)
                .environment(\.clubOwnerFunds, g.ownerFunds)
                .environment(\.clubCustomerTopics, g.customerTopics)
        } else {
            personalBody
        }
    }

    private var personalBody: some View {
        List {
            if !PayoutReceiverBridge.readsOpen(session) {
                PayoutAreaClosedNote()
            } else {
                switch state {
                case .loading: Section { CYLoadingState() }
                case .empty: Section { ClubMPEmptyState(title: Text("clubSettlement.empty", tableName: "PayoutReceiver")) }
                case .failed(let issue):
                    Section { ClubSettlementLoadFailure(issue: issue) { await load() } }
                case .ready(let summary): ready(summary)
                }
            }
        }
        .socialLiquidCanvas()
        .navigationTitle(Text("clubSettlement.title", tableName: "PayoutReceiver"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task(id: session.sessionRevision) { await load() }
        .onChange(of: scenePhase) { old, phase in
            if old == .background, phase == .active { Task { await load(background: true) } }
        }
        .cyToast(verbatimMessage: $toastMessage)
        .themeDomain(.player) // CLB-r10-nat-settlement-01: List draws the system background.
    }

    @ViewBuilder private func ready(_ summary: ClubSettlementSummaryView) -> some View {
        // Live wxml: the direct ledger is the owner's only; 自由探索参考结算 follows for every club summary.
        if summary.isOwner { ClubDirectLedgerSection(scope: .club(clubID: clubID, topicID: nil)) }
        else { ClubFEReferenceSettlementHost() }
        // CLB-r9-settlement-01 (MP settlement wxml:13): cy-funds-stages for the owner or the personal view.
        if summary.isOwner || summary.personal {
            ClubPersonalFundsStagesSection(context: session.clubOwnerFundsContext(),
                                           availability: $fundsAvailability, complaintWaiting: $complaintWaiting)
        }
        if summary.isOwner { ClubPayoutReceiverLink(clubID: clubID) }
        if summary.isEmpty {
            Section { ClubMPEmptyState(title: Text("clubSettlement.empty", tableName: "PayoutReceiver"), messageIdentifier: "clubSettlement.empty") }
        }
        if !summary.topics.isEmpty {
            Section {
                // Live .settled-card: caption, server amount, and the unverified-count caption. Unknown is 金额待核验.
                VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                    Text("clubSettlement.settled", tableName: "PayoutReceiver")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                    Group {
                        if let amount = summary.settledAmountText {
                            Text(verbatim: ClubMoneyText.display(amount))
                        } else {
                            Text("clubSettlement.amountUnverified", tableName: "PayoutReceiver")
                        }
                    }
                    .cyText(.data2XL)
                    .foregroundStyle(CYColor.textPrimary)
                    if summary.unverifiedSettledCount > 0 {
                        Text(verbatim: String(localized: LocalizedStringResource("clubSettlement.unverifiedCount \(summary.unverifiedSettledCount)", table: "PayoutReceiver", locale: locale)))
                            .cyText(.caption)
                            .foregroundStyle(CYColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("clubSettlement.settledCard")
            }
        }
        // Live wxml paints 联系平台客服提现 under the card. It stays hidden while withdrawals are off.
        if ReleaseMoneyWriteSwitch.withdrawalEnabled, !summary.isEmpty {
            Section {
                NavigationLink { WithdrawalSupportContactView() } label: { Text("clubSettlement.withdrawSupport", tableName: "PayoutReceiver") }
                    .disabled(!fundsAvailability.allowsWithdraw)
                    .accessibilityIdentifier("clubSettlement.withdrawSupport")
            } footer: {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    if fundsAvailability == .zero && complaintWaiting {
                        Text("clubSettlement.withdraw.complaintWaiting").accessibilityIdentifier("clubSettlement.withdraw.complaintWaiting")
                    } else if fundsAvailability == .unknown && !summary.isOwner && !summary.personal {
                        Text("clubOps.settlement.withdraw.ownerOnly", tableName: "ClubOpsCustomer")
                    }
                    Text("clubSettlement.withdrawSupportHint", tableName: "PayoutReceiver")
                }
            }
        }
        ClubSettlementSessionsSection(sessions: summary.sessions)
        if !summary.topics.isEmpty {
            Section {
                ForEach(summary.topics) { row in
                    // CLB-settlement-04 (fix-r8-club): MP goTopicSettlement (js:243-254) opens coop/settlement-detail
                    // source=club by the row id (else topicId), keeping personal=1.
                    NavigationLink {
                        CoopClubSettlementScreen(reader: session.cooperationFlowReader, clubID: clubID,
                                                 recordID: String(row.id > 0 ? row.id : row.topicID), personal: summary.personal,
                                                 recordKey: row.id > 0 ? "id" : "topicId")
                    } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(verbatim: row.name).font(.headline)
                            Spacer()
                            if let amount = row.amountText { Text(verbatim: ClubMoneyText.display(amount)).monospacedDigit() }
                            else { Text("clubSettlement.chip.unverified", tableName: "PayoutReceiver") }
                        }
                        Text("clubSettlement.original \(ClubMoneyText.display(row.originalAmountText))", tableName: "PayoutReceiver").font(.subheadline)
                        Text("clubSettlement.adjustment \(ClubMoneyText.display(row.executedAdjustmentText))", tableName: "PayoutReceiver").font(.subheadline)
                        Text("clubSettlement.net \(ClubMoneyText.display(row.netAmountText))", tableName: "PayoutReceiver").font(.subheadline)
                        Text(verbatim: row.arrivedText).font(.subheadline).foregroundStyle(.secondary)
                        if row.showsPaidText { Text(verbatim: row.paidText).font(.subheadline).foregroundStyle(.secondary) }
                        Text(verbatim: payoutText(row.chipKey, locale))
                            .font(.subheadline)
                            .foregroundStyle(row.status == "settled" && row.amountText != nil ? CYColor.successText : Color.secondary)
                    }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("clubSettlement.topic.\(row.id)")
                }
            } header: { Text("clubSettlement.topics", tableName: "PayoutReceiver") }
        }
    }

    private func load(background: Bool = false) async {
        guard PayoutReceiverBridge.readsOpen(session) else { return }
        let hasData: Bool
        if case .ready = state { hasData = true } else { hasData = false }
        let ticket = reads.begin(revision: session.sessionRevision, background: background, hasData: hasData)
        if !ticket.quiet { state = .loading }
        do {
            let summary = try await PayoutReceiverBridge.call(session) { try await $0.settlementSummary(clubID: clubID, personal: personal, token: $1) }
            guard reads.accepts(ticket, revision: session.sessionRevision) else { return }
            state = .ready(summary)
        } catch {
            guard reads.accepts(ticket, revision: session.sessionRevision) else { return }
            if ticket.quiet { toastMessage = clubSettlementQuietRefreshNotice(error, locale: locale) }
            else { state = .failed(error as? PayoutReceiverIssue ?? .network) }
        }
    }
}

/// Live `cy-error`: 网络连接失败 / 网络没有连上, otherwise 结算数据暂不可用, both with 重新加载.
@MainActor private struct ClubSettlementLoadFailure: View {
    @Environment(\.locale) private var locale
    let issue: PayoutReceiverIssue
    let reload: () async -> Void
    var body: some View {
        if issue == .closed {
            PayoutReceiverIssueText(issue: issue, fallbackKey: "clubSettlement.unavailable")
        } else if issue == .network {
            ContentUnavailableView {
                Label {
                    Text(verbatim: ChannelCopy.text("网络连接失败", "Network connection failed", locale: locale))
                } icon: { Image(systemName: "exclamationmark.triangle") }
            } description: {
                Text(verbatim: ChannelCopy.text("网络没有连上", "Not connected", locale: locale))
            } actions: { reloadButton }
        } else {
            ContentUnavailableView {
                Label {
                    Text("clubSettlement.unavailable", tableName: "PayoutReceiver")
                } icon: { Image(systemName: "exclamationmark.triangle") }
            } description: {
                if let sentence = issue.serverSentence { Text(verbatim: sentence) }
            } actions: { reloadButton }
        }
    }

    private var reloadButton: some View {
        CYStateActions {
            Button { Task { await reload() } } label: { Text("payoutReceiver.reload", tableName: "PayoutReceiver") }
                .buttonStyle(.cy(.secondary))
        }
    }
}

/// Quiet refresh (MP onShow background): a transport failure says the network did not connect; any other miss keeps the catalog sentence.
private func clubSettlementQuietRefreshNotice(_ error: Error, locale: Locale) -> String {
    if (error as? PayoutReceiverIssue) == .network {
        return ChannelCopy.text("网络没有连上，结算数据没刷新", "Not connected, so the settlement did not refresh", locale: locale)
    }
    return payoutText("clubSettlement.refreshFailed", locale)
}

/// 各场次结算 (F-16 session money, paid straight to the owner). Shared by the personal settlement page and the
/// 管理 → 结算 read (CLB-settlement-01), so both show the same rows.
struct ClubSettlementSessionsSection: View {
    let sessions: [ClubSettlementSummaryView.Session]
    var body: some View {
        if !sessions.isEmpty {
            Section {
                ForEach(sessions) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { Text(verbatim: row.name).font(.headline); Spacer(); Text(verbatim: row.netText).monospacedDigit() }
                        Text(verbatim: row.dateText).font(.subheadline).foregroundStyle(.secondary)
                        if let gross = row.grossText { Text("clubSettlement.gross \(gross)", tableName: "PayoutReceiver").font(.subheadline) }
                        if let fee = row.feeText {
                            if let rate = row.feeRateText { Text("clubSettlement.feeWithRate \(rate) \(fee)", tableName: "PayoutReceiver").font(.subheadline) }
                            else { Text("clubSettlement.fee \(fee)", tableName: "PayoutReceiver").font(.subheadline) }
                        }
                        if let merchantFee = row.merchantFeeText { Text("clubSettlement.merchantFee \(merchantFee)", tableName: "PayoutReceiver").font(.subheadline) }
                        Text(verbatim: row.payeeText).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("clubSettlement.session.\(row.activityID)")
                }
            } header: { Text("clubSettlement.sessions", tableName: "PayoutReceiver") }
        }
    }
}

/// Owner-only row on the club settlement page (mini-program `openPayoutReceiver`).
struct ClubPayoutReceiverLink: View {
    let clubID: Int
    var body: some View {
        // Owner 2026-12-01 (v1 without IAP): payouts are off, so the receiver entry is not built.
        if ReleaseMoneyWriteSwitch.payoutEnabled {
        Section {
            NavigationLink { ClubPayoutReceiverView(clubID: clubID) } label: {
                Label { Text("payoutReceiver.title", tableName: "PayoutReceiver") } icon: { Image(systemName: "person.crop.circle.badge.checkmark") }
            }
            .accessibilityIdentifier("clubSettlement.openPayoutReceiver")
        }
        }
    }
}

/// `cy-club-direct-ledger`: 「商家计酬」 (club view) or 「俱乐部计酬」 (merchant view), paid by the club directly.
/// On the club settlement page a ready ledger with no rows is not drawn (k4: three ¥0.00 cells would read as a debt).
@MainActor struct ClubDirectLedgerSection: View {
    @EnvironmentObject private var session: AppSession
    let scope: ClubDirectLedger.Scope
    @State private var state: PayoutPageState<ClubDirectLedger> = .loading
    private var isClub: Bool { if case .club = scope { return true } else { return false } }

    var body: some View {
        ledgerBody
        // CLB-G17 / CLB-r7-D-01 (fix-r8-club): MP settlement wxml:9-11, the reference settlement follows the ledger.
        if isClub { ClubFEReferenceSettlementHost() }
    }

    private var ledgerBody: some View {
        Group {
            if !PayoutReceiverBridge.readsOpen(session) {
                EmptyView()
            } else if case .ready(let ledger) = state, isClub, ledger.rows.isEmpty {
                EmptyView()
            } else {
                Section {
                    switch state {
                    case .loading, .empty: CYSkeleton(variant: .row, label: "wallet.loading").listRowBackground(Color.clear)
                    case .failed:
                        HStack {
                            Text("directLedger.failed", tableName: "PayoutReceiver").foregroundStyle(.secondary)
                            Spacer()
                            Button { Task { await load() } } label: { Text("payoutReceiver.retry", tableName: "PayoutReceiver") }
                                .accessibilityIdentifier("directLedger.retry")
                        }
                    case .ready(let ledger): rows(ledger)
                    }
                } header: {
                    HStack {
                        Text(LocalizedStringKey(isClub ? "directLedger.title.club" : "directLedger.title.merchant"), tableName: "PayoutReceiver")
                        Spacer()
                        if case .ready(let ledger) = state { Text("directLedger.count \(ledger.activeCount)", tableName: "PayoutReceiver").monospacedDigit() }
                    }
                } footer: { Text("directLedger.subtitle", tableName: "PayoutReceiver") }
            }
        }
        .task(id: scope) { await load() }
    }

    @ViewBuilder private func rows(_ ledger: ClubDirectLedger) -> some View {
        HStack(spacing: 12) {
            stat("directLedger.stat.open", ledger.openCents)
            stat("directLedger.stat.settled", ledger.settledCents)
            stat("directLedger.stat.refundDue", ledger.refundDueCents)
        }
        if ledger.rows.isEmpty {
            Text("directLedger.empty", tableName: "PayoutReceiver").foregroundStyle(.secondary)
        }
        ForEach(ledger.rows) { row in
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("directLedger.redemption \(String(row.redemptionID))", tableName: "PayoutReceiver").font(.headline)
                    HStack(spacing: 4) {
                        Text(verbatim: row.timeText)
                        Text(verbatim: "·").accessibilityHidden(true)
                        Text(LocalizedStringKey(row.statusKey), tableName: "PayoutReceiver")
                    }.font(.subheadline).foregroundStyle(.secondary)
                    if let claim = row.claimNumber { Text("directLedger.claim \(claim)", tableName: "PayoutReceiver").font(.subheadline) }
                    if let voucher = row.voucher { Text("directLedger.voucher \(voucher)", tableName: "PayoutReceiver").font(.subheadline) }
                }
                Spacer()
                Text(verbatim: ClubDirectLedger.amountText(row.amountCents)).monospacedDigit()
                    .strikethrough(row.status == "VOID")
                    .foregroundStyle(row.status == "VOID" ? Color.secondary : Color.primary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("directLedger.row.\(row.id)")
        }
        if !ledger.rows.isEmpty {
            // Live hint under the rows. The mini-program button is WeChat contact; this build has no WeChat SDK
            // and does not open the withdraw sheet from the ledger.
            Text("directLedger.support", tableName: "PayoutReceiver")
                .cyText(.caption)
                .foregroundStyle(CYColor.textTertiary)
        }
    }

    private func stat(_ key: String, _ cents: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringKey(key), tableName: "PayoutReceiver").font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: ClubDirectLedger.amountText(cents)).font(.headline).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        guard PayoutReceiverBridge.readsOpen(session) else { return }
        state = .loading
        do {
            let scope = self.scope
            state = .ready(try await PayoutReceiverBridge.call(session) { try await $0.directLedger(scope, token: $1) })
        } catch { state = .failed(error as? PayoutReceiverIssue ?? .network) }
    }
}

/// 「我的」 entries: club owners get 俱乐部结算 (mine list) and 个人收款 (mine=1); merchants get 收款账户.
@MainActor struct PayoutAccountLinks: View {
    @Environment(\.locale) private var locale
    enum Audience { case club, merchant }
    let audience: Audience
    var body: some View {
        // Owner 2026-12-01 (v1 without IAP): settlement, payout-receiver and payout-account entries follow the payout switch.
        if ReleaseMoneyWriteSwitch.payoutEnabled { links }
    }
    @ViewBuilder private var links: some View {
        switch audience {
        case .club:
            NavigationLink { ClubSettlementMineView() } label: {
                Label(payoutText("clubSettlement.title", locale), systemImage: "yensign.circle")
            }.accessibilityIdentifier("account.clubSettlementMine")
            NavigationLink { ClubPayoutReceiverView(clubID: nil, mine: true) } label: {
                Label(payoutText("payoutReceiver.title", locale), systemImage: "person.crop.circle.badge.checkmark")
            }.accessibilityIdentifier("account.payoutReceiver")
        case .merchant:
            NavigationLink { MerchantPayoutAccountView() } label: {
                Label(payoutText("payoutAccount.title", locale), systemImage: "building.columns")
            }.accessibilityIdentifier("account.merchantPayoutAccount")
        }
    }
}
