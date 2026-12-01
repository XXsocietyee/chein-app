import XCTest
@testable import QuestifyCore

/// G2-wp-money: mini-program `pages/club/settlement` read rules (`_loadEpoch`, `_acceptRead`, onShow background read).
final class ClubSettlementReadEpochTests: XCTestCase {
    func testFirstReadIsNeverQuiet() {
        var reads = ClubSettlementReadEpoch()
        let ticket = reads.begin(revision: 1, background: true, hasData: true)
        XCTAssertFalse(ticket.quiet, "nothing was loaded for this session yet")
        XCTAssertTrue(reads.accepts(ticket, revision: 1))
    }

    func testForegroundReReadKeepsRowsOnlyForTheSameSessionWithData() {
        var reads = ClubSettlementReadEpoch()
        _ = reads.begin(revision: 4, background: false, hasData: false)
        XCTAssertTrue(reads.begin(revision: 4, background: true, hasData: true).quiet)
        XCTAssertFalse(reads.begin(revision: 4, background: true, hasData: false).quiet, "an error or loading page reloads in full")
        XCTAssertFalse(reads.begin(revision: 4, background: false, hasData: true).quiet, "pull to refresh clears like the MP")
        XCTAssertFalse(reads.begin(revision: 5, background: true, hasData: true).quiet, "another account never keeps old rows")
    }

    func testLaterReadOrAnotherSessionDropsAnEarlierAnswer() {
        var reads = ClubSettlementReadEpoch()
        let first = reads.begin(revision: 2, background: false, hasData: false)
        let second = reads.begin(revision: 2, background: false, hasData: false)
        XCTAssertFalse(reads.accepts(first, revision: 2))
        XCTAssertTrue(reads.accepts(second, revision: 2))
        XCTAssertFalse(reads.accepts(second, revision: 3), "signed out or switched while the read was in flight")
    }
}
