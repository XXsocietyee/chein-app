import Foundation
import SRCore
@testable import SRQuestions
import XCTest

final class ArrangementTests: XCTestCase {
    private let scope = "最后一件失物"
    private func rows(_ ids: String...) -> [QZItem] { ids.map { QZItem(id: $0, text: $0) } }
    private func question(_ body: QZBody) -> QZQuestion { QZQuestion(id: "item", title: scope, body: body, canHint: true) }

    func testEveryBoardRestoresOnlyForTheSameScopeAndRevision() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = QZFileOutbox(folder: folder)
        let items = rows("a", "b")
        let bodies: [QZBody] = [.choice(items), .image(items), .story(.init(id: "s", text: "", options: items)),
                                .spell(slots: [.init(index: 4, kind: .blank), .init(index: 8, kind: .blank)], pool: ["物", "物"]),
                                .order(items, word: nil), .match(left: items, right: items), .sorting(bins: items, items: items)]
        XCTAssertEqual(Set(bodies.map(\.kind)), Set(QZKind.allCases))
        for body in bodies {
            var q = question(body)
            let shell = QZShell(question: q, scope: scope, entrance: false)
            var board = QZArrangement(q)
            switch body {
            case .choice, .image, .story: board.select("a", multi: false)
            case .spell: board.fill(1, in: q)
            case .order: board.move(0, by: 1)
            case .match: board.chooseLeft("b"); board.link("a")
            case .sorting: board.place("b", in: "a")
            }
            XCTAssertNotEqual(board, QZArrangement(q))
            try files.storeDraft(QZDraft(board, scope: scope, question: q, seq: 3))
            XCTAssertEqual(QZFileOutbox(folder: folder).draft(scope: scope, question: q, seq: 3), board)
            XCTAssertNil(files.draft(scope: "other", question: q, seq: 3))
            XCTAssertNil(files.draft(scope: scope, question: q, seq: 4))
            XCTAssertNil(files.load(scope: scope, questionID: q.id))
            XCTAssertNil(shell.session.pending)
            q.revision = "changed"
            XCTAssertNil(files.draft(scope: scope, question: q, seq: 3))
        }
    }

    func testFirstFailedPairStopsBatchAndDuplicateReceiptCostsNothing() throws {
        let q = question(.match(left: rows("a", "b", "c"), right: rows("x", "y", "z", "other")))
        var shell = QZShell(question: q, scope: scope, entrance: false)
        var board = QZArrangement(q)
        board.chooseLeft("c"); board.link("z")
        board.chooseLeft("b"); board.link("y")
        XCTAssertNil(board.next(q))
        board.chooseLeft("a"); board.link("x")
        let first = try XCTUnwrap(board.next(q))
        XCTAssertEqual(first, .pairs([.init(left: "a", right: "x")]))
        _ = shell.handle(.submit(first), now: 0, id: "one")
        let sent = try XCTUnwrap(shell.session.pending)
        XCTAssertTrue(shell.handle(.submit(first), now: 12, id: "double").isEmpty)
        let step = QZSubmitResult.verdict(.init(.step, seq: 1, confirmed: first))
        _ = shell.receive(step, for: sent.id, now: 13)
        let second = try XCTUnwrap(board.continuation(after: sent, result: step, shell: shell))
        XCTAssertEqual(second, .pairs([.init(left: "b", right: "y")]))
        _ = shell.handle(.submit(second), now: 13, id: "two")
        let pending = try XCTUnwrap(shell.session.pending)
        _ = shell.receive(.offline, for: pending.id, now: 16)
        XCTAssertTrue(shell.resend().contains(.send(pending)))
        XCTAssertTrue(shell.resend().isEmpty)
        let verdict = QZVerdict(.wrong, wrongIDs: ["b", "y"], seq: 2, confirmed: first)
        let result = QZSubmitResult.verdict(verdict)
        let effects = shell.receive(result, for: pending.id, now: 17)
        XCTAssertEqual(effects.filter { $0 == .missed(misses: 1) }.count, 1)
        XCTAssertNil(board.continuation(after: pending, result: result, shell: shell))
        XCTAssertEqual(board.firstError(q, verdict: verdict), "b")
        XCTAssertTrue(shell.receive(result, for: pending.id, now: 18).isEmpty)
        XCTAssertEqual(shell.session.misses, 1)
        XCTAssertEqual(board.pairs.count, 3)
    }

    func testEmptyCategoryRoundAndWholeFallback() throws {
        var q = question(.sorting(bins: rows("x", "y", "z"), items: rows("a", "b")))
        var board = QZArrangement(q)
        board.place("b", in: "z")
        XCTAssertNil(board.next(q))
        board.place("a", in: "y")
        XCTAssertEqual(board.next(q), .round(bin: "x", rows: ["a", "b"], inside: []))
        q.rounds = 1
        XCTAssertEqual(board.next(q), .round(bin: "y", rows: ["a", "b"], inside: ["a"]))
        q.checkSteps = false
        q.rounds = 0
        var session = QZSession(question: q)
        session.entered()
        let whole = try XCTUnwrap(board.next(q))
        XCTAssertEqual(whole, .placement(["a": "y", "b": "z"]))
        let request = try XCTUnwrap(session.submit(whole, now: 0))
        XCTAssertNil(request.seq)
        XCTAssertTrue(session.receive(.init(.right), for: request.id, now: 1))
        XCTAssertNil(session.final)
    }

    func testSpellDuplicateTilesNonContiguousSlotsAndFirstMistake() throws {
        let q = question(.spell(slots: [.init(index: 2, kind: .blank), .init(index: 4, kind: .separator, char: "·"),
                                        .init(index: 9, kind: .blank)], pool: ["物", "物"]))
        var board = QZArrangement(q)
        board.fill(1, in: q); board.fill(1, in: q)
        XCTAssertNil(board.next(q))
        board.fill(0, in: q)
        XCTAssertEqual(board.next(q)?.check(for: q.body), .object(["text": .string("物·物")]))
        let judge = QZJudge(kind: .spell, seq: 1, result: "wrong", bad: [.number(0), .number(2)])
        XCTAssertEqual(board.firstError(q, verdict: judge.verdict(for: q.body)), "2")
        board.clear(9)
        XCTAssertEqual(board.tiles, [2: 1])
    }

    func testFinalRetrySurvivesRestart() throws {
        let q = question(.order(rows("a", "b"), word: nil))
        let judge = QZJudge(kind: .order, seq: 1, result: "solved", done: .object(["order": .array([.string("a"), .string("b")])]))
        var shell = QZShell(question: q, scope: scope, judge: judge)
        let request = try XCTUnwrap(shell.session.final)
        let saved = QZSavedRequest(request, scope: scope, stepID: nil)
        XCTAssertEqual(shell.opened(), [.save(saved), .send(request)])
        _ = shell.receive(.offline, for: request.id, now: 3)
        var reopened = QZShell(question: q, scope: scope, judge: judge, saved: saved)
        XCTAssertEqual(reopened.opened(), [.save(saved), .send(request)])
        XCTAssertTrue(reopened.opened().isEmpty)
        XCTAssertTrue(reopened.receive(.verdict(.init(.right)), for: request.id, now: 4).contains(.erase(requestID: request.id)))
        XCTAssertTrue(reopened.canContinue)
    }
}
