import XCTest
@testable import QuestifyCore

/// MP `utils/barter-plan.js` + `playkit-mixer` (G1-playkit-a).
final class PlayKitBarterMixerTests: XCTestCase {
    private func wire(_ text: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)) }
    private let barter = #"{"title":"换到车票","items":[{"id":"clip","name":"回形针","icon":"clip"},{"id":"cup","name":"杯子","icon":"cup"},{"id":"tk","name":"车票","icon":"nope"}],"start":["clip"],"goals":[{"id":"g1","label":"车票","need":"tk"},{"id":"g2","label":"回形针","keep":"clip"}],"offers":[{"id":"o1","key":"A","give":"clip","get":"cup"},{"id":"o2","key":"B","give":"cup","get":"tk"}]}"#

    func testRehearsalPicksOnlyWhatTheBagAllowsAndUndoes() throws {
        let plan = PlayKitBarterPlan(try wire(barter))
        XCTAssertEqual(plan.items.last?.icon, "", "unknown icons fall back to the glyph")
        XCTAssertEqual(plan.pick([], "o2"), [], "no cup yet")
        let one = plan.pick([], "o1")
        XCTAssertEqual(one, ["o1"])
        XCTAssertEqual(plan.pick(one, "o1"), one, "an offer is used once")
        let two = plan.pick(one, "o2")
        let view = plan.view(order: two, receipt: .null)
        XCTAssertEqual(view.goals.map(\.met), [true, false])
        XCTAssertEqual(view.lostKeep, "回形针")
        XCTAssertEqual(view.offers.map(\.step), [1, 2])
        XCTAssertEqual(PlayKitBarterPlan.undo(two), ["o1"])
        XCTAssertFalse(plan.view(order: [], receipt: .null).canSubmit)
    }

    func testFailedGoalsAreRedOnlyForTheJudgedPlan() throws {
        let plan = PlayKitBarterPlan(try wire(barter))
        let receipt = try wire(#"{"passed":false,"lastOrder":["o1","o2"],"failedGoals":["g2"],"lastFeedback":""}"#)
        let judged = plan.view(order: ["o1", "o2"], receipt: receipt)
        XCTAssertEqual(judged.goals.last?.state, .failed)
        XCTAssertEqual(judged.wrongGoal, "回形针")
        let edited = plan.view(order: ["o1"], receipt: receipt)
        XCTAssertEqual(edited.goals.last?.state, .open)
        XCTAssertEqual(edited.wrongGoal, "")
    }

    func testMixerConfirmsOnlyAnOpenTrackAndReportsTurnedOnTracks() throws {
        var mixer = PlayKitMixer(try wire(#"{"title":"谁把声音删掉了","tracks":[{"id":"a","label":"鼓"},{"id":"b","label":"人声","muted":true}]}"#))
        XCTAssertFalse(mixer.canConfirm("b"))
        mixer.toggle("b")
        XCTAssertTrue(mixer.canConfirm("b"))
        XCTAssertEqual(mixer.unmuted, ["b"])
        XCTAssertEqual(PlayKitMixer.wave("a"), PlayKitMixer.wave("a"))
        XCTAssertEqual(PlayKitMixer.wave("a").count, 24)
        XCTAssertTrue(PlayKitMixer.wave("a").allSatisfy { (20...100).contains($0) })
    }

    /// r17 L02: the clip to judge by reaches the board, and the author's answer never does.
    func testMixerCarriesTheClipToJudgeByAndTheKitsAreDeclared() throws {
        let mixer = PlayKitMixer(try wire(#"{"tracks":[{"id":"a","label":"鼓","muted":true}],"audioBefore":"https://example.invalid/before.mp3","audioAfter":"https://example.invalid/after.mp3"}"#))
        XCTAssertEqual(mixer.audioBefore, "https://example.invalid/before.mp3")
        XCTAssertEqual(mixer.audioAfter, "https://example.invalid/after.mp3")
        XCTAssertTrue(Set(PlayClientCapabilities.keys).isSuperset(of: ["game.mixer", "game.barter", "game.hangman"]))
    }

    func testInputContractsForBarterAndMixer() throws {
        let segment = try wire(barter)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER", payload: ["order": .array([.string("o1")])], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER", payload: ["order": .array([])], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "barter", action: "SUBMIT_BARTER", payload: ["order": .array([.string("zz")])], segment: segment))
        let mixer = try wire(#"{"tracks":[{"id":"a","label":"鼓"},{"id":"b","label":"人声","muted":true}]}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "mixer", action: "SUBMIT_MIXER", payload: ["trackId": .string("b"), "unmuted": .array([.string("b")])], segment: mixer))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "mixer", action: "SUBMIT_MIXER", payload: ["trackId": .string("b"), "unmuted": .array([.string("a")])], segment: mixer))
        XCTAssertEqual(PlayKitActionCatalog.actions["barter"], ["SUBMIT_BARTER"])
        XCTAssertEqual(PlayKitActionCatalog.actions["mixer"], ["SUBMIT_MIXER"])
    }
}
