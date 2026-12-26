import CheinRoute
import Foundation
import L13Orders
import Testing
@testable import Questify

// Live providers show things the player did in the phone's zone (CheinZone rule 1); server days stay as sent.
// Every case names its zone, so the machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-12-11 19:40 in New York = 2026-12-12 08:40 in Shanghai.
private let sentInTheEvening = Date(timeIntervalSince1970: 1_797_036_000)
/// 2026-12-12 09:00 in New York = 2026-12-12 22:00 in Shanghai.
private let nextMorning = Date(timeIntervalSince1970: 1_797_084_000)

@Test func noticeTimeInNewYorkIsYesterday() {
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: nextMorning, zone: newYork) == "昨天")
    #expect(L02NoticeTime.text(sentInTheEvening, english: true, now: nextMorning, zone: newYork) == "Yesterday")
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: sentInTheEvening.addingTimeInterval(2 * 3600), zone: newYork) == "19:40")
}

@Test func noticeTimeInShanghaiIsUnchanged() {
    #expect(L02NoticeTime.text(sentInTheEvening, english: false, now: nextMorning, zone: shanghai) == "08:40")
    // Reading the server's text keeps Beijing time.
    #expect(L02NoticeTime.parse("2026-12-12 08:40:00") == sentInTheEvening)
}

/// u3-allin5-1226: a notice of an earlier year reads 2025/3/4 on a Chinese page and Mar 4, 2025 on an English one.
@Test func noticeTimeOfAnEarlierYearIsWrittenPerLanguage() {
    let earlier = Date(timeIntervalSince1970: 1_741_053_600) // 2025-03-04 02:00 UTC
    #expect(L02NoticeTime.text(earlier, english: false, now: nextMorning, zone: shanghai) == "2025/3/4")
    #expect(L02NoticeTime.text(earlier, english: true, now: nextMorning, zone: shanghai) == "Mar 4, 2025")
}

@Test func orderTimesInNewYorkAreTheEveningBefore() {
    #expect(L13LiveMap.playerTime("2026-12-12 08:40:00", zone: newYork) == "2026-12-11 19:40:00")
    #expect(L13LiveMap.playerTime("2026-12-12 08:40:00", zone: shanghai) == "2026-12-12 08:40:00")
    #expect(L13LiveMap.playerTime(nil, zone: newYork) == nil)
}

/// QA-437: the event page and the order say the same time for one event.
@MainActor @Test func eventPageAndOrderAgreeInBothMarkets() {
    let sent = "2026-12-21 08:30:00", zh = Locale(identifier: "zh-Hans")
    func order(_ market: String) -> String? {
        L13LiveMap.short(L13LiveMap.eventTime(sent, zone: CheinZone.eventFallback(phone: newYork, market: market)))
    }
    func page(_ market: String) -> String {
        L11CheckoutLive.dateRange(sent, nil, .event, locale: zh, phone: newYork, market: market) ?? ""
    }
    #expect(order("CN") == "12.21 08:30")
    #expect(page("CN").contains("21日") && page("CN").hasSuffix("08:30"))
    #expect(order("US") == "12.20 19:30")
    #expect(page("US").contains("20日") && page("US").hasSuffix("19:30"))
}

@Test func orderValidityDayWithoutATimeNeverMoves() {
    #expect(L13LiveMap.playerTime("2026-12-12", zone: newYork) == "2026-12-12")
    #expect(L13LiveMap.playerTime("2026-12-12", zone: shanghai) == "2026-12-12")
}

/// The share text of a walk at 10:00 on Dec 11 in New York, read at 19:40 the same evening, when it is already
/// 08:40 on Dec 12 in Beijing: the phone still says 今天; Beijing would say the walk was yesterday.
@Test func shareTextOnANewYorkPhoneSaysTodayWhenBeijingIsTheNextDay() throws {
    let record = try JSONDecoder().decode(RoamHistoryRecord.self, from: Data(#"{"ts":1797001200000}"#.utf8))
    let copy = RoamShareAlbumGuideState.Copy(record: record)
    let english = Locale(identifier: "en_US"), chinese = Locale(identifier: "zh_CN")
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: english, now: sentInTheEvening, zone: newYork).hasPrefix("Today"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: chinese, now: sentInTheEvening, zone: newYork).hasPrefix("今天"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: chinese, now: sentInTheEvening, zone: shanghai).hasPrefix("12月11日"))
    #expect(RoamShareAlbumGuideCopy.text(copy, locale: english, now: sentInTheEvening, zone: shanghai).hasPrefix("Dec 11"))
}

/// QA-385: the L13 order's 查看记录 opens the play by the old order detail's rule (`ProfileOrderRecordSection.scope`,
/// MP scene-member-order-detail `startPlay`): registered, paid, purchaseKind 3, completed, with an owner. Else none.
/// Batch 29: the order's registration goes along as `registrationId`.
@Test func orderRecordPlayFollowsTheOldDetailRule() throws {
    func row(_ json: String) throws -> ProfileOrder { try JSONDecoder().decode(ProfileOrder.self, from: Data(json.utf8)) }
    let topic = try row(#"{"id":41,"ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":2,"purchaseKind":3,"verificationStatus":1}"#)
    #expect(L13LiveMap.playParams(topic) == ["topicId": "77", "registrationId": "41"])
    let activity = try row(#"{"id":42,"ownerType":2,"ownerId":12,"registrationStatus":2,"paymentStatus":2,"purchaseKind":3,"verificationStatus":1}"#)
    #expect(L13LiveMap.playParams(activity) == ["activityId": "12", "registrationId": "42"])
    // No scope, no play: another purchase kind, unpaid, not completed, or no owner.
    for json in [
        #"{"id":43,"ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":2,"purchaseKind":2,"verificationStatus":1}"#,
        #"{"id":44,"ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":1,"purchaseKind":3,"verificationStatus":1}"#,
        #"{"id":45,"ownerType":1,"ownerId":77,"registrationStatus":1,"paymentStatus":2,"purchaseKind":3}"#,
        #"{"id":46,"ownerType":1,"registrationStatus":2,"paymentStatus":2,"purchaseKind":3,"verificationStatus":1}"#
    ] {
        let order = try row(json)
        #expect(ProfileOrderRecordSection.scope(for: order) == nil)
        #expect(L13LiveMap.playParams(order).isEmpty)
    }
}

/// QA-453: a row of 积分明细 reads on the phone's clock; in China it stays as the server sent it.
@Test func pointsReadOnThePhonesClock() {
    let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
    #expect(L14WalletLive.pointTime("2026-12-25 08:04:17", zone: losAngeles) == "2026-12-24 16:04:17")
    #expect(L14WalletLive.pointTime("2026-12-25 08:04:17", zone: shanghai) == "2026-12-25 08:04:17")
    // The row stands under the month it shows.
    #expect(L14WalletLive.pointTime(" 2027-01-01 09:00:00 ", zone: losAngeles).hasPrefix("2026-12"))
    #expect(L14WalletLive.pointTime(nil, zone: losAngeles) == "")
}

/// QA-437 on the theme page: a ticket's session follows the event's zone; a day without a time never moves.
@Test func themeTicketTimesFollowTheEventRule() {
    #expect(L17TopicsLiveFormat.ticketTime(start: "2026-12-12 08:30:00", end: "2026-12-12 10:30:00", zone: newYork)
            == "2026-12-11 19:30:00 – 2026-12-11 21:30:00")
    #expect(L17TopicsLiveFormat.ticketTime(start: "2026-12-12 08:30", end: nil, zone: shanghai) == "2026-12-12 08:30")
    #expect(L17TopicsLiveFormat.ticketTime(start: "2026-12-12", end: "", zone: newYork) == "2026-12-12")
}

/// QA-459: a medal earned in the evening in the US carries that day, not the next one in Beijing.
@MainActor @Test func medalDayIsThePhonesDay() {
    let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
    #expect(L16GrowthLive.plainDay("2026-12-25 08:04:17", zone: losAngeles) == "2026.12.24")
    #expect(L16GrowthLive.plainDay("2026-12-25 08:04:17", zone: shanghai) == "2026.12.25")
    #expect(L16GrowthLive.plainDay("2026-12-25", zone: losAngeles) == "2026.12.25")
    #expect(L16GrowthLive.plainDay(nil, zone: losAngeles) == nil)
}

// orders2 (1226): order-detail shows only what `api/registration/explore-completion` states.
private func completionSnapshot(_ json: String) throws -> ExploreCompletionSnapshot {
    try JSONDecoder().decode(ExploreCompletionSnapshot.self, from: Data(json.utf8))
}

@Test func completionKeepsOnlyTheServersFacts() throws {
    let value = try completionSnapshot("""
    {"registrationId":7,"topicId":3,"completed":true,"requiredChapterCount":2,"redeemedChapterCount":1,
     "stamps":[{"chapterId":11,"title":" 老码头 ","collected":true},{"chapterId":12,"collected":false}],
     "awards":{"credited":true,"items":[{"kind":"POINTS","title":"积分","amount":120},{"kind":"BADGE","title":"夜行者"},{"kind":"X","title":" "}]},
     "revisit":{"clubId":5,"followed":false,"joined":false,"nextEdition":{"topicId":9,"name":"跨年场","startDate":"2026-12-31 19:00:00"}}}
    """)
    let shown = try #require(L13LiveMap.completion(value))
    #expect(shown.stamps == [L13Completion.Stamp(id: 11, title: "老码头", collected: true), L13Completion.Stamp(id: 12, title: nil, collected: false)])
    // A row without a figure shows none (never 0); a row without a title is not drawn.
    #expect(shown.awards == [L13Completion.Award(title: "积分", amount: 120), L13Completion.Award(title: "夜行者", amount: nil)])
    #expect(shown.nextTopicID == "9" && shown.nextName == "跨年场" && shown.nextStart == "12-31")
    #expect(shown.redeemed == 1 && shown.required == 2 && shown.completed)
}

@Test func completionWithoutCreditOrThemeShowsNoAwardsOrNothing() throws {
    let pending = try completionSnapshot("""
    {"registrationId":7,"topicId":3,"completed":false,"requiredChapterCount":3,"redeemedChapterCount":0,
     "stamps":[],"awards":{"credited":false,"items":[{"kind":"POINTS","title":"积分","amount":5}]}}
    """)
    let shown = try #require(L13LiveMap.completion(pending))
    #expect(shown.awards.isEmpty && shown.nextTopicID == nil && shown.nextStart == nil)
    let shell = try completionSnapshot("""
    {"registrationId":7,"completed":false,"requiredChapterCount":0,"redeemedChapterCount":0,"stamps":[],"awards":{"credited":false,"items":[]}}
    """)
    #expect(L13LiveMap.completion(shell) == nil)
}

@Test func nextEditionDayFromMillisecondsUsesTheZone() {
    // 2026-12-31 16:30 UTC is Jan 1 in Shanghai and Dec 31 in New York.
    let ms: Int64 = 1_798_734_600_000
    #expect(L13LiveMap.monthDayText(.milliseconds(ms), zone: shanghai) == "01-01")
    #expect(L13LiveMap.monthDayText(.milliseconds(ms), zone: newYork) == "12-31")
    #expect(L13LiveMap.monthDayText(.text("bad"), zone: shanghai) == nil)
    #expect(L13LiveMap.monthDayText(nil, zone: shanghai) == nil)
}

@Test func anUnknownOrderStateIsNotInProgress() {
    #expect(L13LiveMap.status(.unknown) == .unknown)
    #expect(L13LiveMap.status(.inProgress) == .inProgress)
}

/// u3-allin11 orderwords: registrationStatus 4 is 已过期 (server CmsRegistration, OrderCloseTask.closeExpired; MP
/// order-status.js:94) on order-list and order-detail, never 已取消; 3 keeps 已取消, an unknown code is never a done word.
@Test func anExpiredUnpaidOrderReadsExpiredNotCanceled() throws {
    func row(_ status: Int) throws -> ProfileOrder {
        try JSONDecoder().decode(ProfileOrder.self, from: Data(#"{"id":41,"memberId":81,"ownerType":2,"ownerId":7,"registrationStatus":\#(status),"paymentStatus":0}"#.utf8))
    }
    // The page word is `statusTag ?? status.text` (L13Order.statusText), fed by `historyTagKey` (L13LiveMap.order).
    func tag(_ status: Int) throws -> String? { L13LiveMap.statusTag(try row(status).historyTagKey(now: nextMorning))?.zh }
    func state(_ status: Int) throws -> L13OrderStatus { L13LiveMap.status(try row(status).historyState(now: nextMorning)) }
    #expect(try state(4) == .cancelled)
    #expect(try tag(4) == "已过期")
    #expect(L13LiveMap.statusTag("orderLifecycle.state.expired")?.en == "Expired")
    #expect(try state(3) == .cancelled)
    #expect(try tag(3) == nil)
    #expect(try state(1) == .pendingPayment)
    #expect(try state(99) == .unknown)
    #expect(try tag(99) == nil)
    #expect(L13LiveMap.statusTag("orderLifecycle.state.expired")?.zh == "已过期")
    #expect(L13LiveMap.statusTag("orderLifecycle.state.cancelled") == nil)
}

// MARK: place time on the order, wallet and pass pages (plan us-event-timezone-20261224, L13 / L12)
// A Los Angeles event: China 2026-12-12 08:40 is 2026-12-11 16:40 PST (the local day is the day before the China
// day); China 2026-07-04 10:00 is 2026-07-03 19:00 PDT. Each case names the phone's zone.

private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!

private func placeOrder(zone: String? = "America/Los_Angeles", winter: Bool = true, utc: Bool = true,
                        refund: String = "可免费取消至 2026-12-11 19:30") throws -> ProfileOrder {
    var fields: [String] = []
    let start = winter ? "2026-12-12 08:40:00" : "2026-07-04 10:00:00"
    let end = winter ? "2026-12-12 10:00:00" : "2026-07-04 12:00:00"
    if let zone { fields.append("\"timezone\":\"\(zone)\"") }
    if utc {
        fields.append(winter ? "\"startAtUtc\":\"2026-12-12T00:40:00Z\",\"endAtUtc\":\"2026-12-12T02:00:00Z\""
                             : "\"startAtUtc\":\"2026-07-04T02:00:00Z\",\"endAtUtc\":\"2026-07-04T04:00:00Z\"")
        fields.append(winter ? "\"usableUntilUtc\":\"2026-12-12T02:00:00Z\"" : "\"usableUntilUtc\":\"2026-07-04T04:00:00Z\"")
        fields.append("\"refundDeadlineUtc\":\"2026-12-11T11:30:00Z\"")
    }
    let json = "{\"id\":41,\"cmsActivity\":{\"startDate\":\"\(start)\",\"endDate\":\"\(end)\"},\"expiresAt\":\"\(end)\","
        + "\"refundDeadlineDisplay\":\"\(refund)\"" + fields.map { "," + $0 }.joined() + "}"
    return try JSONDecoder().decode(ProfileOrder.self, from: Data(json.utf8))
}

@Test func orderEventTimesAreAtThePlaceInWinter() throws {
    let row = try placeOrder()
    #expect(L13LiveMap.whenText(row, phone: shanghai) == "12.11 16:40 PST – 12.11 18:00")
    #expect(L13LiveMap.whenText(row, phone: losAngeles) == "12.11 16:40 – 12.11 18:00")
    #expect(L13LiveMap.validUntil(row, phone: shanghai) == "2026-12-11 18:00:00 PST")
    #expect(L13LiveMap.validUntil(row, phone: losAngeles) == "2026-12-11 18:00:00")
}

@Test func orderEventTimesAreAtThePlaceInSummerWithOrWithoutTheUTCFields() throws {
    for utc in [true, false] {
        let row = try placeOrder(winter: false, utc: utc)
        #expect(L13LiveMap.whenText(row, phone: shanghai) == "07.03 19:00 PDT – 07.03 21:00")
        #expect(L13LiveMap.whenText(row, phone: losAngeles) == "07.03 19:00 – 07.03 21:00")
        #expect(L13LiveMap.validUntil(row, phone: shanghai) == "2026-07-03 21:00:00 PDT")
    }
}

@Test func orderWithoutAZoneKeepsTodaysText() throws {
    for zone in [nil, "", "+08:00", "Mars/Olympus"] as [String?] {
        let row = try placeOrder(zone: zone)
        let today = (L13LiveMap.short(L13LiveMap.eventTime("2026-12-12 08:40:00")) ?? "") + " – "
            + (L13LiveMap.short(L13LiveMap.eventTime("2026-12-12 10:00:00")) ?? "")
        #expect(L13LiveMap.whenText(row, phone: shanghai) == today)
        #expect(L13LiveMap.whenText(row, phone: losAngeles) == today)
        #expect(L13LiveMap.validUntil(row, phone: losAngeles) == L13LiveMap.eventTime("2026-12-12 10:00:00"))
        #expect(OrderPlaceTime.refundLine(row.refundDeadlineDisplay, row.placeTime, phone: losAngeles) == nil)
    }
}

@Test func freeCancellationLineIsAtThePlaceOnlyFromItsUTCField() throws {
    let row = try placeOrder()
    #expect(OrderPlaceTime.refundLine(row.refundDeadlineDisplay, row.placeTime, phone: shanghai) == "可免费取消至 2026-12-11 03:30 PST")
    #expect(OrderPlaceTime.refundLine(row.refundDeadlineDisplay, row.placeTime, phone: losAngeles) == "可免费取消至 2026-12-11 03:30")
    // Without `refundDeadlineUtc` the server's line stays.
    let noUTC = try placeOrder(utc: false)
    #expect(OrderPlaceTime.refundLine(noUTC.refundDeadlineDisplay, noUTC.placeTime, phone: shanghai) == nil)
    // The server already wrote the place's time and zone, or a Beijing label: never a second zone, never converted again.
    for line in ["可免费取消至 2026-12-11 03:30 PST", "可免费取消至 2026-12-11 19:30（北京时间）", "可免费取消至 2026-12-11 19:30 GMT+8"] {
        let labelled = try placeOrder(refund: line)
        #expect(OrderPlaceTime.refundLine(labelled.refundDeadlineDisplay, labelled.placeTime, phone: shanghai) == nil)
    }
    // A line whose time is not that moment (already the place's clock, unlabelled) is kept as sent.
    let other = try placeOrder(refund: "可免费取消至 2026-12-11 03:30")
    #expect(OrderPlaceTime.refundLine(other.refundDeadlineDisplay, other.placeTime, phone: shanghai) == nil)
}

private func placeTicket(zone: Bool = true) throws -> TicketWalletTicket {
    let fields = zone ? ",\"timezone\":\"America/Los_Angeles\",\"usableFromUtc\":\"2026-12-12T00:40:00Z\",\"usableUntilUtc\":\"2026-12-12T02:00:00Z\"" : ""
    let json = "{\"id\":5,\"ownerType\":1,\"ownerId\":7,\"usableState\":\"UPCOMING\",\"usableFrom\":\"2026-12-12 08:40:00\","
        + "\"usableUntil\":\"2026-12-12 10:00:00\"" + fields + "}"
    return try JSONDecoder().decode(TicketWalletTicket.self, from: Data(json.utf8))
}

@Test func walletStartAndValidityAreAtThePlace() throws {
    let row = try placeTicket()
    #expect(L13LiveMap.walletStart(row)?.month == 12 && L13LiveMap.walletStart(row)?.day == 11)
    #expect(L13LiveMap.walletUntil(row, phone: shanghai) == "12.11 18:00 PST")
    #expect(L13LiveMap.walletUntil(row, phone: losAngeles) == "12.11 18:00")
    let old = try placeTicket(zone: false)
    let today = L13LiveMap.monthDay(L13LiveMap.eventTime("2026-12-12 08:40:00"))
    #expect(L13LiveMap.walletStart(old)?.month == today?.month && L13LiveMap.walletStart(old)?.day == today?.day)
    #expect(L13LiveMap.walletUntil(old, phone: shanghai) == L13LiveMap.short(L13LiveMap.eventTime("2026-12-12 10:00:00")))
}

private func placeDetail(zone: Bool = true) throws -> OrderLifecycleDetail {
    let fields = zone ? ",\"timezone\":\"America/Los_Angeles\",\"startAtUtc\":\"2026-12-12T00:40:00Z\",\"endAtUtc\":\"2026-12-13T02:00:00Z\",\"refundDeadlineUtc\":\"2026-12-11T11:30:00Z\"" : ""
    let json = "{\"id\":77,\"registrationStatus\":2,\"cmsActivity\":{\"startDate\":\"2026-12-12 08:40:00\",\"endDate\":\"2026-12-13 10:00:00\"},"
        + "\"refundInfo\":{\"deadline\":\"2026-12-11 19:30:00\"}" + fields + "}"
    return try JSONDecoder().decode(OrderLifecycleDetail.self, from: Data(json.utf8))
}

@Test func orderLifecycleTimesAreAtThePlace() throws {
    let zh = Locale(identifier: "zh_CN"), detail = try placeDetail()
    #expect(OrderPlaceTime.civilRange(start: detail.ownerStartDate, end: detail.ownerEndDate, detail.placeTime, locale: zh, phone: shanghai)
            == "2026-12-11 16:40 PST – 2026-12-12 18:00")
    #expect(OrderPlaceTime.civilRange(start: detail.ownerStartDate, end: detail.ownerEndDate, detail.placeTime, locale: zh, phone: losAngeles)
            == "2026-12-11 16:40 – 2026-12-12 18:00")
    #expect(OrderPlaceTime.civilText(detail.refundDeadline, utc: detail.placeTime.refundDeadlineUtc, detail.placeTime, locale: zh, phone: shanghai)
            == "2026-12-11 03:30 PST")
    // The review sheet shows the server's text as it is today; at the place it keeps that pattern.
    #expect(OrderPlaceTime.wallText(detail.refundDeadline, utc: detail.placeTime.refundDeadlineUtc, detail.placeTime, phone: losAngeles)
            == "2026-12-11 03:30:00")
    let old = try placeDetail(zone: false)
    #expect(OrderPlaceTime.civilRange(start: old.ownerStartDate, end: old.ownerEndDate, old.placeTime, locale: zh, phone: losAngeles) == nil)
    #expect(OrderPlaceTime.civilText(old.refundDeadline, utc: nil, old.placeTime, locale: zh, phone: losAngeles) == nil)
    #expect(OrderPlaceTime.wallText(old.refundDeadline, utc: nil, old.placeTime, phone: losAngeles) == nil)
}

@MainActor @Test func passRecordDaysAreThePlacesDays() throws {
    #expect(L12PassesLive.recordDates(try placeDetail()) == "12.11 – 12.12")
    #expect(L12PassesLive.recordDates(try placeDetail(zone: false)) == "12.12 – 12.13")
}

@Test func oldOrderPageShowsTheScheduleInThePlacesZone() throws {
    let row = try placeOrder()
    let schedule = ProfileOrderSchedulePresentation(row)
    #expect(schedule.placeZone?.identifier == "America/Los_Angeles")
    #expect(schedule.start.display(phoneTimeZone: schedule.placeZone ?? shanghai) == "2026-12-11 16:40:00 -08:00")
    #expect(ProfileOrderSchedulePresentation(try placeOrder(zone: nil)).placeZone == nil)
}

/// QA-584: 首次扫码 is drawn only for a scan the server states. The list answer has no field for a pass started
/// with one tap, so such a pass carries no scan time (and the state rules stay as the server's fields allow).
@Test func firstScanOnlyForAScanTheServerStates() throws {
    func row(_ json: String) throws -> ProfileOrder { try JSONDecoder().decode(ProfileOrder.self, from: Data(json.utf8)) }
    let base = #""ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":2,"purchaseKind":2"#
    // Started with one tap: the server wrote no scan.
    let tapped = try row("{\"id\":51,\(base)}")
    #expect(L13LiveMap.firstScan(tapped, zone: shanghai) == nil)
    // Scanned: the time on the phone's clock, and the pass is in progress, not finished.
    let scanned = try row("{\"id\":52,\(base),\"firstSuccessfulScanAt\":\"2026-12-12 08:40:00\"}")
    #expect(L13LiveMap.firstScan(scanned, zone: newYork) == "2026-12-11 19:40:00")
    #expect(scanned.historyState(now: sentInTheEvening) == .inProgress)
    // Unused pass: no scan, still usable.
    let unused = try row("{\"id\":53,\(base),\"firstSuccessfulScanAt\":null}")
    #expect(L13LiveMap.firstScan(unused, zone: shanghai) == nil)
    #expect(unused.historyState(now: sentInTheEvening) == .notStarted)
    // An old answer sends 0 for "no scan".
    let old = try row("{\"id\":54,\(base),\"firstSuccessfulScanAt\":0}")
    #expect(L13LiveMap.firstScan(old, zone: shanghai) == nil)
}

/// u3-allin11 orderwords: an approved withdrawal (server status 1) is not paid yet, so it reads
/// 处理中 (0); only 已打款 (server 3) is 已到账 (1); failed stays failed, anything Core cannot place stays unconfirmed (3), never done.
@Test func anApprovedWithdrawalIsNotPaidOut() {
    #expect(L14WalletLive.withdrawalState(WithdrawalHistoryRow.status(0)) == 0)
    #expect(L14WalletLive.withdrawalState(WithdrawalHistoryRow.status(1)) == 0)
    #expect(L14WalletLive.withdrawalState(WithdrawalHistoryRow.status(2)) == 2)
    #expect(L14WalletLive.withdrawalState(WithdrawalHistoryRow.status(3)) == 1)
    #expect(L14WalletLive.withdrawalState(WithdrawalHistoryRow.status(nil)) == 3)
}

/// QA-584: a pass started with one tap reads 进行中 on order-list / order-detail, while its state (and with it 申请退款)
/// stays 未开始; neither field reads as before.
@Test func aPassStartedWithOneTapReadsInProgress() throws {
    func row(_ extra: String) throws -> ProfileOrder {
        let json = #"{"id":41,"ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":2,"purchaseKind":2,"cmsTopic":{"startDate":"2026-12-01","endDate":"2027-01-31"}"# + extra + "}"
        return try JSONDecoder().decode(ProfileOrder.self, from: Data(json.utf8))
    }
    let started = try row(#","playStartedAt":"2026-12-12 08:00:00""#)
    #expect(L13LiveMap.status(started.historyState(now: nextMorning)) == .notStarted)
    #expect(L13LiveMap.statusTag(started.historyTagKey(now: nextMorning))?.zh == "进行中")
    #expect(started.startedByPlayOnly(now: nextMorning))
    let neither = try row("")
    #expect(L13LiveMap.statusTag(neither.historyTagKey(now: nextMorning))?.zh == "可使用")
    #expect(!neither.startedByPlayOnly(now: nextMorning))
}

/// Fourteenth group, orders (1): the order detail's 发票 block reads the order's own invoice request from
/// `api/registration/info`, as the MP order detail `loadInvoice`: a status other than NONE counts only with its request
/// id; NONE, REJECTED, an unpaid order or a missing id leave it to the apply rule.
@Test func orderInvoiceStateComesFromTheRegistrationRead() throws {
    func row(_ extra: String, paid: Int = 2) throws -> ProfileOrder {
        let json = #"{"id":41,"ownerType":2,"ownerId":7,"registrationStatus":2,"paymentStatus":"# + String(paid) + extra + "}"
        return try JSONDecoder().decode(ProfileOrder.self, from: Data(json.utf8))
    }
    let issued = try #require(L13LiveMap.invoice(try row(#","invoiceStatus":"ISSUED","invoiceApplicationId":"88","invoiceNo":"2631200001""#)))
    #expect(issued.status == .issued)
    #expect(issued.applicationID == "88")
    #expect(issued.number == "2631200001")
    let issuing = try #require(L13LiveMap.invoice(try row(#","invoiceStatus":"PROCESSING","invoiceApplicationId":"89","invoiceNo":"x""#)))
    #expect(issuing.status == .issuing)
    #expect(issuing.number == nil)
    let paused = try #require(L13LiveMap.invoice(try row(#","invoiceStatus":"PAUSED","invoiceApplicationId":"90""#)))
    #expect(paused.status == .paused)
    #expect(L13LiveMap.invoice(try row(#","invoiceStatus":"NONE","invoiceApplicationId":"91""#)) == nil)
    #expect(L13LiveMap.invoice(try row(#","invoiceStatus":"REJECTED","invoiceApplicationId":"92""#)) == nil)
    #expect(L13LiveMap.invoice(try row(#","invoiceStatus":"ISSUED""#)) == nil)
    #expect(L13LiveMap.invoice(try row(#","invoiceStatus":"ISSUED","invoiceApplicationId":"93""#, paid: 1)) == nil)
    let order = L13LiveMap.order(try row(#","invoiceStatus":"ISSUED","invoiceApplicationId":"88","invoiceNo":"2631200001""#), now: Date())
    #expect(order.invoiceApplicationID == "88")
    #expect(order.invoiceNo == "2631200001")
}
