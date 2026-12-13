import CheinApp
import XCTest

final class RoutingTests: XCTestCase {
    func testEveryPageHasExactlyOneOwner() {
        var seen: [String: CheinLane] = [:]
        for lane in CheinLane.allCases {
            for page in lane.pages {
                XCTAssertNil(seen[page.id], "\(page.id) is owned by \(seen[page.id]!) and \(lane)")
                seen[page.id] = lane
            }
        }
        XCTAssertGreaterThanOrEqual(seen.count, 200)
    }
}
