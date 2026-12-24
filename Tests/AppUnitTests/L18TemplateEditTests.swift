import Foundation
import L18Publish
import XCTest
@testable import Questify

/// 编辑我的玩法 (`template-editor` with `id` + `scope=my`): a save sends the server's template with only what the form
/// changed; every field the form doesn't show goes back unchanged. Memory-only; no server.
final class L18TemplateEditTests: XCTestCase {
    func testUnchangedFieldsComeBackAsTheServerHadThem() {
        let base: [String: TemplateAuthoringJSON] = [
            "title": .string("老城寻味"), "description": .string("走一遍老城"), "players": .string("2-4"),
            "duration": .number(30), "couponId": .number(7), "createTime": .string("2026-12-01 10:00:00")
        ]
        let edit = L18TemplateEdit(base: base, loaded: TemplateAuthoringDraft(title: "老城寻味"))
        XCTAssertNil(edit.base["createTime"], "server bookkeeping is not sent back")
        let before: [String: TemplateAuthoringJSON] = ["title": .string("老城寻味"), "description": .string("走一遍老城"), "isSync": .number(1)]
        let after: [String: TemplateAuthoringJSON] = ["title": .string("老城夜行"), "description": .string("走一遍老城"), "isSync": .number(1)]
        let body = L18TemplateEdit.patch(base: edit.base, before: before, after: after)
        XCTAssertEqual(body["title"], .string("老城夜行"))
        XCTAssertEqual(body["players"], .string("2-4"))
        XCTAssertEqual(body["duration"], .number(30))
        XCTAssertEqual(body["couponId"], .number(7))
    }

    func testAKeyTheFormDroppedIsRemoved() {
        let base: [String: TemplateAuthoringJSON] = ["title": .string("x"), "medalName": .string("老城探秘者")]
        let before: [String: TemplateAuthoringJSON] = ["title": .string("x"), "medalName": .string("老城探秘者")]
        let after: [String: TemplateAuthoringJSON] = ["title": .string("x")]
        XCTAssertNil(L18TemplateEdit.patch(base: base, before: before, after: after)["medalName"])
    }

    func testAdvancedSectionsTheFormDoesNotWriteAreKept() throws {
        let base = #"{"branch":{"enabled":true,"x":1},"qa":{"enabled":true,"title":"A"},"schemaVersion":1}"#
        let before = #"{"qa":{"enabled":true,"title":"A"},"schemaVersion":1}"#
        let after = #"{"qa":{"enabled":true,"title":"B"},"schemaVersion":1}"#
        let merged = try XCTUnwrap(L18TemplateEdit.advanced(base: base, before: before, after: after)?.string)
        let object = try JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: Data(merged.utf8))
        XCTAssertEqual(object["branch"]?.object?["x"], .number(1))
        XCTAssertEqual(object["qa"]?.object?["title"], .string("B"))
    }

    func testTheReadFormShowsTheTemplate() {
        let advanced = #"{"qa":{"enabled":true,"mode":"TYPE","title":"钟楼几点敲响？","answerText":"十三"},"schemaVersion":1}"#
        let fields: [String: TemplateAuthoringJSON] = [
            "title": .string("钟楼之谜"), "description": .string("找到第十三声"), "activityCategoryids": .string("3,5"),
            "validationMethod": .number(5), "advancedConfigJson": .string(advanced), "medalName": .string("守钟人")
        ]
        let form = L18TemplateRead.form(fields)
        XCTAssertEqual(form.title, "钟楼之谜")
        XCTAssertEqual(form.highlights, "找到第十三声")
        XCTAssertEqual(form.categoryIDs, [3, 5])
        XCTAssertEqual(form.join, "gps")
        XCTAssertEqual(form.game, "qaText")
        XCTAssertEqual(form.question, "钟楼几点敲响？")
        XCTAssertEqual(form.answer, "十三")
        XCTAssertTrue(form.rewardMedal)
        XCTAssertTrue(form.modules.contains("finish"))
    }
}
