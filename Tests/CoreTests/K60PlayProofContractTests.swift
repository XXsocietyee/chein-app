import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// Store-day recorder: the offline-harness marker lets the real `PlayStoreDayService` dispatch without a release gate.
private final class K60StoreDayRecorder: PlayStoreDayOfflineTransport, @unchecked Sendable {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        if let reply = replies[path] { return (Data(reply.utf8), 200) }
        return (Data(#"{"code":404,"msg":"missing"}"#.utf8), 404)
    }
}

/// K60-B API contract pins for the basic play proofs (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 21):
/// `api/play/answer` (route player and store day), `api/play/arrive`, `api/play/checkin`, `api/play/photo`.
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the body part names and the fields decoded from a realistic fixture.
@MainActor final class K60PlayProofContractTests: XCTestCase {
    private final class ProofRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            if let reply = replies[path] { return (Data(reply.utf8), 200) }
            return (Data(#"{"code":404,"msg":"missing"}"#.utf8), 404)
        }
    }

    private let proofBase = URL(string: "https://proof.test/")!
    private let proofContext = #"{"code":200,"msg":"ok","data":{"routeSessionId":"993803","expectedRouteVersion":4}}"#
    private let proofNodes = #"{"topicId":71,"topicName":"Bund night walk","mode":1,"playable":true,"total":3,"doneCount":1,"nodes":[{"nodeId":7,"done":false,"validationMethod":1,"question":"Which year is carved above the clock?"},{"nodeId":8,"done":false,"locked":true}]}"#

    private func proofPartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func proofPart(_ request: URLRequest, _ field: String) -> Bool {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("name=\"" + field + "\"")
    }

    private func proofQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func storeDay(_ t: K60StoreDayRecorder) throws -> PlayStoreDayService {
        let session = try PlayStoreDaySession(accountID: 9001, epoch: 1, token: "test-token")
        return PlayStoreDayService(configuration: try APIConfiguration(baseURL: proofBase), transport: t, market: .china,
                                   execution: .injectedOfflineHarness, readsEnabled: true, currentSession: { session })
    }

    // MARK: api/play/answer (route player, PlayService)

    func testRouteAnswerIsMultipartPostWithScopeNodeAnswerAndRunIdentityAndDecodesReceipt() async throws {
        let t = ProofRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/answer"] = #"{"code":200,"msg":"ok","data":{"nodeId":7,"firstTime":true,"done":2,"total":3,"completed":false,"xp":20,"puzzleScore":15}}"#
        let snapshot = try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self, from: Data(proofNodes.utf8)))
        let service = PlayService(configuration: try APIConfiguration(baseURL: proofBase), transport: t)
        let receipt = try await service.answer(snapshot: snapshot, nodeID: 7, answer: "1893", token: "test-token")
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/play/action-context", "/api/play/answer"])
        let context = t.requests[0]
        XCTAssertEqual(context.httpMethod, "GET")
        XCTAssertEqual(proofQueryNames(context), ["topicId", "nodeId"])
        let request = t.requests[1]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        XCTAssertEqual(try proofPartNames(request), ["topicId", "nodeId", "answer", "routeActionId", "expectedRouteVersion", "routeSessionId"])
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"answer\"\r\n\r\n1893\r\n"))
        XCTAssertTrue(body.contains("name=\"routeSessionId\"\r\n\r\n993803\r\n"))
        XCTAssertEqual(receipt.nodeID, 7)
        XCTAssertEqual(receipt.firstTime, true)
        XCTAssertEqual(receipt.doneCount, 2)
        XCTAssertEqual(receipt.total, 3)
        XCTAssertEqual(receipt.completed, false)
        XCTAssertEqual(receipt.xp, 20)
        XCTAssertEqual(receipt.puzzleScore, 15)
    }

    // MARK: Store day (pages/play/merchant): answer, checkin, photo, arrive

    func testStoreDayAnswerIsMultipartPostWithTrimmedAnswerAndRunIdentity() async throws {
        let t = K60StoreDayRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/answer"] = #"{"code":200,"msg":"回答正确","data":{"nodeId":701,"done":true,"xp":10}}"#
        let service = try storeDay(t)
        let outcome = await service.answer(scope: .activity(41), nodeID: 701, answer: "  lantern  ")
        XCTAssertEqual(t.requests.count, 2)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/answer")
        XCTAssertEqual(try proofPartNames(request), ["activityId", "nodeId", "answer", "routeActionId", "expectedRouteVersion", "routeSessionId"])
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("name=\"answer\"\r\n\r\nlantern\r\n"))
        guard case .confirmed(let message, let data) = outcome else { return XCTFail("expected a confirmed answer") }
        XCTAssertEqual(message, "回答正确")
        XCTAssertEqual(data["nodeId"].integer, 701)
        XCTAssertEqual(data["done"].bool, true)
    }

    func testStoreDayCheckinIsMultipartPostWithNodeAndTrimmedCodeAndDecodesArrival() async throws {
        let t = K60StoreDayRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/checkin"] = #"{"code":200,"msg":"打卡成功","data":{"nodeId":701,"arrived":true,"merchantId":81,"question":"店招上的年份？"}}"#
        let service = try storeDay(t)
        let outcome = await service.checkin(scope: .activity(41), nodeID: 701, code: " qr-701 ")
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/checkin")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try proofPartNames(request), ["activityId", "nodeId", "code", "routeActionId", "expectedRouteVersion", "routeSessionId"])
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("name=\"code\"\r\n\r\nqr-701\r\n"))
        guard case .confirmed(_, let data) = outcome else { return XCTFail("expected a confirmed checkin") }
        XCTAssertEqual(data["arrived"].bool, true)
        XCTAssertEqual(data["merchantId"].integer, 81)
        XCTAssertEqual(data["question"].text, "店招上的年份？")
    }

    func testStoreDayPhotoIsMultipartPostWithNodeAndHTTPSPictureURL() async throws {
        let t = K60StoreDayRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/photo"] = #"{"code":200,"msg":"已上传","data":{"nodeId":701,"selfReported":true,"picUrl":"https://cdn.proof.test/p/701.jpg"}}"#
        let service = try storeDay(t)
        let outcome = await service.photo(scope: .topic(71), nodeID: 701, pictureURL: "https://cdn.proof.test/p/701.jpg")
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/photo")
        XCTAssertEqual(try proofPartNames(request), ["topicId", "nodeId", "picUrl", "routeActionId", "expectedRouteVersion", "routeSessionId"])
        XCTAssertFalse(proofPart(request, "activityId"))
        guard case .confirmed(_, let data) = outcome else { return XCTFail("expected a confirmed photo") }
        XCTAssertEqual(data["selfReported"].bool, true)
        XCTAssertEqual(data["picUrl"].text, "https://cdn.proof.test/p/701.jpg")
        let contract = PlayStoreDayService.photoContract(scope: .topic(71), nodeID: 701, pictureURL: "https://cdn.proof.test/p/701.jpg")
        XCTAssertEqual(contract.map { Set($0.keys) }, ["topicId", "nodeId", "picUrl"])
    }

    func testStoreDayArriveIsMultipartPostWithNodeCoordinatesAndAccuracy() async throws {
        let t = K60StoreDayRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/arrive"] = #"{"code":200,"msg":"已到店","data":{"nodeId":701,"arrived":true,"distanceMeters":42}}"#
        let service = try storeDay(t)
        let outcome = await service.arrive(scope: .activity(41), nodeID: 701, longitude: 121.4905, latitude: 31.2397, accuracy: 18)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/arrive")
        XCTAssertEqual(try proofPartNames(request), ["activityId", "nodeId", "longitude", "latitude", "accuracy", "routeActionId", "expectedRouteVersion", "routeSessionId"])
        guard case .write(.confirmed(_, let data)) = outcome else { return XCTFail("expected a confirmed arrival") }
        XCTAssertEqual(data["arrived"].bool, true)
        XCTAssertEqual(data["distanceMeters"].integer, 42)
    }

    func testStoreDayArriveTooFarDecodesDistanceAndRelocateRetry() async throws {
        let t = K60StoreDayRecorder()
        t.replies["/api/play/action-context"] = proofContext
        t.replies["/api/play/arrive"] = #"{"code":400,"msg":"距离门店太远","errorCode":"ARRIVE_TOO_FAR","data":{"distanceMeters":420.4}}"#
        let service = try storeDay(t)
        let outcome = await service.arrive(scope: .activity(41), nodeID: 701, longitude: 121.4905, latitude: 31.2397, accuracy: nil)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertFalse(proofPart(request, "accuracy"))
        XCTAssertEqual(outcome, .refused(.tooFar(meters: 420)))
        XCTAssertEqual(PlayStoreDayArriveRefusal.tooFar(meters: 420).retry, .locate)
    }
}
