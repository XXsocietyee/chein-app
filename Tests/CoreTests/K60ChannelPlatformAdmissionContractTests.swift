import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for the admission request receipt `api/channel-platform/admission/requests/{requestId}`,
/// read by `ChannelAdmissionGovernanceClient.recover` after a join / cancel / review / leave / pause / revoke
/// whose outcome was lost. Bare GET, no query, no body; the row must echo the original request id.
final class K60ChannelPlatformAdmissionContractTests: XCTestCase {
    private final class K60ChannelPlatformAdmissionRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return replies.isEmpty ? (Data("{\"code\":200}".utf8), 200) : replies.removeFirst()
        }
    }

    private func k60AdmissionClient(_ recorder: K60ChannelPlatformAdmissionRecorder) throws -> ChannelAdmissionGovernanceClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://admission-k60.test/")!)
        let identity = try ChannelAccount4Identity(accountID: 101, epoch: 1)
        let admission = try ChannelRulesAdmission(identity: identity, consentedVersion: 3)
        return try ChannelAdmissionGovernanceClient(configuration: configuration, transport: recorder, token: "k60-admission-token", admission: admission)
    }

    func testAdmissionReceiptIsBareGetOnRequestIDAndDecodesAppliedRow() async throws {
        let recorder = K60ChannelPlatformAdmissionRecorder()
        recorder.replies = [(Data(#"{"code":200,"msg":"ok","data":{"request_id":"join-k60-0001","state":"APPLIED","operation":"SUBMIT","result":{"application_id":"5501","status":0,"guild_kind":2,"guild_id":"88"},"created_at":"2026-11-28 10:00:00"}}"#.utf8), 200)]
        let row = try await k60AdmissionClient(recorder).recover(requestID: "join-k60-0001")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/channel-platform/admission/requests/join-k60-0001")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-admission-token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(row["request_id"] as? String, "join-k60-0001")
        XCTAssertEqual(row["state"] as? String, "APPLIED")
        XCTAssertEqual(row["operation"] as? String, "SUBMIT")
        let result = try XCTUnwrap(row["result"] as? [String: Any])
        XCTAssertEqual(result["application_id"] as? String, "5501")
        XCTAssertEqual(result["status"] as? Int, 0)
        XCTAssertEqual(result["guild_kind"] as? Int, 2)
        XCTAssertEqual(result["guild_id"] as? String, "88")
    }

    func testAdmissionReceiptForAnotherRequestIDIsRejected() async throws {
        let recorder = K60ChannelPlatformAdmissionRecorder()
        recorder.replies = [(Data(#"{"code":200,"data":{"request_id":"join-k60-0002","state":"APPLIED"}}"#.utf8), 200)]
        do {
            _ = try await k60AdmissionClient(recorder).recover(requestID: "join-k60-0001")
            XCTFail("a receipt for another request must not settle this one")
        } catch ChannelAuthorizationError.invalidCatalog {}
        XCTAssertEqual(recorder.requests.count, 1)
    }

    func testAdmissionUnknownReceiptMustNotCarryOperationOrResult() async throws {
        let recorder = K60ChannelPlatformAdmissionRecorder()
        recorder.replies = [(Data(#"{"code":200,"data":{"request_id":"join-k60-0001","state":"UNKNOWN","operation":"SUBMIT"}}"#.utf8), 200)]
        do {
            _ = try await k60AdmissionClient(recorder).recover(requestID: "join-k60-0001")
            XCTFail("UNKNOWN with an operation is malformed")
        } catch ChannelAuthorizationError.invalidCatalog {}
    }

    func testAdmissionReceiptWithPathCharactersIsNotSent() async throws {
        let recorder = K60ChannelPlatformAdmissionRecorder()
        do {
            _ = try await k60AdmissionClient(recorder).recover(requestID: "join/../k60")
            XCTFail("a request id with a slash must not be sent")
        } catch ChannelAuthorizationError.invalidCatalog {}
        XCTAssertTrue(recorder.requests.isEmpty)
    }
}
