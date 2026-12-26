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
        case "branch":
            form.question = "门楼下，你会怎么告别？"; form.branchLead = "四点二十，钟声刚停。"; form.branchStart = "start"
            form.branch = [L18TemplateBranchChoice(label: "挥手", ending: "轻轻告别", endingText: "她笑着走远。", optionID: "opt_1", stepID: "end_1", outcome: "COMPLETED"),
                           L18TemplateBranchChoice(label: "约下次", ending: "下周再见", endingText: "群里多了一条约定。", optionID: "opt_2", stepID: "end_2", outcome: "COMPLETED")]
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
        for game in ["qaText", "qaPick", "photoCheck", "objectCard", "dice", "d20", "branch"] { XCTAssertTrue(covered.contains(game), game) }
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

    // MARK: removed parts, moved options, answer keys, draft status

    private func fullTemplate() -> [String: TemplateAuthoringJSON] {
        let advanced = #"{"present":"inline","qa":{"answerText":"1937","enabled":true,"mode":"TYPE","reveal":false,"title":"钟楼停摆的那一年是？"},"schemaVersion":1}"#
        let story = #"[{"imgs":[],"tag":"","text":"钟声停在 1937 年。"}]"#
        return [
            "title": .string("钟楼的第十三声"), "description": .string("听钟声数年份"), "isSync": .number(1),
            "validationMethod": .number(5), "advancedConfigJson": .string(advanced),
            "hint1": .string("留意门楣上的浮雕"), "hint2": .string("数一数台阶"),
            "medalName": .string("守钟人"), "medalImg": .string("https://cdn.example.test/medal.png"), "medalStyle": .string("glow"),
            "requiredMaterials": .string("手机"), "storyJson": .string(story), "storyText": .string("钟声停在 1937 年。"),
            "storyImg": .string("https://cdn.example.test/story.jpg"), "players": .string("2-4")
        ]
    }

    func testARemovedPartIsSentEmpty() throws {
        let base = fullTemplate()
        let hints = try save(base: base) { $0.hints = false; $0.hint1 = ""; $0.hint2 = "" }
        XCTAssertEqual(hints["hint1"], .string(""))
        XCTAssertEqual(hints["hint2"], .string(""))
        XCTAssertEqual(hints["medalName"], base["medalName"])

        let medal = try save(base: base) { $0.rewardMedal = false; $0.modules.removeAll { $0 == "reward" } }
        XCTAssertEqual(medal["medalName"], .string(""))
        XCTAssertEqual(medal["medalImg"], .string(""))
        XCTAssertEqual(medal["hint1"], base["hint1"])

        let materials = try save(base: base) { $0.materials = "" }
        XCTAssertEqual(materials["requiredMaterials"], .string(""))
        XCTAssertEqual(materials["players"], .string("2-4"))

        let story = try save(base: base) { $0.modules.removeAll { $0 == "story" }; $0.beats = [] }
        XCTAssertEqual(story["storyJson"], .string(""))
        XCTAssertNil(story["storyImg"])
        XCTAssertEqual(story["clearFields"], .array([.string("storyImg")]))

        let game = try save(base: base) { $0.modules.removeAll { $0 == "finish" }; $0.game = "" }
        XCTAssertEqual(game["advancedConfigJson"], .string(""))
        XCTAssertNil(game["clearFields"])
    }

    func testOptionsKeepTheirOwnFeedbackAndIDsWhenDeletedMovedOrRenamed() throws {
        let advanced = #"{"qa":{"enabled":true,"mode":"PICK","options":[{"correct":true,"fb":"对了","id":"s1","label":"十三点"},{"correct":false,"fb":"差一点","id":"s2","label":"十二点"},{"correct":false,"fb":"太早了","id":"s3","label":"九点"},{"correct":false,"fb":"太晚了","id":"s4","label":"午夜"}],"title":"钟楼几点敲响？"},"schemaVersion":1}"#
        let base: [String: TemplateAuthoringJSON] = ["title": .string("钟楼之谜"), "description": .string("数钟声"), "isSync": .number(1),
                                                    "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
        let body = try save(base: base) { form in
            form.options.remove(at: 1)                       // 十二点 goes
            let last = form.options.removeLast()             // 午夜 to the front
            form.options.insert(last, at: 0)
            form.options[2] = L18TemplateOption(text: "九点整", correct: false)   // renamed
        }
        let rows = try XCTUnwrap(object(body["advancedConfigJson"])["qa"]?.object?["options"]?.array)
        XCTAssertEqual(rows.map { $0.object?["label"] }, [.string("午夜"), .string("十三点"), .string("九点整")])
        XCTAssertEqual(rows.map { $0.object?["id"] }, [.string("s4"), .string("s1"), .string("s3")])
        XCTAssertEqual(rows.map { $0.object?["fb"] }, [.string("太晚了"), .string("对了"), .string("太早了")])
    }

    func testAnAnswerStoredAsAKeyNamesTheKeptItem() throws {
        let advanced = #"{"blindTaste":{"answerKey":"x1","enabled":true,"options":[{"key":"x1","label":"龙井"},{"key":"x2","label":"碧螺春"},{"key":"x3","label":"普洱"}],"title":"这是哪种茶？"},"schemaVersion":1}"#
        let base: [String: TemplateAuthoringJSON] = ["title": .string("盲品"), "description": .string("尝一口"), "isSync": .number(1),
                                                    "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
        XCTAssertEqual(L18TemplateRead.form(base).game, "blindTaste")
        let body = try save(base: base) { form in
            form.options = form.options.enumerated().map { L18TemplateOption(text: $0.element.text, correct: $0.offset == 2) }
        }
        let section = try XCTUnwrap(object(body["advancedConfigJson"])["blindTaste"]?.object)
        XCTAssertEqual(section["answerKey"], .string("x3"))
        XCTAssertEqual(section["options"]?.array?.map { $0.object?["key"] }, [.string("x1"), .string("x2"), .string("x3")])
    }

    func testOnlyADraftIsSavedAsADraft() {
        XCTAssertTrue(L18TemplateRead.isDraft(["draftStatus": .number(0)]))
        XCTAssertTrue(L18TemplateRead.isDraft(["draftStatus": .string("0")]))
        XCTAssertFalse(L18TemplateRead.isDraft(["draftStatus": .number(1)]))
        XCTAssertFalse(L18TemplateRead.isDraft([:]))
    }

    private func template(_ advanced: String, title: String = "老城寻味") -> [String: TemplateAuthoringJSON] {
        ["title": .string(title), "description": .string("走一遍老城"), "isSync": .number(1),
         "validationMethod": .number(5), "advancedConfigJson": .string(advanced)]
    }

    func testACardWithItsOwnContentLocksTheGamePart() throws {
        let base = template(#"{"random":{"enabled":true,"items":[{"content":"去找一扇红色的门，拍下门环","id":"c1","label":"红门","weight":1},{"content":"数台阶","id":"c2","label":"数台阶","weight":1}]},"schemaVersion":1}"#)
        XCTAssertTrue(L18TemplateRead.form(base).gameLocked)
        let body = try save(base: base) { $0.title = "老城寻味 · 新" }
        XCTAssertEqual(body["advancedConfigJson"], base["advancedConfigJson"])
    }

    func testAListTheFormCantHoldWholeLocksTheGamePart() {
        let five = #"{"predict":{"enabled":true,"options":[{"key":"A","label":"一"},{"key":"B","label":"二"},{"key":"C","label":"三"},{"key":"D","label":"四"},{"key":"E","label":"五"}],"question":"谁会赢？"},"schemaVersion":1}"#
        XCTAssertTrue(L18TemplateRead.form(template(five)).gameLocked)
        let blank = #"{"qa":{"enabled":true,"mode":"PICK","options":[{"correct":true,"fb":"对了","id":"o1","label":"十三点"},{"correct":false,"fb":"","id":"o2","label":""}],"title":"几点？"},"schemaVersion":1}"#
        XCTAssertTrue(L18TemplateRead.form(template(blank)).gameLocked)
    }

    func testTheThirdHintIsTheBackupAnswer() throws {
        var base = fullTemplate()
        base["answerReveal"] = .string("1937 年")
        let read = L18TemplateRead.form(base)
        XCTAssertTrue(read.hints)
        XCTAssertEqual(read.hint3, "1937 年")
        let body = try save(base: base) { $0.hint3 = "一九三七" }
        XCTAssertEqual(body["answerReveal"], .string("一九三七"))
        XCTAssertEqual(body["hint1"], base["hint1"])
        var fresh = form(for: "qaText")
        fresh.hints = true; fresh.hint1 = "看门楣"; fresh.hint3 = "1926"
        let mapped = L18TemplateWire.map(fresh, mode: .draft)
        XCTAssertTrue(mapped.unsupported.isEmpty)
        XCTAssertEqual(try payload(fresh)["answerReveal"], .string("1926"))
    }

    func testTheDurationIsReadAndOnlyAChangeIsSent() throws {
        var base = fullTemplate()
        base["duration"] = .number(30)
        XCTAssertEqual(L18TemplateRead.form(base).minutes, 30)
        XCTAssertEqual(try save(base: base) { $0.title = "钟楼 · 新" }["duration"], .number(30))
        XCTAssertEqual(try save(base: base) { $0.minutes = 45 }["duration"], .number(45))
        var fresh = form(for: "qaText")
        fresh.minutes = 20
        XCTAssertEqual(try payload(fresh)["duration"], .number(20))
    }

    // MARK: 分支剧情

    private let story = #"{"branch":{"enabled":true,"startStepId":"s0","steps":[{"body":"钟声刚停。","id":"s0","options":[{"effects":[{"op":"ADD_TAG","value":"tag.wave"}],"id":"o1","label":"挥手","nextStepId":"e1","score":5},{"id":"o2","label":"约下次","nextStepId":"e2","score":8}],"terminal":false,"title":"怎么告别？"},{"body":"她笑着走远。","id":"e1","options":[],"outcomeCode":"WAVE","outcomeLabel":"挥手结局","terminal":true,"title":"轻轻告别"},{"body":"多了一条约定。","id":"e2","options":[],"outcomeCode":"PLAN","outcomeLabel":"约定结局","terminal":true,"title":"下周再见"}]},"schemaVersion":1}"#

    func testABranchEditMatchesStepsByIDAndKeepsWhatTheFormDoesNotShow() throws {
        let base = template(story)
        let read = L18TemplateRead.form(base)
        XCTAssertEqual(read.game, "branch")
        XCTAssertFalse(read.gameLocked)
        XCTAssertEqual(read.branch.map(\.stepID), ["e1", "e2"])
        let body = try save(base: base) { form in
            form.branch.remove(at: 0)
            form.branch[0].endingText = "群里多了一条约定。"
            form.branch.append(L18TemplateBranchChoice(label: "留下来", ending: "再坐一会", endingText: "茶还热着。"))
        }
        let branch = try XCTUnwrap(object(body["advancedConfigJson"])["branch"]?.object)
        let steps = try XCTUnwrap(branch["steps"]?.array?.compactMap(\.object))
        XCTAssertEqual(steps.map { $0["id"] }, [.string("s0"), .string("e2"), .string("end_1")])
        let options = try XCTUnwrap(steps[0]["options"]?.array?.compactMap(\.object))
        XCTAssertEqual(options.map { $0["nextStepId"] }, [.string("e2"), .string("end_1")])
        XCTAssertEqual(options[0]["score"], .number(8))
        XCTAssertEqual(options[1]["score"], .number(0))
        XCTAssertEqual(steps[1]["outcomeCode"], .string("PLAN"))
        XCTAssertEqual(steps[1]["body"], .string("群里多了一条约定。"))
        XCTAssertEqual(steps[2]["outcomeCode"], .string("COMPLETED"))
        XCTAssertEqual(steps[0]["body"], .string("钟声刚停。"))
    }

    func testABranchUntouchedGoesBackAsTheServerHasIt() throws {
        let base = template(story)
        let body = try save(base: base) { $0.title = "门楼之约" }
        XCTAssertEqual(body["advancedConfigJson"], base["advancedConfigJson"])
    }

    func testADeeperBranchLocksTheGamePart() {
        let deeper = story.replacingOccurrences(of: #""options":[],"outcomeCode":"WAVE""#, with: #""options":[{"id":"o3","label":"回头","nextStepId":"e2"}],"outcomeCode":"WAVE""#)
            .replacingOccurrences(of: #""outcomeLabel":"挥手结局","terminal":true"#, with: #""outcomeLabel":"挥手结局","terminal":false"#)
        XCTAssertNotEqual(deeper, story)
        XCTAssertTrue(L18TemplateRead.form(template(deeper)).gameLocked)
    }

    func testAPhotoGameKeepsItsOwnTitleWhenTheTemplateIsRenamed() throws {
        let base = template(#"{"photoCheck":{"enabled":true,"mode":"","requirement":"拍下门牌","title":"门牌拍照"},"schemaVersion":1}"#)
        let read = L18TemplateRead.form(base)
        XCTAssertFalse(read.gameLocked)
        XCTAssertEqual(read.gameTitle, "门牌拍照")
        let body = try save(base: base) { $0.title = "老城夜行" }
        XCTAssertEqual(body["title"], .string("老城夜行"))
        XCTAssertEqual(try object(body["advancedConfigJson"])["photoCheck"]?.object?["title"], .string("门牌拍照"))
    }
}
