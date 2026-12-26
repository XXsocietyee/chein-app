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
    #expect(shown.prefix(6).allSatisfy { $0.stamped })
    #expect(shown.last?.stamped == false)
}

/// roam-continue (BRIEF-6): the small label of the two game tickets while a city game is paused in memory.
/// A ticket that is shown without a line has a key with a nil value; a missing ticket has no key.
private func gameLines(paused: String?) -> [String: String?] {
    let tickets = RoamTickets.list(preview: true, paused: paused)
    var lines: [String: String?] = [:]
    for kind in [RoamTicket.Kind.orienteering, .monopoly] {
        guard let ticket = tickets.first(where: { $0.kind == kind }) else { continue }
        let line: String? = ticket.shownSub.map { "\($0.zh)|\($0.en)" }
        lines.updateValue(line, forKey: kind.rawValue)
    }
    return lines
}

@Test func roamTicketsNothingPausedKeepTheirOwnLines() throws {
    let lines = gameLines(paused: nil)
    // the ticket is there, and it has no line (no route count without data)
    let orienteering: String? = try #require(lines["orienteering"])
    #expect(orienteering == nil)
    #expect(lines["monopoly"] == "走到店门口就能买|Walk to the door to buy")
    #expect(RoamTickets.list(preview: true).allSatisfy { $0.continuing == nil })
}

@Test func roamTicketsOrienteeringPausedSaysContinue() {
    let lines = gameLines(paused: "orienteering")
    #expect(lines["orienteering"] == "继续|Continue")
    #expect(lines["monopoly"] == "走到店门口就能买|Walk to the door to buy")
}

@Test func roamTicketsOrientWorldPausedContinuesOrienteering() {
    let lines = gameLines(paused: "orient-world")
    #expect(lines["orienteering"] == "继续|Continue")
    #expect(lines["monopoly"] == "走到店门口就能买|Walk to the door to buy")
}

@Test func roamTicketsMonopolyPausedSaysContinueBeforeItsLine() throws {
    let lines = gameLines(paused: "monopoly")
    let orienteering: String? = try #require(lines["orienteering"])
    #expect(orienteering == nil)
    #expect(lines["monopoly"] == "继续 · 走到店门口就能买|Continue · Walk to the door to buy")
}

@Test func roamTicketsCityFogPausedContinuesNoTicket() {
    let tickets = RoamTickets.list(preview: true, paused: "city-fog")
    #expect(tickets.allSatisfy { $0.continuing == nil })
    // 开始漫游 keeps its 城市迷雾 line and does not say 继续.
    #expect(tickets.first?.shownSub?.zh == "城市迷雾")
}

@Test func roamTicketsContinueKeepsIdentifiersAndAppStoreRow() {
    let paused = RoamTickets.list(preview: true, routeCount: 5, paused: "orienteering")
    #expect(paused.first { $0.kind == .orienteering }?.shownSub?.zh == "继续 · 5 条步行路线")
    #expect(paused.first { $0.kind == .orienteering }?.identifier == "roam.orienteering")
    #expect(paused.first { $0.kind == .monopoly }?.identifier == "roam.monopoly")
    // App Store build: no game tickets, so nothing says 继续 even with a paused game.
    #expect(RoamTickets.list(preview: false, paused: "monopoly").allSatisfy { $0.continuing == nil })
}

// MARK: page control (`.u1-dots`)

@MainActor @Test func roamPageControlStopsAtTheEndsOfTheRow() {
    #expect(RoamTicketRow.stop(from: 0, by: 1, count: 3) == 1)
    #expect(RoamTicketRow.stop(from: 2, by: -1, count: 3) == 1)
    #expect(RoamTicketRow.stop(from: 0, by: -1, count: 3) == nil)
    #expect(RoamTicketRow.stop(from: 2, by: 1, count: 3) == nil)
    #expect(RoamTicketRow.stop(from: 0, by: 1, count: 0) == nil)
}

/// allin9-01, MP `introTeamsLive` and `unfinishedRoam`: both lines come from what was read, else they are left out.
@Test func roamTicketsNameTheTeamsNearbyAndTheOpenWalk() {
    func ticket(_ kind: RoamTicket.Kind, teams: Int = 0, open: Bool = false) -> RoamTicket? {
        RoamTickets.list(preview: false, continuing: open, teams: teams).first { $0.kind == kind }
    }
    #expect(ticket(.findTeam)?.sub == nil)
    #expect(ticket(.findTeam, teams: 1)?.sub?.en == "1 team forming nearby")
    #expect(ticket(.findTeam, teams: 4)?.sub?.zh == "附近 4 支队伍在组队")
    #expect(ticket(.roam)?.title.zh == "开始漫游")
    #expect(ticket(.roam, open: true)?.title.en == "Continue roaming")
    #expect(ticket(.roam, open: true)?.page == "roam-start")
}
