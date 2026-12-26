import Foundation
import L18Publish
import L17Topics
import XCTest
@testable import Questify

/// 创建玩法 (`template-editor`): mapping onto the template fields, one template per visit, `requestId` reuse, the
/// original write again after an unknown outcome, the server's refusal, unsupported parts named, nothing kept across
/// accounts. Memory-only; no server.
@MainActor final class L18TemplateSaveTests: XCTestCase {
    /// Memory-only server: records every write, answers as told.
    private final class Wire {
        var answers: [L18TemplateWrite.Answer] = []
        var writes: [L18TemplateWrite] = []
        var nextID = 360
        /// The write at `index`; a missing one fails the test (it throws) instead of crashing the test process.
        func write(_ index: Int, file: StaticString = #filePath, line: UInt = #line) throws -> L18TemplateWrite {
            try XCTUnwrap(writes.indices.contains(index) ? writes[index] : nil, "write \(index) of \(writes.count)", file: file, line: line)
        }
        func send(_ write: L18TemplateWrite) async -> L18TemplateWrite.Answer {
            writes.append(write)
            if !answers.isEmpty { return answers.removeFirst() }
            return .saved(nextID)
        }
    }

    private final class Account {
        var key: String? = "member-36"
    }

    /// Every game in the editor's picker (`EditorGames.ordered`).
    private static let games = ["qaPick", "qaText", "pricePair", "blindTaste", "predict", "qaShot", "photoCheck", "objectCard",
                                "coin", "dice", "random", "check", "d20", "sort", "match", "classify", "barter", "estimate",
                                "hidden", "profile", "mixer", "note", "dailySign", "album", "steps", "react", "shake", "quiet",
                                "compass", "shout", "countdown", "stopwatch", "typeIn"]

    private func saver(_ wire: Wire, _ account: Account) -> L18TemplateSaver {
        L18TemplateSaver(owner: { account.key }, send: { await wire.send($0) })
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

    /// 呈现方式: a game that only plays full screen offers no choice and is saved as 整屏; the others keep the author's.
    func testDisplayChoiceFollowsTheCoreRule() {
        for game in Self.games where L18TemplateWire.sections[game] != nil {
            let saved = L18TemplateWire.map(filled(game), mode: .story).draft.advanced
            XCTAssertEqual(L18TemplateWire.needsFullscreen(game), saved.presentationRequiresFullscreen, game)
            XCTAssertEqual(saved.explicitPresentation, L18TemplateWire.needsFullscreen(game) ? "fullscreen" : "inline", game)
        }
        XCTAssertTrue(L18TemplateWire.needsFullscreen("coin"))
        XCTAssertFalse(L18TemplateWire.needsFullscreen("dice"))
        XCTAssertFalse(L18TemplateWire.needsFullscreen("qaPick"))
        XCTAssertFalse(L18TemplateWire.needsFullscreen(""))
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

    func testStoryWriteIsAnUnsyncedDraftWithItsRequestID() throws {
        let story = L18TemplateWire.map(filled("coin"), mode: .story).draft
        let id = UUID()
        let write = try L18TemplateWrite.make(story, mode: .story, requestID: id, templateID: nil)
        XCTAssertEqual(write.path, "api/template/draft")
        XCTAssertEqual(write.body["isSync"], .number(0))
        XCTAssertEqual(write.body["status"], .number(0))
        XCTAssertEqual(write.body["requestId"], .string(id.uuidString.lowercased()))
        XCTAssertNil(write.body["id"])
        // JSON fields go as strings.
        XCTAssertNotNil(write.body["advancedConfigJson"]?.string)
        let request = try write.urlRequest(baseURL: XCTUnwrap(URL(string: "https://example.test")), token: "fixture-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/template/draft")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Author-Exact-Ids"), "1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "fixture-token")
        let publish = try L18TemplateWrite.make(L18TemplateWire.map(filled("coin"), mode: .draft).draft, mode: .publish, requestID: id, templateID: 360)
        XCTAssertEqual(publish.path, "api/template/publish")
        XCTAssertEqual(publish.body["isSync"], .number(1))
        XCTAssertNil(publish.body["status"])
        XCTAssertEqual(publish.body["id"], .number(360))
    }

    func testServerAnswers() {
        XCTAssertEqual(L18TemplateWrite.answer(Data(#"{"code":200,"data":{"id":42}}"#.utf8), status: 200), .saved(42))
        XCTAssertEqual(L18TemplateWrite.answer(Data(#"{"code":200,"data":42}"#.utf8), status: 200), .saved(42))
        XCTAssertEqual(L18TemplateWrite.answer(Data(#"{"code":500,"msg":"操作过于频繁"}"#.utf8), status: 200), .refused("操作过于频繁"))
        XCTAssertEqual(L18TemplateWrite.answer(Data(#"{"code":401,"msg":"x"}"#.utf8), status: 200), .signedOut)
        XCTAssertEqual(L18TemplateWrite.answer(Data(), status: 401), .signedOut)
        XCTAssertEqual(L18TemplateWrite.answer(Data("<html>".utf8), status: 502), .noAnswer)
        XCTAssertEqual(L18TemplateWrite.answer(Data(#"{"code":200,"data":{}}"#.utf8), status: 200), .noAnswer)
    }

    func testUnsupportedIsNamedAndNothingIsSent() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account)
        var form = filled("coin")
        form.categories = ["city"]
        form.rewardCoupon = true
        form.coupon = "c1"
        form.tools = ["clue"]
        let result = await saver.save(form, as: .story, visit: UUID())
        guard case .unsupported(let keys) = result else { return XCTFail("\(result)") }
        XCTAssertTrue(Set(keys).isSuperset(of: ["categories", "coupon", "clue"]))
        XCTAssertTrue(wire.writes.isEmpty)
        // 发布 no longer asks for 人数 or 时长 (owner 2026-10-10; the server requires only the title).
        let publish = L18TemplateWire.map(filled("coin"), mode: .publish).unsupported
        XCTAssertFalse(publish.contains("players"))
        XCTAssertFalse(publish.contains("minutes"))
        // An untouched sample picture (no URL) stays out; an uploaded one is sent.
        var pictured = filled("coin")
        pictured.cover = "topic-template/covers/game-detail-observation.jpg"
        XCTAssertNil(L18TemplateWire.map(pictured, mode: .story).draft.imgUrl)
        pictured.cover = "https://cdn.example.test/cover.jpg"
        XCTAssertEqual(L18TemplateWire.map(pictured, mode: .story).draft.imgUrl, "https://cdn.example.test/cover.jpg")
    }

    func testTwoSavesInOneVisitAreOneTemplate() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        guard case .saved(let id, let title, _, _, _, let status) = first else { return XCTFail("\(first)") }
        XCTAssertEqual(id, 360)
        XCTAssertEqual(title, "门牌年份观察")
        XCTAssertEqual(status, .draft)
        // The same form again is the same template, no write.
        let second = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(second, first)
        XCTAssertEqual(wire.writes.count, 1)
        // A change updates that template: its id, a new requestId.
        var changed = filled("coin")
        changed.heads = "向前走"
        let third = await saver.save(changed, as: .story, visit: visit)
        guard case .saved(let updated, _, _, _, _, _) = third else { return XCTFail("\(third)") }
        XCTAssertEqual(updated, 360)
        XCTAssertEqual(wire.writes.count, 2)
        XCTAssertEqual(try wire.write(1).body["id"], .number(360))
        XCTAssertNotEqual(try wire.write(1).requestID, try wire.write(0).requestID)
    }

    func testUnknownSendsTheOriginalWriteAgain() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        wire.answers = [.noAnswer, .noAnswer]
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(first, .unknown)
        // 刷新: the same body with the same requestId, never a new template.
        let again = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(again, .unknown)
        XCTAssertEqual(wire.writes.count, 2)
        XCTAssertEqual(try wire.write(1), try wire.write(0))
        // The form changed meanwhile: the original first, then the change as an update with the returned id.
        var changed = filled("coin")
        changed.title = "另一个玩法"
        let settled = await saver.save(changed, as: .story, visit: visit)
        guard case .saved(let id, let title, _, _, _, _) = settled else { return XCTFail("\(settled)") }
        XCTAssertEqual(id, 360)
        XCTAssertEqual(title, "另一个玩法")
        XCTAssertEqual(wire.writes.count, 4)
        XCTAssertEqual(try wire.write(2), try wire.write(0))
        XCTAssertEqual(try wire.write(3).body["id"], .number(360))
        XCTAssertNil(try wire.write(0).body["id"])
    }

    /// The server's text check could not run: the save is refused with `code` + `msg` and nothing is saved.
    func testTextCheckRefusalKeepsTheFormAndReturnsNoTemplate() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        wire.answers = [.refused("内容安全检测暂不可用，请稍后重试")]
        let refused = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(refused, .rejected(message: "内容安全检测暂不可用，请稍后重试"))
        XCTAssertNil(saver.visits[visit]?.saved)
        XCTAssertNil(saver.visits[visit]?.templateID)
        // 完成 again with nothing changed: the same requestId and body.
        let retried = await saver.save(filled("coin"), as: .story, visit: visit)
        guard case .saved = retried else { return XCTFail("\(retried)") }
        XCTAssertEqual(wire.writes.count, 2)
        XCTAssertEqual(try wire.write(1), try wire.write(0))
        // After a refusal, a changed form is a new tap: a new requestId.
        wire.answers = [.refused("操作过于频繁")]
        var changed = filled("coin")
        changed.tails = "原地等"
        _ = await saver.save(changed, as: .story, visit: visit)
        XCTAssertNotEqual(try wire.write(2).requestID, try wire.write(1).requestID)
    }

    func testCorrectedFormAfterARefusalGoesWithANewRequestID() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        wire.answers = [.refused("标题包含不合规内容")]
        _ = await saver.save(filled("coin"), as: .story, visit: visit)
        var corrected = filled("coin")
        corrected.title = "门牌年份"
        let saved = await saver.save(corrected, as: .story, visit: visit)
        guard case .saved(_, let title, _, _, _, _) = saved else { return XCTFail("\(saved)") }
        XCTAssertEqual(title, "门牌年份")
        XCTAssertEqual(wire.writes.count, 2)
        XCTAssertNotEqual(try wire.write(1).requestID, try wire.write(0).requestID)
        XCTAssertEqual(try wire.write(1).body["title"], .string("门牌年份"))
        // Nothing was saved by the refused write, so the correction is no update.
        XCTAssertNil(try wire.write(1).body["id"])
    }

    func testASecondVisitNeverReturnsTheFirstVisitsTemplate() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account)
        let first = await saver.save(filled("coin"), as: .story, visit: UUID())
        guard case .saved(let firstID, _, _, _, _, _) = first else { return XCTFail("\(first)") }
        wire.nextID = 361
        let second = await saver.save(filled("coin"), as: .story, visit: UUID())
        guard case .saved(let secondID, _, _, _, _, _) = second else { return XCTFail("\(second)") }
        XCTAssertNotEqual(secondID, firstID)
        XCTAssertEqual(wire.writes.count, 2)
        XCTAssertNotEqual(try wire.write(1).requestID, try wire.write(0).requestID)
        XCTAssertNil(try wire.write(1).body["id"])
        // Also after an unanswered write in the first visit: the second visit sends its own form.
        let third = UUID(), fourth = UUID()
        wire.answers = [.noAnswer]
        _ = await saver.save(filled("dice"), as: .story, visit: third)
        wire.nextID = 362
        var other = filled("coin")
        other.title = "另一个玩法"
        let fresh = await saver.save(other, as: .story, visit: fourth)
        guard case .saved(let freshID, let freshTitle, _, _, _, _) = fresh else { return XCTFail("\(fresh)") }
        XCTAssertEqual(freshID, 362)
        XCTAssertEqual(freshTitle, "另一个玩法")
        XCTAssertEqual(wire.writes.last?.body["title"], .string("另一个玩法"))
    }

    func testAResendThatIsRefusedGoesOnWithTheCurrentForm() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        wire.answers = [.noAnswer, .refused("操作过于频繁")]
        _ = await saver.save(filled("coin"), as: .story, visit: visit)
        var changed = filled("coin")
        changed.title = "改过的玩法"
        let result = await saver.save(changed, as: .story, visit: visit)
        guard case .saved(_, let title, _, _, _, _) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(title, "改过的玩法")
        XCTAssertEqual(wire.writes.count, 3)
        XCTAssertEqual(try wire.write(1), try wire.write(0))
        XCTAssertNotEqual(try wire.write(2).requestID, try wire.write(0).requestID)
        XCTAssertNil(try wire.write(2).body["id"])
    }

    func testServerCategoriesAreSentByID() {
        var form = filled("coin")
        form.categoryIDs = [7, 12]
        let mapped = L18TemplateWire.map(form, mode: .story)
        XCTAssertTrue(mapped.unsupported.isEmpty)
        XCTAssertEqual(mapped.draft.activityCategoryids, "7,12")
        XCTAssertEqual(mapped.draft.categoryId, 7)
        form.categoryIDs = []
        form.categories = ["city"]
        XCTAssertEqual(L18TemplateWire.map(form, mode: .story).unsupported, ["categories"])
    }

    func testAccountChangeKeepsNothing() async {
        let wire = Wire(), account = Account(), saver = saver(wire, account), visit = UUID()
        let first = await saver.save(filled("coin"), as: .story, visit: visit)
        guard case .saved = first else { return XCTFail("\(first)") }
        account.key = "member-37"
        let after = await saver.save(filled("coin"), as: .story, visit: visit)
        XCTAssertEqual(after, .notSent)
        XCTAssertTrue(saver.visits.isEmpty)
        XCTAssertTrue(saver.dropped.contains(visit))
        XCTAssertEqual(wire.writes.count, 1)
        account.key = nil
        let signedOut = await saver.save(filled("coin"), as: .story, visit: UUID())
        XCTAssertEqual(signedOut, .signedOut)
    }
}

/// 应用 / 复制为新模板 in the native editor (`l18AdoptTemplate`): the server copies the template into a draft of this
/// account, the draft opens in the editor visit and the next save updates it; an unknown answer keeps the journaled
/// request id and the next open asks for its result; a refusal and a signed-out account open nothing. Memory-only.
@MainActor final class L18TemplateAdoptionTests: XCTestCase {
    /// The adoption routes, answered per path. `@REQUEST@` is the request id the adoption sent.
    private final class Router: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        /// Paths that get no answer (the transport fails).
        var silent: Set<String> = []
        var sentRequestID: String?

        func path(_ request: URLRequest) -> String {
            (request.url?.path ?? "").replacingOccurrences(of: "/native/", with: "")
        }

        func count(_ path: String) -> Int { requests.filter { self.path($0) == path }.count }

        func query(_ request: URLRequest, _ name: String) -> String? {
            guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            return parts.queryItems?.first { $0.name == name }?.value
        }

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let route: String = self.path(request)
            if route == TemplateAdoptionService.adoptPath, let body = request.httpBody,
               let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                sentRequestID = object["requestId"] as? String
            }
            if silent.contains(route) { throw URLError(.networkConnectionLost) }
            var text = replies[route] ?? #"{"code":200,"msg":"ok","data":null}"#
            if let sentRequestID { text = text.replacingOccurrences(of: "@REQUEST@", with: sentRequestID) }
            return (Data(text.utf8), 200)
        }
    }

    /// Memory-only template write: records every save of the visit.
    private final class Wire {
        var writes: [L18TemplateWrite] = []
        func send(_ write: L18TemplateWrite) async -> L18TemplateWrite.Answer {
            writes.append(write)
            return .saved(write.body["id"]?.integer ?? 900)
        }
        /// The write at `index`; a missing one fails the test (it throws) instead of crashing the test process.
        func write(_ index: Int, file: StaticString = #filePath, line: UInt = #line) throws -> L18TemplateWrite {
            try XCTUnwrap(writes.indices.contains(index) ? writes[index] : nil, "write \(index) of \(writes.count)", file: file, line: line)
        }
    }

    private let version = String(repeating: "7", count: 32) + String(repeating: "e", count: 32)
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "L18TemplateAdoptionTests-" + UUID().uuidString)
    }

    private func client(_ router: Router) -> PlayerCapabilityClient {
        PlayerCapabilityClient(baseURL: URL(string: "https://template.test/native")!, token: "test-token", transport: router)
    }

    private func saver(_ wire: Wire, owner: String? = "member-36") -> L18TemplateSaver {
        L18TemplateSaver(owner: { owner }, send: { await wire.send($0) })
    }

    private func source(_ router: Router, id: Int = 17) {
        router.replies[TemplateAdoptionService.sourcePath] =
            #"{"code":200,"data":{"originalTemplateId":"\#(id)","sourceVersion":"\#(version)","title":"西湖夜游"}}"#
    }

    private func completed(_ router: Router, path: String = TemplateAdoptionService.adoptPath, id: Int = 17, draft: Int = 501) {
        router.replies[path] =
            #"{"code":200,"data":{"requestId":"@REQUEST@","sourceVersion":"\#(version)","originalTemplateId":"\#(id)","status":"COMPLETED","draftId":"\#(draft)"}}"#
    }

    private func detail(_ router: Router, draft: Int = 501) {
        router.replies[TemplateAdoptionService.detailPath] =
            #"{"code":200,"data":{"id":\#(draft),"title":"西湖夜游","description":"沿湖读碑","draftStatus":0,"advancedConfigJson":""}}"#
    }

    func testAdoptionOpensTheDraftAndTheNextSaveUpdatesIt() async {
        let router = Router(), wire = Wire(), saver = saver(wire), visit = UUID()
        source(router); completed(router); detail(router)
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: visit)
        guard case .loaded(let form, let id) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(id, 501)
        XCTAssertEqual(form.title, "西湖夜游")
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 1)
        // Finished: the journal is cleared.
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())

        var changed = form
        changed.title = "西湖夜游 · 我的版本"
        let saved = await saver.save(changed, as: .draft, visit: visit)
        guard case .saved(let savedID, _, _, _, _, let status) = saved else { return XCTFail("\(saved)") }
        XCTAssertEqual(savedID, 501)
        XCTAssertEqual(status, .draft)
        XCTAssertEqual(wire.writes.count, 1)
        XCTAssertEqual(try wire.write(0).path, "api/template/draft")
        XCTAssertEqual(try wire.write(0).body["id"], .number(501))

        // Opening the same template again after a finished adoption is a new adoption with a new request id.
        let first: String? = router.sentRequestID
        router.sentRequestID = nil
        completed(router, draft: 502); detail(router, draft: 502)
        let again = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: UUID())
        guard case .loaded(_, let secondID) = again else { return XCTFail("\(again)") }
        XCTAssertEqual(secondID, 502)
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 2)
        XCTAssertNotEqual(router.sentRequestID, first)
    }

    func testAnUnknownAnswerKeepsTheRequestIDAndTheNextOpenAsksForTheResult() async throws {
        let router = Router(), wire = Wire(), saver = saver(wire)
        source(router); detail(router)
        router.silent = [TemplateAdoptionService.adoptPath]
        let adopter = L18TemplateAdopter(defaults: defaults)
        let first = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: UUID())
        XCTAssertEqual(first, .pending)
        let kept = try XCTUnwrap(try adopter.journal(owner: 36, sourceID: 17).load())
        XCTAssertEqual(kept.requestId, router.sentRequestID)

        // Opened again: the receipt of the same request first, no new adoption.
        router.silent = []
        completed(router, path: TemplateAdoptionService.receiptPath)
        let visit = UUID()
        let second = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver, visit: visit)
        guard case .loaded(_, let id) = second else { return XCTFail("\(second)") }
        XCTAssertEqual(id, 501)
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 1)
        XCTAssertEqual(router.count(TemplateAdoptionService.sourcePath), 1)
        let receipt = try XCTUnwrap(router.requests.first { router.path($0) == TemplateAdoptionService.receiptPath })
        XCTAssertEqual(router.query(receipt, "requestId"), kept.requestId)
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())
        let saved = await saver.save(L18TemplateDraft(title: "西湖夜游"), as: .draft, visit: visit)
        guard case .saved(let savedID, _, _, _, _, _) = saved else { return XCTFail("\(saved)") }
        XCTAssertEqual(savedID, 501)
    }

    func testARefusalOpensNothingAndClearsTheJournal() async throws {
        for (reason, expected) in [("ADOPTION_CAPABILITY_LOCKED", L18TemplateAdoptResult.refused),
                                   // Changed since it was listed: the error state; 重新加载 reads the present version.
                                   ("SOURCE_VERSION_CONFLICT", L18TemplateAdoptResult.failed)] {
            let router = Router(), wire = Wire()
            source(router)
            router.replies[TemplateAdoptionService.adoptPath] =
                #"{"code":200,"data":{"requestId":"@REQUEST@","sourceVersion":"\#(version)","originalTemplateId":"17","status":"REJECTED","reason":"\#(reason)"}}"#
            let adopter = L18TemplateAdopter(defaults: defaults)
            let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
            XCTAssertEqual(result, expected, reason)
            XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load(), reason)
            XCTAssertEqual(router.count(TemplateAdoptionService.detailPath), 0, reason)
        }
        // A refusal of the write itself (the server's own words are never shown).
        let router = Router(), wire = Wire()
        source(router)
        router.replies[TemplateAdoptionService.adoptPath] = #"{"code":403,"msg":"forbidden","data":null}"#
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(result, .refused)
        XCTAssertEqual(L18TemplateAdopter.refusal("forbidden"), .refused)
    }

    func testNothingStartedIsAFailureThatIsSafeToRetry() async throws {
        let router = Router(), wire = Wire()
        router.silent = [TemplateAdoptionService.sourcePath]
        let adopter = L18TemplateAdopter(defaults: defaults)
        let result = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(result, .failed)
        XCTAssertNil(try adopter.journal(owner: 36, sourceID: 17).load())
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 0)
    }

    func testSignedOutAdoptsNothing() async {
        let router = Router(), wire = Wire()
        source(router); completed(router); detail(router)
        let adopter = L18TemplateAdopter(defaults: defaults)
        let none = await adopter.adopt(sourceID: 17, owner: 0, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(none, .signedOut)
        XCTAssertTrue(router.requests.isEmpty)
        // Signed out while the copy was made: the draft is not primed into the visit.
        let late = await adopter.adopt(sourceID: 17, owner: 36, client: client(router), saver: saver(wire, owner: nil), visit: UUID())
        XCTAssertEqual(late, .signedOut)
        let invalid = await adopter.adopt(sourceID: 0, owner: 36, client: client(router), saver: saver(wire), visit: UUID())
        XCTAssertEqual(invalid, .invalid)
    }

    /// 复制为新模板 of one of my own templates is no adoption: `author-myinfo`, then one `POST api/template/draft`.
    private func myInfo(_ router: Router, id: Int = 12) {
        router.replies[TemplateAdoptionService.authorMyInfoPath] =
            #"{"code":200,"data":{"id":\#(id),"title":"门牌上的年份","advancedConfigJson":"","draftStatus":1}}"#
    }

    private func copy(_ router: Router) async -> L17TemplateCopyResult {
        let service = TemplateAdoptionService(client: client(router))
        return await L17TemplateCopy.run { try await service.copyForNode(sourceID: 12, scope: "") }
    }

    func testAnOwnTemplateIsCopiedWithoutAnAdoption() async {
        let router = Router()
        myInfo(router)
        router.replies[TemplateAdoptionService.templateDraftPath] = #"{"code":200,"data":640}"#
        let result = await copy(router)
        XCTAssertEqual(result, .copied(id: 640))
        XCTAssertEqual(router.count(TemplateAdoptionService.authorMyInfoPath), 1)
        XCTAssertEqual(router.count(TemplateAdoptionService.templateDraftPath), 1)
        // No library read, no adoption: member template 12 is not library template 12.
        XCTAssertEqual(router.count(TemplateAdoptionService.sourcePath), 0)
        XCTAssertEqual(router.count(TemplateAdoptionService.adoptPath), 0)
    }

    func testEachCopyFailureIsKeptApartAndAnUnknownAnswerIsNotSentAgain() async {
        // The source can't be read: nothing was made.
        let unread = Router()
        unread.silent = [TemplateAdoptionService.authorMyInfoPath]
        let first = await copy(unread)
        XCTAssertEqual(first, .sourceUnavailable)
        XCTAssertEqual(unread.count(TemplateAdoptionService.templateDraftPath), 0)
        // Refused: nothing was made.
        let refused = Router()
        myInfo(refused)
        refused.replies[TemplateAdoptionService.templateDraftPath] = #"{"code":500,"msg":"不允许","data":null}"#
        let second = await copy(refused)
        XCTAssertEqual(second, .rejected)
        // No answer: a copy may exist, and the draft was sent once.
        let silent = Router()
        myInfo(silent)
        silent.silent = [TemplateAdoptionService.templateDraftPath]
        let third = await copy(silent)
        XCTAssertEqual(third, .unconfirmed)
        XCTAssertEqual(silent.count(TemplateAdoptionService.templateDraftPath), 1)
        XCTAssertEqual(silent.count(TemplateAdoptionService.adoptPath), 0)
    }

    /// GATE E2: the general transport refuses `POST api/template/draft` in Release, so the copy sends the draft only through
    /// the approved 创建玩法 sender; the `author-myinfo` read still goes over the general transport.
    func testTheCopyDraftGoesOnlyThroughTheTemplateWriteSender() async {
        let reads = Router()
        myInfo(reads)
        var drafts: [URLRequest] = []
        let transport = L17TemplateCopyTransport(reads: reads, draftPath: TemplateAdoptionService.templateDraftPath,
            draftSend: { (request: URLRequest) async throws -> (Data, Int) in
                drafts.append(request)
                return (Data(#"{"code":200,"data":"641"}"#.utf8), 200)
            })
        let client = PlayerCapabilityClient(baseURL: URL(string: "https://template.test/native")!, token: "test-token", transport: transport)
        let service = TemplateAdoptionService(client: client)
        let result: L17TemplateCopyResult = await L17TemplateCopy.run { try await service.copyForNode(sourceID: 12, scope: "") }
        XCTAssertEqual(result, .copied(id: 641))
        XCTAssertEqual(drafts.count, 1)
        XCTAssertEqual(drafts.first?.httpMethod, "POST")
        XCTAssertEqual(reads.count(TemplateAdoptionService.authorMyInfoPath), 1)
        XCTAssertEqual(reads.count(TemplateAdoptionService.templateDraftPath), 0)
    }

    /// The sender closed after the request (account changed): the copy may exist, so it is not confirmed, never failed.
    func testACopyWhoseSenderClosedIsNotConfirmed() async {
        let reads = Router()
        myInfo(reads)
        let transport = L17TemplateCopyTransport(reads: reads, draftPath: TemplateAdoptionService.templateDraftPath,
            draftSend: { (_: URLRequest) async throws -> (Data, Int) in throw CancellationError() })
        let client = PlayerCapabilityClient(baseURL: URL(string: "https://template.test/native")!, token: "test-token", transport: transport)
        let service = TemplateAdoptionService(client: client)
        let result: L17TemplateCopyResult = await L17TemplateCopy.run { try await service.copyForNode(sourceID: 12, scope: "") }
        XCTAssertEqual(result, .unconfirmed)
        XCTAssertEqual(reads.count(TemplateAdoptionService.templateDraftPath), 0)
    }
}

/// 用这个模板 on topic-preview / topic-template-detail (`L17TopicsLive.l17UseTheme`): Core's one-copy model as the page's
/// answer. Memory-only writer; no server.
@MainActor final class L17ThemeUseTests: XCTestCase {
    private final class Writer: TopicTemplateUsing {
        var answers: [TopicTemplateUseOutcome] = []
        var sent: [TopicTemplateUseRequest] = []
        func use(_ request: TopicTemplateUseRequest) async -> TopicTemplateUseOutcome {
            sent.append(request)
            return answers.isEmpty ? .unknown : answers.removeFirst()
        }
    }

    func testNoAnswerIsNotConfirmedAndTheNextTapAsksForTheSameCopy() async {
        let writer = Writer()
        writer.answers = [.unknown, .copied(TopicTemplateUseReceipt(topicId: 901))]
        var ids = 0
        let model = TopicTemplateUseModel(writer: writer, readOnly: false, makeRequestId: { ids += 1; return "tpluse-\(ids)-0000000000" })
        await model.use(id: 7, scope: nil)
        // Sent once, no answer: neither failed nor done.
        XCTAssertEqual(L17ThemeUseMapping.result(model.state), .unconfirmed)
        await model.use(id: 7, scope: nil)
        // The same request id again (the server replays its receipt), and the editor opens on that draft.
        XCTAssertEqual(writer.sent.count, 2)
        XCTAssertEqual(writer.sent[0].formFields["requestId"], writer.sent[1].formFields["requestId"])
        XCTAssertEqual(L17ThemeUseMapping.result(model.state), .copied(topicID: 901))
        // A later tap reopens the same draft and sends nothing.
        await model.use(id: 7, scope: nil)
        XCTAssertEqual(writer.sent.count, 2)
        XCTAssertEqual(L17ThemeUseMapping.result(model.state), .copied(topicID: 901))
    }

    func testARefusalKeepsTheServerSentence() async {
        let writer = Writer()
        writer.answers = [.failed(message: "该主题不是可用模板")]
        let model = TopicTemplateUseModel(writer: writer, readOnly: false)
        await model.use(id: 7, scope: nil)
        XCTAssertEqual(L17ThemeUseMapping.result(model.state), .refused(message: "该主题不是可用模板"))
        XCTAssertEqual(writer.sent.count, 1)
    }

    func testAGatedWriterSendsNothingAndIsNoCopy() async {
        let model = TopicTemplateUseModel(writer: GatedTopicTemplateUser(), readOnly: false)
        await model.use(id: 7, scope: nil)
        XCTAssertEqual(L17ThemeUseMapping.result(model.state), .refused(message: nil))
    }
}

