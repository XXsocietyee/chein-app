import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

/// club-checkin times at the place (`timezone`, `startAtUtc` of the check-in detail), and the customers row count.
@Suite struct L09PlaceTimeTests {
    private static let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!

    private static func record(zone: String?, utc: String?) -> L09CheckinRecord {
        L09CheckinRecord(
            registrationID: 1, displayName: "Lin", avatarURL: nil, phoneText: "—", phoneCallable: false,
            statusCode: "VERIFIED", statusText: "", statusTimeText: "2026-08-31 14:08:00", sessionTimeText: "2026-08-31 14:00",
            topicName: "Night walk", topicID: 9, coverURL: nil, orderNo: "1", ticketText: "", orderTimeText: "",
            paidAmountText: "", verifyTimeText: "2026-08-31 14:08", storeName: "", operatorName: "", railStep: 2,
            refunded: false, memberID: 41, timeZoneID: zone, sessionStartUtc: utc
        )
    }

    @Test func checkinSessionAtAKnownPlaceIsThePlacesTime() {
        let value: L09CheckinRecord = Self.record(zone: "America/Los_Angeles", utc: "2026-08-31T06:00:00Z")
        #expect(L09CheckinText.session(value) == "2026-08-30 23:00")
        #expect(L09CheckinText.verifyTime(value) == "08-30 23:08")
    }

    @Test func checkinWithoutAKnownZoneKeepsTodaysTime() {
        #expect(Self.record(zone: nil, utc: "2026-08-31T06:00:00Z").placeZone == nil)
        #expect(Self.record(zone: "+08:00", utc: nil).placeZone == nil)
        #expect(L09CheckinText.session(Self.record(zone: nil, utc: nil), zone: Self.shanghai) == "2026-08-31 14:00")
    }

    @Test func customersRowCountsOneVisitInTheSingular() {
        let one: L09LiveCustomer = L09LiveCustomer(id: 1, displayName: "Lin", hasRemark: false, pendingCount: 0,
                                                   pendingTopic: nil, verifiedCount: 1, lastVisit: nil, subText: nil)
        #expect(L09CustomersLive.customer(one).summary.en == "Redeemed 1 time")
        let two: L09LiveCustomer = L09LiveCustomer(id: 2, displayName: "Lin", hasRemark: false, pendingCount: 0,
                                                   pendingTopic: nil, verifiedCount: 2, lastVisit: "08-31", subText: nil)
        #expect(L09CustomersLive.customer(two).summary.en == "Redeemed 2 times · Last 08-31")
    }
}
