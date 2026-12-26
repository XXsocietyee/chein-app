import Foundation
import Testing
@testable import L15Account

// profile-edit: the nickname check while typing. Answers are held back by the test, so their order is certain.

@MainActor private final class Server {
    private(set) var asked: [String] = []
    private(set) var cursors: [Int?] = []
    private var waiting: [String: CheckedContinuation<L15ANicknameCheck, Never>] = [:]
    var batches: [L15ANicknameSuggestions?] = []

    var reads: NicknameChecker.Reads {
        NicknameChecker.Reads(
            check: { name in
                await withCheckedContinuation { continuation in
                    self.asked.append(name)
                    self.waiting[name] = continuation
                }
            },
            suggest: { _, cursor in
                self.cursors.append(cursor)
                return self.batches.isEmpty ? nil : self.batches.removeFirst()
            }
        )
    }

    func answer(_ name: String, _ value: L15ANicknameCheck) {
        waiting.removeValue(forKey: name)?.resume(returning: value)
    }
}

@MainActor private func until(_ done: @MainActor () -> Bool) async {
    for _ in 0..<2000 where !done() {
        try? await Task.sleep(for: .milliseconds(1))
    }
}

@MainActor @Test func anOldAnswerNeverReplacesANewerOne() async {
    let server = Server()
    let checker = NicknameChecker(pause: .zero)
    checker.typed("夜行", reads: server.reads)
    await until { server.asked == ["夜行"] }
    checker.typed("夜行者", reads: server.reads)
    await until { server.asked == ["夜行", "夜行者"] }
    server.answer("夜行者", .available)
    await until { checker.state == .available }
    server.answer("夜行", .taken)
    try? await Task.sleep(for: .milliseconds(20))
    #expect(checker.state == .available)
    #expect(checker.name == "夜行者")
    #expect(checker.suggestions.isEmpty)
}

@MainActor @Test func onlyTheTextAfterThePauseIsAsked() async {
    let server = Server()
    let checker = NicknameChecker(pause: .milliseconds(60))
    for text in ["夜行", "夜行者", "夜行者们"] { checker.typed(text, reads: server.reads) }
    #expect(checker.state == .checking)
    await until { !server.asked.isEmpty }
    #expect(server.asked == ["夜行者们"])
    server.answer("夜行者们", .failed)
    await until { checker.state == .failed }
    checker.recheck(reads: server.reads)
    await until { server.asked.count == 2 }
    server.answer("夜行者们", .available)
    await until { checker.state == .available }
    #expect(checker.state == .available)
}

@MainActor @Test func aTakenNameBringsOthersAndShuffleGoesOn() async {
    let server = Server()
    server.batches = [L15ANicknameSuggestions(names: ["夜行#0001"], cursor: 1), L15ANicknameSuggestions(names: ["夜行#0002"], cursor: 2)]
    let checker = NicknameChecker(pause: .zero)
    checker.typed("夜行", reads: server.reads)
    await until { !server.asked.isEmpty }
    server.answer("夜行", .taken)
    await until { !checker.suggestions.isEmpty }
    #expect(checker.state == .taken)
    #expect(checker.suggestions == ["夜行#0001"])
    #expect(await checker.more(reads: server.reads))
    #expect(checker.suggestions == ["夜行#0002"])
    // Nothing more came: the names shown stay, and the page can say so.
    #expect(await checker.more(reads: server.reads) == false)
    #expect(checker.suggestions == ["夜行#0002"])
    #expect(server.cursors == [nil, 1, 2])
    checker.picked("夜行#0002")
    #expect(checker.state == .available)
    #expect(checker.suggestions.isEmpty)
}

@MainActor @Test func withoutTheReadsNothingIsShown() async {
    let checker = NicknameChecker(pause: .zero)
    checker.typed("夜行", reads: nil)
    #expect(checker.state == .idle)
    checker.refused("夜行", reads: nil)
    #expect(checker.state == .taken)
    #expect(checker.suggestions.isEmpty)
}
