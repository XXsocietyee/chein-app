import Foundation
import Testing
import CheinDesign
@testable import L05Journey

// ui-1 play-modules C1 你走过的路 / C2 附近还有一条: rows from the decision log, the time text, the feature gate.

private let names: [Int: CheinCopy] = [
    2: CheinCopy(zh: "永嘉路红砖街角", en: "Yongjia Rd corner"),
    4: CheinCopy(zh: "跟着喂猫的人", en: "Follow the cat feeder")
]

@Test func pathTakenKeepsServerOrderAndDropsUnknownStops() {
    let rows = JourneyReportChoice.rows(
        [(fromNodeID: 1, toNodeID: 2, at: "2026-12-10 14:02:10"),
         (fromNodeID: 2, toNodeID: 9, at: "2026-12-10 14:10:00"),
         (fromNodeID: 2, toNodeID: 4, at: nil)],
        names: names, zone: TimeZone(identifier: "Asia/Shanghai")!
    )
    #expect(rows.map(\.name.zh) == ["永嘉路红砖街角", "跟着喂猫的人"])
    #expect(rows.map(\.time) == ["14:02", nil])
}

@Test func pathTakenEmptyLogShowsNoModule() {
    #expect(JourneyReportChoice.rows([], names: names).isEmpty)
    #expect(JourneyReportChoice.rows([(fromNodeID: 1, toNodeID: 7, at: nil)], names: names).isEmpty)
}

@Test func pathTakenClockReadsZoneLessTextAsBeijingAndZonesInstants() {
    let shanghai = TimeZone(secondsFromGMT: 8 * 3600)!
    #expect(JourneyReportChoice.clock("2026-12-10 14:02:10", timeZone: shanghai) == "14:02")
    #expect(JourneyReportChoice.clock("2026-12-10T14:02:10", timeZone: shanghai) == "14:02")
    #expect(JourneyReportChoice.clock("2026/12/10 14:02", timeZone: shanghai) == "14:02")
    #expect(JourneyReportChoice.clock("2026-12-10T14:02:10+0x:00", timeZone: shanghai) == nil)
    #expect(JourneyReportChoice.clock("2026-12-10T14:26:00+08:00", timeZone: shanghai) == "14:26")
    #expect(JourneyReportChoice.clock("2026-12-10T06:26:00.120Z", timeZone: shanghai) == "14:26")
    #expect(JourneyReportChoice.clock("2026-12-10 06:16:00 UTC", timeZone: shanghai) == "14:16")
    #expect(JourneyReportChoice.clock("soon") == nil)
}

/// CheinZone rules 1 and 4 on a phone in New York: the server's zone-less text is Beijing time, the choices happened to
/// the player, so every row is shown in the phone's zone. Before, the zone-less row kept 14:02 (Beijing) while the ISO
/// row moved to 01:26 (New York): one list, two zones.
@Test func pathTakenOnAPhoneInNewYorkShowsEveryRowInOneZone() throws {
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let rows = JourneyReportChoice.rows(
        [(fromNodeID: 1, toNodeID: 2, at: "2026-12-10 14:02:10"),
         (fromNodeID: 2, toNodeID: 4, at: "2026-12-10T14:26:00+08:00")],
        names: names, zone: newYork
    )
    #expect(rows.map(\.time) == ["01:02", "01:26"])
    // The same log on a phone in China (and the pinned samples) shows the server's own clock.
    let shanghai = try #require(TimeZone(identifier: "Asia/Shanghai"))
    #expect(JourneyReportChoice.rows(
        [(fromNodeID: 1, toNodeID: 2, at: "2026-12-10 14:02:10"),
         (fromNodeID: 2, toNodeID: 4, at: "2026-12-10T14:26:00+08:00")],
        names: names, zone: shanghai
    ).map(\.time) == ["14:02", "14:26"])
}

@Test func nearbyNeedsTheFeatureAndACandidate() {
    let card = JourneyReportNearby(activityID: 12, title: "外滩夜行", distanceMeters: 600)
    #expect(JourneyReportNearby.shown(featureOn: false, card: card) == nil)
    #expect(JourneyReportNearby.shown(featureOn: true, card: nil) == nil)
    #expect(JourneyReportNearby.shown(featureOn: true, card: card) == card)
}

@Test func nearbyDistanceIsWholeMetresAndNamesItsOrigin() {
    #expect(JourneyReportNearby(activityID: 1, distanceMeters: 599.6, origin: .you).distanceLine?.zh == "离你 600 米")
    #expect(JourneyReportNearby(activityID: 1, distanceMeters: 1_240, origin: .lastStop).distanceLine?.zh == "离最后一站 1240 米")
    #expect(JourneyReportNearby(activityID: 1).distanceLine == nil)
}
