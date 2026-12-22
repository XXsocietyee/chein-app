import Foundation
import Testing
@testable import L15Account

// 我同意过的 groups and dates an agreement in the phone's zone (CheinZone rule 1). Every case names its zone, so the
// machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-11-30 19:40 in New York = 2026-12-01 08:40 in Shanghai.
private let agreedInTheEvening = Date(timeIntervalSince1970: 1_796_085_600)
private let now = Date(timeIntervalSince1970: 1_797_084_000)

private func agreement(_ date: Date?) -> ConsentRecordItem {
    ConsentRecordItem(id: "a", titleZh: "隐私政策", titleEn: "Privacy policy", version: "3", date: date, revoked: false, sourceAvailable: true)
}

@Test func agreementInNewYorkBelongsToNovember() {
    let months = ConsentRecordMonths.group([agreement(agreedInTheEvening)], now: now, zone: newYork)
    #expect(months.map(\.key) == ["2026-11"])
    #expect(ConsentRecordMonths.day(agreedInTheEvening, zone: newYork).zh == "11月30日")
    #expect(ConsentRecordMonths.day(agreedInTheEvening, zone: newYork).en == "Nov 30")
}

@Test func agreementInShanghaiIsUnchanged() {
    let months = ConsentRecordMonths.group([agreement(agreedInTheEvening)], now: now, zone: shanghai)
    #expect(months.map(\.key) == ["2026-12"])
    #expect(ConsentRecordMonths.day(agreedInTheEvening, zone: shanghai).zh == "12月1日")
}

#if DEBUG
@Test func sampleAgreementsStayOnTheirShanghaiDays() {
    #expect(ConsentRecordMonths.sampleZone.identifier == "Asia/Shanghai")
    let first = ConsentRecordSamples.items(more: false).first?.date
    #expect(first.map { ConsentRecordMonths.day($0, zone: ConsentRecordMonths.sampleZone).zh } == "12月18日")
}
#endif
