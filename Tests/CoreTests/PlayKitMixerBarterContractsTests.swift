import XCTest
@testable import QuestifyCore

/// r17 L02 mixer and barter: server facts only, mini-program write shapes, local barter rehearsal.
@available(macOS 14.0, *)
final class PlayKitMixerBarterContractsTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }

    private let mixerJSON = #"""
    {"title":"只动一轨","tracks":[{"id":"drums","label":"鼓","muted":false},{"id":"vocal","label":"人声","muted":true},
     {"id":"click","label":"节拍器","muted":true}],"captionBefore":"M2","captionAfter":"R0","maxTries":0,"attempts":1,
     "finished":false,"passed":false,"lastCorrect":false,"lastTrackId":"click","lastFeedback":"这一轨本来就该静着。"}
    """#

    func testMixerProjectionCarriesServerFactsAndNoAnswer() throws {
        let p = PlayKitMixerProjection(segment: try wire(mixerJSON))
        XCTAssertEqual(p.tracks.map(\.id), ["drums", "vocal", "click"])
        XCTAssertEqual(p.tracks.filter(\.muted).count, 2, "several tracks start muted; none is marked as the answer")
        XCTAssertNil(p.remainingTries, "maxTries 0 means no cap")
        XCTAssertEqual(p.lastTrackID, "click")
        XCTAssertEqual(p.lastFeedback, "这一轨本来就该静着。")
        XCTAssertTrue(p.playable)
    }

    func testMixerPayloadMatchesTheMiniProgramTapContract() throws {
        let p = PlayKitMixerProjection(segment: try wire(mixerJSON))
        XCTAssertEqual(p.payload(trackID: "vocal"), ["trackId": .string("vocal"), "unmuted": .array([.string("vocal")])])
        XCTAssertNil(p.payload(trackID: "guitar"), "unknown track")
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "mixer", action: "SUBMIT_MIXER", payload: p.payload(trackID: "vocal")!, segment: try wire(mixerJSON)))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "mixer", action: "SUBMIT_MIXER",
            payload: ["trackId": .string("vocal"), "unmuted": .array([.string("drums")])], segment: try wire(mixerJSON)))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "mixer", action: "SUBMIT_QA", payload: p.payload(trackID: "vocal")!, segment: try wire(mixerJSON)))
        let done = try wire(#"{"tracks":[{"id":"a","label":"A","muted":true},{"id":"b","label":"B"}],"finished":true,"passed":true,"lastFeedback":"x"}"#)
        XCTAssertNil(PlayKitMixerProjection(segment: done).payload(trackID: "a"), "a finished round sends nothing")
        XCTAssertEqual(PlayKitMixerProjection(segment: done).lastFeedback, "", "no wrong reply once passed")
        XCTAssertEqual(PlayKitActionCatalog.actions["mixer"], ["SUBMIT_MIXER"])
    }

    private let barterJSON = #"""
    {"title":"只用夹子换到搬运带","items":[{"id":"coaster","name":"圆杯垫","icon":"coaster"},{"id":"clip","name":"夹子","icon":"clip"},
     {"id":"labels","name":"标签纸"},{"id":"strap","name":"搬运带"},{"id":"tape","name":"黄胶带"}],"start":["coaster","clip"],
     "goals":[{"id":"g1","label":"换到搬运带","need":"strap"},{"id":"g2","label":"圆杯垫留着","keep":"coaster"}],
     "offers":[{"id":"n1","key":"北1","give":"coaster","get":"tape"},{"id":"s1","key":"南1","give":"clip","get":"labels"},
     {"id":"s2","key":"南2","give":"labels","get":"strap"}],"maxTries":0,"attempts":0,"finished":false,"passed":false,
     "lastCorrect":false,"lastOrder":[],"lastFeedback":"","failedGoals":[]}
    """#

    func testBarterRehearsalReplaysLikeTheServer() throws {
        let p = PlayKitBarterProjection(segment: try wire(barterJSON))
        XCTAssertEqual(p.goals.map(\.kind), [.need, .keep])
        XCTAssertEqual(p.available(after: []), ["n1", "s1"], "s2 needs labels, which the bag does not hold yet")
        XCTAssertEqual(p.available(after: ["s1"]), ["n1", "s2"])
        XCTAssertEqual(p.bag(after: ["s1", "s2"]), ["coaster", "strap"])
        XCTAssertNil(p.bag(after: ["s2"]), "an impossible first step")
        XCTAssertEqual(p.payload(order: ["s1", "s2"]), ["order": .array([.string("s1"), .string("s2")])])
        XCTAssertNotNil(p.payload(order: ["n1"]), "a possible but wrong plan is still sent; the server judges goals")
        XCTAssertNil(p.payload(order: []))
        XCTAssertNil(p.payload(order: ["s1", "s1"]))
        XCTAssertNil(p.payload(order: ["s2", "s1"]))
    }

    func testBarterInputContract() throws {
        let segment = try wire(barterJSON)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER",
            payload: ["order": .array([.string("s1"), .string("s2")])], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER",
            payload: ["order": .array([.string("s2")])], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER",
            payload: ["order": .array([.string("s1")]), "extra": .bool(true)], segment: segment))
        XCTAssertEqual(PlayKitActionCatalog.actions["barter"], ["SUBMIT_BARTER"])
    }

    func testCapabilitiesDeclareTheNewKits() {
        let keys = Set(PlayClientCapabilities.keys)
        XCTAssertTrue(keys.isSuperset(of: ["game.mixer", "game.barter", "game.hangman"]))
    }
}
