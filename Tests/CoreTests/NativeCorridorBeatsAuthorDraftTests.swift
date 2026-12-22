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

    func testL29ShapedBeatsSurviveARoundTrip() throws {
        // Self-check 2026-12-22: same as the mini program story-corridor test; nothing L29 wrote is lost or rewritten.
        let progress: [String: ProjectEditJSON] = ["id": .string("l29-9913022-enroute1"), "nodeId": .number(9913022), "chapterId": .number(9913011),
            "phase": .string("enroute"), "castId": .string("zhongbo"), "speaker": .string("钟伯"), "text": .string("穿城洞靠边走。"),
            "triggerType": .string("PROGRESS"), "cooldownSec": .number(120), "minAccuracyM": .number(60), "progressMin": .number(Decimal(string: "0.5")!)]
        let approach: [String: ProjectEditJSON] = ["id": .string("l29-9913022-approach"), "nodeId": .number(9913022), "chapterId": .number(9913011),
            "phase": .string("approach"), "castId": .string("host"), "speaker": .string("主播"), "text": .string("赖府巷到了。"),
            "triggerType": .string("APPROACH"), "radiusM": .number(150), "cooldownSec": .number(90), "minAccuracyM": .number(80)]
        let d = try draft(story: ["schemaVersion": .number(1), "corridorBeats": .array([.object(progress), .object(approach)])])
        var editor = try NativeCorridorBeatsAuthorDraft(draft: d)
        XCTAssertTrue(editor.canApply, "PROGRESS needs no point; station-bound beats take the station's coordinates")
        XCTAssertEqual(editor.beats[1].phase, .approach); XCTAssertEqual(editor.beats[1].phase?.canonical, .enroute)
        XCTAssertEqual(NativeCorridorBeatsAuthorDraft.Phase.pickable, [.enroute, .station, .after])
        editor.beats[0].text = "穿城洞靠边走。 "
        let rows = try XCTUnwrap(try story(try editor.applying(to: d))["corridorBeats"]?.array)
        XCTAssertEqual(rows[0].object, progress)
        XCTAssertEqual(rows[1].object, approach)
        XCTAssertEqual(editor.beats[1].looseSpeaker, "主播")
        editor.beats[1].choose(castID: "")
        XCTAssertNil(editor.beats[1].looseSpeaker)
        XCTAssertNil(try XCTUnwrap(try story(try editor.applying(to: d))["corridorBeats"]?.array)[1].object?["speaker"])
    }
}
