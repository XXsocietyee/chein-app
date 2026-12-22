#if DEBUG
import Foundation
import Testing
@testable import L05Journey
import CheinRoute

/// F11: the journey fixture provider reads the `journey` block of `handoff/fixtures/fixture-passport-1224.json`.
private let journeyFixtureURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // L05JourneyTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // CheinUI
    .deletingLastPathComponent() // repo root
    .appendingPathComponent("handoff/fixtures/fixture-passport-1224.json")

@MainActor
private func journeyProvider(_ role: CheinFixtureRole = .member) throws -> L05JourneyFixtureData {
    let data = try Data(contentsOf: journeyFixtureURL)
    return L05JourneyFixtureData(try CheinFixtureWorld.document(json: data, role: role))
}

@MainActor
@Suite struct L05JourneyFixtureDataTests {
    @Test func flagsAreOn() throws {
        let p = try journeyProvider()
        #expect(p.l05IsSignedIn)
        #expect(p.l05StampCameraEnabled)
    }

    @Test func stampsPage() async throws {
        let p = try journeyProvider()
        guard case .loaded(let first) = await p.l05Stamps(page: 1, pageSize: 4) else { Issue.record("page 1"); return }
        #expect(first.stamps.count == 4)
        #expect(first.hasMore)
        guard case .loaded(let last) = await p.l05Stamps(page: 3, pageSize: 4) else { Issue.record("page 3"); return }
        #expect(last.stamps.count == 2)
        #expect(last.hasMore == false)
        guard case .loaded(let beyond) = await p.l05Stamps(page: 9, pageSize: 4) else { Issue.record("page 9"); return }
        #expect(beyond.stamps.isEmpty)
    }

    @Test func badgesPromoAndXmas() async throws {
        let p = try journeyProvider()
        guard case .loaded(let wall) = await p.l05Badges() else { Issue.record("badges"); return }
        #expect(wall.badges.count == 7)
        #expect(wall.badges.contains { $0.locked })
        #expect(Set(wall.badges.map(\.family)) == [.identity, .city, .achievement])
        guard case .loaded(let promo) = await p.l05Promo() else { Issue.record("promo"); return }
        #expect(promo.buckets.map(\.kind) == ["pending", "confirmed", "paid", "reversed"])
        #expect(promo.hasRecords)
        #expect(promo.links.count == 2)
        guard case .loaded(let xmas) = await p.l05Xmas() else { Issue.record("xmas"); return }
        #expect(xmas.cities.map(\.id) == ["sh", "hk", "bj"])
    }

    @Test func objectsByCategoryAndRename() async throws {
        let p = try journeyProvider()
        guard case .loaded(let all) = await p.l05Objects(category: "all") else { Issue.record("all"); return }
        #expect(all.objects.count == 9)
        guard case .loaded(let food) = await p.l05Objects(category: "food") else { Issue.record("food"); return }
        #expect(food.objects.count == 2)
        guard case .renamed(let title) = await p.l05RenameObject(id: "fx-object-1", title: " 新名字 ") else { Issue.record("rename"); return }
        #expect(title == "新名字")
        guard case .loaded(let renamed) = await p.l05Objects(category: "food") else { Issue.record("food again"); return }
        #expect(renamed.objects.first { $0.id == "fx-object-1" }?.title == "新名字")
        guard case .saved = await p.l05SaveStamp(jpeg: Data(), caption: "测试") else { Issue.record("save"); return }
    }

    @Test func rolesShareTheSameJourney() async throws {
        for role in CheinFixtureRole.allCases {
            let p = try journeyProvider(role)
            guard case .loaded(let all) = await p.l05Objects(category: "all") else { Issue.record("objects \(role)"); return }
            #expect(all.objects.count == 9)
        }
    }
}
#endif
