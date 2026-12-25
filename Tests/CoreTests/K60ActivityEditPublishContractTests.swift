import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor private final class K60ActivityEditStorage: ProjectEditDataStorage {
    var values: [String: Data] = [:]
    func read(_ key: String) throws -> Data? { values[key] }
    func write(_ data: Data, key: String) throws { values[key] = data }
    func remove(_ key: String) throws { values[key] = nil }
}

@MainActor private final class K60ActivityEditJournal: OperationPendingJournal {
    var value: OperationPendingRecord?
    func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? {
        value.flatMap { $0.ownerKey == ownerKey && $0.targetKey == targetKey ? $0 : nil }
    }
    func write(_ record: OperationPendingRecord) throws { value = record }
    func clear(_ record: OperationPendingRecord) throws { value = nil }
}

@MainActor private final class K60ActivityEditRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var writeReply = "{\"code\":200,\"msg\":\"修改成功\"}"
    var info: [String: ProjectEditJSON] = ["id": .number(41), "memberId": .number(7), "timeLocationLocked": .bool(false),
        "name": .string("外滩夜游"), "description": .string("沿江走一圈"), "imgUrl": .string("https://cdn.example.test/c.png"),
        "imgArr": .string("https://cdn.example.test/c.png;https://cdn.example.test/d.png"), "categoryIds": .string("3,8"),
        "addressName": .string("外滩"), "address": .string("中山东一路"), "longitude": .string("121.490000"), "latitude": .string("31.2400"),
        "startDate": .string("2030-01-01 09:00:00"), "endDate": .string("2030-01-01 18:00:00"), "templateId": .number(11),
        "omsTicketList": .array([.object(["id": .number(81), "price": .number(5), "totalInventory": .number(7)])])]
    var reads: [URLRequest] { requests.filter { $0.url?.path == "/api/activity/info" } }
    var writes: [URLRequest] { requests.filter { $0.url?.path == "/api/activity/update" } }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        if request.url?.path == "/api/activity/info" {
            return (try JSONEncoder().encode(["code": ProjectEditJSON.number(200), "data": .object(info)]), 200)
        }
        return (Data(writeReply.utf8), 200)
    }
}

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 25):
/// `api/activity/update` (MP 我的项目 → 编辑, `ActivityEditingService`: `api/activity/info` preflight, then a JSON
/// update of the reviewed fields only) and `api/activity/publish` (MP `pages/publish` activity submit; the native
/// app wraps the same fields in `api/activity/create-requests/submit`, so the logical body is pinned here and the
/// wrapper is pinned in `K60ActivityCreateRequestContractTests`). Synthetic host and token.
@MainActor final class K60ActivityEditPublishContractTests: XCTestCase {
    private let editConfiguration = try! APIConfiguration(baseURL: URL(string: "https://activity.example.test")!)
    private let editSession = PublishingSession(namespace: "k60-activity-edit", accountID: 7, epoch: UUID(), role: "club", region: .china)

    private func editService(_ t: K60ActivityEditRecorder, approved: Bool = true) throws -> ActivityEditingService {
        let credential = try PublishingCredentials(session: editSession, token: "synthetic-activity-token")
        var grants = ActivityEditingGrants()
        if approved {
            grants = ActivityEditingGrants(
                read: try OperationEndpointApproval(baseURL: editConfiguration.baseURL, namespace: editSession.namespace, accountID: 7,
                                                    paths: [ActivityEditingService.readPath]),
                update: try OperationEndpointApproval(baseURL: editConfiguration.baseURL, namespace: editSession.namespace, accountID: 7,
                                                      paths: [ActivityEditingService.updatePath]))
        }
        let store = ActivityEditingDraftStore(storage: K60ActivityEditStorage(), journal: K60ActivityEditJournal())
        return ActivityEditingService(configuration: editConfiguration, transport: t, grants: grants, drafts: store,
                                      credentials: { credential })
    }

    // MARK: api/activity/update

    func testActivityUpdateIsJSONPostWithIDAndEditableFieldsAfterInfoPreflight() async throws {
        let t = K60ActivityEditRecorder()
        let service = try editService(t)
        let snapshot = try await service.load(id: 41, session: editSession)
        XCTAssertEqual(snapshot.id, 41)
        XCTAssertEqual(snapshot.ownerID, 7)
        XCTAssertFalse(snapshot.timeLocationLocked)
        XCTAssertEqual(snapshot.text(.name), "外滩夜游")
        XCTAssertEqual(snapshot.text(.addressName), "外滩")
        var draft = ActivityEditingDraft(source: snapshot)
        draft.set(.name, "外滩夜游·秋")
        let review = try await service.prepare(draft, session: editSession)
        let outcome = await service.submit(review)
        XCTAssertEqual(outcome, .acknowledged)
        XCTAssertEqual(t.writes.count, 1)
        let read = try XCTUnwrap(t.reads.first)
        XCTAssertEqual(read.httpMethod, "POST")
        XCTAssertTrue(read.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let write = try XCTUnwrap(t.writes.first)
        XCTAssertEqual(write.httpMethod, "POST")
        XCTAssertNil(write.url?.query)
        XCTAssertEqual(write.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(write.value(forHTTPHeaderField: "Authorization"), "synthetic-activity-token")
        let body = try JSONDecoder().decode([String: ProjectEditJSON].self, from: XCTUnwrap(write.httpBody))
        // Untouched pictures are left out (QA-468): the server keeps what it has.
        let expectedKeys = Set(ActivityEditingField.allCases.map(\.rawValue) + ["id"]).subtracting(["imgUrl", "imgArr"])
        XCTAssertEqual(Set(body.keys), expectedKeys)
        XCTAssertEqual(body["id"], .number(41))
        XCTAssertEqual(body["name"], .string("外滩夜游·秋"))
        XCTAssertEqual(body["categoryIds"], .string("3,8"))
        XCTAssertEqual(body["templateId"], .number(11))
        XCTAssertNil(body["omsTicketList"])
        XCTAssertNil(body["memberId"])
        XCTAssertNil(body["scope"])
    }

    func testActivityUpdateRejectionKeepsServerSentence() async throws {
        let t = K60ActivityEditRecorder()
        t.writeReply = "{\"code\":409,\"msg\":\"活动已开始，不能修改\"}"
        let service = try editService(t)
        let snapshot = try await service.load(id: 41, session: editSession)
        var draft = ActivityEditingDraft(source: snapshot)
        draft.set(.description, "改一下介绍")
        let review = try await service.prepare(draft, session: editSession)
        let outcome = await service.submit(review)
        XCTAssertEqual(outcome, .rejected("活动已开始，不能修改"))
    }

    func testActivityUpdateWithoutGrantsSendsNothing() async throws {
        let t = K60ActivityEditRecorder()
        let service = try editService(t, approved: false)
        XCTAssertFalse(service.canRead)
        XCTAssertFalse(service.canUpdate)
        do {
            _ = try await service.load(id: 41, session: editSession)
            XCTFail("an unapproved read must not be sent")
        } catch {}
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/activity/publish

    func testActivityPublishRequestIsJSONWithMPFieldsAndTicketShape() throws {
        var draft = ActivityPublishDraft()
        draft.name = " 外滩夜游 "
        draft.description = "沿江走一圈"
        draft.coverURL = "https://cdn.example.test/c.png"
        draft.addressName = "外滩"
        draft.place = try PublishingPlace(id: "poi-1", name: "外滩", address: "中山东一路", latitude: 31.24, longitude: 121.49)
        draft.start = "2030-01-01 09:00"
        draft.end = "2030-01-01 18:00"
        draft.playTemplateID = AuthoringPlayTemplateID(rawValue: 11)
        draft.categoryIDs = [3, 8]
        draft.collaboratorMemberIDs = [21]
        var ticket = ActivityPublishTicket()
        ticket.name = "成人票"
        ticket.price = "39.9"
        ticket.stock = "20"
        draft.tickets = [ticket]
        let request = try PublishingContracts.activity(draft)
        XCTAssertEqual(request.path, "api/activity/publish")
        XCTAssertEqual(request.encoding, .json)
        XCTAssertEqual(Set(request.fields.keys), ["name", "description", "imgUrl", "imgArr", "addressName", "startDate", "endDate",
                                                   "templateId", "categoryIds", "tickets", "collaborators", "address", "longitude", "latitude"])
        XCTAssertEqual(request.fields["name"], .string("外滩夜游"))
        XCTAssertEqual(request.fields["imgArr"], .string("https://cdn.example.test/c.png"))
        XCTAssertEqual(request.fields["startDate"], .string("2030-01-01 09:00:00"))
        XCTAssertEqual(request.fields["endDate"], .string("2030-01-01 18:00:00"))
        XCTAssertEqual(request.fields["templateId"], .number(11))
        XCTAssertEqual(request.fields["categoryIds"], .string("3,8"))
        XCTAssertEqual(request.fields["collaborators"], .array([.number(21)]))
        XCTAssertEqual(request.fields["address"], .string("中山东一路"))
        guard case .array(let tickets)? = request.fields["tickets"], case .object(let first)? = tickets.first else {
            return XCTFail("tickets must be an array of objects")
        }
        XCTAssertEqual(tickets.count, 1)
        XCTAssertEqual(Set(first.keys), ["name", "price", "totalStock", "startTime", "endTime"])
        XCTAssertEqual(first["name"], .string("成人票"))
        XCTAssertEqual(first["totalStock"], .number(20))
        XCTAssertEqual(first["startTime"], .string("2030-01-01 09:00:00"))
        XCTAssertEqual(first["endTime"], .string("2030-01-01 18:00:00"))
    }

    func testActivityPublishWithoutTicketsOrTemplateIsRefusedBeforeAnyRequest() throws {
        var draft = ActivityPublishDraft()
        draft.name = "外滩夜游"
        draft.description = "沿江走一圈"
        draft.coverURL = "https://cdn.example.test/c.png"
        draft.addressName = "外滩"
        draft.start = "2030-01-01 09:00"
        draft.end = "2030-01-01 18:00"
        draft.categoryIDs = [3]
        XCTAssertThrowsError(try PublishingContracts.activity(draft))
        draft.playTemplateID = AuthoringPlayTemplateID(rawValue: 11)
        XCTAssertThrowsError(try PublishingContracts.activity(draft))
    }
}
