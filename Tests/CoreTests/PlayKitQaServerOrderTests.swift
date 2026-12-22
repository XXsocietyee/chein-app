import XCTest
@testable import QuestifyCore

/// r17-L01 (chengyin c2-P0-1, "the answer is always A"): the server now shuffles qa PICK options
/// (`AdvancedGamePublicProjection.qaDisplayOrder`, same order in the public projection and the session view).
/// The app renders that order as received: no sorting, no client shuffle, letters by position, judgement by id.
final class PlayKitQaServerOrderTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue {
        try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
    }

    /// Server-shuffled payload: the correct option (opt_1) arrives third.
    private let shuffled = #"{"mode":"PICK","title":"建于何时","options":[{"id":"opt_3","label":"清道光年间"},{"id":"opt_4","label":"南宋末年"},{"id":"opt_1","label":"明洪武二十七年"},{"id":"opt_2","label":"清乾隆年间"}]}"#

    func testTextOptionsKeepTheServerOrder() throws {
        let projection = PlayKitScreenProjection(kind: .qa, segment: try wire(shuffled))
        XCTAssertEqual(projection.options.map(\.id), ["opt_3", "opt_4", "opt_1", "opt_2"])
        XCTAssertEqual(projection.options.indices.map(PlayKitImageOption.letter(at:)), ["A", "B", "C", "D"])
    }

    func testImageOptionsKeepTheServerOrderAndLetterByPosition() throws {
        let json = #"{"mode":"PICK","options":[{"id":"opt_3","label":"丙","img":"https://example.invalid/c.png"},{"id":"opt_1","label":"甲"},{"id":"opt_2","label":"乙"}]}"#
        let rows = try XCTUnwrap(PlayKitImageOption.read(try wire(json)))
        XCTAssertEqual(rows.map(\.id), ["opt_3", "opt_1", "opt_2"])
        XCTAssertEqual(rows.map(\.key), ["A", "B", "C"])
    }

    func testRevealedAnswerIsLookedUpByIdNotPosition() throws {
        var raw = try wire(shuffled)
        if case .object(var object) = raw { object["answerId"] = .string("opt_1"); object["finished"] = .bool(true); raw = .object(object) }
        let projection = PlayKitScreenProjection(kind: .qa, segment: raw)
        XCTAssertEqual(projection.options.first { $0.id == raw["answerId"].text }?.label, "明洪武二十七年")
    }
}
