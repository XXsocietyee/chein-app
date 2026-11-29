import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the versioned content drafts (receipt `docs/release/receipts/k60-contracts-r3.md`,
/// slice 12): `api/content-draft/{save,restore,list,delete}` through the real `ContentDraftService` and
/// `ContentDraftCoordinator`, plus the cataloged `publish` path that has no Core sender. Synthetic host and token only.
@MainActor final class K60ContentDraftContractTests: XCTestCase {
    private struct DraftPayload: Codable, Equatable { let title: String }
    private let draftBaseURL = URL(string: "https://drafts.example.test/")!

    private final class DraftJournal: ContentDraftSecureJournal {
        let scope: ContentDraftJournalScope
        var value: ContentDraftPending? { didSet { revision += 1 } }
        private var revision: UInt8 = 0
        private var snapshot: ContentDraftJournalSnapshot? { value.map { .init(value: $0, generation: Data(repeating: revision, count: 32)) } }
        init(_ context: RuntimeDependencyContext, _ identity: ContentDraftIdentity) { scope = .init(context: context, identity: identity) }
        func read() throws -> ContentDraftJournalSnapshot? { snapshot }
        func insert(_ value: ContentDraftPending) throws -> ContentDraftJournalSnapshot {
            guard self.value == nil || self.value == value else { throw ContentDraftIssue.storageUnavailable }
            if self.value == nil { self.value = value }; return snapshot!
        }
        func replace(_ old: ContentDraftJournalSnapshot, with new: ContentDraftPending) throws -> ContentDraftJournalSnapshot {
            guard snapshot == old, old.value.mutation == new.mutation else { throw ContentDraftIssue.storageUnavailable }
            value = new; return snapshot!
        }
        func clear(matching value: ContentDraftJournalSnapshot) throws {
            guard snapshot == value else { throw ContentDraftIssue.storageUnavailable }; self.value = nil
        }
    }

    private func draftContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: draftBaseURL, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "k60-draft-realm", token: "synthetic-draft-token"))
    }

    private func draftIdentity() throws -> ContentDraftIdentity {
        try .init(ownerMemberID: 7, businessType: .topic, clientDraftKey: "k60-topic-draft", scope: .personal)
    }

    private func draftService(_ t: ContentDraftRecordingTransport, _ lease: ContentDraftSessionLease) throws -> ContentDraftService {
        let grant = try ContentDraftRouteGrant(context: lease.context, ownerMemberID: 7, scope: .personal,
            routes: Set(ContentDraftRoute.allCases), expiresAt: Date(timeIntervalSince1970: 10_000))
        return ContentDraftService(api: try APIConfiguration(baseURL: draftBaseURL), transport: t, lease: lease,
            grant: grant, now: { Date(timeIntervalSince1970: 100) })
    }

    private func draftRow(id: Int64 = 19, version: Int64 = 1, payload: String = "{\"title\":\"外滩夜游草稿\"}",
                          status: String = "DRAFT", updateTime: String? = nil) -> [String: Any] {
        var row: [String: Any] = ["id": id, "ownerMemberId": 7, "businessType": "TOPIC", "clientDraftKey": "k60-topic-draft",
            "payloadJson": payload, "payloadHash": ContentDraftRecord.hash(payload), "status": status,
            "version": version, "updatedByDevice": "k60-device"]
        if let updateTime { row["updateTime"] = updateTime }
        return row
    }

    private func draftReply(_ t: ContentDraftRecordingTransport, _ data: Any) throws {
        t.response = (try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "操作成功", "data": data]), 200)
    }

    private func draftFormBody(_ request: URLRequest) throws -> String {
        String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
    }

    private func draftJSONBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testListIsPostFormWithScopeAndBusinessTypeAndDecodesDraftRowWithUpdateTime() async throws {
        let c = try draftContext(), t = ContentDraftRecordingTransport()
        let lease = ContentDraftSessionLease(context: c, current: { c })
        try draftReply(t, [draftRow(updateTime: "2026-11-28 21:05:00")])
        let rows = try await draftService(t, lease).list(type: .topic)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/content-draft/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-draft-token")
        let form = try draftFormBody(request)
        XCTAssertEqual(form, "business_type=TOPIC&scope=")
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].id, 19)
        XCTAssertEqual(rows[0].businessType, .topic)
        XCTAssertEqual(rows[0].clientDraftKey, "k60-topic-draft")
        XCTAssertEqual(rows[0].payloadJson, "{\"title\":\"外滩夜游草稿\"}")
        XCTAssertEqual(rows[0].status, .draft)
        XCTAssertEqual(rows[0].version, 1)
        XCTAssertEqual(rows[0].updateTime?.display, "2026-11-28 21:05:00")
    }

    func testRestoreIsPostFormWithDraftIDAndScopeAndDecodesRecord() async throws {
        let c = try draftContext(), t = ContentDraftRecordingTransport()
        let lease = ContentDraftSessionLease(context: c, current: { c })
        try draftReply(t, draftRow(version: 4))
        let record = try await draftService(t, lease).restore(id: 19, identity: try draftIdentity())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/content-draft/restore")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        let form = try draftFormBody(request)
        XCTAssertEqual(form, "draft_id=19&scope=")
        XCTAssertEqual(record.id, 19)
        XCTAssertEqual(record.version, 4)
        XCTAssertEqual(record.ownerMemberId, 7)
        XCTAssertEqual(record.updatedByDevice, "k60-device")
    }

    func testSaveThenDeleteArePostJSONWithExactKeysThroughTheCoordinator() async throws {
        let c = try draftContext(), i = try draftIdentity(), t = ContentDraftRecordingTransport()
        let lease = ContentDraftSessionLease(context: c, current: { c })
        let model = ContentDraftCoordinator<DraftPayload>(identity: i, service: try draftService(t, lease), lease: lease, journal: DraftJournal(c, i))
        await model.initialize()
        try draftReply(t, draftRow())
        model.prepareSave(.init(title: "外滩夜游草稿"), subjectID: nil, deviceID: "k60-device")
        await model.confirm()
        XCTAssertEqual(model.phase, .ready)
        let save = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(save.httpMethod, "POST")
        XCTAssertEqual(save.url?.path, "/api/content-draft/save")
        XCTAssertEqual(save.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let saveBody = try draftJSONBody(save)
        XCTAssertEqual(Set(saveBody.keys), ["businessType", "clientDraftKey", "payloadJson", "expectedVersion", "deviceId", "scope"])
        XCTAssertEqual(saveBody["businessType"] as? String, "TOPIC")
        XCTAssertEqual(saveBody["clientDraftKey"] as? String, "k60-topic-draft")
        XCTAssertEqual(saveBody["expectedVersion"] as? Int, 0)
        XCTAssertEqual(saveBody["deviceId"] as? String, "k60-device")
        XCTAssertNil(saveBody["ownerMemberId"])

        try draftReply(t, draftRow(version: 2, status: "DELETED"))
        model.prepareDelete()
        await model.confirm()
        XCTAssertEqual(model.phase, .deleted)
        let delete = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(delete.httpMethod, "POST")
        XCTAssertEqual(delete.url?.path, "/api/content-draft/delete")
        let deleteBody = try draftJSONBody(delete)
        XCTAssertEqual(Set(deleteBody.keys), ["id", "expectedVersion", "scope"])
        XCTAssertEqual(deleteBody["id"] as? Int, 19)
        XCTAssertEqual(deleteBody["expectedVersion"] as? Int, 1)
    }

    func testPublishIsCatalogedButHasNoCoreRoute() {
        let paths = ContentDraftRoute.allCases.map(\.path)
        XCTAssertEqual(Set(paths), ["api/content-draft/save", "api/content-draft/restore", "api/content-draft/list", "api/content-draft/delete"])
        XCTAssertFalse(paths.contains("api/content-draft/publish"))
    }
}
