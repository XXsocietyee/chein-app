import XCTest
@testable import Questify

/// MP wave2 9bbbb769 (club/customers restoreTail): a same-filter re-read after a save loads back to the depth shown.
@MainActor final class ClubOpsCustomerPagerDepthTests: XCTestCase {
    private func page(_ ids: Range<Int>, total: Int, month: Int = 1) throws -> ClubOpsCustomerListPresentation {
        try ClubOpsCustomerListPresentation(value: rawPage(ids, total: total, month: month))
    }
    private func rawPage(_ ids: Range<Int>, total: Int, month: Int = 1) -> ClubGovernanceValue {
        .object(["total": .integer(total), "monthNew": .integer(month), "items": .array(ids.map {
            .object(["memberId": .integer($0), "verifiedCount": .integer(1), "pendingCount": .integer(0)])
        })])
    }

    func testSameFilterReReadRestoresLoadedDepth() async throws {
        let pager = ClubOpsCustomerPager()
        pager.adopt(try page(1..<51, total: 120), filterKey: "all|")
        await pager.loadMore { _ in self.rawPage(51..<101, total: 120) }
        XCTAssertEqual(pager.list?.rows.count, 100)
        // Saved on the detail page: the first page is read again (one row changed, so it is a new value).
        pager.adopt(try page(1..<51, total: 120, month: 2), filterKey: "all|")
        XCTAssertEqual(pager.restoreTarget, 100)
        var asked: [Int] = []
        await pager.restoreDepth { number in asked.append(number); return self.rawPage(51..<101, total: 120, month: 2) }
        XCTAssertEqual(asked, [2]); XCTAssertEqual(pager.list?.rows.count, 100)
    }

    func testNewFilterStartsFromPageOne() throws {
        let pager = ClubOpsCustomerPager()
        pager.adopt(try page(1..<51, total: 120), filterKey: "all|")
        pager.adopt(try page(1..<11, total: 10), filterKey: "all|林")
        XCTAssertNil(pager.restoreTarget)
    }
}
