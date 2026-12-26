import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor final class ImageJournalTestStorage {
    var values: [String: Data] = [:]
    var failRead = false
    var failWrite = false
    var discardWrite = false
    func journal() -> StoredImageUploadJournal {
        StoredImageUploadJournal(read: { key in
            if self.failRead { throw ImageUploadJournalFailure.unavailable }; return self.values[key]
        }, write: { data, key in
            if self.failWrite { throw ImageUploadJournalFailure.unavailable }
            if !self.discardWrite { self.values[key] = data }
        })
    }
}
private final class JournalUploadTransport: HTTPTransport {
    var count = 0
    var failAfterSend = false
    var beforeReturn: (() -> Void)?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        count += 1; beforeReturn?()
        if failAfterSend { throw URLError(.networkConnectionLost) }
        return (Data(#"{"code":200,"url":"https://media.example.com/a.jpg"}"#.utf8), 200)
    }
}
@MainActor final class ImageUploadJournalTests: XCTestCase {
    func scope(account: Int = 8, epoch: UUID = UUID(), resource: Int? = nil, namespace: String = "deployment-one") throws -> RetainedImageScope {
        try .init(accountID: account, epoch: epoch, realm: "https://api.example.com", destination: .merchant(merchantRowID: 73, field: .imgUrl), accessRevision: UUID(), resourceID: resource, namespace: namespace)
    }
    private func owner(_ scope: RetainedImageScope, _ storage: ImageJournalTestStorage, _ transport: JournalUploadTransport) throws -> RetainedImageUploadCoordinator {
        let uploader = try RetainedImageHTTPUploader(configuration: .init(baseURL: URL(string: scope.realm)!), transport: transport,
            enabled: true, approvedOrigins: ["https://media.example.com"], currentScope: { scope }, token: { "fixture-token" })
        return RetainedImageUploadCoordinator(uploader: uploader, journal: storage.journal())
    }
    func upload(_ owner: RetainedImageUploadCoordinator, scope: RetainedImageScope) async throws {
        owner.prepare(try .init(jpeg: Data([255,216,255]), width: 1, height: 1), scope: scope)
        guard case .reviewing(let review) = owner.state else { return XCTFail("Expected review") }
        await owner.confirm(review)
    }
    func testPartialSendRecreatedOwnerNewEpochNewDraftRemainsLocked() async throws {
        let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), first = try scope()
        transport.failAfterSend = true
        let a = try owner(first, storage, transport)
        try await upload(a, scope: first)
        XCTAssertEqual(a.state, .unknown)
        let second = try scope() // New epoch/access/screen identity; same nil-template target.
        let b = try owner(second, storage, transport)
        b.prepare(try .init(jpeg: Data([255,216,255]), width: 1, height: 1), scope: second)
        XCTAssertEqual(b.state, .unknown); XCTAssertEqual(transport.count, 1)
    }
    func testWriteAheadExistsBeforeTransportAndAcknowledgementIsNotDraftApplication() async throws {
        let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), s = try scope()
        let target = try ImageUploadTarget(scope: s)
        transport.beforeReturn = { XCTAssertEqual(try? storage.journal().entry(for: target)?.phase, .pending) }
        let a = try owner(s, storage, transport); try await upload(a, scope: s)
        guard case .uploaded = a.state else { return XCTFail() }
        XCTAssertEqual(try storage.journal().entry(for: target)?.phase, .acknowledged)
        // No local application was invoked. Recreating must not reconstruct a proof from metadata.
        let recreated = try owner(scope(), storage, transport)
        XCTAssertEqual(recreated.state, .unknown)
        let raw = String(decoding: try XCTUnwrap(storage.values.values.first), as: UTF8.self)
        for secret in ["fixture-token", "media.example.com", "jpeg", "selection", "accessRevision", "epoch"] { XCTAssertFalse(raw.contains(secret)) }
    }
    func testVerifiedLocalConsumptionAllowsOnlyFreshReviewWithoutPublishingReceipt() async throws {
        let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), s = try scope()
        let a = try owner(s, storage, transport); try await upload(a, scope: s)
        guard case .uploaded(let proof) = a.state else { return XCTFail() }
        XCTAssertFalse(a.applyLocally(proof, consume: { _ in false }))
        XCTAssertEqual(try storage.journal().entry(for: ImageUploadTarget(scope: s))?.phase, .acknowledged)
        XCTAssertTrue(a.applyLocally(proof, consume: { image in
            var draft = MerchantNodeTemplate(); draft.id = s.resourceID
            guard let result = try? image.applying(to: .template(draft), expectedScope: s),
                  case .template(let updated) = result else { return false }
            return updated.imgURL == image.url.absoluteString
        }))
        XCTAssertEqual(try storage.journal().entry(for: ImageUploadTarget(scope: s))?.phase, .locallyApplied)
        XCTAssertEqual(transport.count, 1)
        let recreated = try owner(scope(), storage, transport)
        XCTAssertEqual(recreated.state, .idle); XCTAssertEqual(transport.count, 1)
        // Another explicit selection and confirmation is required, never an automatic retry.
        try await upload(a, scope: s); XCTAssertEqual(transport.count, 2)
    }
    func testLocalApplicationWriteFailureDoesNotUnlock() async throws {
        let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), s = try scope()
        let a = try owner(s, storage, transport); try await upload(a, scope: s)
        guard case .uploaded(let proof) = a.state else { return XCTFail() }
        storage.failWrite = true
        XCTAssertFalse(a.applyLocally(proof, consume: { _ in true })); XCTAssertEqual(a.state, .unknown)
        storage.failWrite = false
        XCTAssertEqual(try owner(scope(), storage, transport).state, .unknown)
    }
    func testCorruptionReadErrorAndFailedWriteNeverDispatch() async throws {
        for failure in 0..<4 {
            let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), s = try scope()
            if failure == 0 {
                try storage.journal().begin(target: ImageUploadTarget(scope: s), attemptID: UUID())
                for key in storage.values.keys { storage.values[key] = Data("broken".utf8) }
            }
            if failure == 1 { storage.failRead = true }
            let a = try owner(s, storage, transport)
            if failure == 2 { storage.failWrite = true }
            if failure == 3 { storage.discardWrite = true }
            a.prepare(try .init(jpeg: Data([255,216,255]), width: 1, height: 1), scope: s)
            if case .reviewing(let review) = a.state { await a.confirm(review) }
            XCTAssertEqual(a.state, .unknown); XCTAssertEqual(transport.count, 0)
        }
    }
    func testAcknowledgementPersistenceFailureRetainsUnknown() async throws {
        let storage = ImageJournalTestStorage(), transport = JournalUploadTransport(), s = try scope()
        transport.beforeReturn = { storage.failWrite = true }
        let a = try owner(s, storage, transport); try await upload(a, scope: s)
        XCTAssertEqual(a.state, .unknown)
        storage.failWrite = false
        XCTAssertEqual(try storage.journal().entry(for: ImageUploadTarget(scope: s))?.phase, .pending)
        XCTAssertEqual(try owner(scope(), storage, transport).state, .unknown)
    }
    func testAccountNamespaceAndSavedTemplateRemainIndependent() throws {
        let storage = ImageJournalTestStorage(), s = try scope()
        try storage.journal().begin(target: ImageUploadTarget(scope: s), attemptID: UUID())
        for other in [try scope(account: 9), try scope(resource: 4), try scope(namespace: "deployment-two")] {
            XCTAssertNil(try storage.journal().entry(for: ImageUploadTarget(scope: other)))
        }
    }
    func testTopicDestinationsJournalSeparately() throws {
        let storage = ImageJournalTestStorage()
        let cover = try RetainedImageScope(accountID: 8, epoch: UUID(), realm: "https://api.example.com", destination: .topicCover, namespace: "deployment-one")
        let gallery = try RetainedImageScope(accountID: 8, epoch: UUID(), realm: "https://api.example.com", destination: .topicGallery, resourceID: 71, namespace: "deployment-one")
        let rich = try RetainedImageScope(accountID: 8, epoch: UUID(), realm: "https://api.example.com", destination: .topicRichMedia, namespace: "deployment-one")
        let coverTarget = try ImageUploadTarget(scope: cover)
        XCTAssertEqual(coverTarget.kind, "topic"); XCTAssertEqual(coverTarget.field, "cover"); XCTAssertEqual(coverTarget.entityID, 8)
        let galleryTarget = try ImageUploadTarget(scope: gallery)
        XCTAssertEqual(galleryTarget.field, "gallery"); XCTAssertEqual(galleryTarget.entityID, 71); XCTAssertEqual(galleryTarget.resourceID, 71)
        XCTAssertEqual(try ImageUploadTarget(scope: rich).field, "richMedia")
        try storage.journal().begin(target: coverTarget, attemptID: UUID())
        XCTAssertNil(try storage.journal().entry(for: galleryTarget))
        let poster = try RetainedImageScope(accountID: 8, epoch: UUID(), realm: "https://api.example.com", destination: .roamPoster(poiID: 3), namespace: "deployment-one")
        XCTAssertThrowsError(try ImageUploadTarget(scope: poster))
    }
    func testWrongAttemptAndCorruptVersionCannotUnlock() throws {
        let storage = ImageJournalTestStorage(), target = try ImageUploadTarget(scope: scope())
        try storage.journal().begin(target: target, attemptID: UUID())
        XCTAssertThrowsError(try storage.journal().record(target: target, attemptID: UUID(), phase: .rejected))
        for key in storage.values.keys {
            var json = try XCTUnwrap(JSONSerialization.jsonObject(with: storage.values[key]!) as? [String: Any])
            json["version"] = 99; storage.values[key] = try JSONSerialization.data(withJSONObject: json)
        }
        XCTAssertThrowsError(try storage.journal().entry(for: target))
    }
}

@MainActor private final class StampSaverExecutor: RoamMediaMutationExecuting {
    enum Reply { case created(Int), lost, refused, code(Int), sentence(String?) }
    let enabled = true
    var scope: RetainedImageScope?
    var replies: [Reply] = []
    private(set) var mutations: [RoamExperienceMutation] = []
    func execute(_ mutation: RoamExperienceMutation) async throws -> Data {
        mutations.append(mutation)
        let reply: Reply = replies.isEmpty ? .created(29) : replies.removeFirst()
        switch reply {
        case .created(let id): return Data("{\"code\":200,\"data\":{\"id\":\(id)}}".utf8)
        case .lost: throw URLError(.networkConnectionLost)
        case .refused: throw RetainedImageFailure.rejected(400, nil)
        case .code(let code): throw RetainedImageFailure.rejected(code, nil)
        case .sentence(let text): throw RetainedImageFailure.rejected(500, text)
        }
    }
}
/// allin2-01 (12-26): a stamp save without an answer never blocks the next one and never makes a second stamp.
@MainActor final class RoamStampSaverTests: XCTestCase {
    private lazy var storage = ImageJournalTestStorage()
    private lazy var transport = JournalUploadTransport()
    private lazy var executor = StampSaverExecutor()
    private let photoA = Data([1, 2, 3]), photoB = Data([4, 5, 6])
    private func scope(epoch: UUID = UUID()) throws -> RetainedImageScope {
        try .init(accountID: 3, epoch: epoch, realm: "https://api.example.com", destination: .stamp, namespace: "stamp-saver")
    }
    private var pendingStore: StoredRoamStampPending {
        let storage = self.storage
        return StoredRoamStampPending(read: { storage.values[$0] }, write: { data, key in
            if storage.failWrite { throw ImageUploadJournalFailure.unavailable }
            storage.values[key] = data
        })
    }
    /// A new coordinator over the same storage, as the app makes one per save and after a restart.
    private func coordinator(_ scope: RetainedImageScope) throws -> RoamStampCaptureCoordinator {
        executor.scope = scope
        let uploader = try RetainedImageHTTPUploader(configuration: .init(baseURL: URL(string: scope.realm)!), transport: transport,
            enabled: true, approvedOrigins: ["https://media.example.com"], currentScope: { scope }, token: { "fixture-token" })
        return RoamStampCaptureCoordinator(scope: scope, uploads: .init(uploader: uploader, journal: storage.journal()),
                                           executor: executor, storage: pendingStore)
    }
    private func save(_ saver: RoamStampSaver, _ photo: Data, caption: String = "") async throws -> RoamStampSaver.Outcome {
        let current = try scope()
        return await saver.save(photo: photo, caption: caption, make: { try? self.coordinator(current) },
                                render: { _ in try? RetainedSelectedImage(jpeg: Data([255, 216, 255]), width: 4, height: 5) })
    }
    func testAnUploadWithoutAnAnswerDoesNotBlockTheNextStamp() async throws {
        let saver = RoamStampSaver()
        transport.failAfterSend = true
        let lost = try await save(saver, photoA)
        XCTAssertEqual(lost, .noAnswer); XCTAssertTrue(executor.mutations.isEmpty)
        transport.failAfterSend = false
        let next = try await save(saver, photoA)
        XCTAssertEqual(next, .saved(id: 29)); XCTAssertEqual(executor.mutations.count, 1)
    }
    func testAnUploadLockLeftByAnEarlierRunIsClosed() async throws {
        let target = try ImageUploadTarget(scope: scope())
        for acknowledged in [false, true] {
            storage.values = [:]
            let attempt = UUID()
            try storage.journal().begin(target: target, attemptID: attempt)
            if acknowledged { try storage.journal().record(target: target, attemptID: attempt, phase: .acknowledged) }
            let answer = try await save(RoamStampSaver(), photoA)
            XCTAssertEqual(answer, .saved(id: 29))
        }
    }
    func testTheSamePhotoFinishesItsOwnCreateAndIsNoSecondStamp() async throws {
        let saver = RoamStampSaver()
        executor.replies = [.lost, .created(41)]
        let lost = try await save(saver, photoA, caption: "first")
        XCTAssertEqual(lost, .unconfirmed)
        let again = try await save(saver, photoA, caption: "changed")
        XCTAssertEqual(again, .saved(id: 41))
        XCTAssertEqual(executor.mutations.count, 2); XCTAssertEqual(executor.mutations.first, executor.mutations.last)
        XCTAssertEqual(transport.count, 1)
        let third = try await save(saver, photoA)
        XCTAssertEqual(third, .saved(id: 41)); XCTAssertEqual(executor.mutations.count, 2)
    }
    func testAfterARestartTheKeptCreateIsFinishedBeforeANewPhoto() async throws {
        executor.replies = [.lost, .created(41), .created(42)]
        let lost = try await save(RoamStampSaver(), photoA)
        XCTAssertEqual(lost, .unconfirmed)
        let next = try await save(RoamStampSaver(), photoB)
        XCTAssertEqual(next, .saved(id: 42))
        XCTAssertEqual(executor.mutations.count, 3)
        XCTAssertEqual(executor.mutations[0], executor.mutations[1]); XCTAssertNotEqual(executor.mutations[1], executor.mutations[2])
        XCTAssertEqual(transport.count, 2)
    }
    func testANewPhotoWaitsWhileTheKeptCreateHasNoAnswer() async throws {
        let saver = RoamStampSaver()
        executor.replies = [.lost, .lost, .created(41), .created(42)]
        _ = try await save(saver, photoA)
        let blocked = try await save(saver, photoB)
        XCTAssertEqual(blocked, .unconfirmed); XCTAssertEqual(transport.count, 1)
        let next = try await save(saver, photoB)
        XCTAssertEqual(next, .saved(id: 42)); XCTAssertEqual(transport.count, 2)
        // The first photo is a stamp by now: its page gets that one.
        let first = try await save(saver, photoA)
        XCTAssertEqual(first, .saved(id: 41)); XCTAssertEqual(executor.mutations.count, 4)
    }
    func testARefusedKeptCreateLetsTheNewPhotoThrough() async throws {
        executor.replies = [.lost, .refused, .created(42)]
        _ = try await save(RoamStampSaver(), photoA)
        let next = try await save(RoamStampSaver(), photoB)
        XCTAssertEqual(next, .saved(id: 42))
    }
    /// allin3-02: a refusal that says nothing about the first send keeps the key, so the photo never gets a second create.
    func testARefusalThatProvesNothingKeepsTheKeyOfAnUnansweredCreate() async throws {
        for code in [401, 403, 404, 408, 409, 429, 500, 503] {
            storage.values = [:]
            let restarted = RoamStampSaver(), sentSoFar = executor.mutations.count, uploads = transport.count
            executor.replies = [.lost, .code(code), .created(41)]
            let lost = try await save(restarted, photoA)
            XCTAssertEqual(lost, .unconfirmed)
            let refused = try await save(restarted, photoA)
            XCTAssertEqual(refused, .unconfirmed, "\(code)")
            let after = try await save(restarted, photoA)
            XCTAssertEqual(after, .saved(id: 41), "\(code)")
            let sent = Array(executor.mutations.dropFirst(sentSoFar))
            XCTAssertEqual(sent.count, 3); XCTAssertEqual(sent.first, sent[1]); XCTAssertEqual(sent.first, sent.last)
            XCTAssertEqual(transport.count, uploads + 1)
        }
    }
    func testAFirstCreateTheServerRefusedLocksNothing() async throws {
        executor.replies = [.code(500), .created(42)]
        let refused = try await save(RoamStampSaver(), photoA)
        XCTAssertEqual(refused, .refused(message: nil))
        let next = try await save(RoamStampSaver(), photoA)
        XCTAssertEqual(next, .saved(id: 42))
    }
    /// allin3-02: the server's sentence for a refused create reaches the page; text no player can read does not.
    func testARefusedCreateKeepsTheServersSentence() async throws {
        for (sent, shown) in [(" 今天已经存过了 ", "今天已经存过了"), ("NullPointerException", nil), (nil, nil)] as [(String?, String?)] {
            storage.values = [:]
            executor.replies = [.sentence(sent)]
            let refusal = RoamStampRefusal(), current = try scope()
            let answer = await RoamStampSaver().save(photo: photoA, caption: "", make: { refusal.keep(try? self.coordinator(current)) },
                                                     render: { _ in try? RetainedSelectedImage(jpeg: Data([255, 216, 255]), width: 4, height: 5) })
            XCTAssertEqual(answer, .refused(message: nil)); XCTAssertEqual(refusal.sentence, shown)
        }
    }
    func testTwoSavesAtOnceAreSentOneAfterTheOther() async throws {
        let saver = RoamStampSaver()
        let first = Task { try await self.save(saver, self.photoA) }
        let second = Task { try await self.save(saver, self.photoA) }
        let a = try await first.value, b = try await second.value
        XCTAssertEqual(a, .saved(id: 29)); XCTAssertEqual(b, .saved(id: 29))
        XCTAssertEqual(executor.mutations.count, 1); XCTAssertEqual(transport.count, 1)
    }
    func testUnwritableStorageSendsNothing() async throws {
        storage.failWrite = true
        let answer = try await save(RoamStampSaver(), photoA)
        XCTAssertEqual(answer, .notStored); XCTAssertEqual(transport.count, 0); XCTAssertTrue(executor.mutations.isEmpty)
    }
    func testOnlyStampsCloseAnUnansweredUpload() async throws {
        let merchant = try RetainedImageScope(accountID: 8, epoch: UUID(), realm: "https://api.example.com",
                                              destination: .merchant(merchantRowID: 73, field: .imgUrl), namespace: "stamp-saver")
        try storage.journal().begin(target: ImageUploadTarget(scope: merchant), attemptID: UUID())
        let uploader = try RetainedImageHTTPUploader(configuration: .init(baseURL: URL(string: merchant.realm)!), transport: transport,
            enabled: true, approvedOrigins: ["https://media.example.com"], currentScope: { merchant }, token: { "fixture-token" })
        let owner = RetainedImageUploadCoordinator(uploader: uploader, journal: storage.journal())
        XCTAssertFalse(owner.closeUnansweredStamp()); XCTAssertEqual(owner.state, .unknown)
    }
}
