#if DEBUG
import CheinRoute
import Foundation
import Testing
@testable import L09ClubOffice

@MainActor
@Suite struct L09ClubOfficeFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        // Tests/L09ClubOfficeTests/<file> → Tests → CheinUI → repo root.
        let root: URL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data: Data = try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-merchant-1224.json"))
        return try CheinFixtureWorld.document(json: data, role: role)
    }

    @Test func memberAndLeaderHaveNoOffice() async throws {
        for role in [CheinFixtureRole.member, .leader] {
            let data = L09ClubOfficeFixtureData(try Self.doc(role))
            #expect(data.l09SignedIn)
            guard case .empty = await data.l09OwnedClubs() else { Issue.record("owned clubs not empty for \(role)"); continue }
            guard case .empty = await data.l09SettlementClubs() else { Issue.record("settlement clubs not empty"); continue }
            guard case .failed(let message) = await data.l09Funds() else { Issue.record("funds not refused"); continue }
            #expect(message == L09LoadMessage.noPermission)
            guard case .empty = await data.l09PayoutDefaultClub() else { Issue.record("payout club not empty"); continue }
        }
    }

    @Test func directorOwnsOneClubWithSettlementAndFunds() async throws {
        let data = L09ClubOfficeFixtureData(try Self.doc(.director))
        guard case .loaded(let clubs) = await data.l09OwnedClubs() else { Issue.record("no clubs"); return }
        #expect(clubs.map(\.id) == [9101])
        guard case .loaded(let summary) = await data.l09SettlementSummary(clubID: 9101) else { Issue.record("no summary"); return }
        #expect(summary.topics.count == 2)
        #expect(summary.sessions.count == 1)
        guard case .loaded(let ledger) = await data.l09DirectLedger(clubID: 9101) else { Issue.record("no ledger"); return }
        #expect(ledger.count == 2)
        guard case .loaded(let funds) = await data.l09Funds() else { Issue.record("no funds"); return }
        #expect(funds.withdrawablePositive)
        #expect(funds.complaintPeriod.count == 1)
        guard case .loaded(let status) = await data.l09PayoutStatus(clubID: 9101) else { Issue.record("no payout"); return }
        #expect(status.state == "normal")
        guard case .loaded(let hub) = await data.l09EventOpsHub(clubID: 9101, activityID: nil) else { Issue.record("no hub"); return }
        #expect(hub.canManage)
        #expect(hub.roster == nil)
    }

    @Test func merchantHasBoundPayoutAndLargerLedger() async throws {
        let data = L09ClubOfficeFixtureData(try Self.doc(.merchant))
        guard case .loaded(let clubs) = await data.l09OwnedClubs() else { Issue.record("no clubs"); return }
        #expect(clubs.count == 2)
        guard case .loaded(let ledger) = await data.l09DirectLedger(clubID: 9201) else { Issue.record("no ledger"); return }
        #expect(ledger.count == 6)
        #expect(Set(ledger.map(\.status)) == ["OPEN", "SETTLED", "VOID", "REFUND_DUE", "REFUNDED"])
        guard case .loaded(let summary) = await data.l09SettlementSummary(clubID: 9201) else { Issue.record("no summary"); return }
        #expect(Set(summary.topics.map(\.status)) == ["settled", "pending", "void"])
        #expect(summary.topics.contains { $0.amountText == nil })
        guard case .empty = await data.l09SettlementSummary(clubID: 9202) else { Issue.record("second club not empty"); return }
        guard case .failed = await data.l09SettlementSummary(clubID: 1) else { Issue.record("unknown club not refused"); return }

        guard case .loaded(let club) = await data.l09PayoutDefaultClub() else { Issue.record("no default club"); return }
        #expect(club == 9201)
        guard case .loaded(let bound) = await data.l09PayoutStatus(clubID: 9201) else { Issue.record("no payout"); return }
        #expect(bound.state == "bound")
        #expect(await data.l09PayoutUnbind(clubID: 9201) == .done)
        guard case .loaded(let after) = await data.l09PayoutStatus(clubID: 9201) else { Issue.record("no payout"); return }
        #expect(after.state == "normal")
        #expect(await data.l09PayoutBind(clubID: 9201) == .done)

        guard case .loaded(let hub) = await data.l09EventOpsHub(clubID: 9201, activityID: 8001) else { Issue.record("no hub"); return }
        #expect(hub.topics?.count == 2)
        #expect(hub.series?.count == 3)
        #expect(hub.roster?.buckets["waitlist"]?.count == 3)
        #expect(hub.rosterFailed == false)
        guard case .loaded(let cancelled) = await data.l09EventOpsHub(clubID: 9202, activityID: 1) else { Issue.record("no hub"); return }
        #expect(cancelled.cancelled)
        #expect(cancelled.rosterFailed)
    }
}
#endif
