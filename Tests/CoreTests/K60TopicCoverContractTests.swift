import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/topic/cover/selection` and `api/topic/cover/selection/status`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`). Drives the real `OwnedTopicCoverClient`
/// through a recording transport; pins method, JSON body names and the decoded selection receipt.
@MainActor final class K60TopicCoverContractTests: XCTestCase {
    private final class CoverRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
        func envelope(_ value: ProjectEditJSON) throws { reply = try JSONEncoder().encode(["code": ProjectEditJSON.number(200), "data": value]) }
    }

    private let coverAssetID = "11111111-1111-4111-8111-111111111111"
    private let coverSourceVersion = "22222222-2222-4222-8222-222222222222"
    private let coverHash = String(repeating: "b", count: 64)
    private let coverRequestID = UUID(uuidString: "33333333-3333-4333-8333-333333333333")!

    private func coverAssetFields() -> ProjectEditJSON {
        .object(["kind": .string("OWNED_TOPIC_COVER_V1"), "id": .string(coverAssetID), "assetId": .string(coverAssetID),
                 "sourceVersion": .string(coverSourceVersion), "contentHash": .string(coverHash),
                 "owner": .number(7), "ownerMemberId": .number(7), "policyVersion": .string("OWNED_TOPIC_COVER_V1")])
    }

    private func coverCurrentFields() -> ProjectEditJSON {
        .object(["topicId": .number(101), "topicConfigVersion": .number(4), "selectionVersion": .number(0), "contentSlotId": .number(51),
                 "selectedAtConfigVersion": .null, "selectionState": .string("NONE"), "assetAvailability": .string("NONE"), "display": .null])
    }

    private func coverReceiptFields() -> ProjectEditJSON {
        .object(["topicId": .number(101), "topicConfigVersion": .number(5), "selectionVersion": .number(1), "contentSlotId": .number(51),
                 "cover": coverAssetFields()])
    }

    private func coverClient(_ t: CoverRecorder, session: ProjectEditSession) throws -> OwnedTopicCoverClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://cover.test")!)
        let approval = try OwnedTopicCoverApproval(baseURL: configuration.baseURL, namespace: session.storageNamespace, accountID: 7,
                                                   operations: [.readCurrent, .select, .status])
        return OwnedTopicCoverClient(configuration: configuration, approval: approval, jsonTransport: t, imageTransport: t,
                                     currentCredentials: { try? OwnedTopicCoverCredentials(session: session, token: "test-token") },
                                     currentApproval: { approval })
    }

    private func coverCommand(_ client: OwnedTopicCoverClient, _ t: CoverRecorder, session: ProjectEditSession) async throws -> OwnedTopicCoverSelectionCommand {
        try t.envelope(coverCurrentFields())
        let current = try await client.current(topicID: 101, session: session)
        let asset = try OwnedTopicCoverAsset.decode(coverAssetFields(), owner: 7)
        t.requests.removeAll()
        return OwnedTopicCoverSelectionCommand(current: current, asset: asset, requestID: coverRequestID)
    }

    private func coverBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private let coverBodyKeys: Set<String> = ["topicId", "expectedConfigVersion", "expectedSelectionVersion", "expectedContentSlotId",
                                              "requestId", "assetId", "sourceVersion", "contentHash"]

    func testSelectionIsJSONPostWithCASFieldsAndDecodesReceipt() async throws {
        let session = try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "k60-cover")
        let t = CoverRecorder()
        let client = try coverClient(t, session: session)
        let command = try await coverCommand(client, t, session: session)
        try t.envelope(coverReceiptFields())
        let receipt = try await client.select(command, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/cover/selection")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let body = try coverBody(request)
        XCTAssertEqual(Set(body.keys), coverBodyKeys)
        XCTAssertEqual((body["topicId"] as? NSNumber)?.intValue, 101)
        XCTAssertEqual((body["expectedConfigVersion"] as? NSNumber)?.intValue, 4)
        XCTAssertEqual((body["expectedSelectionVersion"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((body["expectedContentSlotId"] as? NSNumber)?.intValue, 51)
        XCTAssertEqual(body["requestId"] as? String, coverRequestID.uuidString)
        XCTAssertEqual(body["assetId"] as? String, coverAssetID)
        XCTAssertEqual(body["contentHash"] as? String, coverHash)
        XCTAssertEqual(receipt.topicID, 101)
        XCTAssertEqual(receipt.configVersion, 5)
        XCTAssertEqual(receipt.selectionVersion, 1)
        XCTAssertEqual(receipt.contentSlotID, 51)
        XCTAssertEqual(receipt.asset.assetID, coverAssetID)
        XCTAssertEqual(receipt.asset.sourceVersion, coverSourceVersion)
        XCTAssertEqual(receipt.asset.ownerMemberID, 7)
    }

    func testSelectionStatusIsJSONPostWithSameCASFieldsAndDecodesReceipt() async throws {
        let session = try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "k60-cover")
        let t = CoverRecorder()
        let client = try coverClient(t, session: session)
        let command = try await coverCommand(client, t, session: session)
        try t.envelope(coverReceiptFields())
        let receipt = try await client.status(command, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/cover/selection/status")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try coverBody(request)
        XCTAssertEqual(Set(body.keys), coverBodyKeys)
        XCTAssertEqual(body["sourceVersion"] as? String, coverSourceVersion)
        XCTAssertEqual(receipt.configVersion, 5)
        XCTAssertEqual(receipt.selectionVersion, 1)
        XCTAssertEqual(receipt.asset.contentHash, coverHash)
    }
}
