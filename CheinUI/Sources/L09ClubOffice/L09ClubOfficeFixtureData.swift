#if DEBUG
import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// DEBUG only. The fixture world's club office (`handoff/fixtures/fixture-merchant-1224.json`): owned clubs,
// settlement, direct ledger, funds, payout binding and the event-ops hub, all from the role-merged document.
// Writes (bind / unbind) succeed locally and change the in-memory status; nothing reaches a server.

/// The club office pages' data in the fixture world. One object answers `L09ClubOfficeData`, `L09PayoutData` and
/// `L09EventOpsData` (as the live `L09ClubOfficeLive` does).
///
/// Roles come from the file's `roles` blocks: `member` / `leader` own no club (`l09OwnedClubs` is `.empty`, the
/// money reads answer no-permission); `director` and `merchant` own clubs with settlement and funds; `merchant`
/// also has a bound payout and the larger ledger.
@MainActor
public final class L09ClubOfficeFixtureData: L09ClubOfficeData, L09PayoutData, L09EventOpsData {
    let ownedClubs: [L09OwnedClub]
    let settlementClubs: [L09OwnedClub]
    let summaries: [Int: L09LiveSummary]
    let ledgers: [Int: [L09LiveLedgerRow]]
    let funds: L09LiveFunds?
    private(set) var payout: [Int: L09PayoutStatus]
    let hubs: [Int: L09EventOpsHub]
    let rosters: [Int: L09EventRoster]

    public init(_ doc: CheinFixtureNode) {
        ownedClubs = doc.list("ownedClubs").map { L09ClubOfficeFixtureData.club($0) }
        settlementClubs = doc.list("settlementClubs").map { L09ClubOfficeFixtureData.club($0) }

        var summaries: [Int: L09LiveSummary] = [:]
        for node in doc.list("summaries") {
            summaries[node.int("clubId")] = L09ClubOfficeFixtureData.summary(node)
        }
        self.summaries = summaries

        var ledgers: [Int: [L09LiveLedgerRow]] = [:]
        for node in doc.list("ledger") {
            ledgers[node.int("clubId"), default: []].append(L09ClubOfficeFixtureData.ledgerRow(node))
        }
        self.ledgers = ledgers

        if let node = doc["funds"], L09ClubOfficeFixtureData.isObject(node) {
            funds = L09ClubOfficeFixtureData.funds(node)
        } else {
            funds = nil
        }

        var payout: [Int: L09PayoutStatus] = [:]
        for node in doc.list("payout") {
            payout[node.int("clubId")] = L09PayoutStatus(
                state: node.str("state", "normal"),
                payoutPending: node.bool("payoutPending"),
                canUnbind: node.bool("canUnbind")
            )
        }
        self.payout = payout

        var hubs: [Int: L09EventOpsHub] = [:]
        var rosters: [Int: L09EventRoster] = [:]
        for node in doc.list("eventOps") {
            let clubID: Int = node.int("clubId")
            hubs[clubID] = L09ClubOfficeFixtureData.hub(node)
            if let roster = node["roster"], L09ClubOfficeFixtureData.isObject(roster) {
                rosters[clubID] = L09ClubOfficeFixtureData.roster(roster)
            }
        }
        self.hubs = hubs
        self.rosters = rosters
    }

    // MARK: L09ClubOfficeData

    public var l09SignedIn: Bool { true }
    public var l09SettlementOpen: Bool { true }
    public var l09WithdrawalOpen: Bool { true }

    public func l09OwnedClubs() async -> CheinLoad<[L09OwnedClub]> {
        ownedClubs.isEmpty ? .empty : .loaded(ownedClubs)
    }

    public func l09SettlementClubs() async -> CheinLoad<[L09OwnedClub]> {
        settlementClubs.isEmpty ? .empty : .loaded(settlementClubs)
    }

    public func l09SettlementSummary(clubID: Int) async -> CheinLoad<L09LiveSummary> {
        guard let summary = summaries[clubID] else { return .failed(message: L09LoadMessage.noPermission) }
        return summary.isEmpty ? .empty : .loaded(summary)
    }

    public func l09DirectLedger(clubID: Int) async -> CheinLoad<[L09LiveLedgerRow]> {
        let known: Bool = settlementClubs.contains { $0.id == clubID } || ownedClubs.contains { $0.id == clubID }
        guard known else { return .failed(message: L09LoadMessage.noPermission) }
        let rows: [L09LiveLedgerRow] = ledgers[clubID] ?? []
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    public func l09Funds() async -> CheinLoad<L09LiveFunds> {
        guard let funds else { return .failed(message: L09LoadMessage.noPermission) }
        return .loaded(funds)
    }

    public func l09SignInView() -> AnyView {
        AnyView(EmptyView())
    }

    // MARK: L09PayoutData

    public var l09PayoutWritesOpen: Bool { true }

    public var l09PayoutBindOpen: Bool { true }

    public func l09PayoutDefaultClub() async -> CheinLoad<Int> {
        guard let first = settlementClubs.first else { return .empty }
        return .loaded(first.id)
    }

    public func l09PayoutStatus(clubID: Int) async -> CheinLoad<L09PayoutStatus> {
        guard let status = payout[clubID] else { return .failed(message: L09LoadMessage.noPermission) }
        return .loaded(status)
    }

    public func l09PayoutBind(clubID: Int) async -> L09PayoutWrite {
        guard let current = payout[clubID] else { return .failed(message: CheinFixtureCopy.refused.zh) }
        payout[clubID] = L09PayoutStatus(state: "bound", payoutPending: current.payoutPending, canUnbind: true)
        return .done
    }

    public func l09PayoutUnbind(clubID: Int) async -> L09PayoutWrite {
        guard let current = payout[clubID] else { return .failed(message: CheinFixtureCopy.refused.zh) }
        payout[clubID] = L09PayoutStatus(state: "normal", payoutPending: current.payoutPending, canUnbind: false)
        return .done
    }

    // MARK: L09EventOpsData

    public func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub> {
        guard let hub = hubs[clubID] else { return .failed(message: L09LoadMessage.noPermission) }
        guard activityID != nil else { return .loaded(hub) }
        let roster: L09EventRoster? = rosters[clubID]
        return .loaded(L09EventOpsHub(
            canManage: hub.canManage,
            canCheckin: hub.canCheckin,
            topics: hub.topics,
            series: hub.series,
            roster: roster,
            rosterFailed: roster == nil,
            cancelled: hub.cancelled,
            cancelReason: hub.cancelReason
        ))
    }

    // MARK: Mapping

    nonisolated static func isObject(_ node: CheinFixtureNode) -> Bool {
        if case .fields = node { return true }
        return false
    }

    nonisolated static func club(_ node: CheinFixtureNode) -> L09OwnedClub {
        L09OwnedClub(id: node.int("id"), name: node.str("name"), memberCount: node["memberCount"]?.intValue,
                     logoURL: node.optStr("logo"), pendingRequests: node.optInt("pendingJoinRequestCount"))
    }

    nonisolated static func summary(_ node: CheinFixtureNode) -> L09LiveSummary {
        let topics: [L09LiveTopic] = node.list("topics").map { (t: CheinFixtureNode) -> L09LiveTopic in
            L09LiveTopic(
                id: t.int("id"),
                name: t.str("name"),
                amountText: t.optStr("amountText"),
                originalAmountText: t.str("originalAmountText"),
                executedAdjustmentText: t.str("executedAdjustmentText"),
                netAmountText: t.str("netAmountText"),
                arrivedText: t.str("arrivedText"),
                paidText: t.str("paidText"),
                status: t.str("status", "settled")
            )
        }
        let sessions: [L09LiveSession] = node.list("sessions").map { (s: CheinFixtureNode) -> L09LiveSession in
            L09LiveSession(
                activityID: s.int("activityId"),
                name: s.str("name"),
                dateText: s.str("dateText"),
                netText: s.str("netText"),
                payeeText: s.str("payeeText"),
                grossText: s.optStr("grossText"),
                feeText: s.optStr("feeText"),
                feeRateText: s.optStr("feeRateText"),
                merchantFeeText: s.optStr("merchantFeeText")
            )
        }
        return L09LiveSummary(
            settledAmountText: node.optStr("settledAmountText"),
            unverifiedCount: node.int("unverifiedCount"),
            topics: topics,
            sessions: sessions,
            isOwner: node.bool("isOwner", true),
            personal: node.bool("personal", true)
        )
    }

    nonisolated static func ledgerRow(_ node: CheinFixtureNode) -> L09LiveLedgerRow {
        L09LiveLedgerRow(
            id: node.int("id"),
            redemptionID: node.int("redemptionId"),
            amountText: node.str("amountText"),
            status: node.str("status", "OPEN"),
            claimNumber: node.optStr("claimNumber"),
            voucher: node.optStr("voucher"),
            timeText: node.str("timeText")
        )
    }

    nonisolated static func funds(_ node: CheinFixtureNode) -> L09LiveFunds {
        let periods: [L09LiveComplaintPeriod] = node.list("complaintPeriod").map { (p: CheinFixtureNode) -> L09LiveComplaintPeriod in
            L09LiveComplaintPeriod(amountText: p.str("amountText"), availableDate: p.str("availableDate"))
        }
        return L09LiveFunds(
            amountsKnown: node.bool("amountsKnown", true),
            pendingText: node.str("pendingText"),
            disputedText: node.str("disputedText"),
            withdrawableText: node.str("withdrawableText"),
            withdrawablePositive: node.bool("withdrawablePositive"),
            complaintPeriod: periods
        )
    }

    nonisolated static func hub(_ node: CheinFixtureNode) -> L09EventOpsHub {
        let topics: [L09EventTopic] = node.list("topics").map { (t: CheinFixtureNode) -> L09EventTopic in
            L09EventTopic(
                id: t.int("id"),
                name: t.optStr("name"),
                rangeZh: t.optStr("rangeZh"),
                rangeEn: t.optStr("rangeEn"),
                ownClub: t.bool("ownClub", true),
                priceText: t.optStr("priceText"),
                free: t.bool("free"),
                meetingPoint: t.optStr("meetingPoint"),
                sessionTicketCount: t.int("sessionTicketCount"),
                paymentNotice: t.str("paymentNotice")
            )
        }
        let series: [L09EventSeries] = node.list("series").map { (s: CheinFixtureNode) -> L09EventSeries in
            L09EventSeries(
                id: s.int("id"),
                topicID: s.int("topicId"),
                topicName: s.optStr("topicName"),
                recurrence: s.str("recurrence", "ONCE"),
                waitlistEnabled: s["waitlistEnabled"]?.boolValue
            )
        }
        return L09EventOpsHub(
            canManage: node.bool("canManage"),
            canCheckin: node.bool("canCheckin"),
            topics: topics,
            series: series,
            roster: nil,
            rosterFailed: false,
            cancelled: node.bool("cancelled"),
            cancelReason: node.optStr("cancelReason")
        )
    }

    nonisolated static func roster(_ node: CheinFixtureNode) -> L09EventRoster {
        var buckets: [String: [L09RosterPerson]] = [:]
        for key in ["registered", "waitlist", "arrived", "noShow"] {
            buckets[key] = node.list(key).map { (p: CheinFixtureNode) -> L09RosterPerson in
                L09RosterPerson(id: p.int("id"), name: p.optStr("name"), phone: p.optStr("phone"), waitState: p.optStr("waitState"),
                                correctionVersion: p["correctionVersion"]?.intValue)
            }
        }
        return L09EventRoster(
            buckets: buckets,
            correctionStart: node.optStr("correctionStart"),
            correctionEnd: node.optStr("correctionEnd"),
            correctionOpen: node["correctionOpen"]?.boolValue
        )
    }
}
#endif
