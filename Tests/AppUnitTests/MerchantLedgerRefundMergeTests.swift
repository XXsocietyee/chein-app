import XCTest
@testable import Questify

/// G2 pages-ops (MP pages/merchant/ledger/index.js:306-400): the store-wide 核销与退款 ledger merges the three
/// aftercare buckets for aftercare readers, never under 不结现金, and a filter switch reuses the refund rows.
@MainActor final class MerchantLedgerRefundMergeTests: XCTestCase {
    func testStoreLedgerMergesRefundBucketsAndFiltersThem() async throws {
        let reader = try LedgerRefundFake()
        let model = MerchantLedgerRedemptionsModel(reader: reader)
        await model.reload()
        XCTAssertEqual(model.phase, .loaded)
        XCTAssertEqual(reader.queries.filter { if case .aftercare = $0 { return true }; return false }.count, 3)
        XCTAssertFalse(model.refunds.isEmpty)
        XCTAssertTrue(model.items.contains { $0.isRefund })
        XCTAssertTrue(model.items.contains { !$0.isRefund })
        XCTAssertEqual(Set(model.items.map(\.id)).count, model.items.count)

        model.select(.noCash)
        await model.reload()
        XCTAssertEqual(model.filter, .noCash)
        XCTAssertFalse(model.items.contains { $0.isRefund })
    }

    func testTopicLedgerNeverReadsRefunds() async throws {
        let reader = try LedgerRefundFake()
        let model = MerchantLedgerRedemptionsModel(reader: reader, topicID: 7)
        await model.reload()
        XCTAssertFalse(reader.queries.contains { if case .aftercare = $0 { return true }; return false })
        XCTAssertTrue(model.refunds.isEmpty)
    }
}

@MainActor private final class LedgerRefundFake: MerchantBusinessReading {
    var scope: MerchantBusinessScope? = .init(realm: "synthetic", accountID: 99, epoch: 1)
    var isConfigured = true, isOfflineExample = true, canExecuteSyntheticMutation = false
    var authorizationGeneration: UUID? = UUID()
    let accessValue: MerchantBusinessAccess
    var queries: [MerchantBusinessQuery] = []
    init() throws {
        accessValue = try .init(try XCTUnwrap(MerchantBusinessSyntheticFixtures.decode(MerchantBusinessSyntheticFixtures.access).object))
    }
    func access() async throws -> MerchantBusinessAccess { accessValue }
    func snapshot(_ query: MerchantBusinessQuery) async throws -> MerchantBusinessSnapshot {
        queries.append(query)
        return try .init(access: accessValue, document: .init(query: query, payload: MerchantBusinessSyntheticFixtures.payload(query)))
    }
    func redemptions(filter: String, page: Int, topicID: Int) async throws -> MerchantBusinessSnapshot {
        try await snapshot(.redemptions(filter: filter, page: page))
    }
    func execute(_ mutation: MerchantBusinessMutation, requestID: String, scope: MerchantBusinessScope) async throws -> MerchantBusinessReceipt {
        XCTFail("no writes"); throw MerchantBusinessFailure.disabled
    }
}
