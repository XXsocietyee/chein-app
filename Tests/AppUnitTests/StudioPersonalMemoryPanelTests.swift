#if DEBUG
import XCTest
@testable import Questify

final class StudioPersonalMemoryPanelTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)
    private let expiry: Int64 = 2_000_000_060_000

    private func memory(_ facts: [StudioMemoryFact] = [], version: UUID = UUID(),
                        available: [StudioMemoryFact] = [], effects: [StudioMemoryFact] = []) -> StudioPersonalMemory {
        .init(version: version, expiresAt: facts.isEmpty ? nil : expiry,
              facts: facts, available: available, effects: effects)
    }

    func testOnlyTheServerEnabledPerspectiveForThisSceneCanOfferAnAction() throws {
        let scenarios: [(StudioStory.Game, String?, StudioMemoryFact)] = [
            (.partners, nil, .coop), (.fork, nil, .fork), (.field, "site", .archive)
        ]
        let facts = StudioMemoryFact.allCases
        var questions = Set<String>()
        var replies = Set<String>()
        for (game, field, expected) in scenarios {
            for fact in facts {
                let value = memory(facts, effects: [fact])
                let offer = StudioMemoryPerspective.offer(value, game: game, field: field, finished: false, now: now)
                guard expected == fact else { XCTAssertNil(offer); continue }
                let aside = try XCTUnwrap(offer)
                XCTAssertTrue(questions.insert(aside.question).inserted)
                XCTAssertEqual(Set(aside.actions).count, 2)
                XCTAssertEqual(aside.actions.count, aside.replies.count)
                for reply in aside.replies { XCTAssertTrue(replies.insert(reply).inserted) }
                XCTAssertNil(StudioMemoryPerspective.offer(value, game: game, field: field, finished: true, now: now))
                XCTAssertNil(StudioMemoryPerspective.offer(value, game: game, field: field, finished: false,
                                                           now: now.addingTimeInterval(60)))
            }
            for invalid in [memory(facts), memory(facts, effects: facts), memory([], effects: [expected])] {
                XCTAssertNil(StudioMemoryPerspective.offer(invalid, game: game, field: field, finished: false, now: now))
            }
        }
        let archive = memory([.archive], effects: [.archive])
        XCTAssertNil(StudioMemoryPerspective.offer(archive, game: .field, field: "beacon", finished: false, now: now))
        XCTAssertNil(StudioMemoryPerspective.offer(archive, game: .kit, field: "site", finished: false, now: now))
    }

    func testSavingRequiresAnExplicitNewOptInAndAnIndependentMatchingRead() throws {
        let previous = memory([.archive], available: [.coop, .fork])
        var state = StudioPersonalMemoryPanelState()
        XCTAssertFalse(state.expanded)
        state.value = previous
        state.begin(.remember, finished: true, now: now)
        XCTAssertNil(state.request)
        state.consent = true
        state.begin(.remember, finished: false, now: now)
        XCTAssertNil(state.request)
        state.value = memory([.archive])
        state.begin(.remember, finished: true, now: now)
        XCTAssertNil(state.request)
        state.value = previous
        state.begin(.remember, finished: true, now: now)
        let request = try XCTUnwrap(state.request)
        XCTAssertEqual(request.previous, previous.version)
        XCTAssertEqual(request.expected, previous.available)
        XCTAssertFalse(state.consent)
        XCTAssertNil(state.value)
        let receipt = memory(previous.available)
        let read = memory(previous.available, version: receipt.version, available: [.coop, .fork])
        let wrongExpiry = StudioPersonalMemory(version: receipt.version, expiresAt: expiry + 1,
                                              facts: receipt.facts, available: [], effects: [])
        let wrongFacts = memory([.coop], version: receipt.version)
        let mismatches: [(StudioPersonalMemory?, StudioPersonalMemory?)] = [
            (nil, read), (receipt, nil), (receipt, previous), (receipt, wrongExpiry), (receipt, wrongFacts),
            (wrongFacts, wrongFacts), (memory(previous.available, version: previous.version),
                                       memory(previous.available, version: previous.version))
        ]
        for (acknowledgement, latest) in mismatches {
            var attempt = state
            attempt.finish(request.id, receipt: acknowledgement, read: latest, now: now)
            XCTAssertEqual(attempt.notice, .unconfirmed)
            XCTAssertNil(attempt.request)
            XCTAssertFalse(attempt.consent)
        }
        state.finish(request.id, receipt: receipt, read: read, now: now)
        XCTAssertEqual(state.notice, .saved)
        XCTAssertEqual(state.value, read)
        state.begin(.remember, finished: true, now: now)
        XCTAssertNil(state.request)
    }

    func testManagementCanClearWithoutARoomButNotWithStaleConfirmation() throws {
        let prior = memory([.coop])
        var state = StudioPersonalMemoryPanelState()
        state.value = prior
        state.begin(.clear, finished: false, clearing: UUID(), now: now)
        XCTAssertNil(state.request)
        state.begin(.clear, finished: false, clearing: prior.version, now: now)
        let write = try XCTUnwrap(state.request)
        let empty = memory()
        var conflict = state
        conflict.finish(write.id, receipt: empty, read: prior, now: now)
        XCTAssertEqual(conflict.notice, .unconfirmed)
        state.finish(write.id, receipt: empty, read: empty, now: now)
        XCTAssertEqual(state.notice, .cleared)
        XCTAssertEqual(state.value, empty)
        state.begin(.clear, finished: false, clearing: empty.version, now: now)
        XCTAssertNil(state.request)
    }

    func testClosedOrExpiredPanelCannotBeRepopulatedByALateRead() throws {
        var state = StudioPersonalMemoryPanelState()
        state.begin(.read, finished: false, now: now)
        let old = try XCTUnwrap(state.request)
        state = .init()
        let privateValue = memory([.fork], effects: [.fork])
        state.finish(old.id, receipt: nil, read: privateValue, now: now)
        XCTAssertFalse(state.expanded)
        state.begin(.read, finished: false, now: now)
        let fresh = try XCTUnwrap(state.request)
        state.finish(old.id, receipt: nil, read: privateValue, now: now)
        XCTAssertNil(state.value)
        XCTAssertEqual(state.request?.id, fresh.id)
        state.finish(fresh.id, receipt: nil, read: privateValue, now: now.addingTimeInterval(60))
        XCTAssertNil(state.value)
        XCTAssertEqual(state.notice, .failed)
    }
}
#endif
