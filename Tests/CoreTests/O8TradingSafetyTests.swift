import XCTest
@testable import QuestifyCore

/// O8 (wave-1224): coupon validity copy, duplicate check-in refusal and masked contact.
final class O8TradingSafetyTests: XCTestCase {
    private func chinaDate(_ raw: String) -> Date { CouponValidityTime.parse(raw)! }

    func testUntilDayHasNoTimeOfDayAndMatchesThePrototype() {
        let now = chinaDate("2026-12-21 12:00:00")
        let sameYear = CouponValidityTime.untilDay("2026-12-31 23:59:59", now: now)
        XCTAssertEqual(sameYear?.zh, "12月31日")
        XCTAssertEqual(sameYear?.en, "Dec 31")
        let nextYear = CouponValidityTime.untilDay("2027-01-01", now: now)
        XCTAssertEqual(nextYear?.zh, "2027年1月1日")
        XCTAssertEqual(nextYear?.en, "Jan 1, 2027")
        XCTAssertNil(CouponValidityTime.untilDay("2026-13-01", now: now))
        XCTAssertNil(CouponValidityTime.untilDay("soon", now: now))
        XCTAssertNil(CouponValidityTime.untilDay(nil, now: now))
    }

    func testUntilDayUsesChinaTimeNotTheDeviceZone() {
        // 2026-12-31 23:59:59 +08:00 is still Dec 31 in China even though it is Dec 31 15:59 UTC.
        XCTAssertEqual(CouponValidityTime.untilDay("2026-12-31 23:59:59", now: chinaDate("2026-06-01 00:00:00"))?.zh, "12月31日")
        XCTAssertEqual(CouponValidityTime.untilDay("2026-01-01 00:00:00", now: chinaDate("2026-06-01 00:00:00"))?.en, "Jan 1")
    }

    func testRangeTextStopsAtMinutes() {
        XCTAssertEqual(CouponValidityTime.rangeText(start: "2026-12-01 00:00:00", end: "2026-12-31 23:59:59"),
                       "2026.12.01 00:00 – 2026.12.31 23:59")
        XCTAssertNil(CouponValidityTime.rangeText(start: nil, end: "2026-12-31 23:59:59"))
        XCTAssertNil(CouponValidityTime.rangeText(start: "2026-12-01", end: "2026-12-31 23:59:59"))
    }

    func testAlreadyScannedTicketIsNotRetryable() {
        XCTAssertEqual(TicketEntryRefusal.classify(message: "该票已核销", seatVerified: false), .alreadyUsed)
        XCTAssertEqual(TicketEntryRefusal.classify(message: "此席已核销，请勿重复提供权益", seatVerified: false), .alreadyUsed)
        XCTAssertEqual(TicketEntryRefusal.classify(message: "您已签到", seatVerified: false), .alreadyUsed)
        XCTAssertEqual(TicketEntryRefusal.classify(message: nil, seatVerified: true), .alreadyUsed)
        XCTAssertEqual(TicketEntryRefusal.classify(message: "网络繁忙", seatVerified: false), .retryable("网络繁忙"))
        XCTAssertEqual(TicketEntryRefusal.classify(message: "  ", seatVerified: false), .retryable(nil))
        XCTAssertEqual(TicketEntryRefusal.classify(message: nil, seatVerified: false), .retryable(nil))
    }

    func testPhonesAreAlwaysMasked() {
        XCTAssertEqual(ContactPhoneMask.display("13812345621"), "138****5621")
        XCTAssertEqual(ContactPhoneMask.display("+86 138 1234 5621"), "138****5621")
        XCTAssertEqual(ContactPhoneMask.display("138****5621"), "138****5621")
        XCTAssertNil(ContactPhoneMask.display("微信 abc"))
        XCTAssertNil(ContactPhoneMask.display("12345"))
        XCTAssertNil(ContactPhoneMask.display(nil))
    }
}
