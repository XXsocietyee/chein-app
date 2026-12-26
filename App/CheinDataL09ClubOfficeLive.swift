import CheinRoute
import Foundation
import L08Clubs
import L09ClubOffice
import SwiftUI

/// Live data for the native `club-workbench` and `club-settlement` pages (lane L09ClubOffice).
///
/// Built from the same readers the old screens used:
/// - workbench (`MPReviewedPageScreen` `pages/club/workbench/index` → `ClubSingleOwnedEntry`): `AppSession.clubOwned()`;
/// - settlement (`MPParityRoute.clubSettlement(mine: true)` → `ClubSettlementMineView` → `ClubPersonalSettlementView`):
///   `PayoutReceiverBridge` `settlementClubs`, `settlementSummary(personal: true)` and `directLedger(.club)`, and the
///   funds stages through `AppSession.clubOwnerFundsContext()`.
/// Reads only. No write leaves from here; withdrawal stays the platform-support contact.
@MainActor final class L09ClubOfficeLive: L09ClubOfficeData {
    /// Internal so the wave-2 page extensions (`CheinDataL09ClubOffice*Live.swift`) read through the same session.
    weak var session: AppSession?
    /// The server switches `club-event-ops` reads (`clubEventTimezone`), as `ClubLoopFlags` reads the club loop's.
    lazy var eventOpsFlags: ClubLoopFlags? = session.map { (owner: AppSession) -> ClubLoopFlags in ClubLoopFlags(session: owner) }

    init(session: AppSession) {
        self.session = session
    }

    var l09SignedIn: Bool {
        guard let session else { return false }
        return session.token != nil && session.clubIdentity.isSignedIn
    }

    /// Owner 2026-12-01: settlement opens only while payouts are on (else the old route's unavailable state), and the
    /// reads need a configured API (else the old page's closed note).
    var l09SettlementOpen: Bool {
        guard let session else { return false }
        // US leaders have no WeChat payout and see no CNY: settlement (and the payout page behind it) stays closed.
        return ReleaseMoneyWriteSwitch.payoutEnabled && PayoutReceiverBridge.readsOpen(session)
            && RegionalLaunchConfiguration.storefrontMarket == .china
    }

    var l09WithdrawalOpen: Bool { ReleaseMoneyWriteSwitch.withdrawalEnabled }

    func l09OwnedClubs() async -> CheinLoad<[L09OwnedClub]> {
        guard let session else { return .failed(message: "") }
        do {
            let rows: [ClubRecord] = try await session.clubOwned()
            if rows.isEmpty { return .empty }
            return .loaded(rows.map { (row: ClubRecord) -> L09OwnedClub in L09OwnedClub(
                id: row.id, name: row.name, memberCount: row.sourceMemberCount, logoURL: row.logo,
                pendingRequests: row.pendingJoinRequestCount
            ) })
        } catch {
            return .failed(message: error is URLError ? L09LoadMessage.offline : "")
        }
    }

    func l09SettlementClubs() async -> CheinLoad<[L09OwnedClub]> {
        guard let session else { return .failed(message: "") }
        do {
            let clubs: [PayoutSettlementClub] = try await PayoutReceiverBridge.call(session) { service, token in
                try await service.settlementClubs(token: token)
            }
            if clubs.isEmpty { return .empty }
            return .loaded(clubs.map { (club: PayoutSettlementClub) -> L09OwnedClub in L09OwnedClub(id: club.id, name: club.name) })
        } catch {
            return Self.failure(error)
        }
    }

    func l09SettlementSummary(clubID: Int) async -> CheinLoad<L09LiveSummary> {
        guard let session else { return .failed(message: "") }
        do {
            let summary: ClubSettlementSummaryView = try await PayoutReceiverBridge.call(session) { service, token in
                try await service.settlementSummary(clubID: clubID, personal: true, token: token)
            }
            return .loaded(Self.summary(summary))
        } catch {
            return Self.failure(error)
        }
    }

    func l09DirectLedger(clubID: Int) async -> CheinLoad<[L09LiveLedgerRow]> {
        guard let session else { return .failed(message: "") }
        do {
            let ledger: ClubDirectLedger = try await PayoutReceiverBridge.call(session) { service, token in
                try await service.directLedger(.club(clubID: clubID, topicID: nil), token: token)
            }
            if ledger.rows.isEmpty { return .empty }
            return .loaded(ledger.rows.map { (row: ClubDirectLedger.Row) -> L09LiveLedgerRow in
                L09LiveLedgerRow(id: row.id, redemptionID: row.redemptionID, amountText: ClubDirectLedger.amountText(row.amountCents),
                                 status: row.status, claimNumber: row.claimNumber, voucher: row.voucher, timeText: row.timeText)
            })
        } catch {
            return Self.failure(error)
        }
    }

    func l09Funds() async -> CheinLoad<L09LiveFunds> {
        guard let session else { return .failed(message: "") }
        let context: ClubOwnerFundsContext = session.clubOwnerFundsContext()
        guard let reader = context.reader, reader.isConfigured else { return .failed(message: "") }
        do {
            let value: WalletFundsStages = try await reader.readClubOwnerFunds()
            guard context.isCurrent() else { return .failed(message: "") }
            let periods: [L09LiveComplaintPeriod] = value.complaintPeriod.map { (item: WalletFundsStages.Period) -> L09LiveComplaintPeriod in
                L09LiveComplaintPeriod(amountText: Self.money(item.amount),
                                       availableDate: LocaleDisplay.civil(item.availableDate, locale: .current))
            }
            return .loaded(L09LiveFunds(
                amountsKnown: value.amountsKnown,
                pendingText: Self.money(value.pendingSettlement),
                disputedText: Self.money(value.disputed),
                withdrawableText: Self.money(value.withdrawable),
                withdrawablePositive: ClubOwnerFundsAvailability(value) == .positive,
                complaintPeriod: periods
            ))
        } catch {
            return .failed(message: error is URLError ? L09LoadMessage.offline : "")
        }
    }

    func l09SignInView() -> AnyView {
        AnyView(NativeLoginHost(session: session))
    }

    /// 创建俱乐部 only where creating a club is open: club-mine's own check.
    func l09ClubCreation() async -> L09ClubCreation {
        switch await L08ClubCreationCheck.closed() {
        case .some(true): return .closed
        case .some(false): return .allowed
        case .none: return .unknown
        }
    }

    // MARK: mapping

    /// Owner decision 9: ¥ with two decimals through the shared club formatter.
    private static func money(_ amount: WalletAmount) -> String {
        ClubMoneyText.display("¥" + amount.text)
    }

    private static func summary(_ value: ClubSettlementSummaryView) -> L09LiveSummary {
        let topics: [L09LiveTopic] = value.topics.map { (row: ClubSettlementSummaryView.Topic) -> L09LiveTopic in
            L09LiveTopic(
                id: row.id,
                name: row.name,
                amountText: row.amountText.map { (text: String) -> String in ClubMoneyText.display(text) },
                originalAmountText: ClubMoneyText.display(row.originalAmountText),
                executedAdjustmentText: ClubMoneyText.display(row.executedAdjustmentText),
                netAmountText: ClubMoneyText.display(row.netAmountText),
                arrivedText: row.arrivedText,
                paidText: row.paidText,
                status: row.status
            )
        }
        let sessions: [L09LiveSession] = value.sessions.map { (row: ClubSettlementSummaryView.Session) -> L09LiveSession in
            L09LiveSession(
                activityID: row.activityID,
                name: row.name,
                dateText: row.dateText,
                netText: row.netText,
                payeeText: row.payeeText,
                grossText: row.grossText,
                feeText: row.feeText,
                feeRateText: row.feeRateText,
                merchantFeeText: row.merchantFeeText
            )
        }
        return L09LiveSummary(
            settledAmountText: value.settledAmountText.map { (text: String) -> String in ClubMoneyText.display(text) },
            unverifiedCount: value.unverifiedSettledCount,
            topics: topics,
            sessions: sessions,
            isOwner: value.isOwner,
            personal: value.personal
        )
    }

    /// A transport failure is the offline state; a known code or a human server sentence is the error detail.
    private static func failure<Value: Sendable>(_ error: Error) -> CheinLoad<Value> {
        guard let issue = error as? PayoutReceiverIssue else {
            return .failed(message: error is URLError ? L09LoadMessage.offline : "")
        }
        if issue == .network { return .failed(message: L09LoadMessage.offline) }
        if let key = issue.codeKey { return .failed(message: payoutText(key, Locale.current)) }
        return .failed(message: issue.serverSentence ?? "")
    }
}

// MARK: - Shared governance read (wave 2 office pages)

extension L09ClubOfficeLive {
    /// One read through the same `ClubGovernanceAccess` the old 管理 screens (`ClubGovernanceReadView`) used.
    func l09GovernanceRead(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope,
                           options: [String: ClubGovernanceValue] = [:]) async throws -> ClubGovernanceSnapshot {
        guard let session else { throw ClubGovernanceFailure.signedOut }
        return try await session.clubGovernanceAccess.read(operation, scope: scope, options: options)
    }

    /// A governance failure as the page's `CheinLoad` message: offline, no-permission, missing-param, or the
    /// server's own sentence (empty for a generic error).
    static func l09GovernanceFailure<Value: Sendable>(_ error: Error) -> CheinLoad<Value> {
        if error is URLError { return .failed(message: L09LoadMessage.offline) }
        guard let failure = error as? ClubGovernanceFailure else { return .failed(message: "") }
        switch failure {
        case .forbidden, .signedOut:
            return .failed(message: L09LoadMessage.noPermission)
        case .invalidRequest:
            return .failed(message: L09LoadMessage.missingParam)
        default:
            return .failed(message: failure.message ?? "")
        }
    }
}

@MainActor enum L09ClubOfficeLiveRegistration {
    static func register(_ session: AppSession) {
        let live: L09ClubOfficeLive = L09ClubOfficeLive(session: session)
        CheinData.register(L09ClubOfficeData.self, live)
        CheinData.register(L09CustomersData.self, live)
        CheinData.register(L09CheckinData.self, live)
        CheinData.register(L09GovernanceData.self, live)
        CheinData.register(L09EventOpsData.self, live)
        CheinData.register(L09PayoutData.self, live)
        CheinData.register(L09LiveBoardData.self, live)
        // 活动导演台: the approved page around the existing `PlayDirectorCoordinator`.
        let director: L09DirectorLive = L09DirectorLive(session: session)
        CheinData.register(L09DirectorData.self, director)
        // Every way into 活动导演台 / 队伍状态 (club detail, activity detail, topic detail) reads `CheinDirector.canRead`.
        CheinData.register(CheinDirectorAccess.self, director)
        // club-detail 成员与活动概况: plays, completions and the completion rate (`L08ClubNumbersData`, below).
        CheinData.register(L08ClubNumbersData.self, live)
    }
}

// MARK: - club-detail overview numbers (L08 `L08ClubNumbersData`)

/// 成员与活动概况 for the club's owner: the same `stats` read and projection (`ClubStatsOverview`) the old
/// `ClubStatsOverviewView` used. Only numbers the server sent reach the page; an unknown rate stays nil.
extension L09ClubOfficeLive: L08ClubNumbersData {
    /// The China host only (a US build has none), with a configured governance reader.
    var clubNumbersAvailable: Bool {
        guard let session else { return false }
        return RegionalLaunchConfiguration.storefrontMarket == .china && session.clubGovernanceAccess.isConfigured
    }

    var clubNumbersAccount: String? {
        guard let identity: ClubReadIdentity = session?.clubGovernanceAccess.identity,
              let accountID: Int = identity.accountID, accountID > 0 else { return nil }
        return "\(accountID)|\(identity.epoch)"
    }

    func clubNumbers(clubID: Int) async -> L08ClubNumbersResult {
        guard let session, clubID > 0 else { return .failed(offline: false) }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, (identity.accountID ?? 0) > 0 else { return .refused }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID)
        let context: ClubGovernanceReadContext = ClubGovernanceReadContext(
            operation: .stats, scope: scope, identity: identity, viewerRevision: 0,
            authorizationGeneration: access.authorizationGeneration, accessIdentity: ObjectIdentifier(access))
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.stats, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            let overview: ClubStatsOverview = try ClubStatsOverview(snapshot: snapshot, context: context)
            return .loaded(L08ClubNumbers(plays: overview.participants, completions: overview.completed,
                                          ratePercent: Self.ratePercent(overview.completion)))
        } catch {
            return Self.numbersFailure(error)
        }
    }

    /// The server's percentage; no participants or an unknown rate is no number.
    private static func ratePercent(_ completion: ClubStatsCompletion) -> Double? {
        if case .percentage(let value) = completion { return value }
        return nil
    }

    private static func numbersFailure(_ error: Error) -> L08ClubNumbersResult {
        if error is URLError { return .failed(offline: true) }
        if let failure = error as? ClubGovernanceFailure, failure == .forbidden || failure == .signedOut {
            return .refused
        }
        if let api = error as? APIError, api == .unauthorized { return .refused }
        return .failed(offline: false)
    }
}
