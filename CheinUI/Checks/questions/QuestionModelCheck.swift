import Foundation
import SRCore
import SRQuestions

// Exercise the actual @MainActor model with a delayed transport. Run with model-linux.sh.
@main @MainActor
enum QuestionModelCheck {
    private static func until(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            precondition(ContinuousClock.now < deadline, "timed out")
            try await Task.sleep(for: .milliseconds(2))
        }
    }

    static func main() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let scope = "最后一件失物"
        func rows(_ ids: [String]) -> [QZItem] { ids.map { QZItem(id: $0, text: $0) } }
        let question = QZQuestion(id: "check", title: scope,
                                  body: .match(left: rows(["a","b","c"]), right: rows(["x","y","z"])), canHint: true)
        var sent: [QZSession.Request] = []
        var hints = 0, missed = 0, finished = 0
        let host = QZQuestionHost(submit: { request in
            sent.append(request)
            try? await Task.sleep(for: .milliseconds(15))
            switch sent.count {
            case 1: return .offline
            case 2: return .verdict(.init(.step, seq: 1, confirmed: request.payload))
            case 3: return .verdict(.init(.wrong, wrongIDs: ["b", "y"], seq: 2))
            case 4: return .verdict(.init(.step, seq: 3))
            case 5: return .verdict(.init(.right, seq: 4))
            case 6: return .verdict(.init(.right))
            default: fatalError("extra submission")
            }
        }, hint: { hints += 1; return "失物" }, feel: { if $0 == .wrong { missed += 1 } },
        finished: { _ in finished += 1 })

        func open(_ judge: QZJudge? = nil) -> QZQuestionModel {
            let model = QZQuestionModel(question: question, scope: scope, missedBefore: false, passed: nil,
                                        answer: nil, judge: judge, outbox: QZFileOutbox(folder: folder), host: host)
            model.show(host, look: .paper)
            return model
        }
        let first = open()
        first.edit { board in
            for (l,r) in [("b","y"), ("c","z"), ("a","x")] { board.chooseLeft(l); board.link(r) }
        }
        first.leave()
        let second = open()
        precondition(first.board == second.board && second.canConfirm && sent.isEmpty)
        second.hint()
        second.hint()
        second.confirm()
        try await until { !second.shell.askingHint }
        precondition(hints == 1 && sent.isEmpty && second.shell.message?.text == "失物")
        for _ in 0..<10 { second.confirm() }
        try await until { second.shell.phase == .unsent }
        precondition(sent.count == 1 && missed == 0)
        second.leave()
        let third = open()
        precondition(third.shell.phase == .unsent && third.board == first.board)
        third.resend()
        third.resend()
        try await until { third.shell.verdict?.outcome == .wrong }
        precondition(sent.count == 3 && sent[0] == sent[1] && missed == 1)
        precondition(third.board.firstError(question, verdict: third.shell.verdict) == "b")
        third.confirm()
        precondition(!third.canConfirm)
        third.edit { board in
            board.chooseLeft("b"); board.link("z")
            board.chooseLeft("c"); board.link("y")
        }
        third.confirm()
        try await until { third.shell.canContinue }
        precondition(sent.map(\.seq) == [0, 0, 1, 2, 3, nil] && missed == 1)
        precondition(QZFileOutbox(folder: folder).load(scope: scope, questionID: question.id) == nil)
        third.proceed()
        third.proceed()
        precondition(finished == 1)
        let exhausted = open(.init(kind: .match, seq: 2, result: "wrong", left: 0))
        precondition(exhausted.shell.isLost && exhausted.shell.canContinue && !exhausted.canConfirm)
        print("PASS  draft, hint, slow double tap, lost receipt, restart, first error, one miss, final, exhausted")
    }
}
