import Foundation
import Testing
import CheinDesign
@testable import L06Messages

// The message list shows a message in the phone's zone (CheinZone rule 1). Every case names its zone, so the
// machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-12-11 19:40 in New York = 2026-12-12 08:40 in Shanghai.
private let sentInTheEvening = Date(timeIntervalSince1970: 1_797_036_000)
/// 2026-12-12 09:00 in New York = 2026-12-12 22:00 in Shanghai.
private let nextMorning = Date(timeIntervalSince1970: 1_797_084_000)

@Test func messageListLabelInNewYorkIsYesterdayEvening() {
    let label = L06IMListClock.label(sentInTheEvening, now: nextMorning, zone: newYork)
    #expect(label.zh == "昨天")
    #expect(label.en == "Yesterday")
    let sameEvening = L06IMListClock.label(sentInTheEvening, now: sentInTheEvening.addingTimeInterval(2 * 3600), zone: newYork)
    #expect(sameEvening.zh == "19:40")
}

@Test func messageListLabelInShanghaiIsUnchanged() {
    let label = L06IMListClock.label(sentInTheEvening, now: nextMorning, zone: shanghai)
    #expect(label.zh == "08:40")
    #expect(label.en == "08:40")
}

@MainActor @Test func pinnedSampleClockStaysInShanghai() {
    let wasLive = L06IMListClock.live
    defer { L06IMListClock.live = wasLive }
    L06IMListClock.live = false
    #expect(L06IMListClock.displayZone.identifier == "Asia/Shanghai")
    // The sample day of the pictures: Fri 2026-12-11 21:30 in Shanghai, whatever the machine's zone.
    let parts = L06IMListClock.calendar.dateComponents([.day, .hour, .minute], from: L06IMListClock.pinned)
    #expect(parts.day == 11 && parts.hour == 21 && parts.minute == 30)
}
