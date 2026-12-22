import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// The owners built the way AppSession builds them (AppSession.imExpandedCoordinator / imImageUploadCoordinator):
/// a send owner without a recovery journal, and an upload owner with the upload journal and target but no send owner.
@MainActor final class IMChatAppWiringDiscardTests: XCTestCase {
    private func scope() throws -> IMScope { try .init(identity: .init(accountID: 7, epoch: 1), conversationID: 9) }
    private func selection(_ byte: UInt8 = 1) throws -> IMMediaSelection {
        try .init(scope: scope(), bytes: Data([255, 216, 255, byte]), mimeType: "image/jpeg", fileExtension: "jpg")
    }
    private func owners(_ writer: WiringWriter, storage: WiringStorage, picker: IMFixtureImagePicker) throws -> (IMExpandedCoordinator, IMImageUploadCoordinator) {
        let journal = StoredImageUploadJournal(read: { storage.data[$0] }, write: { storage.data[$1] = $0 })
        let target = try ImageUploadTarget(accountID: 7, namespace: "synthetic", realm: "https://example.test", kind: "im", entityID: 9, field: "image")
        let owner = IMExpandedCoordinator(scope: try scope(), writer: writer)
        let upload = IMImageUploadCoordinator(scope: try scope(), writer: writer, picker: picker, journal: journal, target: target)
        return (owner, upload)
    }

    func testARefusedPictureIsDeletedThroughTheSendOwnerAndANewChoiceOpens() async throws {
        let writer = WiringWriter(), storage = WiringStorage(), picker = IMFixtureImagePicker(selection: try selection())
        let (owner, upload) = try owners(writer, storage: storage, picker: picker)
        writer.uploadURL = URL(string: "https://media.example.test/a.jpg")
        await upload.selectAfterConsent()
        await upload.uploadAfterConsent()
        guard case .uploaded(let url) = upload.visibleState else { return XCTFail("uploaded") }
        var intent: IMOutgoingIntent?
        XCTAssertTrue(upload.applyLocally(url) { picked in
            intent = try? upload.outgoingIntent(picked)
            return intent.map { owner.review(.send($0)) } ?? false
        })
        writer.failure = MessagingReadFailure(code: 403)
        await owner.confirm()
        let refused = try XCTUnwrap(intent)
        XCTAssertEqual(owner.visibleState, .rejected(.send(refused)))
        // The upload owner holds nothing of its own and has no send owner: its own path cannot let go.
        XCTAssertNil(upload.originalRequestID)
        XCTAssertFalse(upload.discardRefused(clientMessageID: refused.clientMessageID))
        // The send owner lets go directly, sending nothing.
        XCTAssertTrue(owner.discardRefusedSend(clientMessageID: refused.clientMessageID))
        XCTAssertEqual(owner.visibleState, .idle)
        XCTAssertEqual(writer.mutations, [.send(refused)])
        let next = try selection(2)
        picker.selection = next
        await upload.selectAfterConsent()
        XCTAssertEqual(upload.visibleState, .selected(next))
    }

    func testAFailedUploadIsAbandonedThenChosenAgainAlsoAfterARestart() async throws {
        let writer = WiringWriter(), storage = WiringStorage(), picker = IMFixtureImagePicker(selection: try selection())
        let (_, upload) = try owners(writer, storage: storage, picker: picker)
        await upload.selectAfterConsent()
        await upload.uploadAfterConsent()
        XCTAssertEqual(upload.visibleState, .outcomeUnknown)
        // Blocked: the pending attempt stops every new choice.
        let before = picker.selectionCount
        await upload.selectAfterConsent()
        XCTAssertEqual(picker.selectionCount, before)
        // A restart restores the same block.
        let (_, restarted) = try owners(writer, storage: storage, picker: picker)
        XCTAssertEqual(restarted.visibleState, .outcomeUnknown)
        XCTAssertTrue(restarted.abandonFailedUpload())
        XCTAssertEqual(restarted.visibleState, .idle)
        let next = try selection(3)
        picker.selection = next
        await restarted.selectAfterConsent()
        XCTAssertEqual(restarted.visibleState, .selected(next))
        XCTAssertEqual(writer.uploads, 1)
    }

    func testAnUploadThatBecameAMessageIsNotAbandoned() async throws {
        let writer = WiringWriter(), storage = WiringStorage(), picker = IMFixtureImagePicker(selection: try selection())
        let (owner, upload) = try owners(writer, storage: storage, picker: picker)
        writer.uploadURL = URL(string: "https://media.example.test/b.jpg")
        await upload.selectAfterConsent()
        await upload.uploadAfterConsent()
        guard case .uploaded(let url) = upload.visibleState else { return XCTFail("uploaded") }
        XCTAssertTrue(upload.applyLocally(url) { picked in (try? upload.outgoingIntent(picked)).map { owner.review(.send($0)) } ?? false })
        XCTAssertFalse(upload.abandonFailedUpload())
    }

    func testAnUploadStillRunningIsNotAbandoned() async throws {
        let writer = WiringWriter(), storage = WiringStorage(), picker = IMFixtureImagePicker(selection: try selection())
        let (_, upload) = try owners(writer, storage: storage, picker: picker)
        writer.uploadURL = URL(string: "https://media.example.test/c.jpg")
        writer.holdUpload = true
        await upload.selectAfterConsent()
        let running = Task { @MainActor in await upload.uploadAfterConsent() }
        await waitUntil("upload.visibleState == .uploading") { upload.visibleState == .uploading }
        XCTAssertEqual(upload.visibleState, .uploading)
        XCTAssertFalse(upload.abandonFailedUpload())
        writer.releaseUpload()
        await running.value
        guard case .uploaded = upload.visibleState else { return XCTFail("uploaded") }
        XCTAssertFalse(upload.abandonFailedUpload())
    }

    func testARefusedSendFollowedByAnotherSendHoldsNothingToLetGo() async throws {
        let writer = WiringWriter(), storage = WiringStorage(), picker = IMFixtureImagePicker(selection: nil)
        let (owner, _) = try owners(writer, storage: storage, picker: picker)
        let first = try IMOutgoingIntent(scope: scope(), payload: .route(topicID: 11), clientMessageID: String(repeating: "a", count: 32))
        let second = try IMOutgoingIntent(scope: scope(), payload: .route(topicID: 12), clientMessageID: String(repeating: "b", count: 32))
        writer.failure = MessagingReadFailure(code: 403)
        XCTAssertTrue(owner.review(.send(first)))
        await owner.confirm()
        XCTAssertEqual(owner.visibleState, .rejected(.send(first)))
        // Without a journal the next send is accepted, and then the engine no longer holds the refused one.
        writer.failure = nil
        XCTAssertTrue(owner.review(.send(second)))
        await owner.confirm()
        XCTAssertEqual(owner.visibleState, .acknowledged(.read))
        XCTAssertFalse(owner.discardRefusedSend(clientMessageID: first.clientMessageID))
    }
}

@MainActor private final class WiringStorage { var data: [String: Data] = [:] }

@MainActor private final class WiringWriter: IMExpandedWriting {
    var identity: MessagingReadIdentity? = .init(accountID: 7, epoch: 1)
    var isConfigured = true
    var mutations: [IMMutation] = []
    var failure: Error?
    var uploadURL: URL?
    var uploads = 0
    var holdUpload = false
    private var held: CheckedContinuation<Void, Never>?
    func releaseUpload() { held?.resume(); held = nil; holdUpload = false }
    func perform(_ mutation: IMMutation, expectedIdentity: MessagingReadIdentity) async throws -> IMMutationReceipt {
        mutations.append(mutation)
        if let failure { throw failure }
        return .read
    }
    func upload(_ selection: IMMediaSelection, consent: IMMediaConsent, expectedIdentity: MessagingReadIdentity) async throws -> URL {
        uploads += 1
        if holdUpload { await withCheckedContinuation { held = $0 } }
        if let uploadURL { return uploadURL }
        throw URLError(.networkConnectionLost)
    }
}
