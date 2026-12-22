import CheinDesign
import Testing
@testable import L01Frame

/// ui-1 roam-tab A1: 城市定向 and 城市大富翁 are TestFlight-only (`CheinCityGames.previewBuild`).
@Test func roamTicketsAppStoreBuildShowsTheMiniProgramThree() {
    let tickets = RoamTickets.list(preview: false)
    #expect(tickets.map(\.kind) == [.roam, .findTeam, .myTeams])
    #expect(tickets.map(\.numberText) == ["NO.01", "NO.02", "NO.03"])
    #expect(!tickets.contains { $0.page == "orienteering" || $0.page == "monopoly" })
    // No ticket names a game the App Store build does not have (开始漫游 has no 城市迷雾 line).
    #expect(tickets.allSatisfy { $0.sub == nil })
}

@Test func roamTicketsTestFlightBuildAddsTheTwoGames() {
    let tickets = RoamTickets.list(preview: true)
    #expect(tickets.map(\.kind) == [.roam, .orienteering, .monopoly, .findTeam, .myTeams])
    #expect(tickets.map(\.numberText) == ["NO.01", "NO.02", "NO.03", "NO.04", "NO.05"])
    #expect(tickets.first { $0.kind == .orienteering }?.page == "orienteering")
    #expect(tickets.first { $0.kind == .monopoly }?.page == "monopoly")
    // 开始漫游 opens what it opened before the redesign.
    #expect(tickets.first?.page == "roam-start")
    #expect(tickets.first?.sub?.zh == "城市迷雾")
}

@Test func roamTicketsLeaveOutTheRouteCountWithoutData() {
    let orienteering = RoamTickets.list(preview: true).first { $0.kind == .orienteering }
    #expect(orienteering?.sub == nil)
    let counted = RoamTickets.list(preview: true, routeCount: 5).first { $0.kind == .orienteering }
    #expect(counted?.sub?.zh == "5 条步行路线")
}

@MainActor
@Test func roamSeasonStripShowsSixEarnedThenTheNextOpen() {
    let seals = (0..<12).map { L01LiveStampBook.Seal(glyph: "\($0)", stamped: $0 < 9) }
    let shown = RoamSeasonStrip.shown(seals)
    #expect(shown.count == 7)
    #expect(shown.prefix(6).allSatisfy(\.stamped))
    #expect(shown.last?.stamped == false)
}
