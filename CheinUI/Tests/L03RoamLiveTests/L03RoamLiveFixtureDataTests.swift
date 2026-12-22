#if DEBUG
import Foundation
import Testing
@testable import L03RoamLive
import CheinRoute

/// F11: the roam fixture provider reads `handoff/fixtures/fixture-roam-1224.json`.
private let roamFixtureURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // L03RoamLiveTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .deletingLastPathComponent() // repo root
    .appendingPathComponent("handoff/fixtures/fixture-roam-1224.json")

@MainActor
private func roamProvider(_ role: CheinFixtureRole = .member) throws -> L03RoamLiveFixtureData {
    let data = try Data(contentsOf: roamFixtureURL)
    return L03RoamLiveFixtureData(try CheinFixtureWorld.document(json: data, role: role))
}

@MainActor
@Suite struct L03RoamLiveFixtureDataTests {
    @Test func flagsAndArea() async throws {
        let p = try roamProvider()
        #expect(p.isSignedIn)
        #expect(p.locationAllowed)
        #expect(await p.requestLocation())
        #expect(p.walkStatus() == L03LiveWalk.none)
        #expect(p.unfinishedWalkMeters() == nil)
        #expect(p.nearbyGate() == .ready)
        #expect(p.areaLabel == "上海 · 黄浦（测试）")
    }

    @Test func officialRoutesAndDetail() async throws {
        let p = try roamProvider()
        guard case .loaded(let routes) = await p.officialRoutes() else { Issue.record("routes"); return }
        #expect(routes.count == 5)
        #expect(routes.contains { $0.isTopic })
        guard case .loaded(let detail) = await p.officialRoute(id: "fx-route-bund") else { Issue.record("detail"); return }
        #expect(detail.stops.count == 3)
        #expect(detail.stops.first?.latitude == 31.2400)
        guard case .loaded(let square) = await p.officialRoute(id: "fx-route-square") else { Issue.record("square"); return }
        #expect(square.stops.contains { !$0.located })
        guard case .empty = await p.officialRoute(id: "nope") else { Issue.record("missing route"); return }
    }

    @Test func recentAndPlaces() async throws {
        let p = try roamProvider()
        guard case .loaded(let recent) = await p.recentRoams() else { Issue.record("recent"); return }
        #expect(recent.count >= 5)
        #expect(recent.allSatisfy { Double($0.km) != nil })
        guard case .loaded(let places) = await p.nearbyPlaces(radiusMeters: 3000) else { Issue.record("places"); return }
        #expect(places.count == 5)
        #expect(places.contains { $0.isShop && $0.pendingRedeem })
    }

    @Test func nearbyTeamsAndApply() async throws {
        let p = try roamProvider()
        guard case .loaded(let nearby) = await p.nearbyTeams(radiusMeters: 3000) else { Issue.record("teams"); return }
        #expect(nearby.teams.count == 7)
        #expect(nearby.latitude == 31.2400)
        let statuses = nearby.teams.map(\.status)
        for status in [L03LiveTeamStatus.open, .needsTicket, .pending, .joined, .leader, .rejected, .unknown] {
            #expect(statuses.contains(status))
        }
        #expect(await p.applyToTeam(id: "fx-team-1") == .applied)
        guard case .loaded(let after) = await p.nearbyTeams(radiusMeters: 3000) else { Issue.record("teams again"); return }
        #expect(after.teams.first { $0.id == "fx-team-1" }?.status == .pending)
    }

    @Test func rolesShareTheSameRoam() async throws {
        for role in CheinFixtureRole.allCases {
            let p = try roamProvider(role)
            guard case .loaded(let recent) = await p.recentRoams() else { Issue.record("recent \(role)"); return }
            #expect(recent.count == 6)
        }
    }
}
#endif
