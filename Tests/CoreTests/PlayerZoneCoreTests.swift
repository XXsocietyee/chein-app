import XCTest
@testable import QuestifyCore

/// Rule 1 of `CheinZone` (CheinUI/Sources/CheinRoute/CheinZone.swift) for the Core formatters a shipped page shows:
/// what happened to the player is shown on the phone's clock. Every case names its zone, so no case depends on the
/// machine's zone. The server text `2026-12-12 08:40:00` (Beijing) is 19:40 on Dec 11 in New York (EST, UTC-5).
final class PlayerZoneCoreTests: XCTestCase {
    private let newYork = TimeZone(identifier: "America/New_York")!
    private let shanghai = TimeZone(identifier: "Asia/Shanghai")!

    // MARK: chat dividers (IMInboxTime.dividerText / dividers)

    func testChatDividerNewYorkEveningShowsThePhoneDayAndClock() throws {
        let sent = try XCTUnwrap(IMInboxTime.parse("2026-12-12 08:40:00"))
        let now = try XCTUnwrap(IMInboxTime.parse("2026-12-20 12:00:00"))
        XCTAssertEqual(IMInboxTime.dividerText(sent, now: now, zone: newYork), .date(month: 12, day: 11, clock: "19:40"))
    }

    func testChatDividerShanghaiIsUnchanged() throws {
        let sent = try XCTUnwrap(IMInboxTime.parse("2026-12-12 08:40:00"))
        let now = try XCTUnwrap(IMInboxTime.parse("2026-12-20 12:00:00"))
        XCTAssertEqual(IMInboxTime.dividerText(sent, now: now, zone: shanghai), .date(month: 12, day: 12, clock: "08:40"))
    }

    func testChatDividersYesterdayFollowsThePhoneDay() throws {
        // 12-12 13:30 Beijing is 00:30 on Dec 12 in New York; "now" 12-13 12:30 Beijing is 23:30 on Dec 12 there.
        let page = try JSONDecoder().decode(MessagingPage.self, from: Data(#"""
        {"list":[{"id":1,"conversationId":9,"status":0,"createTime":"2026-12-12 13:30:00"}],"hasMore":false}
        """#.utf8))
        let now = try XCTUnwrap(IMInboxTime.parse("2026-12-13 12:30:00"))
        XCTAssertEqual(IMInboxTime.dividers(for: page.messages, now: now, zone: newYork)[1], .today(clock: "00:30"))
        XCTAssertEqual(IMInboxTime.dividers(for: page.messages, now: now, zone: shanghai)[1], .yesterday(clock: "13:30"))
    }

    func testInboxListTextStaysOnChinaTime() throws {
        // `listText` is drawn only by the old inbox row that no shipped page opens: unchanged.
        let now = try XCTUnwrap(IMInboxTime.parse("2026-12-12 12:00:00"))
        XCTAssertEqual(IMInboxTime.listText("2026-12-12 08:40:00", now: now), .clock("08:40"))
    }

    // MARK: post dates (SquareListTime.chinese / absolute)

    func testPostDateNewYorkEveningIsThePhoneDay() throws {
        let now = try XCTUnwrap(SquareXcxTime.date("2026-12-22 12:00:00"))
        XCTAssertEqual(SquareListTime.chinese("2026-12-12 08:40:00", now: now, zone: newYork), "12月11日")
        // New Year: 2026-01-01 08:40 Beijing is 2025-12-31 19:40 in New York, an earlier year there.
        XCTAssertEqual(SquareListTime.absolute("2026-01-01 08:40:00", now: now, zone: newYork), "2025年12月31日")
    }

    func testPostDateShanghaiIsUnchanged() throws {
        let now = try XCTUnwrap(SquareXcxTime.date("2026-12-22 12:00:00"))
        XCTAssertEqual(SquareListTime.chinese("2026-12-12 08:40:00", now: now, zone: shanghai), "12月12日")
        XCTAssertEqual(SquareListTime.absolute("2026-01-01 08:40:00", now: now, zone: shanghai), "1月1日")
        // A day without a time keeps its digits in every zone.
        XCTAssertEqual(SquareListTime.absolute("2026-12-12", now: now, zone: newYork), "12月12日")
    }

    // MARK: moments of a run (PostGameRunMemory.decode, shown on the journey report)

    private let momentsJSON = Data(#"""
    {"runId":77,"moments":[{"nodeId":11,"name":"桥","checkinTime":"2026-12-12 08:40:00"},
                           {"nodeId":12,"name":"塔","checkinTime":"2026-12-12 13:30:00"}]}
    """#.utf8)

    func testRunMomentsNewYorkEveningAreOnThePhoneDayAndClock() throws {
        let memory = try XCTUnwrap(PostGameRunMemory.decode(momentsJSON, zone: newYork))
        // 08:40 Beijing is 19:40 on Dec 11 there; 13:30 Beijing is 00:30 on Dec 12, a new day.
        XCTAssertEqual(memory.moments.map(\.dayText), ["2026.12.11", "2026.12.12"])
        XCTAssertEqual(memory.moments.map(\.timeText), ["19:40", "00:30"])
    }

    func testRunMomentsShanghaiAreUnchanged() throws {
        let memory = try XCTUnwrap(PostGameRunMemory.decode(momentsJSON, zone: shanghai))
        XCTAssertEqual(memory.moments.map(\.dayText), ["2026.12.12", nil])
        XCTAssertEqual(memory.moments.map(\.timeText), ["08:40", "13:30"])
    }

    func testPostGameServerDaysStayInBeijing() throws {
        let at = try XCTUnwrap(IMInboxTime.parse("2026-12-12 08:40:00"))
        XCTAssertEqual(PostGameText.beijingDay(at), "2026.12.12")
        XCTAssertEqual(PostGameText.beijingClock(at), "08:40")
    }

    // MARK: submitted day of own media (OwnMediaAsset.uploadDate, 设置 → 隐私 → 我的待审媒体)

    func testMediaSubmittedDayNewYorkEveningIsThePhoneDay() {
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12 08:40:00", zone: newYork), "2026-12-11")
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12T00:40:00Z", zone: newYork), "2026-12-11")
        let moment = OwnMediaAsset.uploadMoment(milliseconds: nil, text: "2026-12-12 08:40")
        let asset = OwnMediaAsset(id: 1, reviewState: .hold, reviewReason: "", mediaType: .image, uploadedAt: moment.at, uploadDay: moment.day)
        XCTAssertEqual(asset.uploadDate(in: newYork), "2026-12-11")
        // A day without a time stays as sent.
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12", zone: newYork), "2026-12-12")
    }

    func testMediaSubmittedDayShanghaiIsUnchanged() {
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12 08:40:00", zone: shanghai), "2026-12-12")
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12T00:40:00Z", zone: shanghai), "2026-12-12")
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "2026-12-12 08:40:00.123", zone: shanghai), "2026-12-12")
        XCTAssertEqual(OwnMediaAsset.uploadDateText(milliseconds: nil, text: "soon", zone: shanghai), "")
    }

    // MARK: order times (OrderLifecycleTime.display, ProfileOrder.sourceTimeline; the order detail opened from a topic)

    private func order(_ fields: String) throws -> ProfileOrder {
        try JSONDecoder().decode(ProfileOrder.self, from: Data(("{\"id\":1," + fields + "}").utf8))
    }

    func testOrderDisplayDefaultStaysBeijingAndTakesThePhoneZone() {
        XCTAssertEqual(OrderLifecycleTime.display("2026-12-12 08:40:00"), "2026-12-12 08:40")
        XCTAssertEqual(OrderLifecycleTime.display("2026-12-12 08:40:00", zone: shanghai), "2026-12-12 08:40")
        XCTAssertEqual(OrderLifecycleTime.display("2026-12-12 08:40:00", zone: newYork), "2026-12-11 19:40")
        // A day without a time is a server day in every zone (rule 3); 10 digits are epoch seconds, not a day.
        XCTAssertEqual(OrderLifecycleTime.display("2026-12-12", zone: newYork), "2026-12-12 00:00")
        XCTAssertEqual(OrderLifecycleTime.display("1797036000", zone: newYork), "2026-12-11 19:40")
    }

    func testOrderTimelineNewYorkEveningIsOnThePhoneClock() throws {
        let row = try order(#""registrationStatus":2,"paymentStatus":2,"verificationStatus":1,"payableAmount":20,"createTime":"2026-12-12 08:40:00","paymentTime":"2026-12-12 08:41:00","firstSuccessfulScanAt":"2026-12-12 13:30:00","verificationTime":"2026-12-12 13:31:00","expiresAt":"2026-12-31 23:59:00""#)
        let now = try XCTUnwrap(OrderLifecycleTime.date("2026-12-20 12:00:00"))
        XCTAssertEqual(row.sourceTimeline(now: now, zone: newYork).map(\.time),
                       ["2026-12-11 19:40", "2026-12-11 19:41", "2026-12-12 00:30", "2026-12-12 00:31"])
        XCTAssertEqual(row.sourcePaymentTimeText(zone: newYork), "2026-12-11 19:41")
        XCTAssertEqual(row.sourceVerificationTimeText(zone: newYork), "2026-12-12 00:31")
        // The validity end is a server deadline: Beijing on every phone.
        XCTAssertEqual(row.sourceExpiresAtText, "2026-12-31 23:59")
    }

    func testOrderTimelineShanghaiIsUnchanged() throws {
        let row = try order(#""registrationStatus":2,"paymentStatus":2,"verificationStatus":1,"payableAmount":20,"createTime":"2026-12-12 08:40:00","paymentTime":"2026-12-12 08:41:00","firstSuccessfulScanAt":"2026-12-12 13:30:00","verificationTime":"2026-12-12 13:31:00""#)
        let now = try XCTUnwrap(OrderLifecycleTime.date("2026-12-20 12:00:00"))
        XCTAssertEqual(row.sourceTimeline(now: now, zone: shanghai).map(\.time),
                       ["2026-12-12 08:40", "2026-12-12 08:41", "2026-12-12 13:30", "2026-12-12 13:31"])
        XCTAssertEqual(row.sourcePaymentTimeText(zone: shanghai), "2026-12-12 08:41")
    }

    // MARK: badge earned (GrowthCenterFormatting.badgeMoment, the growth page's badge day)

    func testBadgeEarnedNewYorkEveningIsThePhoneDay() {
        XCTAssertEqual(GrowthCenterFormatting.badgeMoment("2026-12-12 08:40:00", zone: newYork), "2026-12-11 19:40")
        XCTAssertEqual(GrowthCenterFormatting.badgeMoment("2026-12-12T08:40:00", zone: newYork), "2026-12-11 19:40")
        XCTAssertNil(GrowthCenterFormatting.badgeMoment("2026-12-12T08:40:00Z", zone: newYork))
    }

    func testBadgeEarnedShanghaiIsUnchanged() {
        XCTAssertEqual(GrowthCenterFormatting.badgeMoment("2026-12-12 08:40:00", zone: shanghai), "2026-12-12 08:40")
        XCTAssertEqual(GrowthCenterFormatting.badgeMoment("2026-12-12T08:40:00", zone: shanghai), "2026-12-12 08:40")
    }
}
