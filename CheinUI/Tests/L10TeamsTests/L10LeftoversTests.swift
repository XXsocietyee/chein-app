import CheinDesign
import Foundation
import CheinRoute
import Testing
@testable import L10Teams

// Team times follow the phone's 12/24-hour setting, in the place's zone; 举报队伍 sends the fixed Chinese reasons.

@Suite struct L10LeftoversTests {
    private let shanghai: TimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private let newYork: TimeZone = TimeZone(identifier: "America/New_York")!

    @Test func aPhoneOnTwelveHourTimeIsReadFromItsLocale() {
        #expect(L10Clock.phone(Locale(identifier: "en_US")) == .twelve)
        #expect(L10Clock.phone(Locale(identifier: "en_GB")) == .twentyFour)
    }

    @Test func myTeamsStartFollowsTheClockInThePlacesZone() {
        let start: Date? = L10ServerTime.date("2026-10-20 10:00:00")
        let twelve: CheinCopy? = L10LiveCopy.starts(start, zone: shanghai, clock: .twelve)
        #expect(twelve == CheinCopy(zh: "10/20 上午10:00 开始", en: "Starts Oct 20 10:00 AM"))
        #expect(L10LiveCopy.starts(start, zone: newYork, clock: .twelve)?.en == "Starts Oct 19 10:00 PM")
        #expect(L10LiveCopy.starts(start, zone: shanghai, clock: .twentyFour)?.en == "Starts Oct 20 10:00")
    }

    @Test func sessionLinesUseTheTwelveHourClock() {
        let now: Date = L10ServerTime.date("2026-12-22 12:00:00")!
        let soon: Date = L10ServerTime.date("2026-12-25 19:30:00")!
        let line: String? = L10LiveCopy.sessionLine(name: "外滩夜行", start: soon, lang: .en, now: now, zone: shanghai, clock: .twelve)
        #expect(line == "外滩夜行 · Fri 7:30 PM")
        let zh: String? = L10LiveCopy.sessionLine(name: "外滩夜行", start: soon, lang: .zh, now: now, zone: shanghai, clock: .twelve)
        #expect(zh == "外滩夜行 · 周五 下午7:30")
        #expect(L10LiveCopy.sessionStart(soon, lang: .en, zone: shanghai, clock: .twelve) == "Dec 25 7:30 PM")
    }

    @Test func theTeamPagesLineUsesTheTwelveHourClock() {
        let soon: Date = L10ServerTime.date("2026-12-26 19:30:00")!
        #expect(L10EventLine.when(soon, lang: .en, timeZone: shanghai, clock: .twelve) == "Sat Dec 26 7:30 PM")
        #expect(L10EventLine.when(soon, lang: .zh, timeZone: shanghai, clock: .twentyFour) == "12月26日 周六 19:30")
    }

    @Test func reportReasonsAreTheSourceLabels() {
        let sent: [String] = L10TeamReportReason.allCases.map { (reason: L10TeamReportReason) -> String in reason.sent }
        #expect(sent == ["广告或营销骚扰", "色情低俗或违法内容", "诈骗或虚假信息", "辱骂或人身攻击", "其他问题"])
        let english: [String] = L10TeamReportReason.allCases.map { (reason: L10TeamReportReason) -> String in reason.copy.en }
        #expect(english.allSatisfy { (text: String) -> Bool in !text.isEmpty && !text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in (0x4E00...0x9FFF).contains(scalar.value) } })
    }
}
