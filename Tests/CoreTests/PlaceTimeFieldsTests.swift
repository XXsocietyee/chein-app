import XCTest
@testable import QuestifyCore

/// Step 5 of the server plan us-event-timezone-20261224: the optional `timezone` and UTC fields on the event list,
/// event page, tickets, public route, wallet and order rows and the order page. Raw text only; never a decode failure.
final class PlaceTimeFieldsTests: XCTestCase {
    private let zoned = #""timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-12T03:40:00Z""#
    private let broken = #""timezone":8,"startAtUtc":{"at":1},"endAtUtc":true,"signupDeadlineUtc":[],"usableFromUtc":null,"usableUntilUtc":"   ","refundDeadlineUtc":12.5"#

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    private let expected = PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T00:40:00Z",
                                           endAtUtc: "2026-12-12T03:40:00Z")

    func testLenientReaderKeepsTextTrimsAndDropsEverythingElse() throws {
        struct Probe: Decodable { let fields: PlaceTimeFields; init(from decoder: Decoder) throws { fields = PlaceTimeFields(lenient: decoder) } }
        XCTAssertEqual(try decode(Probe.self, #"{"timezone":" America/Los_Angeles ","signupDeadlineUtc":"2026-12-11T10:00:00Z","usableFromUtc":"2026-12-12T00:00:00Z","usableUntilUtc":"2026-12-13T00:00:00Z","refundDeadlineUtc":"2026-12-10T16:00:00Z"}"#).fields,
                       PlaceTimeFields(timezone: "America/Los_Angeles", signupDeadlineUtc: "2026-12-11T10:00:00Z",
                                       usableFromUtc: "2026-12-12T00:00:00Z", usableUntilUtc: "2026-12-13T00:00:00Z",
                                       refundDeadlineUtc: "2026-12-10T16:00:00Z"))
        XCTAssertEqual(try decode(Probe.self, "{" + broken + "}").fields, PlaceTimeFields.empty)
        XCTAssertTrue(try decode(Probe.self, "{}").fields.isEmpty)
        XCTAssertEqual(try decode([Probe].self, #"["text", 3, null]"#).map(\.fields), [PlaceTimeFields.empty, PlaceTimeFields.empty, PlaceTimeFields.empty])
    }

    func testEventListRow() throws {
        XCTAssertEqual(try decode(ActivitySummary.self, #"{"id":1,"startDate":"2026-12-12 08:40:00","# + zoned + "}").placeTime, expected)
        let old = try decode(ActivitySummary.self, #"{"id":1,"startDate":"2026-12-12 08:40:00"}"#)
        XCTAssertEqual(old.placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(old.startDate, "2026-12-12 08:40:00")
        XCTAssertEqual(try decode(ActivitySummary.self, #"{"id":1,"# + broken + "}").placeTime, PlaceTimeFields.empty)
    }

    func testEventPageAndItsTickets() throws {
        let ticket = #"{"id":3,"name":"Adult","startTime":"2026-12-12 08:40:00","timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","signupDeadlineUtc":"2026-12-11T10:00:00Z"}"#
        let page = try decode(ActivityDetail.self, #"{"id":1,"name":"A","# + zoned + #","omsTicketList":["# + ticket + "]}")
        XCTAssertEqual(page.summary.placeTime, expected)
        XCTAssertEqual(page.tickets.first?.placeTime,
                       PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T00:40:00Z",
                                       signupDeadlineUtc: "2026-12-11T10:00:00Z"))
        XCTAssertEqual(page.tickets.first?.startTime, "2026-12-12 08:40:00")
        let old = try decode(ActivityDetail.self, #"{"id":1,"name":"A","omsTicketList":[{"id":3,"name":"Adult"}]}"#)
        XCTAssertEqual(old.summary.placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(old.tickets.first?.placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(ActivityDetail.self, #"{"id":1,"name":"A","# + broken + #","omsTicketList":[{"id":3,"name":"Adult","# + broken + "}]}").tickets.count, 1)
    }

    func testPublicRouteAndItsTickets() throws {
        let route = try decode(TopicDetail.self, #"{"id":17,"name":"Route","# + zoned + #","omsTicketList":[{"id":3,"name":"T","# + zoned + "}]}")
        XCTAssertEqual(route.placeTime, expected)
        XCTAssertEqual(route.tickets.first?.placeTime, expected)
        XCTAssertEqual(try decode(TopicTicket.self, #"{"id":3,"name":"T","# + zoned + "}").placeTime, expected)
        XCTAssertEqual(try decode(TopicDetail.self, #"{"id":17,"name":"Route"}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(TopicDetail.self, #"{"id":17,"name":"Route","# + broken + "}").placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(TopicTicket.self, #"{"id":3,"name":"T","# + broken + "}").placeTime, PlaceTimeFields.empty)
    }

    func testWalletAndOrderListRow() throws {
        let row = try decode(TicketWalletTicket.self, #"{"id":7,"usableFrom":"2026-12-12 08:00:00","timezone":"America/Los_Angeles","usableFromUtc":"2026-12-12T00:00:00Z","usableUntilUtc":"2026-12-13T00:00:00Z","startAtUtc":"2026-12-12T00:40:00Z"}"#)
        XCTAssertEqual(row.placeTime, PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T00:40:00Z",
                                                      usableFromUtc: "2026-12-12T00:00:00Z", usableUntilUtc: "2026-12-13T00:00:00Z"))
        XCTAssertEqual(row.usableFrom, "2026-12-12 08:00:00")
        XCTAssertEqual(try decode(TicketWalletTicket.self, #"{"id":7}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(TicketWalletTicket.self, #"{"id":7,"# + broken + "}").placeTime, PlaceTimeFields.empty)
    }

    func testOrderPage() throws {
        let fields = #""timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-12T03:40:00Z","refundDeadlineUtc":"2026-12-10T16:00:00Z""#
        let order = PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T00:40:00Z",
                                    endAtUtc: "2026-12-12T03:40:00Z", refundDeadlineUtc: "2026-12-10T16:00:00Z")
        XCTAssertEqual(try decode(ProfileOrder.self, "{\"id\":1," + fields + "}").placeTime, order)
        XCTAssertEqual(try decode(OrderLifecycleDetail.self, "{\"id\":7," + fields + "}").placeTime, order)
        XCTAssertEqual(try decode(ProfileOrder.self, #"{"id":1}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(OrderLifecycleDetail.self, #"{"id":7}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(ProfileOrder.self, #"{"id":1,"# + broken + "}").placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(OrderLifecycleDetail.self, #"{"id":7,"# + broken + "}").placeTime, PlaceTimeFields.empty)
    }
    // ui-3 12-26 zones: the same optional fields on the theme list, saved themes, the sessions of a theme,
    // my projects and the official events. Missing, null, mistyped and unknown values never fail the row.

    func testThemeListAndSavedThemesRow() throws {
        let row = try decode(TopicSummary.self, #"{"id":17,"name":"Route","startDate":"2026-12-12 08:40:00","# + zoned + "}")
        XCTAssertEqual(row.placeTime, expected)
        XCTAssertEqual(row.startDate, "2026-12-12 08:40:00")
        XCTAssertEqual(try decode(TopicSummary.self, #"{"id":17,"name":"Route"}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(TopicSummary.self, #"{"id":17,"name":"Route","# + broken + "}").placeTime, PlaceTimeFields.empty)
    }

    func testSessionsOfATheme() throws {
        let session = try decode(TopicActivitySummary.self, #"{"id":101,"name":"Night","startDate":"2026-12-12 08:40:00","# + zoned + "}")
        XCTAssertEqual(session.placeTime, expected)
        XCTAssertEqual(session.startDate, "2026-12-12 08:40:00")
        XCTAssertEqual(try decode(TopicActivitySummary.self, #"{"id":101,"name":"Night"}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(TopicActivitySummary.self, #"{"id":101,"name":"Night","# + broken + "}").placeTime, PlaceTimeFields.empty)
        // A theme with one zoned and one older session keeps both.
        let page = try decode(TopicDetail.self, #"{"id":17,"name":"Route","activityList":[{"id":101,"name":"A","# + zoned + #"},{"id":102,"name":"B"}]}"#)
        XCTAssertEqual(page.activities?.map(\.placeTime), [expected, PlaceTimeFields.empty])
    }

    func testMyProjectsRow() throws {
        let row = try decode(CreatorContentProject.self, #"{"id":7,"bizType":"activity","startTime":"2026-12-12 08:40:00","# + zoned + "}")
        XCTAssertEqual(row.placeTime, expected)
        XCTAssertEqual(row.startTime, "2026-12-12 08:40:00")
        XCTAssertEqual(try decode(CreatorContentProject.self, #"{"id":7,"bizType":"topic"}"#).placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(try decode(CreatorContentProject.self, #"{"id":7,"bizType":"topic","# + broken + "}").placeTime, PlaceTimeFields.empty)
    }

    func testOfficialEventsWithSignupStartInWinterAndSummer() throws {
        // Los Angeles: PST (-8) on Jan 15, PDT (-7) on Jul 15. Core keeps the server's instants as sent.
        let winter = #"{"id":5,"title":"Winter","timezone":"America/Los_Angeles","startAtUtc":"2098-01-15T18:00:00Z","endAtUtc":"2098-01-15T20:00:00Z","signupStartUtc":"2098-01-01T16:00:00Z"}"#
        XCTAssertEqual(try decode(OfficialEvent.self, winter).placeTime,
                       PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2098-01-15T18:00:00Z",
                                       endAtUtc: "2098-01-15T20:00:00Z", signupStartUtc: "2098-01-01T16:00:00Z"))
        let summer = #"{"id":6,"title":"Summer","timezone":"America/Los_Angeles","startAtUtc":"2098-07-15T17:00:00Z"}"#
        XCTAssertEqual(try decode(OfficialEvent.self, summer).placeTime,
                       PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2098-07-15T17:00:00Z"))
        let old = try decode(OfficialEvent.self, #"{"id":5,"title":"Old","activityStart":"2098-01-16 10:00:00"}"#)
        XCTAssertEqual(old.placeTime, PlaceTimeFields.empty)
        XCTAssertNotNil(old.activityStart)
        let mixed = try decode(OfficialEvent.self, #"{"id":5,"title":"Odd","# + broken + #","signupStartUtc":5}"#)
        XCTAssertEqual(mixed.placeTime, PlaceTimeFields.empty)
        XCTAssertEqual(mixed.title, "Odd")
        XCTAssertEqual(try decode([OfficialEvent].self, "[" + winter + #",{"id":7,"title":"Plain"}]"#).map(\.id), [5, 7])
    }

    func testUnknownZoneNameIsKeptAsTextForThePageRuleToRefuse() throws {
        // Core decides nothing; `CheinPlaceTime.zone` refuses unknown names and offsets, and the page keeps today's text.
        let row = try decode(TopicSummary.self, #"{"id":17,"timezone":"Mars/Olympus","startAtUtc":"not a time"}"#)
        XCTAssertEqual(row.placeTime, PlaceTimeFields(timezone: "Mars/Olympus", startAtUtc: "not a time"))
        XCTAssertEqual(try decode(OfficialEvent.self, #"{"id":5,"title":"T","timezone":"+08:00"}"#).placeTime.timezone, "+08:00")
    }
}
