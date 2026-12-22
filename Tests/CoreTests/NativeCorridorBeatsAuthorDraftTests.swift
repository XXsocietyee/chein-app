import Foundation
import XCTest
@testable import QuestifyCore

/// r17-L10 #11 editor "沿途语音": only journeyStory.corridorBeats changes; other keys survive.
final class NativeCorridorBeatsAuthorDraftTests: XCTestCase {
    private func draft(story: [String: ProjectEditJSON]?) throws -> ProjectEditDraft {
        var draft = ProjectEditDraft(), node = ProjectEditNode(), chapter = ProjectEditChapter()
        node.id = "local-node"; node.name = "外滩"; node.localMetadata["id"] = .number(5)
        chapter.id = "local-chapter"; chapter.nodes = [node]; draft.chapters = [chapter]
        draft.name = "Topic"; draft.baseRevision = "rev"
        if let story { draft.preserved["journeyStory"] = .string(String(decoding: try XCTUnwrap(ProjectEditPendingMaterials.exactData(ProjectEditJSON.object(story))), as: UTF8.self)) }
        return draft
    }
    private func story(_ d: ProjectEditDraft) throws -> [String: ProjectEditJSON] {
        try XCTUnwrap(JSONDecoder().decode(ProjectEditJSON.self, from: Data(try XCTUnwrap(d.preserved["journeyStory"]?.text).utf8)).object)
    }

    func testUntouchedIsExactNoOp() throws {
        let d = try draft(story: ["schemaVersion": .number(1), "ending": .object(["endings": .array([])]),
            "corridorBeats": .array([.object(["id": .string("b1"), "triggerType": .string("LANDMARK"), "lat": .number(31.2), "lng": .number(121.4),
                                              "radiusM": .number(35), "text": .string("一句"), "bearing": .number(90)])])])
        let editor = try NativeCorridorBeatsAuthorDraft(draft: d)
        XCTAssertEqual(editor.beats.count, 1)
        XCTAssertEqual(ProjectEditPendingMaterials.exactData(try editor.applying(to: d)), ProjectEditPendingMaterials.exactData(d))
    }

    func testAddKeepsOtherKeysAndHiddenFields() throws {
        let d = try draft(story: ["schemaVersion": .number(1), "lines": .object(["c_abc123": .object(["near": .string("快到了")])])])
        var editor = try NativeCorridorBeatsAuthorDraft(draft: d)
        editor.add(station: (id: 5, latitude: "31.24", longitude: "121.49"), seed: "k")
        XCTAssertFalse(editor.canApply, "台词必填")
        editor.beats[0].text = "走到这里听到的一句"; editor.beats[0].castID = "c_abc123"
        let out = try story(try editor.applying(to: d))
        XCTAssertEqual(out["lines"], .object(["c_abc123": .object(["near": .string("快到了")])]))
        let row = try XCTUnwrap(out["corridorBeats"]?.array?.first?.object)
        XCTAssertEqual(row["nodeId"], .number(5)); XCTAssertEqual(row["phase"], .string("enroute")); XCTAssertEqual(row["castId"], .string("c_abc123"))
        XCTAssertEqual(row["lat"], .number(Decimal(string: "31.24")!))
    }

    func testIssuesAndStaleDraftRefused() throws {
        let d = try draft(story: nil)
        var editor = try NativeCorridorBeatsAuthorDraft(draft: d)
        editor.add(station: nil, seed: "x")
        XCTAssertEqual(editor.issues(editor.beats[0]), [.textMissing, .pointMissing])
        editor.beats[0].text = "x"; editor.beats[0].latitude = "1"; editor.beats[0].longitude = "2"; editor.beats[0].radius = "2"
        XCTAssertEqual(editor.issues(editor.beats[0]), [.radiusOutOfRange])
        editor.beats[0].radius = "40"
        var changed = d; changed.name = "Other"
        XCTAssertThrowsError(try editor.applying(to: changed)) { XCTAssertEqual($0 as? NativeCorridorBeatsAuthorDraft.Failure, .changed) }
        XCTAssertNoThrow(try editor.applying(to: d))
    }
}
