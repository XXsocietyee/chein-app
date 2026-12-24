import Foundation
import L18Publish
import XCTest
@testable import Questify

/// 编辑我的玩法 (`template-editor` with `id` + `scope=my`): the read is the reverse of the write, game by game, and a save
/// sends the server's template with only what the form changed, field by field. Memory-only; no server.
final class L18TemplateEditTests: XCTestCase {
    /// A form with only the fields `L18TemplateWire.game` writes for `game` filled.
    private func form(for game: String) -> L18TemplateDraft {
        var form = L18TemplateDraft(title: "门牌年份观察", highlights: "沿着门牌找年份", modules: ["finish"], game: game, join: "gps")
        let two: [L18TemplateOption] = [L18TemplateOption(text: "1926 年", correct: true), L18TemplateOption(text: "1937 年", correct: false)]
        switch game {
        case "qaText": form.question = "门牌上写着哪一年？"; form.answer = "1926"
        case "qaPick": form.question = "门牌上写着哪一年？"; form.options = two
        case "qaShot": form.question = "找到门牌"; form.answer = "1926"; form.photoPrompt = "在门牌前拍一张"
        case "blindTaste": form.question = "这是哪种茶？"; form.options = two
        case "predict": form.question = "今晚谁会赢？"; form.options = two.map { L18TemplateOption(text: $0.text, correct: false) }
        case "photoCheck", "objectCard": form.photoPrompt = "在门牌前拍一张"
        case "coin": form.question = "往哪边走？"; form.heads = "向左走"; form.tails = "向右走"
        case "dice": form.question = "掷一次"; form.faces = ["一", "二", "三", "四", "五", "六"]
        case "d20":
            form.question = "推开暗门"; form.dc = 14; form.bonus = 2; form.roll = "advantage"
            form.passText = "找到了暗门"; form.failText = "什么也没发现"
        case "check": form.tier = "hard"; form.passText = "找到了暗门"; form.failText = "什么也没发现"
        case "random": form.cards = ["找一扇红门", "数台阶"]
        case "estimate": form.question = "这条街有多少棵梧桐？"; form.guess = "128"
        default: break
        }
        return form
    }

    private func payload(_ form: L18TemplateDraft) throws -> [String: TemplateAuthoringJSON] {
        try TemplateAuthoringContract.payload(L18TemplateWire.map(form, mode: .draft).draft)
    }

    private func save(base: [String: TemplateAuthoringJSON], edited: (inout L18TemplateDraft) -> Void) throws -> [String: TemplateAuthoringJSON] {
        let read = L18TemplateRead.form(base)
        let edit = L18TemplateEdit(base: base, loaded: L18TemplateWire.map(read, mode: .draft).draft)
        var changed = read
        edited(&changed)
        let before = try TemplateAuthoringContract.payload(edit.loaded)
        let after = try payload(changed)
        return L18TemplateEdit.patch(base: edit.base, before: before, after: after)
    }

    private func object(_ value: TemplateAuthoringJSON?) throws -> [String: TemplateAuthoringJSON] {
        let text = try XCTUnwrap(value?.string)
        return try XCTUnwrap(JSONDecoder().decode(TemplateAuthoringJSON.self, from: Data(text.utf8)).object)
    }

    func testEveryGameReadsBackWhatTheWriteSent() throws {
        var covered: [String] = []
        for game in L18TemplateWire.sections.keys.sorted() {
            let input = form(for: game)
            guard L18TemplateWire.map(input, mode: .draft).unsupported.isEmpty, let fields = try? payload(input) else { continue }
            XCTAssertEqual(L18TemplateRead.form(fields), input, game)
            covered.append(game)
        }
        for game in ["qaText", "qaPick", "photoCheck", "objectCard", "dice", "d20"] { XCTAssertTrue(covered.contains(game), game) }
    }

    func testAnUntouchedSaveSendsTheServersTemplate() throws {
        var base = try payload(form(for: "d20"))
        base["players"] = .string("2-4")
        base["duration"] = .number(30)
        base["couponId"] = .number(7)
        base["createTime"] = .string("2026-12-01 10:00:00")
        let body = try save(base: base) { _ in }
        XCTAssertEqual(body, L18TemplateEdit(base: base, loaded: TemplateAuthoringDraft()).base)
        XCTAssertNil(body["createTime"], "server bookkeeping is not sent back")
    }

    func testRenamingAPhotoGameKeepsItsRequirement() throws {
        let advanced = #"{"photoCheck":{"enabled":true,"extra":"x","mode":"","requirement":"拍下门牌","title":"旧名"},"present":"inline","schemaVersion":1}"#
        let base: [String: TemplateAuthoringJSON] = ["title": .string("旧名"), "description": .string("找门牌"), "isSync": .number(1),
                                                    "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
        XCTAssertEqual(L18TemplateRead.form(base).game, "photoCheck")
        let body = try save(base: base) { $0.title = "新名" }
        XCTAssertEqual(body["title"], .string("新名"))
        let section = try XCTUnwrap(object(body["advancedConfigJson"])["photoCheck"]?.object)
        XCTAssertEqual(section["requirement"], .string("拍下门牌"))
        XCTAssertEqual(section["extra"], .string("x"))
    }

    func testAPickQuestionChangeKeepsTheOptionsFeedbackAndIDs() throws {
        let advanced = #"{"qa":{"enabled":true,"mode":"PICK","options":[{"correct":false,"fb":"差一点","id":"o1","label":"十二点"},{"correct":true,"fb":"对了","id":"o2","label":"十三点"}],"title":"钟楼几点敲响？"},"schemaVersion":1}"#
        let base: [String: TemplateAuthoringJSON] = ["title": .string("钟楼之谜"), "description": .string("数钟声"), "isSync": .number(1),
                                                    "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
        let read = L18TemplateRead.form(base)
        XCTAssertEqual(read.game, "qaPick")
        XCTAssertEqual(read.options.map(\.text), ["十二点", "十三点"])
        let body = try save(base: base) { $0.question = "钟楼第几声停下？" }
        let qa = try XCTUnwrap(object(body["advancedConfigJson"])["qa"]?.object)
        XCTAssertEqual(qa["title"], .string("钟楼第几声停下？"))
        let options = try XCTUnwrap(qa["options"]?.array)
        XCTAssertEqual(options.map { $0.object?["id"] }, [.string("o1"), .string("o2")])
        XCTAssertEqual(options.map { $0.object?["fb"] }, [.string("差一点"), .string("对了")])
    }

    func testTwoGamesLockTheGamePartAndKeepBoth() throws {
        let advanced = #"{"coinFlip":{"enabled":true,"kicker":"往哪边走"},"qa":{"enabled":true,"mode":"TYPE","title":"A"},"schemaVersion":1}"#
        let base: [String: TemplateAuthoringJSON] = ["title": .string("双玩法"), "description": .string("两段"), "isSync": .number(1),
                                                    "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
        let read = L18TemplateRead.form(base)
        XCTAssertTrue(read.gameLocked)
        XCTAssertEqual(read.game, "")
        let body = try save(base: base) { $0.title = "双玩法 · 新" }
        XCTAssertEqual(body["advancedConfigJson"], .string(advanced))
        XCTAssertEqual(body["validationMethod"], .number(5))
    }

    func testAKeyTheFormDroppedIsRemoved() {
        let base: [String: TemplateAuthoringJSON] = ["title": .string("x"), "medalName": .string("老城探秘者")]
        let before: [String: TemplateAuthoringJSON] = ["title": .string("x"), "medalName": .string("老城探秘者")]
        let after: [String: TemplateAuthoringJSON] = ["title": .string("x")]
        XCTAssertNil(L18TemplateEdit.patch(base: base, before: before, after: after)["medalName"])
    }
}
