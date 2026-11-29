import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the roam leftovers: `api/roam/presence-visibility` (read, enable, disable),
/// `api/roam/share/snapshot` (publish + anonymous receiver read) and `api/roam/stamp/received`.
/// Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13.
@MainActor final class K60RoamShareContractTests: XCTestCase {
    private final class RoamShareK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = ""
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(reply.utf8), 200)
        }
    }

    private let roamShareBase = URL(string: "https://roam-share.test/native")!
    private let roamShareToken = "test-token"

    private func roamShareConfiguration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: roamShareBase)
    }

    private func roamShareOnly(_ t: RoamShareK60Recorder) throws -> URLRequest {
        XCTAssertEqual(t.requests.count, 1)
        return try XCTUnwrap(t.requests.first)
    }

    private func roamShareQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func roamShareForm(_ request: URLRequest) -> [String: String] {
        let text = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var values: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            values[parts[0]] = parts.count > 1 ? parts[1] : ""
        }
        return values
    }

    private func roamShareMultipart(_ request: URLRequest) -> [String: String] {
        let text = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        var values: [String: String] = [:]
        for chunk in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            guard let quote = chunk.range(of: "\"\r\n\r\n") else { continue }
            let key = String(chunk[chunk.startIndex..<quote.lowerBound])
            let rest = chunk[quote.upperBound...]
            let end = rest.range(of: "\r\n")?.lowerBound ?? rest.endIndex
            values[key] = String(rest[rest.startIndex..<end])
        }
        return values
    }

    // MARK: api/roam/presence-visibility (MP utils/roam-presence-privacy.js)

    func testPresenceReadIsGetWithSessionIDOnlyAndDecodesBoolean() async throws {
        let t = RoamShareK60Recorder()
        t.reply = #"{"code":200,"msg":"ok","data":true}"#
        let service = RoamPresenceVisibilityService(configuration: try roamShareConfiguration(), transport: t)
        let visible = await service.readPresence(token: roamShareToken, sessionID: 9001)
        XCTAssertEqual(visible, true)
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/roam/presence-visibility")
        XCTAssertEqual(roamShareQuery(request), ["sessionId": "9001"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), roamShareToken)
    }

    func testPresenceEnableIsFormPostWithSessionVisibleAndConsentVersionAndNeedsEcho() async throws {
        let t = RoamShareK60Recorder()
        t.reply = #"{"code":200,"msg":"ok","data":true}"#
        let service = RoamPresenceVisibilityService(configuration: try roamShareConfiguration(), transport: t)
        let echo = await service.setPresence(token: roamShareToken, sessionID: 9001, visible: true, consentAccepted: true)
        XCTAssertEqual(echo, true)
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/roam/presence-visibility")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(roamShareForm(request), ["sessionId": "9001", "visible": "true", "consentVersion": RoamPresenceVisibilityContract.consentVersion])
        XCTAssertEqual(RoamPresenceVisibilityContract.consentVersion, "roam-presence-v1")
        let noConsent = await service.setPresence(token: roamShareToken, sessionID: 9001, visible: true, consentAccepted: false)
        XCTAssertNil(noConsent)
        XCTAssertEqual(t.requests.count, 1)
    }

    func testPresenceDisableIsFormPostWithVisibleFalseAndEmptySessionAndConsent() async throws {
        let t = RoamShareK60Recorder()
        t.reply = #"{"code":200,"msg":"ok","data":false}"#
        let service = RoamPresenceVisibilityService(configuration: try roamShareConfiguration(), transport: t)
        let outcome = await service.disablePresence(token: roamShareToken)
        XCTAssertEqual(outcome, .disabled)
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(roamShareForm(request), ["sessionId": "", "visible": "false", "consentVersion": ""])
        t.requests = []
        t.reply = #"{"code":500,"msg":"会话已结束"}"#
        let rejected = await service.disablePresence(token: roamShareToken)
        XCTAssertEqual(rejected, .rejected("会话已结束"))
    }

    // MARK: api/roam/share/snapshot (MP utils/roam-share-snapshot.js)

    private let roamShareRecordJSON = #"{"ts":1764400000000,"serverSessionID":9001,"zone":"西湖","distance":2.4,"explorePct":18,"shops":3,"time":"42:10","photos":[],"pois":[{"id":5,"name":"湖畔咖啡","cat":"merchant","lat":30.25,"lng":120.15}],"track":[{"lat":30.25,"lng":120.15},{"lat":30.251,"lng":120.152}],"medal":"西湖行者","shopMedalName":"探店新手"}"#

    func testSharePublishIsMultipartPostWithClientTsSessionAndSnapshotAndDecodesToken() async throws {
        let t = RoamShareK60Recorder()
        let issued = String(repeating: "ab", count: 16)
        t.reply = #"{"code":200,"msg":"ok","data":{"token":"\#(issued)"}}"#
        let record = try JSONDecoder().decode(RoamHistoryRecord.self, from: Data(roamShareRecordJSON.utf8))
        let token = roamShareToken
        let publisher = RoamShareSnapshotPublisher(configuration: try roamShareConfiguration(), transport: t, token: { token })
        let outcome = await publisher.publish(record, includeRoute: false, routeName: "西湖夜游")
        XCTAssertEqual(outcome, .ready(issued))
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/roam/share/snapshot")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), roamShareToken)
        let fields = roamShareMultipart(request)
        XCTAssertEqual(Set(fields.keys), ["clientTs", "sessionId", "snapshot"])
        XCTAssertEqual(fields["clientTs"], "1764400000000")
        XCTAssertEqual(fields["sessionId"], "9001")
        let snapshotText = fields["snapshot"] ?? ""
        let snapshot = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(snapshotText.utf8)) as? [String: Any])
        XCTAssertEqual(Set(snapshot.keys), ["routeName", "time", "medal", "shopMedalName", "track", "pois", "distance", "explorePct", "shops"])
        XCTAssertEqual(snapshot["routeName"] as? String, "西湖夜游")
        XCTAssertEqual(snapshot["time"] as? String, "42:10")
        XCTAssertEqual(snapshot["medal"] as? String, "西湖行者")
        XCTAssertEqual((snapshot["track"] as? [Any])?.count, 0)
        let pois = try XCTUnwrap(snapshot["pois"] as? [[String: Any]])
        XCTAssertEqual(pois.count, 1)
        XCTAssertEqual(pois[0]["name"] as? String, "湖畔咖啡")
        XCTAssertNil(pois[0]["lat"])
    }

    func testShareReceiverReadIsAnonymousGetWithTokenOnlyAndDecodesFootprint() async throws {
        let t = RoamShareK60Recorder()
        t.reply = RoamShareSnapshotFixtureReader.readyBody
        let token = try XCTUnwrap(RoamShareToken(RoamShareSnapshotFixtureReader.readyToken))
        let reader = RoamShareSnapshotHTTPReader(baseURL: roamShareBase, transport: t, isApproved: { true })
        let outcome = await reader.snapshot(token)
        guard case .ready(let snapshot) = outcome else { return XCTFail("expected ready") }
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/roam/share/snapshot")
        XCTAssertEqual(roamShareQuery(request), ["token": token.value])
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(snapshot.routeName, "Demo lane footprints")
        XCTAssertEqual(snapshot.time, "42:10")
        XCTAssertEqual(snapshot.distance, 2.4)
        XCTAssertEqual(snapshot.explorePct, 18)
        XCTAssertEqual(snapshot.shops, 3)
        XCTAssertEqual(snapshot.track.count, 2)
        XCTAssertEqual(snapshot.pois.first?.catLabel, "Cafe")
    }

    // MARK: api/roam/stamp/received (MP subpackageRoam album, 收到的印章 tab)

    func testReceivedStampsIsMultipartPostWithPagingOnlyAndDecodesStampRows() async throws {
        let t = RoamShareK60Recorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"list":[{"id":71,"picUrl":"https://cdn.test/stamp/71.jpg","caption":"断桥残雪","kind":1,"checkState":1,"createTime":"2026-11-20 18:02:11"},{"id":72,"picUrl":"https://cdn.test/stamp/72.jpg","kind":0,"checkState":0}],"total":2,"pageNum":1,"pageSize":20}}"#
        let service = RoamReceivedStampService(configuration: try roamShareConfiguration(), transport: t)
        let page = try await service.page(page: 1, pageSize: 20, token: roamShareToken)
        let request = try roamShareOnly(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/roam/stamp/received")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(roamShareMultipart(request), ["pageNum": "1", "pageSize": "20"])
        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.pageNum, 1)
        XCTAssertEqual(page.pageSize, 20)
        XCTAssertFalse(page.hasMore)
        XCTAssertEqual(page.list.map(\.id), [71, 72])
        XCTAssertEqual(page.list[0].picUrl, "https://cdn.test/stamp/71.jpg")
        XCTAssertEqual(page.list[0].caption, "断桥残雪")
        XCTAssertEqual(page.list[0].kind, 1)
        XCTAssertEqual(page.list[0].checkState, 1)
        XCTAssertEqual(page.list[0].createTime, "2026-11-20 18:02:11")
        XCTAssertNil(page.list[1].caption)
        XCTAssertTrue(page.list[1].isVisible)
    }
}
