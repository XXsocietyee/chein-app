import XCTest
@testable import QuestifyCore

final class NPCChatRecordsAnswerTests: XCTestCase {
    private func make() throws -> (NPCChatRecordsAnswer, UserDefaults) {
        let suite = "npc-chat-answer-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return (NPCChatRecordsAnswer(defaults: defaults), defaults)
    }

    func testOneYesOrNoPerAccount() throws {
        let (answer, _) = try make()
        XCTAssertNil(answer.last(namespace: "cn", accountID: 7))
        answer.save(true, namespace: "cn", accountID: 7)
        answer.save(false, namespace: "cn", accountID: 8)
        XCTAssertEqual(answer.last(namespace: "cn", accountID: 7), true)
        XCTAssertEqual(answer.last(namespace: "cn", accountID: 8), false)
        XCTAssertNil(answer.last(namespace: "test", accountID: 7))
        answer.save(false, namespace: "cn", accountID: 7)
        XCTAssertEqual(answer.last(namespace: "cn", accountID: 7), false)
        answer.save(true, namespace: "cn", accountID: 0)
        XCTAssertNil(answer.last(namespace: "cn", accountID: 0))
    }

    func testSignOutLeavesNothing() throws {
        let (answer, defaults) = try make()
        answer.save(true, namespace: "cn", accountID: 7)
        answer.removeAll()
        XCTAssertNil(answer.last(namespace: "cn", accountID: 7))
        XCTAssertNil(defaults.object(forKey: NPCChatRecordsAnswer.key))
    }

    /// Counts the reads and gives the next answer; nil is a failed read.
    @MainActor private final class Server {
        var answers: [Bool?]
        var reads = 0
        init(_ answers: [Bool?]) { self.answers = answers }
        func read() async -> Bool? { reads += 1; return answers.isEmpty ? nil : answers.removeFirst() }
    }

    @MainActor func testWithYesNothingIsRead() async throws {
        let (answer, _) = try make(), server = Server([false])
        answer.save(true, namespace: "cn", accountID: 7)
        for _ in 0..<2 {
            let known = await NPCChatRecordsAsks().hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
            XCTAssertEqual(known, true)
        }
        XCTAssertEqual(server.reads, 0)
    }

    @MainActor func testWithNoTheSecondOpeningReadsNothing() async throws {
        let (answer, _) = try make(), server = Server([false, true])
        answer.save(false, namespace: "cn", accountID: 7)
        let asks = NPCChatRecordsAsks()
        for _ in 0..<2 {
            let known = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
            XCTAssertEqual(known, false)
        }
        XCTAssertEqual(server.reads, 1)
        // The next app start asks once again and learns about new records.
        let later = await NPCChatRecordsAsks().hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        XCTAssertEqual(later, true)
        XCTAssertEqual(server.reads, 2)
    }

    @MainActor func testAfterAFailedReadTheNextOpeningReadsAgain() async throws {
        let (answer, _) = try make(), server = Server([nil, false])
        let asks = NPCChatRecordsAsks()
        let failed = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        XCTAssertNil(failed)
        XCTAssertNil(answer.last(namespace: "cn", accountID: 7))
        let known = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        XCTAssertEqual(known, false)
        XCTAssertEqual(server.reads, 2)
    }

    @MainActor func testAnotherAccountReadsForItselfAndSignOutResets() async throws {
        let (answer, _) = try make(), server = Server([false, true, false])
        let asks = NPCChatRecordsAsks()
        let first = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        let second = await asks.hasRecords(answer, namespace: "cn", accountID: 8, read: server.read)
        XCTAssertEqual(first, false)
        XCTAssertEqual(second, true)
        XCTAssertEqual(server.reads, 2)
        asks.reset(answer)
        let again = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        XCTAssertEqual(again, false)
        XCTAssertEqual(server.reads, 3)
    }

    @MainActor func testTheSheetsReadAndADeleteCorrectTheAnswer() async throws {
        let (answer, _) = try make(), server = Server([])
        let asks = NPCChatRecordsAsks()
        answer.save(true, namespace: "cn", accountID: 7)
        asks.record(false, in: answer, namespace: "cn", accountID: 7)
        let known = await asks.hasRecords(answer, namespace: "cn", accountID: 7, read: server.read)
        XCTAssertEqual(known, false)
        XCTAssertEqual(server.reads, 0)
    }
}
