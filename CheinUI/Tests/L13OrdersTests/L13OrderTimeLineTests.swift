import CheinDesign
import XCTest
@testable import L13Orders

/// An order's time line: the dates, else until when the ticket can be played, else nothing. Never a dash.
final class L13OrderTimeLineTests: XCTestCase {
    private func order(when: String, until: String?, status: L13OrderStatus = .notStarted) -> L13Order {
        let plain = CheinCopy(zh: "外滩", en: "Bund")
        return L13Order(id: "1", title: plain, mode: plain, modeTone: .ok, when: CheinCopy(zh: when, en: when), address: nil,
                        status: status, price: 0, qty: 1, points: 0, pointYuan: 0, number: "1", ticket: plain, org: plain,
                        team: false, free: true, reason: nil,
                        facts: L13OrderFacts(paidAt: nil, registrant: nil, phone: nil, signupDate: nil, redeemedAt: nil,
                                             validUntil: until))
    }

    func testDatesStay() {
        XCTAssertEqual(order(when: "12.12 19:30", until: "2027-03-24 23:59:59").timeLine.zh, "12.12 19:30")
    }

    func testOpenPlaySaysUntilWhen() {
        let line = order(when: "", until: "2027-03-24 23:59:59").timeLine
        XCTAssertEqual(line.zh, "可玩至 3月24日")
        XCTAssertEqual(line.en, "Playable until Mar 24")
    }

    func testNoLineWithoutADayOrForAClosedOrder() {
        for until in [nil, "", "—", "soon", "2027-13-40"] { XCTAssertEqual(order(when: "", until: until).timeLine.zh, "") }
        for status in [L13OrderStatus.refunded, .cancelled, .completed, .pendingPayment] {
            XCTAssertEqual(order(when: "", until: "2027-03-24", status: status).timeLine.zh, "")
        }
    }

    func testRefundLineHasNoLooseDot() {
        XCTAssertEqual(L13Copy.ticketLine("单人票", 1, "").zh, "单人票 × 1")
    }

    /// QA-574 (c): the ticket's validity line, English in the L13 form; Chinese as approved.
    func testTicketValidityReadsAsEnglishDate() {
        let line = L13TicketDates.validUntil("03.26 10:48")
        XCTAssertEqual(line.zh, "03.26 10:48 前有效")
        XCTAssertEqual(line.en, "Valid until Mar 26, 10:48")
        // A day without a time, or anything unreadable, stays as sent.
        XCTAssertEqual(L13TicketDates.validUntil("2026-03-26").en, "Valid until 2026-03-26")
    }

    /// A ticket that starts later: `Starts Mar 26`, as the other English dates of L13.
    func testUpcomingTagReadsAsEnglishDate() {
        let tag = L13TicketDates.starts(month: 3, day: 26)
        XCTAssertEqual(tag.zh, "3月26日开始")
        XCTAssertEqual(tag.en, "Starts Mar 26")
    }
}
