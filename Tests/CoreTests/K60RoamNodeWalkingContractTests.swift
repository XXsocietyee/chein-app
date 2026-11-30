import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 22): the city-node
/// detail and completion of MP `pages/play/poi-challenge` (`_load`, `completeNode`), the merchant node
/// block of `merchant-node-favorite.js`, and the walking target read. Drives the real `RoamService`,
/// `PlayerGapService` and `CityWalkingAuthorityReader` through recording transports. Dummy tokens only.
@MainActor private final class K60NodeWalkWire: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [(Data, Int)] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return replies.isEmpty ? (Data(), 200) : replies.removeFirst()
    }
}

private final class K60NodeWalkClock: WalkingMonotonicClock {
    var uptime: TimeInterval = 4_000
}

@MainActor final class K60RoamNodeWalkingContractTests: XCTestCase {
    private let nodeBase = URL(string: "https://roam-node.example.test/")!
    private let nodeToken = "k60-node-test-token"

    private func roam(_ wire: K60NodeWalkWire) throws -> RoamService {
        RoamService(configuration: try APIConfiguration(baseURL: nodeBase), transport: wire)
    }

    private func gap(_ wire: K60NodeWalkWire) -> PlayerGapService {
        PlayerGapService(baseURL: URL(string: "https://gap-node.example.test/")!, accountID: 7, token: { "k60-gap-node-token" }, transport: wire)
    }

    private func nodeFix() throws -> RoamDeviceFix {
        let point = try XCTUnwrap(RoamCoordinate(latitude: 31.2304, longitude: 121.4737))
        return try RoamDeviceFix(coordinate: point, accuracyMeters: 12, measuredAt: Date(), datum: .gcj02)
    }

    private func envelope(_ data: String) -> (Data, Int) {
        (Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8), 200)
    }

    /// Field name → value of a multipart body built by `AuthRequestBuilder.makeFormRequest`.
    private func multipartFields(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var fields: [String: String] = [:]
        for part in text.components(separatedBy: "name=\"").dropFirst() {
            guard let quote = part.firstIndex(of: "\"") else { continue }
            let key = String(part[..<quote])
            let rest = part[part.index(after: quote)...]
            guard let start = rest.range(of: "\r\n\r\n") else { continue }
            let tail = rest[start.upperBound...]
            let end = tail.range(of: "\r\n")?.lowerBound ?? tail.endIndex
            fields[key] = String(tail[..<end])
        }
        return fields
    }

    private let nodeJSON = #"{"poiId":501,"name":"外滩观景台","description":"黄浦江边的老码头","lat":31.2397,"lng":121.4909,"radiusM":80,"nodeLevel":2,"tags":"江景,夜景","status":1,"merchantId":3301,"merchantName":"湖滨咖啡","merchantAddress":"中山东一路 1 号","templateTitle":"城市知识问答","validationMethod":3,"completed":false,"favorited":true,"canInteract":true,"needRedeem":true,"couponId":66,"photoRequired":1,"questionName":"外滩万国建筑群有多少栋?","questionA":"26","questionB":"52","questionC":"12","badgeCode":"BUND","photoRequireDesc":"请拍摄江面","quotesJson":"[{\"text\":\"上海的客厅\"}]","photoCredit":"摄影 · 阿成","averageRating":4.6,"ratingCount":12}"#

    // MARK: city node detail

    func testNodeDetailIsBareGetOnNodePathAndDecodesTheChallengeCard() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [envelope(nodeJSON)]
        let node = try await roam(wire).nodeDetail(id: 501, token: nodeToken)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/city/nodes/501")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), nodeToken)
        XCTAssertEqual(node.id, 501)
        XCTAssertEqual(node.name, "外滩观景台")
        XCTAssertEqual(node.description, "黄浦江边的老码头")
        XCTAssertEqual(node.coordinate?.latitude, 31.2397)
        XCTAssertEqual(node.coordinate?.longitude, 121.4909)
        XCTAssertEqual(node.radiusM, 80)
        XCTAssertEqual(node.nodeLevel, 2)
        XCTAssertEqual(node.tags, "江景,夜景")
        XCTAssertTrue(node.isPublished)
        XCTAssertEqual(node.merchantId, 3301)
        XCTAssertEqual(node.merchantName, "湖滨咖啡")
        XCTAssertEqual(node.merchantAddress, "中山东一路 1 号")
        XCTAssertEqual(node.templateTitle, "城市知识问答")
        XCTAssertFalse(node.completed)
        XCTAssertTrue(node.favorited)
        XCTAssertEqual(node.canInteract, true)
        XCTAssertTrue(node.needRedeem)
        XCTAssertEqual(node.couponId, 66)
        XCTAssertTrue(node.photoRequired)
        XCTAssertEqual(node.questionName, "外滩万国建筑群有多少栋？")
        XCTAssertEqual(node.quizOptions.map(\.id), ["A", "B", "C"])
        XCTAssertEqual(node.quizOptions.map(\.text), ["26", "52", "12"])
        XCTAssertTrue(node.isQuiz)
        XCTAssertEqual(node.badgeCode, "BUND")
        XCTAssertEqual(node.photoRequireDesc, "请拍摄江面")
        XCTAssertEqual(node.quotesJSON, #"[{"text":"上海的客厅"}]"#)
        XCTAssertEqual(node.photoCreditRaw, "摄影 · 阿成")
        XCTAssertEqual(node.ratingText, "4.6")
        XCTAssertEqual(node.ratingCount, 12)
    }

    func testNodeDetailForAnotherNodeOrOfflineNodeIsNotShown() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [envelope(#"{"poiId":502,"name":"别的据点"}"#)]
        do { _ = try await roam(wire).nodeDetail(id: 501, token: nodeToken); XCTFail("A different poiId must not decode") }
        catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
        wire.replies = [(Data(#"{"code":410,"msg":"据点未开放"}"#.utf8), 410)]
        do { _ = try await roam(wire).nodeDetail(id: 501, token: nodeToken); XCTFail("410 is unavailable") }
        catch { XCTAssertEqual(error as? RoamReadFailure, .nodeUnavailable) }
        wire.replies = [(Data(#"{"code":500,"msg":"节点不存在"}"#.utf8), 200)]
        do { _ = try await roam(wire).nodeDetail(id: 501, token: nodeToken); XCTFail("Missing node is not found") }
        catch { XCTAssertEqual(error as? RoamReadFailure, .nodeNotFound) }
        do { _ = try await roam(wire).nodeDetail(id: 0, token: nodeToken); XCTFail("Non-positive ids are not sent") } catch {}
        XCTAssertEqual(wire.requests.count, 3)
    }

    // MARK: city node completion

    func testCompleteNodeIsMultipartPostWithGCJFixAnswerPhotoCodeAndDecodesRedeemReceipt() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [envelope(#"{"needRedeem":true,"alreadyClaimed":false,"poiId":501}"#)]
        let receipt = try await roam(wire).completeNode(poiID: 501, fix: try nodeFix(), answer: "B",
                                                        photoURL: "https://cdn.example.test/p/501.jpg", code: "", token: nodeToken)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/city/nodes/501/complete")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), nodeToken)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        let fields = multipartFields(request)
        XCTAssertEqual(Set(fields.keys), ["lat", "lng", "answer", "photoUrl", "code"])
        XCTAssertEqual(fields["lat"], "31.2304")
        XCTAssertEqual(fields["lng"], "121.4737")
        XCTAssertEqual(fields["answer"], "B")
        XCTAssertEqual(fields["photoUrl"], "https://cdn.example.test/p/501.jpg")
        XCTAssertEqual(fields["code"], "")
        XCTAssertTrue(receipt.needRedeem)
        XCTAssertFalse(receipt.alreadyClaimed)
        XCTAssertEqual(receipt.poiID, 501)
    }

    func testCompleteNodeRejectionCarriesServerReasonAndForeignReceiptIsMalformed() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [(Data(#"{"code":500,"msg":"距离据点太远"}"#.utf8), 200)]
        do { _ = try await roam(wire).completeNode(poiID: 501, fix: try nodeFix(), token: nodeToken); XCTFail("Business rejection") }
        catch { XCTAssertEqual(error as? RoamActionFailure, .rejected("距离据点太远")) }
        wire.replies = [envelope(#"{"needRedeem":false,"poiId":777}"#)]
        do { _ = try await roam(wire).completeNode(poiID: 501, fix: try nodeFix(), token: nodeToken); XCTFail("Receipt for another node") }
        catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
        wire.replies = [envelope(#"{"alreadyClaimed":true}"#)]
        do { _ = try await roam(wire).completeNode(poiID: 501, fix: try nodeFix(), token: nodeToken); XCTFail("needRedeem is required") }
        catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
        XCTAssertEqual(wire.requests.count, 3)
    }

    // MARK: merchant node block

    func testMerchantNodeIsBareGetOnMerchantPathAndDecodesPoiNameFavorited() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [envelope(#"{"poiId":501,"name":"湖滨咖啡 · 外滩店","favorited":true}"#)]
        let node = await gap(wire).merchantCityNode(merchantID: 3301)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/city/nodes/merchant/3301")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        let value = try XCTUnwrap(node)
        XCTAssertEqual(value.poiID, 501)
        XCTAssertEqual(value.name, "湖滨咖啡 · 外滩店")
        XCTAssertTrue(value.favorited)
    }

    func testMerchantNodeWithoutPoiHidesTheBlockAndBadIDSendsNothing() async throws {
        let wire = K60NodeWalkWire()
        wire.replies = [envelope("null")]
        let hidden = await gap(wire).merchantCityNode(merchantID: 3301)
        XCTAssertNil(hidden)
        let none = await gap(wire).merchantCityNode(merchantID: 0)
        XCTAssertNil(none)
        XCTAssertEqual(wire.requests.count, 1)
    }

    // MARK: walking target

    private func walkingReader(_ wire: K60NodeWalkWire, wall: Date, clock: K60NodeWalkClock) throws -> CityWalkingAuthorityReader {
        let session = try PlayExperienceSession(accountID: 17, epoch: 3, namespace: "k60-walking", token: "k60-walking-token")
        let owner = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://walking.example.test/native")!, role: "player", session: session)
        return CityWalkingAuthorityReader(owner: owner, transport: wire, current: { true }, now: { wall }, monotonicClock: clock)
    }

    private func walkingBody(id: Int, issued: Int64, revision: String, datum: String = "wgs84") throws -> Data {
        try JSONSerialization.data(withJSONObject: ["schemaVersion": 1, "kind": "cityNode", "id": id, "title": "外滩观景台",
            "longitude": 121.4859, "latitude": 31.2416, "datum": datum, "region": "CN", "authorityRevision": revision,
            "issuedAtMs": issued, "expiresAtMs": issued + 120_000] as [String: Any])
    }

    func testWalkingTargetIsGetWithPoiIDOnlyAndDecodesWGS84Lease() async throws {
        let wall = Date(timeIntervalSince1970: 1_800_000_000), ms = Int64(1_800_000_000_000)
        let wire = K60NodeWalkWire(), clock = K60NodeWalkClock()
        wire.replies = [(try walkingBody(id: 501, issued: ms, revision: "city:501:r7"), 200)]
        let reference = try WalkingTargetReference(kind: .cityNode, id: 501)
        let target = try await walkingReader(wire, wall: wall, clock: clock).authorize(reference)
        XCTAssertEqual(wire.requests.count, 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city/walking/target")
        XCTAssertEqual(request.url?.query, "poi_id=501")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-walking-token")
        XCTAssertTrue(CityWalkingReadRoute.accepts(request, baseURL: URL(string: "https://walking.example.test/native")!))
        XCTAssertEqual(target.reference, reference)
        XCTAssertEqual(target.title, "外滩观景台")
        XCTAssertEqual(target.coordinate.datum, .wgs84)
        XCTAssertEqual(target.coordinate.region, "CN")
        XCTAssertEqual(target.coordinate.point.latitude, 31.2416)
        XCTAssertEqual(target.coordinate.point.longitude, 121.4859)
        XCTAssertEqual(target.authorityRevision, "city:501:r7")
        XCTAssertEqual(target.expiresAt, Date(timeIntervalSince1970: 1_800_000_120))
        XCTAssertEqual(target.monotonicDeadline, 4_120)
    }

    func testWalkingTargetForAnotherNodeOrGCJDatumIsRejectedAndOtherKindsSendNothing() async throws {
        let wall = Date(timeIntervalSince1970: 1_800_000_000), ms = Int64(1_800_000_000_000)
        let wire = K60NodeWalkWire(), clock = K60NodeWalkClock()
        let reference = try WalkingTargetReference(kind: .cityNode, id: 501)
        wire.replies = [(try walkingBody(id: 501, issued: ms, revision: "city:502:r7"), 200)]
        do { _ = try await walkingReader(wire, wall: wall, clock: clock).authorize(reference); XCTFail("Revision must name the node") } catch {}
        wire.replies = [(try walkingBody(id: 501, issued: ms, revision: "city:501:r7", datum: "gcj02"), 200)]
        do { _ = try await walkingReader(wire, wall: wall, clock: clock).authorize(reference); XCTFail("Only WGS84 is accepted") } catch {}
        let merchant = try WalkingTargetReference(kind: .merchant, id: 3301)
        do { _ = try await walkingReader(wire, wall: wall, clock: clock).authorize(merchant); XCTFail("Only city nodes are read here") } catch {}
        XCTAssertEqual(wire.requests.count, 2)
    }
}
