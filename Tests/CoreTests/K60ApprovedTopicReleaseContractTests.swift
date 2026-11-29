import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the approved-topic review and release routes (receipt
/// `docs/release/receipts/k60-contracts-r3.md`, slice 13). Drives the real `ApprovedTopicReviewClient`,
/// `ApprovedTopicReleasePreparationClient` and `ApprovedTopicReleasePublicationClient` through one recording
/// transport. Every route is a JSON POST; the tests pin the exact body keys and decode the strict server shapes.
/// Synthetic sessions and dummy tokens only; nothing here is a money route.
@MainActor final class K60ApprovedTopicReleaseContractTests: XCTestCase {
    @MainActor private final class ReleaseRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? Data(#"{"code":500}"#.utf8) : replies.removeFirst()
            return (next, 200)
        }
    }

    private let releaseBaseURL = URL(string: "https://release.example.test")!

    private func releaseSession() throws -> ProjectEditSession {
        try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "k60-approved-release")
    }

    private func releaseTarget(_ s: ProjectEditSession) throws -> ApprovedTopicReleaseReadTarget {
        let ack = try ProjectEditBundleAcknowledgment.decode(.object(["topicId": .number(7901), "auditTaskId": .number(3301), "reviewState": .string("PENDING"), "published": .bool(true), "bundledTemplateIds": .array([.number(73)])]), expectedTopicID: nil)
        let pending = try ProjectEditPending(operationID: UUID(), ownerKey: s.ownerKey, identity: .init(), payload: ProjectEditContract.payload(ProjectEditSyntheticFixtures.draft(), topicID: nil, scope: .full), completedTopicID: 7901, serverAcknowledged: true, bundleAcknowledgment: ack)
        return try XCTUnwrap(ApprovedTopicReleaseReadTarget(pending: pending, session: s))
    }

    private func envelope(_ value: ProjectEditJSON) throws -> Data {
        try JSONEncoder().encode(["code": ProjectEditJSON.number(200), "data": value])
    }

    private func releaseBody(_ request: URLRequest) throws -> [String: ProjectEditJSON] {
        let bytes = try XCTUnwrap(request.httpBody)
        return try JSONDecoder().decode([String: ProjectEditJSON].self, from: bytes)
    }

    private func reviewClient(_ s: ProjectEditSession, _ t: ReleaseRecorder) throws -> ApprovedTopicReviewClient {
        let configuration = try APIConfiguration(baseURL: releaseBaseURL)
        let approval = try OperationEndpointApproval(baseURL: releaseBaseURL, namespace: s.storageNamespace, accountID: s.accountID,
                                                     paths: [ApprovedTopicReviewPath.sources, ApprovedTopicReviewPath.prepare, ApprovedTopicReviewPath.submit,
                                                             ApprovedTopicReviewPath.status, ApprovedTopicReviewPath.current])
        let credentials = try ApprovedTopicReviewCredentials(session: s, token: "synthetic-review-token")
        return ApprovedTopicReviewClient(configuration: configuration, approval: approval, transport: t, currentCredentials: { credentials })
    }

    private func preparationClient(_ s: ProjectEditSession, _ t: ReleaseRecorder) throws -> ApprovedTopicReleasePreparationClient {
        let configuration = try APIConfiguration(baseURL: releaseBaseURL)
        let approval = try OperationEndpointApproval(baseURL: releaseBaseURL, namespace: s.storageNamespace, accountID: s.accountID, paths: [ApprovedTopicReleasePaths.prepare])
        let credentials = try ApprovedTopicReleaseCredentials(session: s, token: "synthetic-release-token")
        return ApprovedTopicReleasePreparationClient(configuration: configuration, approval: approval, transport: t, currentCredentials: { credentials })
    }

    private func publicationClient(_ s: ProjectEditSession, _ t: ReleaseRecorder) throws -> ApprovedTopicReleasePublicationClient {
        let configuration = try APIConfiguration(baseURL: releaseBaseURL)
        let approval = try OperationEndpointApproval(baseURL: releaseBaseURL, namespace: s.storageNamespace, accountID: s.accountID,
                                                     paths: [ApprovedTopicReleasePublicationPath.publish, ApprovedTopicReleasePublicationPath.status])
        let credentials = try ApprovedTopicReleasePublicationCredentials(session: s, token: "synthetic-publication-token")
        return ApprovedTopicReleasePublicationClient(configuration: configuration, approval: approval, transport: t, currentCredentials: { credentials })
    }

    private func reviewRecord(_ s: ProjectEditSession, _ target: ApprovedTopicReleaseReadTarget, _ journal: ApprovedTopicReviewJournal) throws -> ApprovedTopicReviewJournal.Record {
        let capture = try ApprovedTopicReviewCapture.decode(ApprovedTopicReviewSynthetic.captureFields(), topicID: 7901, observedAuditTaskID: 3301)
        let saved = try journal.begin(capture, origin: target, expected: journal.read(session: s, topicID: 7901), session: s)
        return try XCTUnwrap(saved.current)
    }

    private static let selectorKeys: Set<String> = ["topicId", "observedAuditTaskId", "observedAuditTaskVersion", "sourceConfigVersion", "snapshotHash", "requestId"]

    // MARK: review

    func testReviewSourcesIsPostWithTopicAndObservedTaskAndDecodesConfirmationGroups() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        let selection: ProjectEditJSON = .object(["memberTemplateId": .number(73),
            "source": .object(["kind": .string("MERCHANT_AI_TEMPLATE_SOURCE_V1"), "sourceId": .number(91), "sourceVersion": .number(1), "contentHash": .string(String(repeating: "a", count: 64))]),
            "merchantConfirmation": .object(["kind": .string("MERCHANT_STORE_FACTS_CONFIRMATION_V1"), "sourceId": .number(92), "sourceVersion": .number(1), "contentHash": .string(String(repeating: "b", count: 64))])])
        let choices: ProjectEditJSON = .object(["contract": .string("questify.topic-release.merchant-source-choices.v1"), "templateIdNamespace": .string("CMS_MEMBER_TEMPLATE"),
            "currentness": .string("CONFIRMED_HISTORICAL_INPUTS"), "ownerMemberId": .number(7), "topicId": .number(7901), "observedAuditTaskId": .number(3301),
            "observedAuditTaskVersion": .number(0), "sourceConfigVersion": .number(1), "approvalProof": .bool(false), "publicationAuthority": .bool(false),
            "sources": .array([.object(["memberTemplateId": .number(73), "hasOlderConfirmations": .bool(false),
                "confirmations": .array([.object(["selection": selection, "templateTitle": .string("湖滨茶馆寻香记"), "templateContentHash": .string(String(repeating: "c", count: 64)), "confirmedAtEpochMillis": .number(1700000000000)])])])])])
        t.replies = [try envelope(choices)]
        let decoded = try await reviewClient(s, t).sources(target, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/review/sources")
        let body = try releaseBody(request)
        XCTAssertEqual(body, ["topicId": .number(7901), "observedAuditTaskId": .number(3301)])
        XCTAssertEqual(decoded.ownerMemberID, 7)
        XCTAssertEqual(decoded.topicID, 7901)
        XCTAssertEqual(decoded.observedAuditTaskID, 3301)
        XCTAssertEqual(decoded.sourceConfigVersion, 1)
        XCTAssertEqual(decoded.groups.map(\.memberTemplateID), [73])
        let group = try XCTUnwrap(decoded.groups.first)
        XCTAssertFalse(group.hasOlderConfirmations)
        let choice = try XCTUnwrap(group.confirmations.first)
        XCTAssertEqual(choice.title, "湖滨茶馆寻香记")
        XCTAssertEqual(choice.confirmedAtEpochMillis, 1700000000000)
        XCTAssertEqual(choice.selection.memberTemplateID, 73)
        XCTAssertEqual(choice.selection.merchantConfirmation.sourceID, 92)
    }

    func testReviewPrepareIsPostWithTopicAndObservedTaskOnlyAndDecodesCapture() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        t.replies = [try envelope(ApprovedTopicReviewSynthetic.captureFields())]
        let capture = try await reviewClient(s, t).prepare(target, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/review/prepare")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try releaseBody(request)
        XCTAssertEqual(body, ["topicId": .number(7901), "observedAuditTaskId": .number(3301)])
        XCTAssertNil(body["sourceSelections"])
        XCTAssertEqual(capture.topicID, 7901)
        XCTAssertEqual(capture.observedAuditTaskID, 3301)
        XCTAssertEqual(capture.observedAuditTaskVersion, 0)
        XCTAssertEqual(capture.sourceConfigVersion, 1)
        XCTAssertEqual(capture.snapshotHash, String(repeating: "c", count: 64))
        XCTAssertEqual(capture.name, "Test-only current review capture")
        XCTAssertEqual(capture.categoryIDs, "7,999")
        XCTAssertEqual(capture.coverReference, "fixture://review-cover/reference-only")
        XCTAssertEqual(capture.chapters.map(\.id), [201])
        let blocks = try XCTUnwrap(capture.chapters.first).blocks
        XCTAssertEqual(blocks.map(\.type), ["text", "node"])
        let node = try XCTUnwrap(blocks.last?.node)
        XCTAssertEqual(node.templateID, 73)
        XCTAssertEqual(node.address, "Test-only captured address")
        XCTAssertEqual(node.questionText, "Test-only captured question?")
        XCTAssertTrue(node.answerPresent)
        XCTAssertNil(capture.selectedCover)
    }

    func testReviewSubmitIsPostWithTheSixSelectorKeysAndDecodesReceipt() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        let journal = ApprovedTopicReviewJournal(storage: ProjectEditMemoryStorage())
        let record = try reviewRecord(s, target, journal)
        t.replies = [try envelope(ApprovedTopicReviewSynthetic.receiptFields(command: record.command.fields))]
        let receipt = try await reviewClient(s, t).submit(record, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/review/submit")
        let body = try releaseBody(request)
        XCTAssertEqual(Set(body.keys), Self.selectorKeys)
        XCTAssertEqual(body["topicId"], .number(7901))
        XCTAssertEqual(body["requestId"], .string(record.command.requestID))
        XCTAssertEqual(body["snapshotHash"], .string(String(repeating: "c", count: 64)))
        XCTAssertEqual(receipt.topicID, 7901)
        XCTAssertEqual(receipt.auditTaskID, 4402)
        XCTAssertEqual(receipt.submittedTaskVersion, 0)
        XCTAssertEqual(receipt.submittedTaskStatus, 0)
        XCTAssertEqual(receipt.requestID, record.command.requestID)
    }

    func testReviewStatusIsPostWithReadSelectorAndDecodesTheSameReceipt() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        let journal = ApprovedTopicReviewJournal(storage: ProjectEditMemoryStorage())
        let record = try reviewRecord(s, target, journal)
        t.replies = [try envelope(ApprovedTopicReviewSynthetic.receiptFields(command: record.command.fields, taskID: 4410))]
        let receipt = try await reviewClient(s, t).status(record, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/review/status")
        let body = try releaseBody(request)
        XCTAssertEqual(body, record.command.readSelectorFields)
        XCTAssertEqual(Set(body.keys), Self.selectorKeys)
        XCTAssertEqual(receipt.auditTaskID, 4410)
        XCTAssertEqual(receipt.sourceConfigVersion, 1)
    }

    func testReviewCurrentIsPostWithReadSelectorAndDecodesObservation() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        let journal = ApprovedTopicReviewJournal(storage: ProjectEditMemoryStorage())
        let record = try reviewRecord(s, target, journal)
        let receiptJSON = ApprovedTopicReviewSynthetic.receiptFields(command: record.command.fields)
        let receipt = try ApprovedTopicReviewReceipt.decode(receiptJSON, command: record.command)
        let saved = try journal.record(receipt, expected: journal.read(session: s, topicID: 7901), session: s)
        let submitted = try XCTUnwrap(saved.current)
        t.replies = [try envelope(ApprovedTopicReviewSynthetic.observationFields(receipt: receiptJSON, status: .approved))]
        let observation = try await reviewClient(s, t).observe(submitted, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/review/current")
        let body = try releaseBody(request)
        XCTAssertEqual(body, submitted.command.readSelectorFields)
        XCTAssertEqual(observation.status, .approved)
        XCTAssertEqual(observation.auditTaskID, 4402)
        XCTAssertEqual(observation.submittedTaskVersion, 0)
        XCTAssertEqual(observation.observedTaskVersion, 1)
        XCTAssertTrue(observation.matchesSubmittedCapture)
    }

    // MARK: release

    func testReleasePrepareIsPostWithTopicAndAuditTaskAndDecodesApprovedSummary() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        t.replies = [try ApprovedTopicReleaseSyntheticSource.preparationData()]
        let prepared = try await preparationClient(s, t).prepare(target, session: s)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/approved-topic-release/v1/prepare")
        let body = try releaseBody(request)
        XCTAssertEqual(body, ["topicId": .number(7901), "auditTaskId": .number(3301)])
        XCTAssertEqual(prepared.contract, ApprovedTopicReleasePreparation.textCityContract)
        XCTAssertEqual(prepared.auditTaskVersion, 2)
        XCTAssertEqual(prepared.manifestHash, String(repeating: "a", count: 64))
        XCTAssertEqual(prepared.headRevision, 0)
        XCTAssertEqual(prepared.name, "Synthetic server-approved title")
        XCTAssertEqual(prepared.categoryIDs, "7,999")
        let node = try XCTUnwrap(prepared.chapters.first?.blocks.last?.node)
        XCTAssertEqual(node.templateCategoryID, 4)
        XCTAssertEqual(node.questionText, "Server-captured question?")
    }

    func testReleasePublishAndStatusArePostWithTheSevenCommandKeysAndDecodeReceipt() async throws {
        let s = try releaseSession(), target = try releaseTarget(s), t = ReleaseRecorder()
        t.replies = [try ApprovedTopicReleaseSyntheticSource.preparationData()]
        let prepared = try await preparationClient(s, t).prepare(target, session: s)
        let journal = ApprovedTopicReleasePublicationJournal(storage: ProjectEditMemoryStorage())
        let record = try XCTUnwrap(journal.begin(prepared, expected: journal.read(session: s, topicID: 7901), session: s).current)
        let receiptRow: ProjectEditJSON = .object(["releaseId": .number(501), "topicId": .number(7901), "sourceConfigVersion": .number(1), "auditTaskId": .number(3301),
            "auditRecordId": .number(81), "auditTaskVersion": .number(2), "schemaVersion": .number(1), "manifestHash": .string(String(repeating: "a", count: 64)),
            "auditSnapshotHash": .string(String(repeating: "c", count: 64)), "currentlyApproved": .bool(true)])
        t.replies = [try envelope(receiptRow), try envelope(receiptRow)]
        let publisher = try publicationClient(s, t)
        let published = try await publisher.publish(record, session: s)
        let checked = try await publisher.status(record, session: s)
        XCTAssertEqual(t.requests.count, 3)
        let publish = t.requests[1], status = t.requests[2]
        XCTAssertEqual(publish.httpMethod, "POST")
        XCTAssertEqual(publish.url?.path, "/api/approved-topic-release/v1/publish")
        XCTAssertEqual(status.httpMethod, "POST")
        XCTAssertEqual(status.url?.path, "/api/approved-topic-release/v1/status")
        let publishBody = try releaseBody(publish)
        XCTAssertEqual(Set(publishBody.keys), ["topicId", "auditTaskId", "auditTaskVersion", "auditSnapshotHash", "expectedHeadRevision", "expectedManifestHash", "requestId"])
        XCTAssertEqual(publishBody["expectedHeadRevision"], .number(0))
        XCTAssertEqual(publishBody["expectedManifestHash"], .string(String(repeating: "a", count: 64)))
        let statusBody = try releaseBody(status)
        XCTAssertEqual(statusBody, publishBody)
        XCTAssertEqual(published.releaseID, 501)
        XCTAssertEqual(published.auditRecordID, 81)
        XCTAssertTrue(published.currentlyApproved)
        XCTAssertEqual(checked, published)
    }
}
