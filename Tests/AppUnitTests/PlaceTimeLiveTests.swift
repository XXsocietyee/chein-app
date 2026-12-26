import CheinRoute
import L11Checkout
import L17Topics
import XCTest
@testable import Questify

/// Server plan us-event-timezone-20261224 step 5, part 2: event page, checkout, public route page, discover and the
/// old route page show their times at the place. A Los Angeles event on a Shanghai phone and on a Los Angeles phone,
/// winter (PST) and summer (PDT), a local day before the China day, and no zone (today's output: the helpers say nil).
@MainActor final class PlaceTimeLiveTests: XCTestCase {
    private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
    private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
    private let zh = Locale(identifier: "zh_CN")
    private let en = Locale(identifier: "en_US")

    // China 2026-12-12 08:40 / 11:40 = Los Angeles Fri 2026-12-11 16:40 / 19:40 PST (the day before the China day).
    private let winterStart = "2026-12-12 08:40:00", winterEnd = "2026-12-12 11:40:00"
    private let winter = PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T00:40:00Z",
                                         endAtUtc: "2026-12-12T03:40:00Z")
    private let winterText = PlaceTimeFields(timezone: "America/Los_Angeles")
    // China 2026-07-04 10:00 = Los Angeles Fri 2026-07-03 19:00 PDT.
    private let summerStart = "2026-07-04 10:00:00"
    private let summer = PlaceTimeFields(timezone: "America/Los_Angeles", startAtUtc: "2026-07-04T02:00:00Z")
    private let noZone = PlaceTimeFields(startAtUtc: "2026-12-12T00:40:00Z", endAtUtc: "2026-12-12T03:40:00Z")
    private let unknownZone = PlaceTimeFields(timezone: "GMT+8", startAtUtc: "2026-12-12T00:40:00Z")

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    private func utc(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    // MARK: zone and moment

    func testNoZoneOrAnUnknownZoneGivesNilEverywhere() {
        for fields in [noZone, unknownZone, PlaceTimeFields.empty] {
            XCTAssertNil(PlaceTimeLive.eventRange(fields, start: winterStart, end: winterEnd, startUtc: fields.startAtUtc,
                                                  endUtc: fields.endAtUtc, locale: zh, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.cardDate(fields, utc: fields.startAtUtc, chinaText: winterStart, locale: zh, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.cardRange(fields, start: winterStart, end: winterEnd, locale: zh, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.wallStart(fields, winterStart, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.ticketTime(fields, start: winterStart, end: winterEnd, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.sessionTime(fields, start: winterStart, end: winterEnd, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.civilWindow(fields, start: winterStart, end: winterEnd, locale: zh, phone: losAngeles))
            XCTAssertNil(PlaceTimeLive.calendarMoment(fields, utc: fields.startAtUtc))
            XCTAssertNil(PlaceTimeLive.endDay(fields, chinaText: "2026-12-11", calendar: CheinZone.calendar(shanghai)))
        }
    }

    func testADayWithoutATimeKeepsTodaysPath() {
        XCTAssertNil(PlaceTimeLive.eventRange(winterText, start: "2026-12-12", end: nil, startUtc: nil, endUtc: nil, locale: zh, phone: shanghai))
        XCTAssertNil(PlaceTimeLive.cardDate(winterText, utc: nil, chinaText: "2026-12-12", locale: zh, phone: shanghai))
        XCTAssertNil(PlaceTimeLive.wallStart(winterText, "2026-12-12", phone: shanghai))
    }

    func testTicketTakesTheEventZoneWhenItHasNone() {
        let ticket = PlaceTimeFields(startAtUtc: "2026-12-12T00:40:00Z")
        XCTAssertEqual(PlaceTimeLive.fields(ticket, parent: winter).timezone, "America/Los_Angeles")
        XCTAssertEqual(PlaceTimeLive.fields(ticket, parent: winter).startAtUtc, "2026-12-12T00:40:00Z")
        XCTAssertEqual(PlaceTimeLive.fields(summer, parent: PlaceTimeFields(timezone: "Asia/Shanghai")).timezone, "America/Los_Angeles")
        XCTAssertEqual(PlaceTimeLive.fields(ticket, parent: .empty), ticket)
    }

    // MARK: event page (hero, 时间与地点, tickets, share text)

    func testEventRangeWinterOnAShanghaiPhoneAndOnALosAngelesPhone() {
        XCTAssertEqual(PlaceTimeLive.eventRange(winter, start: winterStart, end: winterEnd, startUtc: winter.startAtUtc,
                                                endUtc: winter.endAtUtc, locale: zh, phone: shanghai),
                       "12月11日 周五 16:40 – 19:40 PST")
        XCTAssertEqual(PlaceTimeLive.eventRange(winter, start: winterStart, end: winterEnd, startUtc: winter.startAtUtc,
                                                endUtc: winter.endAtUtc, locale: en, phone: shanghai),
                       "Fri, Dec 11, 16:40 – 19:40 PST")
        XCTAssertEqual(PlaceTimeLive.eventRange(winter, start: winterStart, end: winterEnd, startUtc: winter.startAtUtc,
                                                endUtc: winter.endAtUtc, locale: zh, phone: losAngeles),
                       "12月11日 周五 16:40 – 19:40")
        // From the China text alone (an older UTC-less row with a zone): the same moment.
        XCTAssertEqual(PlaceTimeLive.eventRange(winterText, start: winterStart, end: winterEnd, startUtc: nil, endUtc: nil,
                                                locale: zh, phone: shanghai),
                       "12月11日 周五 16:40 – 19:40 PST")
    }

    func testEventRangeSummer() {
        XCTAssertEqual(PlaceTimeLive.eventRange(summer, start: summerStart, end: nil, startUtc: summer.startAtUtc, endUtc: nil,
                                                locale: en, phone: shanghai), "Fri, Jul 3, 19:00 PDT")
        XCTAssertEqual(PlaceTimeLive.eventRange(summer, start: summerStart, end: nil, startUtc: summer.startAtUtc, endUtc: nil,
                                                locale: zh, phone: losAngeles), "7月3日 周五 19:00")
    }

    func testAChinaEventOnAChinaPhoneLooksAsToday() {
        let china = PlaceTimeFields(timezone: "Asia/Shanghai")
        XCTAssertEqual(PlaceTimeLive.eventRange(china, start: winterStart, end: winterEnd, startUtc: nil, endUtc: nil, locale: zh, phone: shanghai),
                       L11CheckoutLive.dateRange(winterStart, winterEnd, .event, locale: zh, phone: shanghai, market: "CN"))
        XCTAssertEqual(PlaceTimeLive.eventRange(china, start: winterStart, end: winterEnd, startUtc: nil, endUtc: nil, locale: en, phone: shanghai),
                       L11CheckoutLive.dateRange(winterStart, winterEnd, .event, locale: en, phone: shanghai, market: "CN"))
    }

    func testEventPageAdapterUsesThePlaceAndKeepsTodayWithoutAZone() throws {
        let ticket = #"{"id":3,"name":"Adult","startTime":"2026-12-12 08:40:00","endTime":"2026-12-12 11:40:00","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-12T03:40:00Z"}"#
        let zoned = try decode(ActivityDetail.self, #"{"id":1,"name":"A","startDate":"2026-12-12 08:40:00","endDate":"2026-12-12 11:40:00","timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-12T03:40:00Z","omsTicketList":["# + ticket + "]}")
        let now = utc("2026-12-01T00:00:00Z")
        let page = L11CheckoutLive.activity(zoned, signedIn: false, merchant: false, now: now, locale: zh)
        let expected = PlaceTimeLive.eventRange(zoned.summary.placeTime, start: winterStart, end: winterEnd,
                                                startUtc: zoned.summary.placeTime.startAtUtc, endUtc: zoned.summary.placeTime.endAtUtc, locale: zh)
        XCTAssertNotNil(expected)
        XCTAssertEqual(page.dateText, expected)
        // The ticket has no zone of its own: the event's.
        XCTAssertEqual(page.tickets.first?.when, expected)
        XCTAssertTrue(page.dateText?.hasPrefix("12月11日 周五 16:40 – 19:40") == true)

        let old = try decode(ActivityDetail.self, #"{"id":1,"name":"A","startDate":"2026-12-12 08:40:00","endDate":"2026-12-12 11:40:00","omsTicketList":[{"id":3,"name":"Adult","startTime":"2026-12-12 08:40:00","endTime":"2026-12-12 11:40:00"}]}"#)
        let today = L11CheckoutLive.activity(old, signedIn: false, merchant: false, now: now, locale: zh)
        XCTAssertEqual(today.dateText, L11CheckoutLive.dateRange(winterStart, winterEnd, .event, locale: zh))
        XCTAssertEqual(today.tickets.first?.when, L11CheckoutLive.dateRange(winterStart, winterEnd, .event, locale: zh))
    }

    func testEventPageIsOverFromEndAtUtc() throws {
        // A day-only end read as the Beijing day ends 16 h before the Los Angeles day does.
        let detail = try decode(ActivityDetail.self, #"{"id":1,"name":"A","startDate":"2026-12-10","endDate":"2026-12-11","timezone":"America/Los_Angeles","endAtUtc":"2026-12-12T07:59:59Z"}"#)
        XCTAssertNotEqual(L11CheckoutLive.activityStage(detail, now: utc("2026-12-12T00:00:00Z")), .ended)
        XCTAssertEqual(L11CheckoutLive.activityStage(detail, now: utc("2026-12-12T08:00:00Z")), .ended)
        XCTAssertNil(PlaceTimeLive.endMoment(.empty))
    }

    // MARK: checkout

    private func cardText(_ date: Date, _ zone: TimeZone, _ locale: Locale) -> String {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().hour().minute().locale(locale)
        style.timeZone = zone
        return date.formatted(style)
    }

    func testCheckoutEventRowAndResultLine() {
        let now = utc("2026-12-01T00:00:00Z")
        let moment = utc("2026-12-12T00:40:00Z")
        XCTAssertEqual(PlaceTimeLive.cardDate(winter, utc: winter.startAtUtc, chinaText: winterStart, locale: zh, phone: shanghai, now: now),
                       cardText(moment, losAngeles, zh) + " PST")
        XCTAssertEqual(PlaceTimeLive.cardDate(winter, utc: winter.startAtUtc, chinaText: winterStart, locale: zh, phone: losAngeles, now: now),
                       cardText(moment, losAngeles, zh))
        XCTAssertTrue(cardText(moment, losAngeles, zh).hasPrefix("12月11日"))
        let july = utc("2026-07-04T02:00:00Z")
        XCTAssertEqual(PlaceTimeLive.cardDate(summer, utc: summer.startAtUtc, chinaText: summerStart, locale: en, phone: shanghai, now: now),
                       cardText(july, losAngeles, en) + " PDT")
        // Without a China text the row stays as today (no date).
        XCTAssertNil(PlaceTimeLive.cardDate(winter, utc: winter.startAtUtc, chinaText: nil, locale: zh, phone: shanghai))
    }

    func testCheckoutTicketPickerAndDeadline() throws {
        let now = utc("2026-12-01T00:00:00Z")
        let from = utc("2026-12-12T00:40:00Z"), to = utc("2026-12-12T03:40:00Z")
        XCTAssertEqual(PlaceTimeLive.cardRange(winter, start: winterStart, end: winterEnd, locale: zh, phone: shanghai, now: now),
                       cardText(from, losAngeles, zh) + " – " + cardText(to, losAngeles, zh) + " PST")
        XCTAssertEqual(PlaceTimeLive.cardRange(winter, start: winterStart, end: winterEnd, locale: zh, phone: losAngeles, now: now),
                       cardText(from, losAngeles, zh) + " – " + cardText(to, losAngeles, zh))

        let detail = try decode(ActivityDetail.self, #"{"id":1,"name":"A","endDate":"2026-12-13 08:00:00","timezone":"America/Los_Angeles","omsTicketList":[{"id":3,"name":"Adult","endTime":"2026-12-12 11:40:00"},{"id":4,"name":"Kid"}]}"#)
        XCTAssertEqual(PlaceTimeLive.signupDeadline(detail.tickets[0], summary: detail.summary, locale: zh, phone: shanghai, now: now),
                       cardText(to, losAngeles, zh) + " PST")
        // No ticket end: the event's end date (China 12-13 08:00 = Los Angeles 12-12 16:00).
        XCTAssertEqual(PlaceTimeLive.signupDeadline(detail.tickets[1], summary: detail.summary, locale: zh, phone: shanghai, now: now),
                       cardText(utc("2026-12-13T00:00:00Z"), losAngeles, zh) + " PST")
        let old = try decode(ActivityDetail.self, #"{"id":1,"name":"A","endDate":"2026-12-13 08:00:00","omsTicketList":[{"id":3,"name":"Adult","endTime":"2026-12-12 11:40:00"}]}"#)
        XCTAssertNil(PlaceTimeLive.signupDeadline(old.tickets[0], summary: old.summary, locale: zh, phone: shanghai, now: now))
    }

    // MARK: discover and route page rows (the server's text at the place)

    func testDiscoverCardsAndMapPoints() throws {
        XCTAssertEqual(PlaceTimeLive.wallStart(winter, winterStart, phone: shanghai), "2026-12-11 16:40:00 PST")
        XCTAssertEqual(PlaceTimeLive.wallStart(winter, winterStart, phone: losAngeles), "2026-12-11 16:40:00")
        XCTAssertEqual(PlaceTimeLive.wallEnd(winter, winterEnd, phone: shanghai), "2026-12-11 19:40:00 PST")
        XCTAssertEqual(PlaceTimeLive.wallStart(summer, summerStart, phone: shanghai), "2026-07-03 19:00:00 PDT")
        XCTAssertEqual(PlaceTimeLive.wallStart(PlaceTimeFields(timezone: "Asia/Shanghai"), winterStart, phone: losAngeles), "2026-12-12 08:40:00 GMT+8")
        XCTAssertEqual(PlaceTimeLive.wallStart(PlaceTimeFields(timezone: "Asia/Shanghai"), winterStart, phone: shanghai), winterStart)
        let event = try decode(ActivitySummary.self, #"{"id":1,"startDate":"2026-12-12 08:40:00","timezone":"America/Los_Angeles"}"#)
        XCTAssertEqual(PlaceTimeLive.fields(.activity(event)).timezone, "America/Los_Angeles")
        XCTAssertNil(PlaceTimeLive.wallStart(PlaceTimeLive.fields(.activity(try decode(ActivitySummary.self, #"{"id":1,"startDate":"2026-12-12 08:40:00"}"#))), winterStart))
    }

    func testRoutePageTicketRows() throws {
        XCTAssertEqual(PlaceTimeLive.ticketTime(winter, start: winterStart, end: winterEnd, phone: shanghai),
                       "2026-12-11 16:40:00 – 2026-12-11 19:40:00 PST")
        XCTAssertEqual(PlaceTimeLive.ticketTime(winter, start: winterStart, end: winterEnd, phone: losAngeles),
                       "2026-12-11 16:40:00 – 2026-12-11 19:40:00")
        XCTAssertEqual(PlaceTimeLive.ticketTime(summer, start: summerStart, end: nil, phone: shanghai), "2026-07-03 19:00:00 PDT")
        XCTAssertNil(PlaceTimeLive.ticketTime(winter, start: winterStart, end: "soon", phone: shanghai))

        let zoned = try decode(TopicDetail.self, #"{"id":17,"name":"Route","timezone":"America/Los_Angeles","omsTicketList":[{"id":3,"name":"T","startTime":"2026-12-12 08:40:00","endTime":"2026-12-12 11:40:00"}]}"#)
        XCTAssertEqual(L17TopicsLiveFormat.topic(zoned).tickets.first?.time,
                       PlaceTimeLive.ticketTime(winterText, start: winterStart, end: winterEnd))
        let old = try decode(TopicDetail.self, #"{"id":17,"name":"Route","omsTicketList":[{"id":3,"name":"T","startTime":"2026-12-12 08:40:00","endTime":"2026-12-12 11:40:00"}]}"#)
        XCTAssertEqual(L17TopicsLiveFormat.topic(old).tickets.first?.time,
                       L17TopicsLiveFormat.ticketTime(start: winterStart, end: winterEnd))
    }

    func testRoutePageIsOverFromEndAtUtc() throws {
        let route = try decode(TopicDetail.self, #"{"id":17,"name":"Route","endDate":"2026-12-11","timezone":"America/Los_Angeles","endAtUtc":"2026-12-12T07:59:59Z"}"#)
        XCTAssertEqual(PlaceTimeLive.routeEnded(route, now: utc("2026-12-12T00:00:00Z")), false)
        XCTAssertEqual(PlaceTimeLive.routeEnded(route, now: utc("2026-12-12T08:00:00Z")), true)
        // A sale deadline keeps today's check; so does a route without endAtUtc.
        XCTAssertNil(PlaceTimeLive.routeEnded(try decode(TopicDetail.self, #"{"id":17,"name":"R","saleEndAt":"2026-12-10 00:00:00","endAtUtc":"2026-12-12T07:59:59Z"}"#)))
        XCTAssertNil(PlaceTimeLive.routeEnded(try decode(TopicDetail.self, #"{"id":17,"name":"R","endDate":"2026-12-11"}"#)))
    }

    // MARK: old route page

    func testOldRoutePageSessionLine() {
        XCTAssertEqual(PlaceTimeLive.sessionTime(winter, start: winterStart, end: winterEnd, phone: shanghai), "12-11 16:40–19:40 PST")
        XCTAssertEqual(PlaceTimeLive.sessionTime(winter, start: winterStart, end: winterEnd, phone: losAngeles), "12-11 16:40–19:40")
        XCTAssertEqual(PlaceTimeLive.sessionTime(summer, start: summerStart, end: nil, phone: shanghai), "07-03 19:00 PDT")
        XCTAssertEqual(PlaceTimeLive.civilWindow(winter, start: winterStart, end: winterEnd, locale: zh, phone: shanghai),
                       LocaleDisplay.civil("2026-12-11 16:40:00", locale: zh) + " – " + LocaleDisplay.civil("2026-12-11 19:40:00", locale: zh) + " PST")
        XCTAssertEqual(PlaceTimeLive.civilWindow(winter, start: winterStart, end: nil, locale: en, phone: losAngeles),
                       LocaleDisplay.civil("2026-12-11 16:40:00", locale: en))
    }

    func testOldRoutePageDaysCountInThePlace() throws {
        // Los Angeles 2026-12-01 09:00 is China 2026-12-02 01:00: 10 days to 12-11 there, 9 in China.
        let now = utc("2026-12-01T17:00:00Z")
        let route = try decode(TopicDetail.self, #"{"id":17,"name":"Route","productType":2,"endDate":"2026-12-11","timezone":"America/Los_Angeles"}"#)
        XCTAssertEqual(PlaceTimeLive.validDays(route, now: now), 10)
        XCTAssertEqual(TopicXcxStatRules.freeExploreValidDays(endDate: "2026-12-11", now: now), 9)
        XCTAssertNil(PlaceTimeLive.validDays(try decode(TopicDetail.self, #"{"id":17,"name":"Route","endDate":"2026-12-11"}"#), now: now))
        XCTAssertEqual(PlaceTimeLive.revealZone(route)?.identifier, "America/Los_Angeles")
        let calendar = CheinZone.calendar(losAngeles)
        // endAtUtc wins: China 12-12 08:40 is the Los Angeles day 12-11.
        XCTAssertEqual(PlaceTimeLive.endDay(winter, chinaText: winterEnd, calendar: calendar),
                       calendar.date(from: DateComponents(year: 2026, month: 12, day: 11)))
        XCTAssertEqual(PlaceTimeLive.endDay(winterText, chinaText: "2026-12-11", calendar: calendar),
                       calendar.date(from: DateComponents(year: 2026, month: 12, day: 11)))
    }

    func testTeamRowsAndCalendarEntry() throws {
        let route = try decode(TopicDetail.self, #"{"id":17,"name":"Route","timezone":"America/Los_Angeles"}"#)
        XCTAssertEqual(PlaceTimeLive.teamZone(route)?.identifier, "America/Los_Angeles")
        XCTAssertEqual(PlaceTimeLive.teamSuffix(route, at: utc("2026-12-12T00:40:00Z"), phone: shanghai), " PST")
        XCTAssertEqual(PlaceTimeLive.teamSuffix(route, at: utc("2026-07-04T02:00:00Z"), phone: shanghai), " PDT")
        XCTAssertEqual(PlaceTimeLive.teamSuffix(route, at: utc("2026-12-12T00:40:00Z"), phone: losAngeles), "")
        let old = try decode(TopicDetail.self, #"{"id":17,"name":"Route"}"#)
        XCTAssertNil(PlaceTimeLive.teamZone(old))
        XCTAssertEqual(PlaceTimeLive.teamSuffix(old, at: Date(), phone: shanghai), "")

        let now = utc("2026-12-01T00:00:00Z")
        let event = try decode(ActivitySummary.self, #"{"id":1,"name":"A","startDate":"2026-12-12 08:40:00","endDate":"2026-12-12 11:40:00","timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-12T03:40:00Z"}"#)
        let draft = try XCTUnwrap(ActivityCalendarDraft.make(summary: event, now: now))
        XCTAssertEqual(draft.start, utc("2026-12-12T00:40:00Z"))
        XCTAssertEqual(draft.end, utc("2026-12-12T03:40:00Z"))
        XCTAssertEqual(draft.timeZone?.identifier, "America/Los_Angeles")
        let plain = try XCTUnwrap(ActivityCalendarDraft.make(summary: try decode(ActivitySummary.self, #"{"id":1,"name":"A","startDate":"2026-12-12 08:40:00"}"#), now: now))
        XCTAssertEqual(plain.start, utc("2026-12-12T00:40:00Z"))
        XCTAssertNil(plain.timeZone)
    }
}
