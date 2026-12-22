#if DEBUG
import CheinRoute
import Foundation
import Testing
@testable import L14Wallet

@MainActor
@Suite struct L14WalletFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        // Tests/L14WalletTests/<file> → Tests → CheinUI → repo root.
        let root: URL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data: Data = try Data(contentsOf: root.appendingPathComponent("handoff/fixtures/fixture-merchant-1224.json"))
        return try CheinFixtureWorld.document(json: data, role: role)
    }

    @Test func overviewCoversEveryInvoiceState() async throws {
        let data = L14WalletFixtureData(try Self.doc(.member))
        #expect(data.l14SignedIn)
        guard case .loaded(let overview) = await data.l14InvoiceOverview(manual: false) else { Issue.record("no overview"); return }
        #expect(overview.titles.count == 2)
        #expect(overview.applyGroups.count == 3)
        #expect(overview.applyGroups.last?.blocked == true)
        #expect(Set(overview.invoices.map(\.key)) == ["ing", "paused", "issued", "rejected", "cancelled"])
        guard case .loaded(let issued) = await data.l14InvoiceDetail(id: "fx-inv-3") else { Issue.record("no detail"); return }
        #expect(issued.invoiceNo == "FX00000001")
        #expect(issued.orderCount == 2)
        guard case .failed = await data.l14InvoiceDetail(id: "missing") else { Issue.record("unknown id loaded"); return }
    }

    @Test func writesChangeTheLocalLists() async throws {
        let data = L14WalletFixtureData(try Self.doc(.member))
        #expect(await data.l14CancelInvoice(id: "fx-inv-1") == .done)
        guard case .loaded(let cancelled) = await data.l14InvoiceDetail(id: "fx-inv-1") else { Issue.record("no detail"); return }
        #expect(cancelled.key == "cancelled")
        #expect(await data.l14CancelInvoice(id: "fx-inv-3") == .rejected(code: nil))

        #expect(await data.l14ApplyInvoice(titleID: "fx-title-1", orderIDs: ["fx-ord-101", "fx-ord-102"]) == .done)
        guard case .loaded(let overview) = await data.l14InvoiceOverview(manual: false) else { Issue.record("no overview"); return }
        #expect(overview.invoices.count == 6)
        #expect(overview.invoices.first?.total == 300)
        #expect(overview.applyGroups.count == 2)

        #expect(await data.l14SaveTitle(id: nil, company: true, name: "示例新抬头", taxNo: "91000000000000000X", isDefault: true) == .done)
        #expect(await data.l14DeleteTitle(id: "fx-title-2") == .done)
        guard case .loaded(let after) = await data.l14InvoiceOverview(manual: false) else { Issue.record("no overview"); return }
        #expect(after.titles.count == 2)
        #expect(after.titles.filter(\.isDefault).count == 1)
    }

    @Test func pointsLoad() async throws {
        let data = L14WalletFixtureData(try Self.doc(.director))
        guard case .loaded(let points) = await data.l14Points() else { Issue.record("no points"); return }
        #expect(points.count == 4)
        #expect(points.contains { $0.delta == nil && $0.after == nil })
    }

    @Test func withdrawalsDifferByRole() async throws {
        for role in [CheinFixtureRole.member, .leader] {
            let data = L14WalletFixtureData(try Self.doc(role))
            guard case .empty = await data.l14Withdrawals(more: false) else { Issue.record("\(role) has withdrawals"); continue }
        }

        let director = L14WalletFixtureData(try Self.doc(.director))
        guard case .loaded(let one) = await director.l14Withdrawals(more: false) else { Issue.record("no director page"); return }
        #expect(one.rows.count == 3)
        #expect(one.hasMore == false)

        let merchant = L14WalletFixtureData(try Self.doc(.merchant))
        guard case .loaded(let first) = await merchant.l14Withdrawals(more: false) else { Issue.record("no first page"); return }
        #expect(first.rows.count == 4)
        #expect(first.hasMore)
        #expect(Set(first.rows.map(\.status)) == [0, 1, 2, 3])
        #expect(first.rows.contains { $0.amount == nil })
        guard case .loaded(let second) = await merchant.l14Withdrawals(more: true) else { Issue.record("no second page"); return }
        #expect(second.rows.count == 6)
        #expect(second.hasMore == false)
        #expect(second.moreFailed == false)
    }
}
#endif
