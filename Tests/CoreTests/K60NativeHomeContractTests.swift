import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, k60-contracts-c slice 13: private home point (`api/native/home`)
/// driven through the real `PrivateHomeService` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// One path, three methods: GET snapshot, PUT save, DELETE clear. Writes stay behind `enabled`.
/// No secrets: hosts are `*.example.test`, tokens are dummy strings.
@MainActor private final class K60NativeHomeWire: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = ""
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(reply.utf8), 200)
    }
}

@MainActor final class K60NativeHomeContractTests: XCTestCase {
    private func owner() throws -> PlayExperienceSession {
        try PlayExperienceSession(accountID: 17, epoch: 3, namespace: "k60-home", token: "test-token")
    }

    private func service(_ wire: K60NativeHomeWire, enabled: Bool = true) throws -> PrivateHomeService {
        let session = try owner()
        return PrivateHomeService(api: try APIConfiguration(baseURL: URL(string: "https://home.example.test/")!),
            transport: wire, owner: session, enabled: enabled, current: { session })
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        return Set(object.keys)
    }

    func testGetHasNoQueryOrBodyAndDecodesActiveSnapshot() async throws {
        let wire = K60NativeHomeWire()
        wire.reply = #"{"code":200,"msg":"ok","data":{"version":3,"status":"ACTIVE","changedAt":1764300000000,"effectiveAt":1764300000000,"label":"家","latitude":31.2304,"longitude":121.4737,"datum":"WGS84"}}"#
        let snapshot = try await service(wire).load()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/native/home")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(snapshot.version, 3)
        XCTAssertEqual(snapshot.status, .active)
        XCTAssertEqual(snapshot.changedAt, 1764300000000)
        XCTAssertEqual(snapshot.effectiveAt, 1764300000000)
        XCTAssertEqual(snapshot.label, "家")
        XCTAssertEqual(snapshot.latitude, Decimal(string: "31.2304"))
        XCTAssertEqual(snapshot.longitude, Decimal(string: "121.4737"))
        XCTAssertEqual(snapshot.datum, "WGS84")
    }

    func testGetDecodesDeletedSnapshotWithoutPoint() async throws {
        let wire = K60NativeHomeWire()
        wire.reply = #"{"code":200,"data":{"version":4,"status":"DELETED"}}"#
        let snapshot = try await service(wire).load()
        XCTAssertEqual(snapshot.status, .deleted)
        XCTAssertEqual(snapshot.version, 4)
        XCTAssertNil(snapshot.label)
        XCTAssertNil(snapshot.latitude)
    }

    func testSaveIsPutWithExactBodyAndDecodesSavedReceipt() async throws {
        let wire = K60NativeHomeWire()
        wire.reply = #"{"code":200,"data":{"requestId":"k60-home-save","decision":"SAVED","version":4}}"#
        let point = try PrivateHomePoint.parse(latitude: "31.2304", longitude: "121.4737")
        let mutation = try PrivateHomeMutation(requestId: "k60-home-save", expectedVersion: 3, label: "家", point: point)
        let receipt = try await service(wire).mutate(mutation)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/api/native/home")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["requestId", "expectedVersion", "label", "latitude", "longitude", "datum"])
        XCTAssertEqual(receipt.requestId, "k60-home-save")
        XCTAssertEqual(receipt.decision, .saved)
        XCTAssertEqual(receipt.version, 4)
    }

    func testCooldownReceiptKeepsTheVersion() async throws {
        let wire = K60NativeHomeWire()
        wire.reply = #"{"code":200,"data":{"requestId":"k60-home-cool","decision":"HOME_CHANGE_COOLDOWN","version":3}}"#
        let point = try PrivateHomePoint.parse(latitude: "31.2304", longitude: "121.4737")
        let mutation = try PrivateHomeMutation(requestId: "k60-home-cool", expectedVersion: 3, label: "家", point: point)
        let receipt = try await service(wire).mutate(mutation)
        XCTAssertEqual(receipt.decision, .cooldown)
        XCTAssertEqual(receipt.version, 3)
    }

    func testDeleteIsDeleteWithRequestIDAndVersionOnly() async throws {
        let wire = K60NativeHomeWire()
        wire.reply = #"{"code":200,"data":{"requestId":"k60-home-delete","decision":"DELETED","version":4}}"#
        let mutation = try PrivateHomeMutation(requestId: "k60-home-delete", expectedVersion: 3)
        let receipt = try await service(wire).mutate(mutation)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/api/native/home")
        XCTAssertEqual(try bodyKeys(request), ["requestId", "expectedVersion"])
        XCTAssertEqual(receipt.decision, .deleted)
    }

    func testDisabledServiceSendsNothing() async throws {
        let wire = K60NativeHomeWire()
        do {
            _ = try await service(wire, enabled: false).load()
            XCTFail("The private home read is off by default")
        } catch {}
        XCTAssertTrue(wire.requests.isEmpty)
    }
}
