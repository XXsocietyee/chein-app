#if DEBUG
import XCTest
@testable import Questify

final class StudioPersonalMemoryTests: XCTestCase {
    private let base = URL(string: "https://memory.invalid/")!
    private let prior = UUID()
    private let clock = Date(timeIntervalSince1970: 1_700_000_000)

    // Shape-only fixture. Its deliberately invalid signature must never reach the transport.
    private func room(_ game: String? = nil, field: String? = nil) -> StudioChannelState {
        let done = game == nil
        var state = StudioChannelState(roomId: UUID(), revision: 9, scene: done ? 0 : 4,
            game: game, prompt: done ? nil : "只在本局展示", options: done || field != nil ? [] : ["甲", "乙"],
            clue: field == "site" ? "仅查档\n档案线索" : (game == "partners" ? "本席的线索" : nil),
            waiting: false, finished: done,
            feedback: "不上传剧情", field: field)
        state.style = .paper
        state.releaseId = UUID()
        state.publication = .init(workId: UUID(), revision: 2, topicId: 1, activityId: 2,
                                  nodeId: done ? nil : 3)
        state.stationPack = .init(envelope: Data("not signed".utf8), theme: Data("no transcript".utf8))
        return state
    }

    private func state(_ facts: [StudioMemoryFact] = [], available: [StudioMemoryFact] = [],
                       effects: [StudioMemoryFact] = [], version: UUID = UUID()) -> StudioPersonalMemory {
        .init(version: version, expiresAt: facts.isEmpty ? nil : 1_700_000_001_000,
              facts: facts, available: available, effects: effects)
    }

    @MainActor func testCardSaveRequiresConsentSignedRecapAndMatchingCounts() async throws {
        var done = room()
        XCTAssertThrowsError(try StudioMemoryRoute.saveCard(team: 1, room: done, consent: true)
            .request(baseURL: base, token: "unit"))
        done.recap = .init(stages: 4, partners: [2], decisions: [])
        let route = StudioMemoryRoute.saveCard(team: 1, room: done, consent: true)
        let request = try route.request(baseURL: base, token: "unit")
        XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/memory/save-card"))
        XCTAssertEqual(request.httpBody, try JSONSerialization.data(withJSONObject: [
            "roomId": done.roomId.uuidString, "revision": 9, "teamId": 1, "consent": true
        ], options: .sortedKeys))
        XCTAssertThrowsError(try StudioMemoryRoute.saveCard(team: 1, room: done, consent: false)
            .request(baseURL: base, token: "unit"))
        var invited = done
        invited.publication = nil
        XCTAssertThrowsError(try StudioMemoryRoute.saveCard(team: 1, room: invited, consent: true)
            .request(baseURL: base, token: "unit"))
        func page(_ partners: Int) -> StudioCompletionPage {
            .init(items: [.init(cardId: prior, stages: 4, partners: partners, decisions: 0,
                                savedAt: 1, shareVersion: UUID(), shareExpiresAt: nil)],
                  hasMore: false, removed: nil, token: nil)
        }
        XCTAssertTrue(page(1).matches(route))
        XCTAssertFalse(page(2).matches(route))
        XCTAssertFalse(page(Int.max).matches(.cards()))
        do {
            _ = try await route.performCards(baseURL: base, token: "unit") { _ in
                XCTFail("Invalid station signature reached transport")
                return page(1)
            }
            XCTFail("Unverified save")
        } catch { XCTAssertFalse(error is CancellationError) }
    }

    @MainActor func testCardPaginationAndMutationAdmissionAreBoundToOneRequest() async throws {
        let version = UUID()
        let change = ["cardId": prior.uuidString, "expectedVersion": version.uuidString]
        let cases: [(StudioMemoryRoute, String, [String: String])] = [
            (.cards(), "cards", [:]), (.cards(cardId: prior), "cards", ["cardId": prior.uuidString]),
            (.cards(beforeCardId: prior), "cards", ["beforeCardId": prior.uuidString]),
            (.removeCard(prior), "remove-card", ["cardId": prior.uuidString]),
            (.shareCard(prior, expectedVersion: version), "share-card", change),
            (.revokeCard(prior, expectedVersion: version), "revoke-card", change)
        ]
        for (route, path, body) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/memory/" + path))
            XCTAssertEqual(request.httpBody, try JSONSerialization.data(withJSONObject: body, options: .sortedKeys))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        XCTAssertThrowsError(try StudioMemoryRoute.cards(beforeCardId: prior, cardId: prior)
            .request(baseURL: base, token: "unit"))
        let removed = try await StudioMemoryRoute.removeCard(prior).performCards(baseURL: base, token: "unit") { request in
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: self.base))
            var altered = request
            altered.httpBody = Data("{}".utf8)
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: self.base))
            altered = request
            altered.url = self.base.appendingPathComponent("api/studio/memory/cards")
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: self.base))
            return .init(items: [], hasMore: false, removed: self.prior, token: nil)
        }
        XCTAssertFalse(removed.matches(.removeCard(UUID())))
        XCTAssertFalse(removed.matches(.cards()))
        let batch = (0..<20).map { _ in StudioCompletionCard(cardId: UUID(), stages: 3, partners: 2,
            decisions: 1, savedAt: 1, shareVersion: version, shareExpiresAt: nil) }
        let page = StudioCompletionPage(items: batch, hasMore: true, removed: nil, token: nil)
        XCTAssertTrue(page.matches(.cards()))
        XCTAssertFalse(page.matches(.cards(beforeCardId: batch[0].id)))
        XCTAssertFalse(page.matches(.cards(cardId: batch[0].id)))
        XCTAssertFalse(StudioCompletionPage(items: batch + [batch[0]], hasMore: false, removed: nil, token: nil).matches(.cards()))
        XCTAssertFalse(StudioCompletionPage(items: [batch[0], batch[0]], hasMore: false, removed: nil, token: nil).matches(.cards()))
    }

    func testCardLinkRequiresExactReadbackAndNeverUsesProductionOrQuery() throws {
        let expiry: Int64 = 1_700_086_400_000
        func card(_ version: UUID, _ until: Int64?) -> StudioCompletionCard {
            .init(cardId: prior, stages: 8, partners: 2, decisions: 1, savedAt: 1_700_000_000_000,
                  shareVersion: version, shareExpiresAt: until)
        }
        let initial = card(UUID(), nil), rotated = card(UUID(), expiry)
        let route = StudioMemoryRoute.shareCard(prior, expectedVersion: initial.shareVersion)
        let value = String(repeating: "A", count: 43)
        func page(_ token: String?) -> StudioCompletionPage {
            .init(items: [rotated], hasMore: false, removed: nil, token: token)
        }
        let issued = page(value)
        XCTAssertTrue(issued.matches(route, now: clock))
        XCTAssertFalse(issued.matches(.cards(cardId: prior)))
        XCTAssertFalse(issued.matches(.shareCard(prior, expectedVersion: rotated.shareVersion), now: clock))
        XCTAssertFalse(issued.matches(route, now: clock.addingTimeInterval(86_400)))
        for invalid in [value + "=", value + "#", String(value.dropLast()) + "B", String(value.dropLast()) + "/"] {
            XCTAssertFalse(page(invalid).matches(route, now: clock))
        }
        let endpoint = try XCTUnwrap(StudioCompletionPage.previewEndpoint(enabled: true))
        XCTAssertNil(StudioCompletionPage.previewEndpoint(enabled: false))
        XCTAssertNil(StudioCompletionPage.previewEndpoint(host: "https://example.invalid", enabled: true))
        XCTAssertNil(issued.link(for: initial, verified: rotated, endpoint: base, now: clock))
        XCTAssertNil(issued.link(for: initial, verified: initial, endpoint: endpoint, now: clock))
        XCTAssertNil(issued.link(for: initial, verified: card(rotated.shareVersion, expiry - 1), endpoint: endpoint, now: clock))
        let url = try XCTUnwrap(issued.link(for: initial, verified: rotated, endpoint: endpoint, now: clock))
        XCTAssertEqual(url.host, URL(string: E2ETestHostOverride.testHost)?.host)
        XCTAssertEqual(url.path, "/api/studio/memory/preview")
        XCTAssertNil(url.query)
        XCTAssertEqual(url.fragment, value)
        let revoke = StudioMemoryRoute.revokeCard(prior, expectedVersion: rotated.shareVersion)
        XCTAssertFalse(page(nil).matches(revoke))
        XCTAssertTrue(StudioCompletionPage(items: [card(UUID(), nil)], hasMore: false, removed: nil, token: nil).matches(revoke))
    }

    func testWireContainsOnlyRoomRevisionAndExplicitConsent() throws {
        let done = room()
        let cases: [(StudioMemoryRoute, String, [String: Any])] = [
            (.manage, "read", [:]),
            (.read(team: 7, room: done), "read",
                ["teamId": 7, "roomId": done.roomId.uuidString, "revision": 9]),
            (.remember(team: 7, room: done, expectedVersion: prior, consent: true), "remember",
                ["teamId": 7, "roomId": done.roomId.uuidString, "revision": 9,
                 "expectedVersion": prior.uuidString, "consent": true]),
            (.clear(expectedVersion: prior), "clear", ["expectedVersion": prior.uuidString])
        ]
        for (route, endpoint, expected) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/memory/" + endpoint))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            XCTAssertEqual(request.httpBody, try JSONSerialization.data(withJSONObject: expected, options: .sortedKeys))
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        XCTAssertThrowsError(try StudioMemoryRoute.manage.request(baseURL: base, token: ""))
        XCTAssertThrowsError(try StudioMemoryRoute.manage.request(baseURL: XCTUnwrap(URL(string: "http://memory.invalid")), token: "unit"))
    }

    @MainActor func testOnlyTheCurrentApprovedOperationCanEnterTransport() async throws {
        for route in [StudioMemoryRoute.manage, .clear(expectedVersion: prior)] {
            let original = try route.request(baseURL: base, token: "unit")
            let empty = state()
            let reply = try await route.perform(baseURL: base, token: "unit") { request in
                XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: self.base))
                var changed = request
                changed.httpBody = Data(#"{"memberId":1,"facts":["COOP"]}"#.utf8)
                XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: self.base))
                changed = request
                changed.url = self.base.appendingPathComponent("api/studio/memory/remember")
                XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: self.base))
                changed = request
                changed.httpMethod = "GET"
                XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: self.base))
                changed = request
                changed.setValue("other", forHTTPHeaderField: "Authorization")
                XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: self.base))
                changed = request
                changed.httpShouldHandleCookies = true
                XCTAssertFalse(StudioRemoteRoute.accepts(changed, baseURL: self.base))
                return empty
            }
            XCTAssertEqual(reply, empty)
            XCTAssertFalse(StudioRemoteRoute.accepts(original, baseURL: base))
        }
    }

    @MainActor func testPublicSignatureAndConsentAreRequiredBeforeDelivery() async {
        let done = room()
        var invited = done
        invited.publication = nil
        var unsigned = done
        unsigned.stationPack = nil
        let rejected: [StudioMemoryRoute] = [
            .read(team: 0, room: done), .read(team: 7, room: invited), .read(team: 7, room: unsigned),
            .remember(team: 7, room: room("fork"), expectedVersion: prior, consent: true),
            .remember(team: 7, room: done, expectedVersion: prior, consent: false),
            .remember(team: 7, room: invited, expectedVersion: prior, consent: true)
        ]
        for route in rejected { XCTAssertThrowsError(try route.request(baseURL: base, token: "unit")) }
        for route in [StudioMemoryRoute.read(team: 7, room: done),
                      .remember(team: 7, room: done, expectedVersion: prior, consent: true)] {
            do {
                _ = try await route.perform(baseURL: base, token: "unit") { _ in
                    XCTFail("Unverified station reached transport")
                    return self.state()
                }
                XCTFail("Unverified station accepted")
            } catch {
                XCTAssertFalse(error is CancellationError)
            }
        }
    }

    func testOnlyTheCurrentChallengeMayUseAnUnexpiredRememberedFact() {
        let games: [(StudioChannelState, StudioMemoryFact?)] = [
            (room("partners"), .coop), (room("fork"), .fork), (room("field", field: "site"), .archive),
            (room("quiz"), nil), (room("field", field: "dial"), nil)
        ]
        for (current, allowed) in games {
            XCTAssertTrue(current.valid)
            let read = StudioMemoryRoute.read(team: 7, room: current)
            XCTAssertTrue(state([.coop]).matches(read, now: clock))
            XCTAssertFalse(state(available: [.coop]).matches(read, now: clock))
            for fact in StudioMemoryFact.allCases {
                XCTAssertFalse(state(effects: [fact]).matches(read, now: clock))
                let memory = state(StudioMemoryFact.allCases, effects: [fact])
                XCTAssertEqual(memory.matches(read, now: clock), allowed == fact)
                XCTAssertFalse(memory.matches(read, now: clock.addingTimeInterval(1)))
                XCTAssertFalse(state([fact], effects: [fact, fact]).matches(read, now: clock))
            }
        }
    }

    func testVersionAndExpiryAreBoundToTheOperation() {
        let done = room()
        let read = StudioMemoryRoute.read(team: 7, room: done)
        let save = StudioMemoryRoute.remember(team: 7, room: done, expectedVersion: prior, consent: true)
        let clear = StudioMemoryRoute.clear(expectedVersion: prior)
        let available = state(available: [.archive, .fork])
        XCTAssertTrue(available.matches(read, now: clock))
        XCTAssertFalse(available.matches(.manage, now: clock))
        XCTAssertFalse(available.matches(save, now: clock))
        XCTAssertFalse(available.matches(clear, now: clock))
        XCTAssertFalse(state([.coop], effects: [.coop]).matches(read, now: clock))
        XCTAssertFalse(state(available: [.fork, .fork]).matches(read, now: clock))
        XCTAssertFalse(state([.coop, .coop]).matches(.manage, now: clock))
        XCTAssertFalse(state([.fork], version: prior).matches(save, now: clock))
        XCTAssertFalse(state([.fork], available: [.archive]).matches(save, now: clock))
        XCTAssertTrue(state([.fork]).matches(save, now: clock))
        XCTAssertTrue(state([.fork], available: [.fork]).matches(save, now: clock))
        XCTAssertFalse(state([.fork]).matches(clear, now: clock))
        XCTAssertFalse(state(version: prior).matches(clear, now: clock))
        XCTAssertTrue(state().matches(clear, now: clock))
        let nonexpiring = StudioPersonalMemory(version: prior, expiresAt: nil, facts: [.coop], available: [], effects: [])
        let orphan = StudioPersonalMemory(version: prior, expiresAt: 1_700_000_001_000, facts: [], available: [], effects: [])
        XCTAssertFalse(nonexpiring.matches(.manage, now: clock))
        XCTAssertFalse(orphan.matches(.manage, now: clock))
    }

    @MainActor func testCancelledReadAndStaleWriteReceiptDoNotReturnData() async {
        let empty = state(version: prior)
        do {
            _ = try await StudioMemoryRoute.clear(expectedVersion: prior)
                .perform(baseURL: base, token: "unit") { _ in empty }
            XCTFail("A stale clear receipt must not update the panel")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
        let endpoint = base
        let read = Task { @MainActor in
            try await StudioMemoryRoute.manage.perform(baseURL: endpoint, token: "unit") { _ in
                withUnsafeCurrentTask { $0?.cancel() }
                return empty
            }
        }
        do {
            _ = try await read.value
            XCTFail("A reply arriving after cancellation must be discarded")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    @MainActor func testServerStateRequiresAllListsAndOnlyKnownValues() throws {
        let data: [String: Any] = ["version": prior.uuidString, "facts": [], "available": [], "effects": []]
        @MainActor func decode(_ fields: [String: Any]) throws -> StudioPersonalMemory {
            let bytes = try JSONSerialization.data(withJSONObject: ["code": 200, "data": fields])
            return try StudioRemoteAPI.decode((bytes, 200))
        }
        XCTAssertEqual(try decode(data), state(version: prior))
        var explicit = data
        explicit["expiresAt"] = NSNull()
        XCTAssertEqual(try decode(explicit), state(version: prior))
        for list in ["facts", "available", "effects"] {
            var broken = data
            broken[list] = nil
            XCTAssertThrowsError(try decode(broken))
            broken[list] = ["ANSWER"]
            XCTAssertThrowsError(try decode(broken))
        }
    }
}
#endif
