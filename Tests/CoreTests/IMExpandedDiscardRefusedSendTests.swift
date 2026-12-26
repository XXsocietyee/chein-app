import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// `IMExpandedCoordinator.discardRefusedSend(clientMessageID:)`: a refused send can be let go, with and without a
/// recovery journal; nothing else can.
@MainActor final class IMExpandedDiscardRefusedSendTests: XCTestCase {
    private let key = "11111111-1111-4111-8111-111111111111"
    private func context() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: URL(string: "https://api.example.test")!, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "CN:discard-test", token: "fixture-token"))
    }
    private func scope() throws -> IMScope { try .init(identity: .init(accountID: 7, epoch: 1), conversationID: 9) }
    private func voice(_ id: String) throws -> IMOutgoingIntent {
        try .init(scope: scope(), payload: .voice(.init(uploadRequestID: key, assetID: 5, durationMS: 1000, waveform: "AQ==", size: 100)),
                  clientMessageID: id)
    }
    private let first = String(repeating: "a", count: 32)
    private let second = String(repeating: "b", count: 32)

    private func refusedOwner(durable: Bool) async throws -> (IMExpandedCoordinator, DiscardStorage, DiscardWriter) {
        let store = DiscardStorage(), writer = DiscardWriter()
        let journal = IMExpandedRecoveryJournal(storage: store, scope: try .init(context: context(), conversationID: 9))
        let owner = try IMExpandedCoordinator(scope: scope(), writer: writer, recovery: durable ? journal : nil)
        writer.failure = MessagingReadFailure(code: 403)
        XCTAssertTrue(owner.review(.send(try voice(first))))
        await owner.confirm()
        XCTAssertEqual(owner.visibleState, .rejected(.send(try voice(first))))
        return (owner, store, writer)
    }

    func testARefusedSendIsLetGoAndANewSendIsAcceptedWithAJournal() async throws {
        let (owner, store, writer) = try await refusedOwner(durable: true)
        XCTAssertFalse(store.rows.isEmpty)
        // Kept by the journal: no new review while it is refused.
        XCTAssertFalse(owner.review(.send(try voice(second))))
        XCTAssertTrue(owner.discardRefusedSend(clientMessageID: first))
        XCTAssertEqual(owner.visibleState, .idle)
        XCTAssertTrue(store.rows.isEmpty)
        XCTAssertTrue(owner.review(.send(try voice(second))))
        // Nothing was sent or uploaded by letting go.
        XCTAssertEqual(writer.mutations, [.send(try voice(first))])
    }

    func testARefusedSendIsLetGoWithoutAJournal() async throws {
        let (owner, store, writer) = try await refusedOwner(durable: false)
        XCTAssertTrue(owner.discardRefusedSend(clientMessageID: first))
        XCTAssertEqual(owner.visibleState, .idle)
        XCTAssertTrue(store.rows.isEmpty)
        XCTAssertTrue(owner.review(.send(try voice(second))))
        XCTAssertEqual(writer.mutations.count, 1)
    }

    func testAnotherClientIDChangesNothing() async throws {
        let (owner, store, _) = try await refusedOwner(durable: true)
        let rows = store.rows
        XCTAssertFalse(owner.discardRefusedSend(clientMessageID: second))
        XCTAssertEqual(owner.visibleState, .rejected(.send(try voice(first))))
        XCTAssertEqual(store.rows, rows)
    }

    /// QA-523: a refused route card (code 500) that the server does not hold is a failure, not an open question.
    func testARefusedCardWithoutAReceiptIsRejectedOnlyWhenTheReceiptWasReallyRead() async throws {
        for reads in [true, false] {
            let writer = ReceiptWriter()
            writer.canReadSent = reads
            let owner = try IMExpandedCoordinator(scope: scope(), writer: writer, recovery: nil)
            let route = try IMOutgoingIntent(scope: scope(), payload: .route(topicID: 3), clientMessageID: first)
            XCTAssertTrue(owner.review(.send(route)))
            await owner.confirm()
            XCTAssertEqual(owner.visibleState, reads ? .rejected(.send(route)) : .outcomeUnknown(.send(route)))
            XCTAssertEqual(owner.refusal, reads ? "路线不存在" : nil)
        }
    }

    func testAnUnknownOutcomeWithoutAReceiptAnswerIsNotLetGo() async throws {
        let store = DiscardStorage(), writer = DiscardWriter()
        let journal = IMExpandedRecoveryJournal(storage: store, scope: try .init(context: context(), conversationID: 9))
        let owner = try IMExpandedCoordinator(scope: scope(), writer: writer, recovery: journal)
        writer.failure = URLError(.timedOut)
        XCTAssertTrue(owner.review(.send(try voice(first))))
        await owner.confirm()
        XCTAssertEqual(owner.visibleState, .outcomeUnknown(.send(try voice(first))))
        XCTAssertFalse(owner.discardRefusedSend(clientMessageID: first))
        XCTAssertEqual(owner.visibleState, .outcomeUnknown(.send(try voice(first))))
        XCTAssertFalse(store.rows.isEmpty)
    }
}

@MainActor private final class ReceiptWriter: IMExpandedWriting, IMSentReading {
    var identity: MessagingReadIdentity? = .init(accountID: 7, epoch: 1)
    var isConfigured = true
    var canReadSent = true
    func perform(_ mutation: IMMutation, expectedIdentity: MessagingReadIdentity) async throws -> IMMutationReceipt {
        throw MessagingReadFailure(code: 500, message: "路线不存在")
    }
    func readSent(_ intent: IMOutgoingIntent, expectedIdentity: MessagingReadIdentity) async throws -> MessagingMessage? { nil }
    func upload(_ selection: IMMediaSelection, consent: IMMediaConsent, expectedIdentity: MessagingReadIdentity) async throws -> URL {
        throw APIError.notConfigured
    }
}

@MainActor private final class DiscardStorage: ProjectEditDataStorage {
    var rows: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { rows[key] }
    func write(_ data: Data, key: String) throws { rows[key] = data }
    func remove(_ key: String) throws { rows[key] = nil }
}

@MainActor private final class DiscardWriter: IMExpandedWriting {
    var identity: MessagingReadIdentity? = .init(accountID: 7, epoch: 1)
    var isConfigured = true
    var canSendVoice: Bool { true }
    var mutations: [IMMutation] = []
    var failure: Error = URLError(.timedOut)
    func perform(_ mutation: IMMutation, expectedIdentity: MessagingReadIdentity) async throws -> IMMutationReceipt {
        mutations.append(mutation)
        throw failure
    }
    func upload(_ selection: IMMediaSelection, consent: IMMediaConsent, expectedIdentity: MessagingReadIdentity) async throws -> URL {
        throw APIError.notConfigured
    }
}
