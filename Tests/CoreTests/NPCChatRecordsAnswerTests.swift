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
}
