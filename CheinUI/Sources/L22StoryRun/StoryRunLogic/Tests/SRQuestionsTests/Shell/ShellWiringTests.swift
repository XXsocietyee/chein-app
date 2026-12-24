import Foundation
import SRCore
import SRSkins
import XCTest
@testable import SRQuestions

/// 外壳和各题之间接上的那几根线（任务书 a5-12 第六节）。
final class QuestionShellWiringTests: XCTestCase {
    private struct Cases: Decodable {
        struct Font: Decodable { var size: Double, leading: Double }
        struct Bottom: Decodable { var rows: Int, y0: Double }
        struct Fonts: Decodable { var title: Font, message: Font, reply: Font, hint: Font, replyGap: Double, top: Double, bottoms: [Bottom] }
        struct Floor: Decodable { var lines: [[Double]], y: Double?, by: Double? }
        var type: Fonts, floors: [Floor]
    }
    private func cases() throws -> Cases { try JSONDecoder().decode(Cases.self, from: Data(ShellCases.json.utf8)) }
    private let measure: QZStoryLayout.Measure = { text, size in text.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } }
    private let last = QZStoryStep(id: "s9", title: "天亮了", text: "灯又亮了。", options: [], terminal: true)

    private func spoken(_ effects: [QZShell.Effect]) -> [String] {
        effects.compactMap { if case let .announce(text) = $0 { text } else { nil } }
    }
    private func story(_ id: String = "a") -> QZShell {
        var s = QZShell(question: QZSamples.short(.story), scope: "局1"); s.entered()
        _ = s.handle(.submit(.branch(index: 0, optionID: "o1")), now: 0, id: id)
        return s
    }

    // MARK: 剧情选择走到头，最后一段只出现一次

    /// 正常写完：真的让画面写一遍，再数两边加起来有几份。
    func testTheEndingIsSaidExactlyOnce() throws {
        for look in Look.allCases {
            for (reply, byPicture) in [("", true), (" \n", true), ("楼下没有人。", false)] {
                let question = QZSamples.short(.story), context = QZContext(look: look)
                var desk = try XCTUnwrap(QZStoryDesk(question: question, record: nil, context: context, measure: measure))
                var s = QZShell(question: question, scope: "局1"); s.entered()
                for _ in 0..<240 { _ = desk.tick(1.0 / 30) }
                var asked = desk.write(0, phase: s.phase), n = 0
                while !asked.contains(where: { if case .submit = $0 { true } else { false } }), n < 600 { asked += desk.tick(1.0 / 30); n += 1 }
                for event in asked { _ = s.handle(event, now: 0, id: "a") }
                XCTAssertEqual(s.phase, .sending, "\(look)")
                _ = desk.sync(phase: s.phase, question: s.question, refusals: s.refusals)
                let got = s.receive(.verdict(QZVerdict(.next(last), reply: reply)), for: "a", now: 1)
                var events = desk.sync(phase: s.phase, question: s.question, refusals: s.refusals); n = 0
                while !events.contains(.settled), n < 900 { events += desk.tick(1.0 / 30); n += 1 }
                _ = s.handle(.settled, now: 9, id: "")
                XCTAssertEqual(s.stage, .reading, "\(look)"); XCTAssertEqual(s.isEndingWritten, byPicture, "\(look)")
                let picture = QZStoryKeep(final: desk).scene.runs.map(\.text).joined(), all = picture + s.closing
                XCTAssertEqual(all.components(separatedBy: byPicture ? "灯又亮了。" : "楼下没有人。").count - 1, 1, "\(look)：不空也不重复")
                XCTAssertEqual(spoken(got).isEmpty, byPicture, "画面自己会念")
            }
        }
    }

    /// 杀掉重进、重交以后直接走到头：画面没写过，由外壳写。
    func testTheEndingAfterBeingKilledComesFromTheShell() throws {
        let question = QZSamples.short(.story)
        let saved = QZSavedRequest(.init(id: "a", questionID: question.id, payload: .branch(index: 0, optionID: "o1")), scope: "局1", stepID: "s1")
        var s = QZShell(question: question, scope: "局1", saved: saved)
        XCTAssertTrue(s.isRestored); _ = s.resend()
        let got = s.receive(.verdict(QZVerdict(.next(last))), for: "a", now: 1)
        XCTAssertEqual(s.stage, .reading); XCTAssertFalse(s.isEndingWritten)
        XCTAssertEqual(s.closing, "天亮了\n灯又亮了。"); XCTAssertEqual(spoken(got), ["天亮了\n灯又亮了。"])
        // 本机那份字迹还停在交上去那一刻，成品里没有最后一段
        var record = QZStoryRecord(); record.step = "s1"
        guard case let .story(step) = question.body else { return XCTFail() }
        record.pending = QZStorySaid(text: step.options[0].text, after: "", fontSize: 20, lines: [], dwell: [])
        let keep = try XCTUnwrap(QZStoryKeep(question: question, answer: .branch(index: 0, optionID: "o1"), record: record, context: QZContext(look: .paper), measure: measure))
        XCTAssertFalse(keep.scene.runs.map(\.text).joined().contains("灯又亮了"))
    }

    func testReopeningAFinishedStoryDoesNotRepeatIt() {
        let passed = QZVerdict(.ended, reply: "灯又亮了。"), question = QZSamples.short(.story)
        XCTAssertEqual(QZShell(question: question, scope: "局1", passed: passed, endingWritten: true).closing, "")
        XCTAssertEqual(QZShell(question: question, scope: "局1", passed: passed).closing, "灯又亮了。")
        XCTAssertEqual(QZShell(question: QZSamples.short(.order), scope: "局1", passed: QZVerdict(.right, reply: "开门"), endingWritten: true).closing, "开门", "别的题不受影响")
    }

    func testAStuckPictureHandsTheEndingBack() {
        var s = story(); _ = s.receive(.verdict(QZVerdict(.next(last))), for: "a", now: 1)
        XCTAssertEqual(s.closing, "")
        let out = s.overdue()
        XCTAssertEqual(s.stage, .reading); XCTAssertEqual(s.closing, "天亮了\n灯又亮了。"); XCTAssertEqual(spoken(out), [s.closing])
        XCTAssertTrue(s.overdue().isEmpty)
    }

    // MARK: 提示和回应写在哪

    func testStoryWordsGoIntoThePicture() {
        var s = QZShell(question: QZQuestion(id: "q", title: "", body: QZSamples.short(.story).body, canHint: true), scope: "局1"); s.entered()
        _ = s.handle(.hint, now: 0, id: ""); _ = s.hinted("先看灯", now: 1)
        XCTAssertEqual(s.storyHint(1), "先看灯"); XCTAssertEqual(s.feedback(1), "")
        _ = s.handle(.submit(.branch(index: 0, optionID: "o1")), now: 2, id: "a"); XCTAssertEqual(s.storyHint(2), "", "提示不带到下一段")
        let next = QZStoryStep(id: "s2", text: "它点了点头", options: [QZItem(id: "o1", text: "带它回家"), QZItem(id: "o2", text: "送它到门口")])
        let got = s.receive(.verdict(QZVerdict(.next(next), reply: "门开了。")), for: "a", now: 3)
        XCTAssertEqual(s.storyHint(3), "门开了。"); XCTAssertEqual(s.feedback(3), ""); XCTAssertEqual(spoken(got), ["门开了。"])

        var order = QZShell(question: QZQuestion(id: "q", title: "题", body: QZSamples.short(.order).body, canHint: true), scope: "局1"); order.entered()
        _ = order.handle(.hint, now: 0, id: ""); _ = order.hinted("先看灯", now: 1)
        XCTAssertEqual(order.feedback(1), "先看灯"); XCTAssertEqual(order.storyHint(1), "")
    }

    func testAWrongChoiceIsOnlySpoken() {
        for (kind, shows) in [(QZKind.choice, false), (.image, true), (.order, true)] {
            var s = QZShell(question: QZSamples.short(kind), scope: "局1"); s.entered()
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
            let got = s.receive(.verdict(QZVerdict(.wrong, reply: "他那天不在。")), for: "a", now: 1)
            XCTAssertEqual(s.feedback(5), shows ? "他那天不在。" : "", "\(kind)"); XCTAssertTrue(spoken(got).contains("不对。他那天不在。"), "\(kind)")
        }
        // 提示照样写
        var s = QZShell(question: QZQuestion(id: "q", title: "题", body: QZSamples.short(.choice).body, canHint: true), scope: "局1"); s.entered()
        _ = s.handle(.hint, now: 0, id: ""); _ = s.hinted("先看灯", now: 1); XCTAssertEqual(s.feedback(1), "先看灯")
    }

    // MARK: 大词、没做对、选过的路

    func testTheWordArrivesWithTheWholeAnswer() throws {
        var s = QZShell(question: QZSamples.short(.order), scope: "局1"); s.entered()
        _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
        _ = s.receive(.verdict(QZVerdict(.right, seq: 1)), for: "a", now: 1)
        let final = try XCTUnwrap(s.session.final)
        _ = s.receive(.verdict(QZVerdict(.right, reply: "灯亮了", word: "平安")), for: final.id, now: 2)
        XCTAssertEqual(s.verdict?.word, "平安")
        for question in [s.question, s.answered] {
            guard case let .order(_, word) = question.body else { return XCTFail() }
            XCTAssertEqual(word, "平安", "题和成品都要有")
        }
    }

    func testEndingWithoutGettingItRightEarnsNothing() throws {
        for kind in QZKind.allCases {
            var s = QZShell(question: QZSamples.short(kind), scope: "局1"); s.entered()
            _ = s.handle(.submit(QZSamples.answer(s.question.body)), now: 0, id: "a")
            _ = s.receive(.verdict(QZVerdict(.ended, reply: "他早走了。")), for: "a", now: 1)
            let shown = s.handle(.settled, now: 2, id: "")
            XCTAssertEqual(s.stage, .reading); XCTAssertEqual(s.closing, "他早走了。"); XCTAssertEqual(s.isLost, kind != .story)
            XCTAssertEqual(shown, kind == .story ? [.petRight(first: false)] : [], "\(kind)")
            _ = s.proceed()
            guard case let .finished(done)? = s.landed().first else { return XCTFail("\(kind)") }
            XCTAssertEqual(done.firstTry, kind == .story, "\(kind)")
        }
    }

    func testPathKeepsWhatWasChosenBeforeBeingKilled() {
        let now = [QZStoryChoice(stepID: "s3", option: QZItem(id: "o2", text: "再等一等"))]
        let whole = QZStoryChoice.whole(now, written: ["推门", "点灯", "再等一等"])
        XCTAssertEqual(whole.map(\.option.text), ["推门", "点灯", "再等一等"]); XCTAssertEqual(whole.last, now[0]); XCTAssertEqual(whole.map(\.stepID), ["", "", "s3"])
        XCTAssertEqual(QZStoryChoice.whole(now, written: ["再等一等"]), now)
        XCTAssertEqual(QZStoryChoice.whole(now, written: ["推门", "点灯"]), now, "对不上就不接")
        XCTAssertEqual(QZStoryChoice.whole([], written: ["推门"]), [], "这次什么都没选，不拿以前的充数")
    }

    // MARK: 字和位置

    func testTypeIsTheWebPage() throws {
        let want = try cases().type
        for (mine, web) in [(QZShellType.title, want.title), (.message, want.message), (.reply, want.reply), (.hint, want.hint)] {
            XCTAssertEqual(mine.size, web.size); XCTAssertEqual(mine.leading, web.leading)
        }
        XCTAssertEqual(QZShellType.replyGap, want.replyGap, accuracy: 0.001)
        let layout = QZShellLayout()
        XCTAssertEqual(layout.questionTop, want.top); XCTAssertEqual(layout.questionBottom(box: 0), want.top)
        for one in want.bottoms {
            let box = Double(one.rows) * QZShellType.title.line()
            // 量出来的高按像素取整，多一点少一点都不能差一位
            for extra in [-0.4, 0, 0.34, 0.67] { XCTAssertEqual(layout.questionBottom(box: box + extra), one.y0, "\(one.rows) 行 \(extra)") }
        }
        XCTAssertEqual(layout.questionBottom(box: 900), (layout.questionTop + layout.questionMaxHeight - 0.05).rounded(.up), "再长就缩小字")
    }

    func testSpacingFillsWhatTheFontLacks() {
        let type = QZShellType.title, n = Double(QZShellType.probe.count)
        for natural in [23.87, 24, 28] {
            let gap = type.gap(natural: natural)
            XCTAssertEqual(3 * natural + 2 * gap + gap, 3 * type.line(), accuracy: 1e-9, "三行加上下两半")
        }
        XCTAssertEqual(type.gap(natural: 40), 0, "字体自己就很高，不往回缩")
        // 系统字每个字 19.25 宽：量的时候加了 1 点
        XCTAssertEqual(type.kerning(width: n * 20.25), 0.75, accuracy: 1e-9)
        XCTAssertEqual(type.kerning(width: n * 21), 0.001, "文楷本来就是一个字号宽")
        XCTAssertEqual(type.kerning(width: 0), 0); XCTAssertEqual(type.kerning(width: n * 40), -2, accuracy: 1e-9)
        XCTAssertEqual(type.kerning(width: n * 25.0, scale: 1.25), 1, accuracy: 1e-9)
    }

    // MARK: 宠物

    func testPetStaysOffTheLowestDotOnSmallScreens() {
        let spot = QZChoiceDotPet.spot
        for (height, top, bottom, want) in [(667.0, 20.0, 0.0, -30.0), (812, 50, 34, -6), (844, 47, 34, -6), (956, 62, 34, -6)] {
            let layout = QZShellLayout(width: 375, height: height, safeTop: top, safeBottom: bottom)
            XCTAssertEqual(QZShellPet.lowered(spot, screen: height, bottom: layout.bodyBottom).bottom, want, "\(height)")
        }
    }

    func testStoryPetFindsTheFloorOfThePrototype() throws {
        for (n, want) in try cases().floors.enumerated() {
            let visit = QZShellPet.story(QZStoryPet.cue, lines: want.lines.map { QZRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) }, layout: QZShellLayout())
            guard let y = want.y, let by = want.by else { XCTAssertNil(visit, "第 \(n) 组没地方站"); continue }
            let got = try XCTUnwrap(visit, "第 \(n) 组")
            XCTAssertEqual(844 - got.spot.bottom, y, accuracy: 0.001); XCTAssertEqual(got.spot.scale, by, accuracy: 0.001)
            XCTAssertEqual(got.act, .walk, "先走进来"); XCTAssertEqual(got.beats.first?.act, .sniff); XCTAssertEqual(got.line, ""); XCTAssertNil(got.leaveAt); XCTAssertFalse(got.asideButton)
        }
    }

    func testReplyLinesAreWhereTheyAreDrawn() {
        let layout = QZShellLayout(), line = QZShellType.reply.line()
        let rows = QZShellPet.replies([String(repeating: "灯", count: 25), "天亮了"], top: 200, room: 400, layout: layout)
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows[1].y - rows[0].y, line, accuracy: 1e-9); XCTAssertEqual(rows[2].y - rows[1].y, line + QZShellType.replyGap, accuracy: 1e-9)
        XCTAssertEqual(rows[2].width, 49.5, accuracy: 1e-9)
        XCTAssertEqual(QZShellPet.replies(["灯", "灯", "灯"], top: 200, room: line, layout: layout).count, 1, "露不出来的不算")
    }

    func testWrittenLinesFollowTheKeepsake() throws {
        let question = QZSamples.short(.story)
        let keep = try XCTUnwrap(QZStoryKeep(question: question, answer: .branch(index: 0, optionID: "o1"), record: nil, context: QZContext(look: .paper), measure: measure))
        let run = try XCTUnwrap(keep.scene.runs.first), rows = QZShellPet.written(keep, place: .init(x: 10, y: 112, scale: 0.5, replyTop: 0))
        XCTAssertEqual(rows.count, keep.scene.runs.reduce(0) { $0 + $1.lines.count })
        XCTAssertEqual(rows[0].x, 10 + run.x * 0.5 - 6, accuracy: 1e-9); XCTAssertEqual(rows[0].y, 112 + QZStoryKeep.margin * 0.5 - 6, accuracy: 1e-9)
    }
}
