import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Independent synthetic coverage for the opt-in host. Existing GroupPollTests
/// remains unchanged and continues to specify the nil-sidecar legacy contract.
@MainActor final class GroupPollOptionalRecoveryTests: XCTestCase {
    private let base = URL(string: "https://poll-recovery.example.test/prod-api")!
    private let namespace = "optional-recovery-test"
    private var scope: IMScope { try! .init(identity: .init(accountID: 7, epoch: 1), conversationID: 12) }
    private func sidecar(_ storage: OptionalPollStorage) throws -> GroupPollCreateRecoveryJournal {
        try .init(storage: storage, namespace: namespace, realm: base, accountID: 7, conversationID: 12)
    }
    private func owner(_ client: OptionalPollClient, _ reader: OptionalPollReader, _ journal: OptionalPollJournal,
                       sidecar: GroupPollCreateRecoveryJournal? = nil, reference: GroupPollReference? = nil) throws -> GroupPollCoordinator {
        try .init(scope: scope, reference: reference, client: client, reader: reader, journal: journal,
                  namespace: namespace, realm: base, creationRecovery: sidecar)
    }
    private func unknown(_ owner: GroupPollCoordinator, client: OptionalPollClient, deadline: Date? = nil) async throws -> GroupPollDraft {
        client.failSend = true
        await owner.reviewCreate(question: "Original", options: ["River", "Park"], deadline: deadline)
        await owner.confirm()
        guard case .create(let draft)? = client.mutations.first else { throw APIError.invalidRequest }
        XCTAssertEqual(owner.visiblePhase, .unknown)
        return draft
    }
    func testNilSidecarKeepsLegacyCreationRetryAndMessageReadback() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal()
        let original = try owner(client, reader, journal)
        let draft = try await unknown(original, client: client)
        XCTAssertTrue(original.canRetryCreation); XCTAssertFalse(original.canRecoverCreationReceipt)
        await original.retryCreationUnchanged()
        XCTAssertEqual(client.mutations, [.create(draft), .create(draft)])
        let reopened = try owner(client, reader, journal)
        XCTAssertEqual(reopened.visiblePhase, .unknown); XCTAssertFalse(reopened.canRetryCreation)
        let detail = try owner(client, reader, journal, reference: GroupPollReference(poll: XCTUnwrap(client.poll)))
        await detail.refresh()
        XCTAssertTrue(journal.records.isEmpty)
        original.resume(); XCTAssertEqual(original.visiblePhase, .idle); XCTAssertTrue(original.canCreate)
    }
    func testSuccessfulOptInConfirmationClearsOnlyItsOriginalLockAndPayload() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
        await original.confirm()
        XCTAssertEqual(original.visiblePhase, .acknowledged); XCTAssertEqual(client.mutations.count, 1)
        XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore()); XCTAssertTrue(original.canStartAnother)
    }
    func testSidecarRestoresExactDraftAndRetryBytesWithoutCreatingAnotherKey() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), first = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(first, client: client)
        let bytes = storage.values, locks = journal.records
        let reopened = try owner(client, reader, journal, sidecar: sidecar(storage))
        XCTAssertEqual(reopened.originalCreationDraft, draft); XCTAssertTrue(reopened.canRetryCreation)
        await reopened.retryCreationUnchanged()
        XCTAssertEqual(client.mutations, [.create(draft), .create(draft)])
        XCTAssertEqual(try client.mutations[0].body(), try client.mutations[1].body())
        XCTAssertEqual(storage.values, bytes); XCTAssertEqual(journal.records, locks)
    }
    func testReceiptOnlyGrantRecoversWithoutSENDResultOrCurrentMembershipGrant() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(original, client: client)
        client.paths = ["api/im/poll/create-receipt"]; reader.isConfigured = false; reader.member = false
        XCTAssertFalse(original.canRead); XCTAssertFalse(original.canRetryCreation); XCTAssertTrue(original.canRecoverCreationReceipt)
        await original.recoverCreationReceipt()
        XCTAssertEqual(original.visiblePhase, .acknowledged); XCTAssertEqual(original.reference?.pollID, 31)
        XCTAssertFalse(original.isMember); XCTAssertFalse(original.canVote); XCTAssertFalse(original.canClose)
        XCTAssertEqual(client.mutations, [.create(draft)]); XCTAssertEqual(client.receiptCalls, 1)
        XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore())
    }
    /// Way out 1: the chat shows this person's own poll with the create's key. The server answers the same key with the
    /// same poll, so that read settles the lock and the stored original; 投票 can start a new poll again.
    func testReadingMyOwnPollWithTheKeySettlesTheCreate() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        _ = try await unknown(original, client: client)
        XCTAssertFalse(original.canCreate)
        let detail = try owner(client, reader, journal, sidecar: sidecar(storage), reference: GroupPollReference(poll: XCTUnwrap(client.poll)))
        await detail.refresh()
        XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore())
        original.resume(); XCTAssertEqual(original.visiblePhase, .idle); XCTAssertTrue(original.canCreate)
        XCTAssertEqual(client.mutations.count, 1)
    }
    /// Someone else's poll, or my poll with another key, settles nothing.
    func testAnotherPollOnScreenKeepsTheCreateLock() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(original, client: client), locks = journal.records
        let other = try GroupPollDraft(conversationID: 12, question: "Other", options: ["A", "B"])
        client.poll = try JSONDecoder().decode(GroupPoll.self, from: JSONSerialization.data(withJSONObject: optionalPollObject(other)))
        let detail = try owner(client, reader, journal, sidecar: sidecar(storage), reference: GroupPollReference(poll: XCTUnwrap(client.poll)))
        await detail.refresh()
        XCTAssertEqual(journal.records, locks); XCTAssertEqual(try payload.restore(), draft)
        XCTAssertFalse(original.canCreate); XCTAssertTrue(original.canRetryCreation)
    }
    /// Way out 2: the identical poll is sent again with the same key, and its answer settles the create.
    func testIdenticalResendSettlesTheCreate() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(original, client: client)
        XCTAssertFalse(original.canCreate); XCTAssertTrue(original.canRetryCreation)
        XCTAssertEqual(original.originalCreationDraft, draft)
        client.failSend = false
        await original.retryCreationUnchanged()
        XCTAssertEqual(original.visiblePhase, .acknowledged)
        XCTAssertEqual(client.mutations, [.create(draft), .create(draft)])
        XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore()); XCTAssertTrue(original.canStartAnother)
    }
    /// Way out 3: past its closing time, or a day after it was sent, and only once the messages were read since.
    func testStaleCreateIsReleasedOnlyAfterTheMessagesWereRead() async throws {
        // Past its closing time.
        do {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            let closes = Date().addingTimeInterval(600)
            _ = try await unknown(original, client: client, deadline: closes)
            XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, now: closes.addingTimeInterval(-60)))
            XCTAssertFalse(original.releaseStaleCreation(messagesRead: false, now: closes.addingTimeInterval(60)))
            XCTAssertFalse(journal.records.isEmpty)
            XCTAssertTrue(original.releaseStaleCreation(messagesRead: true, now: closes.addingTimeInterval(60)))
            XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore())
            XCTAssertEqual(original.visiblePhase, .idle); XCTAssertTrue(original.canCreate); XCTAssertEqual(client.mutations.count, 1)
        }
        // A day after it was first sent, without a closing time.
        do {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            _ = try await unknown(original, client: client)
            let sent = try XCTUnwrap(try payload.sentAt())
            XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, now: sent.addingTimeInterval(23 * 3600)))
            XCTAssertFalse(original.releaseStaleCreation(messagesRead: false, now: sent.addingTimeInterval(25 * 3600)))
            XCTAssertTrue(original.releaseStaleCreation(messagesRead: true, now: sent.addingTimeInterval(25 * 3600)))
            XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore()); XCTAssertTrue(original.canCreate)
        }
    }
    /// A key-only lock without its stored original is never let go by age: nothing says when it was sent.
    func testKeyOnlyLockIsNotReleasedByAge() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        _ = try await unknown(owner(client, reader, journal), client: client); let locks = journal.records
        let reopened = try owner(client, reader, journal, sidecar: sidecar(storage))
        XCTAssertFalse(reopened.releaseStaleCreation(messagesRead: true, now: Date().addingTimeInterval(48 * 3600)))
        XCTAssertEqual(journal.records, locks)
    }
    /// Definite refusals of a first create release it; 409 for a key already taken and the general failures keep it.
    func testDefiniteCreateRefusalsReleaseAndTheRestKeepTheLock() async throws {
        let cases: [(MessagingReadFailure, Bool)] = [
            (MessagingReadFailure(code: 400), true),
            (MessagingReadFailure(code: 404), true),
            (MessagingReadFailure(code: 409, message: "投票创建失败"), true),
            (MessagingReadFailure(code: 409, message: "clientPollKey 已被不同投票占用"), false),
            (MessagingReadFailure(code: 500, message: "内容包含不当信息，请修改后重试"), true),
            (MessagingReadFailure(code: 500, errorCode: "INTERNAL_ERROR", message: "内容包含不当信息"), false),
            (MessagingReadFailure(code: 500, errorCode: "UPSTREAM_UNAVAILABLE", message: "内容包含不当信息"), false),
            (MessagingReadFailure(code: 500, message: "系统繁忙，请稍后重试"), false),
            (MessagingReadFailure(code: 500, message: "Could not commit JDBC transaction"), false),
            (MessagingReadFailure(httpStatus: 500, code: 500, message: "内容包含不当信息"), false),
            (MessagingReadFailure(code: 502, message: "内容包含不当信息"), false)
        ]
        for (failure, releases) in cases {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            client.failure = failure
            await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
            await original.confirm()
            let label = "\(failure)"
            XCTAssertEqual(journal.records.isEmpty, releases, label)
            XCTAssertEqual(try payload.restore() == nil, releases, label)
            XCTAssertEqual(original.visiblePhase, releases ? .rejected : .unknown, label)
        }
        // Votes and ends keep the earlier rule: only 400, 401, 403 and 404.
        XCTAssertFalse(GroupPollCoordinator.isDefiniteRefusal(MessagingReadFailure(code: 409, message: "投票失败"), mutation: .vote(pollID: 31, optionID: 51)))
        XCTAssertFalse(GroupPollCoordinator.isDefiniteRefusal(MessagingReadFailure(code: 500, message: "投票已结束"), mutation: .close(pollID: 31, expectedVersion: 1)))
        XCTAssertTrue(GroupPollCoordinator.isDefiniteRefusal(MessagingReadFailure(code: 403), mutation: .vote(pollID: 31, optionID: 51)))
    }
    /// A refusal of the first send releases at once; a refusal of a resend keeps the lock (the first send may have
    /// arrived) and only gives the form the server's sentence. 「clientPollKey 已被不同投票占用」 creates nothing.
    func testRefusalOfTheFirstSendReleasesButARefusedResendKeepsTheLock() async throws {
        let refused = MessagingReadFailure(code: 500, message: "内容包含不当信息，请修改后重试")
        do {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            client.failure = refused
            await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
            await original.confirm()
            XCTAssertEqual(original.visiblePhase, .rejected); XCTAssertEqual(original.refusal, "内容包含不当信息，请修改后重试")
            XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore()); XCTAssertTrue(original.canCreate)
        }
        for failure in [refused, MessagingReadFailure(code: 409, message: "投票创建失败"),
                        MessagingReadFailure(code: 409, message: "clientPollKey 已被不同投票占用")] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            let draft = try await unknown(original, client: client), locks = journal.records
            client.failSend = false; client.failure = failure
            await original.retryCreationUnchanged()
            let label = "\(failure)"
            XCTAssertEqual(original.visiblePhase, .unknown, label)
            XCTAssertEqual(journal.records, locks, label); XCTAssertEqual(try payload.restore(), draft, label)
            XCTAssertFalse(original.canCreate, label); XCTAssertTrue(original.canRetryCreation, label)
            XCTAssertEqual(client.mutations, [.create(draft), .create(draft)], label)
            // The key-taken answer is no refusal: nothing to show, the chat is read.
            XCTAssertEqual(original.refusal == nil, failure.message == "clientPollKey 已被不同投票占用", label)
        }
    }
    /// The stale release waits while a poll of this person among the newest messages is not read yet (keys nil) or
    /// has the create's key: that poll settles it instead.
    func testStaleCreateWaitsForMyPollsOnScreen() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(original, client: client)
        let late = try XCTUnwrap(try payload.sentAt()).addingTimeInterval(25 * 3600)
        XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, keysOnScreen: nil, now: late))
        XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, keysOnScreen: [draft.clientPollKey], now: late))
        XCTAssertFalse(journal.records.isEmpty)
        XCTAssertTrue(original.releaseStaleCreation(messagesRead: true, keysOnScreen: ["another-key"], now: late))
        XCTAssertTrue(journal.records.isEmpty); XCTAssertNil(try payload.restore())
    }
    /// A draft stored by an older build has no time: it counts from the first time this build sees it, and a resend
    /// does not renew the time.
    func testDraftWithoutATimeCountsFromWhenItIsFirstSeen() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        let draft = try await unknown(original, client: client)
        // As an older build wrote it: the same record without `sentAt`.
        let key = try XCTUnwrap(storage.values.keys.first)
        var row = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(storage.values[key])) as? [String: Any])
        row["sentAt"] = nil
        storage.values[key] = try JSONSerialization.data(withJSONObject: row)
        XCTAssertNil(try payload.sentAt()); XCTAssertEqual(try payload.restore(), draft)
        let seen = Date().addingTimeInterval(3600)
        // First seen now: not stale yet, but the time is kept from here on.
        XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, now: seen))
        XCTAssertEqual(try XCTUnwrap(try payload.sentAt()).timeIntervalSince1970, seen.timeIntervalSince1970, accuracy: 0.01)
        // A resend keeps the first time.
        client.failSend = true
        await original.retryCreationUnchanged()
        XCTAssertEqual(try XCTUnwrap(try payload.sentAt()).timeIntervalSince1970, seen.timeIntervalSince1970, accuracy: 0.01)
        XCTAssertFalse(original.releaseStaleCreation(messagesRead: true, now: seen.addingTimeInterval(23 * 3600)))
        XCTAssertTrue(original.releaseStaleCreation(messagesRead: true, now: seen.addingTimeInterval(25 * 3600)))
        XCTAssertTrue(journal.records.isEmpty)
    }
    /// A resend that fails before it goes out, in the membership read (offline, or 403): the create still waits. The
    /// lock and the stored original stay, it can be sent again, and with the network back the same draft goes out.
    func testResendFailingInTheMembershipReadKeepsTheCreateWaiting() async throws {
        for failure in [URLError(.notConnectedToInternet) as Error, MessagingReadFailure(code: 403)] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            let draft = try await unknown(original, client: client), locks = journal.records, bytes = storage.values
            reader.failure = failure
            await original.retryCreationUnchanged()
            let label = "\(failure)"
            XCTAssertEqual(original.visiblePhase, .unknown, label)
            XCTAssertEqual(journal.records, locks, label); XCTAssertEqual(storage.values, bytes, label)
            XCTAssertEqual(try payload.restore(), draft, label)
            XCTAssertEqual(client.mutations, [.create(draft)], label)
            XCTAssertTrue(original.canRetryCreation, label); XCTAssertFalse(original.canCreate, label)
            XCTAssertNil(original.refusal, label)
            // The network is back: the second resend sends the same draft.
            reader.failure = nil; client.failSend = false
            await original.retryCreationUnchanged()
            XCTAssertEqual(client.mutations, [.create(draft), .create(draft)], label)
            XCTAssertEqual(original.visiblePhase, .acknowledged, label)
            XCTAssertTrue(journal.records.isEmpty, label); XCTAssertNil(try payload.restore(), label)
        }
    }
    /// After a refused first send, a new try that fails in the membership read shows no old sentence.
    func testANewTryClearsTheOldRefusal() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let original = try owner(client, reader, journal, sidecar: sidecar(storage))
        client.failure = MessagingReadFailure(code: 500, message: "内容包含不当信息，请修改后重试")
        await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
        await original.confirm()
        XCTAssertEqual(original.refusal, "内容包含不当信息，请修改后重试")
        reader.failure = URLError(.notConnectedToInternet)
        await original.reviewCreate(question: "Changed", options: ["River", "Park"], deadline: nil)
        XCTAssertNil(original.refusal); XCTAssertEqual(original.visiblePhase, .failed)
    }
    func testLegacyKeyOnlyRecoveryNeverInventsDraftOrGrantsRetry() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        _ = try await unknown(owner(client, reader, journal), client: client)
        let reopened = try owner(client, reader, journal, sidecar: sidecar(storage))
        XCTAssertNil(reopened.originalCreationDraft); XCTAssertFalse(reopened.canRetryCreation)
        client.paths = ["api/im/poll/create-receipt"]
        await reopened.recoverCreationReceipt()
        XCTAssertEqual(reopened.visiblePhase, .acknowledged); XCTAssertTrue(reopened.recoveredCreationWithoutDraft)
        XCTAssertTrue(journal.records.isEmpty); XCTAssertTrue(storage.values.isEmpty); XCTAssertEqual(client.mutations.count, 1)
    }
    func testNotFoundUnknownAndWrongHashKeepBothOriginalStoresAndNeverSend() async throws {
        for state in [GroupPollOriginalCreateReceipt.State.notFound, .unknown, .applied] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            let draft = try await unknown(original, client: client), locks = journal.records, bytes = storage.values
            client.receiptState = state; client.hashOverride = String(repeating: "0", count: 64)
            await original.recoverCreationReceipt()
            XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertEqual(journal.records, locks); XCTAssertEqual(storage.values, bytes)
            XCTAssertEqual(client.mutations, [.create(draft)]); XCTAssertNil(original.reference)
        }
    }
    func testExpiredStoredDraftRemainsReadableButCannotRetry() throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage)
        let draft = try GroupPollDraft(conversationID: 12, question: "Old", options: ["A", "B"],
                                      deadline: Date(timeIntervalSince1970: 100), now: Date(timeIntervalSince1970: 0))
        try payload.save(draft)
        let ownerKey = [namespace, base.absoluteString, "7"].map { "\($0.utf8.count):\($0)" }.joined(separator: "|")
        try journal.write(.init(operationID: XCTUnwrap(UUID(uuidString: draft.clientPollKey)), ownerKey: ownerKey, targetKey: "im.poll.conversation.12.create"))
        let reopened = try owner(client, reader, journal, sidecar: payload)
        XCTAssertEqual(reopened.originalCreationDraft, draft); XCTAssertFalse(reopened.canRetryCreation)
        XCTAssertTrue(reopened.canRecoverCreationReceipt); XCTAssertTrue(client.mutations.isEmpty)
    }
    func testCorruptSidecarFailsClosedAndDoesNotTouchLegacyLock() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        _ = try await unknown(original, client: client); let locks = journal.records
        storage.values[try XCTUnwrap(storage.values.keys.first)] = Data("{}".utf8)
        XCTAssertThrowsError(try owner(client, reader, journal, sidecar: payload))
        XCTAssertEqual(journal.records, locks); XCTAssertEqual(client.mutations.count, 1); XCTAssertEqual(client.receiptCalls, 0)
    }
    func testSynchronousJournalSuspendKeepsUnknownWithoutDispatchForBothModes() async throws {
        for protected in [false, true] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let original = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil)
            await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
            journal.afterWrite = { original.suspend() }
            await original.confirm()
            XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertEqual(journal.records.count, 1)
            XCTAssertTrue(client.mutations.isEmpty); XCTAssertTrue(storage.values.isEmpty)
        }
    }
    func testSynchronousSidecarSuspendKeepsExactDraftAndUnknownWithoutDispatch() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
        storage.afterWrite = { original.suspend() }
        await original.confirm()
        XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertNotNil(try payload.restore())
        XCTAssertEqual(journal.records.count, 1); XCTAssertTrue(client.mutations.isEmpty)
    }
    func testSourceLossDuringMembershipPreflightCannotWriteOrPersist() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let original = try owner(client, reader, journal, sidecar: sidecar(storage))
        await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
        var current = true; reader.beforeRead = { current = false }
        await original.confirm(sourceIsCurrent: { current })
        XCTAssertEqual(original.visiblePhase, .idle); XCTAssertTrue(client.mutations.isEmpty)
        XCTAssertTrue(journal.records.isEmpty); XCTAssertTrue(storage.values.isEmpty)
    }
    func testCancelledReceiptCannotSettleOrReviveAfterReentry() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
        _ = try await unknown(original, client: client)
        let receipt = try client.receipt(), locks = journal.records, bytes = storage.values
        let gate = OptionalPollGate<GroupPollOriginalCreateReceipt>(), started = expectation(description: "receipt suspended")
        gate.onStart = { started.fulfill() }; client.receiptOperation = { await gate.wait() }
        let task = Task { await original.recoverCreationReceipt() }
        await fulfillment(of: [started], timeout: 2)
        task.cancel(); original.suspend(); original.resume(); gate.resume(receipt); await task.value
        XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertNil(original.reference)
        XCTAssertEqual(journal.records, locks); XCTAssertEqual(storage.values, bytes); XCTAssertEqual(client.mutations.count, 1)
    }
    func testSourceLossOnReceiptCannotClearEitherStore() async throws {
        let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
        let original = try owner(client, reader, journal, sidecar: sidecar(storage))
        _ = try await unknown(original, client: client)
        let locks = journal.records, bytes = storage.values; var current = true
        client.beforeReceipt = { current = false }
        await original.recoverCreationReceipt(sourceIsCurrent: { current })
        XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertNil(original.reference)
        XCTAssertEqual(journal.records, locks); XCTAssertEqual(storage.values, bytes)
    }
    func testSynchronousRetirementDuringEachSettlementStepNeverPublishesLateSuccess() async throws {
        for retireAtLock in [true, false] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let payload = try sidecar(storage), original = try owner(client, reader, journal, sidecar: payload)
            let draft = try await unknown(original, client: client)
            if retireAtLock { journal.afterClear = { original.suspend() } }
            else { storage.afterRemove = { original.suspend() } }
            await original.recoverCreationReceipt()
            XCTAssertNil(original.reference); XCTAssertNil(original.visiblePoll)
            XCTAssertEqual(client.mutations, [.create(draft)]); XCTAssertTrue(journal.records.isEmpty)
            if retireAtLock {
                XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertEqual(try payload.restore(), draft)
                journal.afterClear = nil
                await original.recoverCreationReceipt()
                XCTAssertEqual(original.visiblePhase, .acknowledged); XCTAssertNil(try payload.restore())
            } else {
                XCTAssertEqual(original.visiblePhase, .idle); XCTAssertNil(try payload.restore())
            }
        }
    }
    func testReviewOnChangeRetirementPreventsMembershipRequest() async throws {
        for protected in [false, true] {
            for withdrawSource in [false, true] {
                let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
                let original = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil)
                var current = true
                original.onChange = {
                    guard original.visiblePhase == .loading else { return }
                    original.onChange = nil
                    if withdrawSource { current = false } else { original.suspend() }
                }
                await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil, sourceIsCurrent: { current })
                XCTAssertEqual(reader.membershipCalls, 0); XCTAssertEqual(client.resultCalls, 0)
                XCTAssertTrue(client.mutations.isEmpty); XCTAssertTrue(journal.records.isEmpty); XCTAssertTrue(storage.values.isEmpty)
                XCTAssertEqual(original.visiblePhase, .idle)
            }
        }
    }
    func testRefreshOnChangeRetirementPreventsResultAndMembershipRequests() async throws {
        for protected in [false, true] {
            for withdrawSource in [false, true] {
                let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
                let draft = try GroupPollDraft(conversationID: 12, question: "Original", options: ["River", "Park"])
                let poll = try JSONDecoder().decode(GroupPoll.self, from: JSONSerialization.data(withJSONObject: optionalPollObject(draft)))
                client.poll = poll
                let detail = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil, reference: GroupPollReference(poll: poll))
                var current = true
                detail.onChange = {
                    guard detail.visiblePhase == .loading else { return }
                    detail.onChange = nil
                    if withdrawSource { current = false } else { detail.suspend() }
                }
                await detail.refresh(sourceIsCurrent: { current })
                XCTAssertEqual(client.resultCalls, 0); XCTAssertEqual(reader.membershipCalls, 0)
                XCTAssertTrue(client.mutations.isEmpty); XCTAssertEqual(detail.visiblePhase, .idle); XCTAssertFalse(detail.isMember)
            }
        }
    }
    func testDispatchOnChangeRetirementPreventsEveryPreflightAndWrite() async throws {
        for protected in [false, true] {
            for creating in [false, true] {
                for withdrawSource in [false, true] {
                    let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
                    let original: GroupPollCoordinator
                    if creating {
                        original = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil)
                        await original.reviewCreate(question: "Original", options: ["River", "Park"], deadline: nil)
                    } else {
                        let draft = try GroupPollDraft(conversationID: 12, question: "Original", options: ["River", "Park"])
                        let poll = try JSONDecoder().decode(GroupPoll.self, from: JSONSerialization.data(withJSONObject: optionalPollObject(draft)))
                        client.poll = poll
                        original = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil, reference: GroupPollReference(poll: poll))
                        await original.refresh(); original.reviewVote(optionID: 51)
                    }
                    client.resultCalls = 0; reader.membershipCalls = 0
                    var current = true
                    original.onChange = {
                        guard original.visiblePhase == .submitting else { return }
                        original.onChange = nil
                        if withdrawSource { current = false } else { original.suspend() }
                    }
                    await original.confirm(sourceIsCurrent: { current })
                    XCTAssertEqual(client.resultCalls, 0); XCTAssertEqual(reader.membershipCalls, 0)
                    XCTAssertTrue(client.mutations.isEmpty); XCTAssertTrue(journal.records.isEmpty); XCTAssertTrue(storage.values.isEmpty)
                    XCTAssertEqual(original.visiblePhase, .idle)
                }
            }
        }
    }
    func testReceiptOnChangeRetirementReadsNothingAndRetainsOriginalStores() async throws {
        for withdrawSource in [false, true] {
            let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
            let original = try owner(client, reader, journal, sidecar: sidecar(storage))
            let draft = try await unknown(original, client: client), locks = journal.records, bytes = storage.values
            reader.membershipCalls = 0
            var current = true
            original.onChange = {
                guard original.visiblePhase == .loading else { return }
                original.onChange = nil
                if withdrawSource { current = false } else { original.suspend() }
            }
            await original.recoverCreationReceipt(sourceIsCurrent: { current })
            XCTAssertEqual(client.receiptCalls, 0); XCTAssertEqual(client.resultCalls, 0); XCTAssertEqual(reader.membershipCalls, 0)
            XCTAssertEqual(client.mutations, [.create(draft)]); XCTAssertEqual(journal.records, locks); XCTAssertEqual(storage.values, bytes)
            XCTAssertEqual(original.visiblePhase, .unknown); XCTAssertNil(original.reference)
        }
    }
    func testRefreshLockClearRetirementDoesNotReadMembershipAfterCallback() async throws {
        for protected in [false, true] {
            for withdrawSource in [false, true] {
                let client = OptionalPollClient(), reader = OptionalPollReader(), journal = OptionalPollJournal(), storage = OptionalPollStorage()
                // A real legacy key-only lock may still be reconciled by its matching result.
                // The empty optional sidecar must preserve that exact compatibility rule.
                let draft = try await unknown(owner(client, reader, journal), client: client)
                let detail = try owner(client, reader, journal, sidecar: protected ? sidecar(storage) : nil,
                                       reference: GroupPollReference(poll: XCTUnwrap(client.poll)))
                client.resultCalls = 0; reader.membershipCalls = 0
                var current = true
                journal.afterClear = {
                    journal.afterClear = nil
                    if withdrawSource { current = false } else { detail.suspend() }
                }
                await detail.refresh(sourceIsCurrent: { current })
                XCTAssertEqual(client.resultCalls, 1); XCTAssertEqual(reader.membershipCalls, 0)
                XCTAssertEqual(client.mutations, [.create(draft)]); XCTAssertTrue(journal.records.isEmpty)
                XCTAssertEqual(detail.visiblePhase, .idle); XCTAssertFalse(detail.isMember)
            }
        }
    }
    func testIndependentReceiptRouteUsesExactGETAndDefaultOff() async throws {
        let transport = OptionalPollTransport(), draft = try GroupPollDraft(conversationID: 12, question: "Original", options: ["River", "Park"])
        let object: [String: Any] = ["source": "original-poll-create-v1", "state": "APPLIED", "conversation_id": "12",
            "creator_member_id": "7", "client_poll_key": draft.clientPollKey, "poll_id": "31", "message_id": "44",
            "request_hash": GroupPollCreateRecoveryJournal.originalRequestHash(draft), "poll": optionalPollObject(draft)]
        transport.bytes = try JSONSerialization.data(withJSONObject: ["code": 200, "data": object])
        let disabled = GroupPollService(configuration: try .init(baseURL: base), transport: transport)
        do { _ = try await disabled.creationReceipt(scope: scope, clientPollKey: draft.clientPollKey, token: "fixture-token"); XCTFail("No implicit grant") } catch {}
        XCTAssertTrue(transport.requests.isEmpty)
        let service = GroupPollService(configuration: try .init(baseURL: base), transport: transport, enabledPaths: ["api/im/poll/create-receipt"])
        let result = try await service.creationReceipt(scope: scope, clientPollKey: draft.clientPollKey, token: "fixture-token")
        XCTAssertEqual(result.state, .applied); XCTAssertEqual(transport.requests.count, 1)
        let request = try XCTUnwrap(transport.requests.first), parts = try XCTUnwrap(URLComponents(url: XCTUnwrap(request.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(request.httpMethod, "GET"); XCTAssertEqual(parts.path, "/prod-api/api/im/poll/create-receipt")
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") }), ["conversation_id": "12", "client_poll_key": draft.clientPollKey])
        XCTAssertNil(request.httpBody); XCTAssertFalse(request.httpShouldHandleCookies)
    }
    func testTypeNineRequiresExactServerOriginAndOriginalTypeFourIdentity() throws {
        func message(sender: Int = 0, type: Int = 9, source: String = "original-poll-result-v1", original: Int = 44) throws -> MessagingMessage {
            let extra = try JSONSerialization.data(withJSONObject: ["source": source, "pollId": 31, "originalMessageId": original, "creatorMemberId": 7])
            return try JSONDecoder().decode(MessagingMessage.self, from: JSONSerialization.data(withJSONObject: ["id": 99, "conversationId": 12,
                "senderId": sender, "status": 0, "msgType": type, "extraJson": String(decoding: extra, as: UTF8.self)]))
        }
        let reference = try XCTUnwrap(message().pollReference)
        XCTAssertEqual(reference.pollID, 31); XCTAssertEqual(reference.messageID, 44); XCTAssertEqual(reference.creatorID, 7)
        XCTAssertNil(try message(type: 3).pollReference)
        XCTAssertNil(try message(sender: 7).pollReference); XCTAssertNil(try message(source: "other").pollReference)
        XCTAssertNil(try message(original: 99).pollReference); XCTAssertNil(try message(original: 0).pollReference)
        for key in ["hangout_81", "hangout_081"] {
            let row = try JSONDecoder().decode(MessagingConversation.self, from: JSONSerialization.data(withJSONObject: ["conversationId": 12, "type": 4, "counterparty": ["bizKey": key]]))
            XCTAssertFalse(row.supportsGroupPolls)
        }
    }
}

private func optionalPollObject(_ draft: GroupPollDraft) -> [String: Any] {
    var row: [String: Any] = ["id": 31, "conversationId": 12, "creatorMemberId": 7, "messageId": 44,
        "clientPollKey": draft.clientPollKey, "question": draft.question, "selectionMode": "SINGLE", "visibility": "PUBLIC", "status": "OPEN", "version": 1,
        "totalVoters": 0, "options": draft.options.enumerated().map { i, text in ["id": 51+i, "pollId": 31, "position": i+1, "content": text, "voteCount": 0] as [String: Any] }]
    if let deadline = draft.deadlineAt { row["deadlineAt"] = deadline }
    return row
}
@MainActor private final class OptionalPollStorage: ProjectEditDataStorage {
    var values: [String: Data] = [:]
    var afterWrite: (() -> Void)?
    var afterRemove: (() -> Void)?
    func read(_ key: String) throws -> Data? { values[key] }
    func write(_ value: Data, key: String) throws { values[key] = value; afterWrite?() }
    func remove(_ key: String) throws { values[key] = nil; afterRemove?() }
}
@MainActor private final class OptionalPollJournal: OperationPendingJournal {
    var records: [String: OperationPendingRecord] = [:]
    var afterWrite: (() -> Void)?
    var afterClear: (() -> Void)?
    func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey+targetKey] }
    func write(_ record: OperationPendingRecord) throws { records[record.ownerKey+record.targetKey] = record; afterWrite?() }
    func clear(_ record: OperationPendingRecord) throws { records[record.ownerKey+record.targetKey] = nil; afterClear?() }
}
@MainActor private final class OptionalPollReader: MessagingReading {
    var identity: MessagingReadIdentity? = .init(accountID: 7, epoch: 1)
    var isConfigured = true, member = true
    var membershipCalls = 0
    var beforeRead: (() -> Void)?
    /// Thrown by the membership read (offline, or refused).
    var failure: Error?
    func messagingConversations() async throws -> [MessagingConversation] {
        membershipCalls += 1; beforeRead?()
        if let failure { throw failure }
        if !member { return [] }
        return [try JSONDecoder().decode(MessagingConversation.self, from: Data(#"{"conversationId":12,"type":4,"counterparty":{"bizKey":"club_81"}}"#.utf8))]
    }
    func messagingMessages(conversationID: Int, cursor: Int) async throws -> MessagingPage { throw APIError.notConfigured }
}
@MainActor private final class OptionalPollClient: GroupPollServing {
    var identity: MessagingReadIdentity? = .init(accountID: 7, epoch: 1)
    var paths: Set<String> = ["api/im/poll/create", "api/im/poll/result", "api/im/poll/vote", "api/im/poll/close", "api/im/poll/create-receipt"]
    var failSend = false
    /// Thrown instead of an answer, after the request went out.
    var failure: Error?
    var mutations: [GroupPollMutation] = []
    var poll: GroupPoll?
    var draft: GroupPollDraft?
    var receiptCalls = 0
    var resultCalls = 0
    var receiptState: GroupPollOriginalCreateReceipt.State = .applied
    var hashOverride: String?
    var beforeReceipt: (() -> Void)?
    var receiptOperation: (() async -> GroupPollOriginalCreateReceipt)?
    func permits(_ path: String) -> Bool { paths.contains(path) }
    func result(_ reference: GroupPollReference, expectedIdentity: MessagingReadIdentity) async throws -> GroupPoll { resultCalls += 1; return try XCTUnwrap(poll) }
    func perform(_ mutation: GroupPollMutation, scope: IMScope, reference: GroupPollReference?) async throws -> GroupPoll {
        mutations.append(mutation)
        guard case .create(let original) = mutation else { throw APIError.invalidRequest }
        draft = original; poll = try JSONDecoder().decode(GroupPoll.self, from: JSONSerialization.data(withJSONObject: optionalPollObject(original)))
        if let failure { throw failure }
        if failSend { throw URLError(.timedOut) }
        return try XCTUnwrap(poll)
    }
    func receipt() throws -> GroupPollOriginalCreateReceipt {
        if receiptState != .applied { return .init(state: receiptState, poll: nil, requestHash: nil) }
        let hash: String
        if let hashOverride { hash = hashOverride }
        else { hash = GroupPollCreateRecoveryJournal.originalRequestHash(try XCTUnwrap(draft)) }
        return .init(state: .applied, poll: try XCTUnwrap(poll), requestHash: hash)
    }
    func creationReceipt(scope: IMScope, clientPollKey: String) async throws -> GroupPollOriginalCreateReceipt {
        receiptCalls += 1; beforeReceipt?()
        if let receiptOperation { return await receiptOperation() }
        return try receipt()
    }
}
@MainActor private final class OptionalPollGate<Value> {
    var onStart: (() -> Void)?
    private var continuation: CheckedContinuation<Value, Never>?
    func wait() async -> Value { await withCheckedContinuation { continuation = $0; onStart?() } }
    func resume(_ value: Value) { let saved = continuation; continuation = nil; saved?.resume(returning: value) }
}
private final class OptionalPollTransport: HTTPTransport {
    var bytes = Data()
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (bytes, 200) }
}
