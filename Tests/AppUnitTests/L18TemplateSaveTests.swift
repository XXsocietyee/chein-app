import Foundation
import L18Publish
import XCTest
@testable import Questify

/// 创建玩法 (`template-editor`) on the old template core: mapping, one template per visit, no second write after an
/// unknown outcome, unsupported parts named, nothing kept across accounts. Memory-only transport; no server.
@MainActor final class L18TemplateSaveTests: XCTestCase {
    private final class Wire: TemplateAuthoringTransport {
        var authority: TemplateAuthoringAuthority = .injectedHTTP
        var raw = #"{"code":200,"data":{"id":360}}"#
        var fails = false
        var calls = 0
        func send(_ request: TemplateAuthoringRequest) async throws -> (Data, Int) {
            calls += 1
            if fails { throw TemplateAuthoringError.uncertain }
            return (Data(raw.utf8), 200)
        }
    }

    private final class Account {
        var key: String? = "member-36"
        var session: TemplateAuthoringSession? = try? .init(accountID: 36, namespace: "l18-template", epoch: 1, authorizationRevision: "creator")
    }

    /// Every game in the editor's picker (`EditorGames.ordered`).
    private static let games = ["qaPick", "qaText", "pricePair", "blindTaste", "predict", "qaShot", "photoCheck", "objectCard",
                                "coin", "dice", "random", "check", "d20", "sort", "match", "classify", "barter", "estimate",
                                "hidden", "profile", "mixer", "note", "dailySign", "album", "steps", "react", "shake", "quiet",
                                "compass", "shout", "countdown", "stopwatch", "typeIn"]

    private func saver(_ wire: Wire, _ account: Account) -> L18TemplateSaver {
        let store = TemplateAuthoringLocalStore(storage: TemplateAuthoringMemoryStorage())
        return L18TemplateSaver(owner: { account.key }, make: {
            TemplateAuthoringCoordinator(adapter: TemplateAuthoringAdapter(transport: wire), store: store,
                                         currentSession: { account.session })
        })
    }

    private func filled(_ game: String) -> L18TemplateDraft {
        L18TemplateDraft(title: "门牌年份观察", game: game, question: "这座建筑的门牌上写着哪一年？", answer: "1926",
                         options: [L18TemplateOption(text: "1926 年", correct: true), L18TemplateOption(text: "1937 年", correct: false)],
                         photoPrompt: "在门牌前拍一张", dc: 14, bonus: 2, roll: "advantage", tier: "hard",
                         passText: "找到了暗门", failText: "什么也没发现", heads: "向左走", tails: "向右走",
                         faces: ["一", "二", "三", "四", "五", "六"], cards: ["找一扇红门", "数台阶"], guess: "128")
    }

    func testEveryEditorGameHasASectionOrIsNamed() throws {
        XCTAssertEqual(Set(Self.games).count, 33)
        for game in Self.games {
            let mapped = L18TemplateWire.map(filled(game), mode: .story)
            guard let section = L18TemplateWire.sections[game] else {
                XCTAssertTrue(mapped.unsupported.contains(game), game)
                continue
            }
            XCTAssertTrue(mapped.draft.finishEnabled, game)
            XCTAssertTrue(mapped.draft.advanced.enabled(section), game)
            if mapped.unsupported.isEmpty {
                // Whatever is not named goes onto the wire in full.
                let payload = try TemplateAuthoringContract.payload(mapped.draft)
                XCTAssertNotNil(payload["advancedConfigJson"]?.string, game)
            } else {
                XCTAssertEqual(mapped.unsupported, [game], game)
            }
        }
        XCTAssertEqual(L18TemplateWire.map(filled("bingo"), mode: .story).unsupported, ["bingo"])
    }

    func testGameFieldsLandInTheirSections() {
        func value(_ game: String, _ section: String, _ field: String) -> String {
            L18TemplateWire.map(filled(game), mode: .story).draft.advanced.text(section, field)
        }
        XCTAssertEqual(value("qaText", "qa", "mode"), "TYPE")
        XCTAssertEqual(value("qaText", "qa", "title"), "这座建筑的门牌上写着哪一年？")
        XCTAssertEqual(value("qaText", "qa", "answerText"), "1926")
        XCTAssertEqual(value("qaPick", "qa", "mode"), "PICK")
        let pick = L18TemplateWire.map(filled("qaPick"), mode: .story).draft.advanced.rows("qa", "options")
        XCTAssertEqual(pick.count, 2)
        XCTAssertEqual(pick.first?.object?["correct"], .bool(true))
        XCTAssertEqual(value("qaShot", "qa", "shotNote"), "在门牌前拍一张")
        XCTAssertEqual(value("photoCheck", "photoCheck", "requirement"), "在门牌前拍一张")
        XCTAssertEqual(value("objectCard", "photoCheck", "mode"), "CARD")
        XCTAssertEqual(value("blindTaste", "blindTaste", "answerKey"), "A")
        XCTAssertEqual(value("d20", "diceRoll", "mode"), "d20")
        XCTAssertEqual(value("d20", "diceRoll", "dc"), "14")
        XCTAssertEqual(value("d20", "diceRoll", "modifier"), "2")
        XCTAssertEqual(value("d20", "diceRoll", "rollMode"), "advantage")
        XCTAssertEqual(value("d20", "diceRoll", "successText"), "找到了暗门")
        XCTAssertEqual(value("check", "check", "tier"), "hard")
        XCTAssertEqual(value("check", "check", "failText"), "什么也没发现")
        XCTAssertEqual(value("estimate", "estimate", "answer"), "128")
        let coin = L18TemplateWire.map(filled("coin"), mode: .story).draft.advanced.value["coinFlip"]?.object
        XCTAssertEqual(coin?["heads"]?.object?["action"], .string("向左走"))
        XCTAssertEqual(coin?["tails"]?.object?["action"], .string("向右走"))
        let faces = L18TemplateWire.map(filled("dice"), mode: .story).draft.advanced.rows("diceRoll", "faces")
        XCTAssertEqual(faces.compactMap(\.string), ["一", "二", "三", "四", "五", "六"])
        XCTAssertEqual(L18TemplateWire.map(filled("random"), mode: .story).draft.advanced.rows("random", "items").count, 2)
    }

    func testStoryTemplateIsAnUnsyncedDraft() throws {
        let story = L18TemplateWire.map(filled("coin"), mode: .story).draft
        XCTAssertEqual(story.isSync, 0)
        XCTAssertEqual(try TemplateAuthoringContract.request(story, intent: .saveDraft).path, "/api/template/draft")
        XCTAssertEqual(L18TemplateWire.map(filled("coin"), mode: .draft).draft.isSync, 1)
    }

    func testUnsupportedIsNamedAndNothingIsSent() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account)
        var form = filled("coin")
        form.categories = ["city"]
        form.rewardCoupon = true
        form.coupon = "c1"
        form.cover = "topic-template/covers/game-detail-observation.jpg"
        form.tools = ["clue"]
        let result = await saver.save(form, as: .story, visit: UUID())
        guard case .unsupported(let keys) = result else { return XCTFail("\(result)") }
        XCTAssertTrue(Set(keys).isSuperset(of: ["categories", "coupon", "cover", "clue"]))
        XCTAssertEqual(wire.calls, 0)
        // 发布 needs 人数 and 时长, which the form does not have.
        let publish = L18TemplateWire.map(filled("coin"), mode: .publish).unsupported
        XCTAssertTrue(publish.contains("players"))
        XCTAssertTrue(publish.contains("minutes"))
    }

    func testTwoSavesInOneVisitAreOneTemplate() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        guard case .saved(let id, let title, _, _, _, let status) = first else { return XCTFail("\(first)") }
        XCTAssertEqual(id, 360)
        XCTAssertEqual(title, "门牌年份观察")
        XCTAssertEqual(status, .draft)
        let second = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(second, first)
        var changed = filled("coin")
        changed.heads = "向前走"
        let third = await saver.save(changed, as: .story, visit: visit)
        XCTAssertEqual(third, .unsupported(["resave"]))
        XCTAssertEqual(wire.calls, 1)
    }

    func testNoSecondWriteAfterUnknown() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        wire.fails = true
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(first, .unknown)
        wire.fails = false
        var changed = filled("coin")
        changed.title = "另一个玩法"
        let again = await saver.save(changed, as: .story, visit: visit)
        XCTAssertEqual(again, .unknown)
        XCTAssertEqual(wire.calls, 1)
    }

    func testAccountChangeKeepsNothing() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        guard case .saved = first else { return XCTFail("\(first)") }
        account.key = "member-37"
        account.session = try? .init(accountID: 37, namespace: "l18-template", epoch: 2, authorizationRevision: "creator")
        let after = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(after, .notSent)
        XCTAssertTrue(saver.visits.isEmpty)
        XCTAssertTrue(saver.dropped.contains(visit))
        XCTAssertEqual(wire.calls, 1)
        account.key = nil
        let signedOut = await saver.save(filled("coin"), as: .story, visit: UUID())
        XCTAssertEqual(signedOut, .signedOut)
    }
}
