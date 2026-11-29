import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the roam map, session, album, tile, territory and extras routes
/// (`api/roam/*`, receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 11).
/// Writes are driven through the real Core builders; no release switch is changed.
@MainActor final class K60RoamMapContractTests: XCTestCase {
    private final class RoamMapRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data() : replies.removeFirst(), 200)
        }
    }

    private let mapBase = URL(string: "https://roam-map.test/")!
    private let mapToken = "test-token"

    private func mapService(_ t: RoamMapRecorder) throws -> RoamService {
        RoamService(configuration: try APIConfiguration(baseURL: mapBase), transport: t)
    }

    private func mapExperience(_ t: RoamMapRecorder) throws -> RoamExperienceService {
        RoamExperienceService(configuration: try APIConfiguration(baseURL: mapBase), transport: t)
    }

    private func mapArea() throws -> RoamSearchArea {
        let point = try XCTUnwrap(RoamCoordinate(latitude: 31.2304, longitude: 121.4737))
        return RoamSearchArea(coordinate: point, label: "人民广场")
    }

    private func mapFix() throws -> RoamDeviceFix {
        let point = try XCTUnwrap(RoamCoordinate(latitude: 31.2304, longitude: 121.4737))
        return try RoamDeviceFix(coordinate: point, accuracyMeters: 12, measuredAt: Date(), datum: .gcj02)
    }

    private func mapQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var out: [String: String] = [:]
        for item in parts.queryItems ?? [] { out[item.name] = item.value ?? "" }
        return out
    }

    private func mapBodyText(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    /// Field names of a multipart body built by `AuthRequestBuilder.makeFormRequest`.
    private func mapMultipartNames(_ request: URLRequest) -> Set<String> {
        var names: Set<String> = []
        for part in mapBodyText(request).components(separatedBy: "name=\"").dropFirst() {
            if let end = part.firstIndex(of: "\"") { names.insert(String(part[..<end])) }
        }
        return names
    }

    private func mapMultipartHas(_ request: URLRequest, _ key: String, _ value: String) -> Bool {
        mapBodyText(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n")
    }

    /// Field names of an `application/x-www-form-urlencoded` body (PlayerCapabilityClient.formRequest), in order.
    private func mapURLFormNames(_ request: URLRequest) -> [String] {
        let text = mapBodyText(request)
        guard !text.isEmpty else { return [] }
        return text.split(separator: "&").map { String($0.split(separator: "=", maxSplits: 1).first ?? "") }
    }

    private func mapJSONKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    // MARK: RoamService reads

    func testPoisIsGetWithLatLngRadiusAndDecodesSupportedPlaces() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":[{"id":501,"name":"外滩观景台","lat":31.2397,"lng":121.4905,"type":1,"radiusM":80,"address":"中山东一路","description":"看浦江夜景","tags":"夜景,地标","coverImg":"https://cdn.roam-map.test/poi/501.jpg","xp":10,"couponTemplateId":0,"found":true,"pendingRedeem":false,"nodeLevel":2},{"id":602,"name":"老街咖啡","lat":31.2311,"lng":121.4722,"type":2,"description":"手冲咖啡","found":false},{"id":700,"name":"retired kind","lat":31.2,"lng":121.4,"type":9}]}"#.utf8)]
        let places = try await mapService(t).places(area: try mapArea(), radiusM: 3000, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/pois")
        XCTAssertEqual(Set(mapQuery(request).keys), ["lat", "lng", "radius"])
        XCTAssertEqual(mapQuery(request)["radius"], "3000")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(places.count, 2)
        XCTAssertEqual(places[0].id, 501)
        XCTAssertEqual(places[0].name, "外滩观景台")
        XCTAssertEqual(places[0].coordinate?.latitude, 31.2397)
        XCTAssertEqual(places[0].radiusM, 80)
        XCTAssertEqual(places[0].address, "中山东一路")
        XCTAssertEqual(places[0].tags, ["夜景", "地标"])
        XCTAssertEqual(places[0].coverImage, "https://cdn.roam-map.test/poi/501.jpg")
        XCTAssertEqual(places[0].xp, 10)
        XCTAssertEqual(places[0].readStatus.discovered, .yes)
        XCTAssertEqual(places[0].readStatus.pendingRedemption, .no)
        XCTAssertEqual(places[0].nodeLevel, 2)
        XCTAssertEqual(places[1].type, 2)
        XCTAssertEqual(places[1].merchantDescriptionText, "手冲咖啡")
        XCTAssertEqual(places[1].readStatus.pendingRedemption, .unknown)
    }

    func testHangoutNearbyIsGetWithLatLngRadiusAndDecodesEventsWithoutRetiredHangouts() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"items":[{"id":31,"kind":"activity","title":"城墙夜跑","description":"8 公里","latitude":31.23,"longitude":121.47,"addressName":"人民广场 2 号口","startDate":"2026-12-01 19:00","distance":420.5,"productType":1},{"id":32,"kind":"topic","name":"老城寻味","lat":31.22,"lng":121.48,"distance":"880"},{"id":33,"kind":"hangout","title":"retired"}],"radius":3000,"suggestedRadius":5000,"suggestedCount":6}}"#.utf8)]
        let events = try await mapService(t).events(area: try mapArea(), token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/hangout/nearby")
        XCTAssertEqual(Set(mapQuery(request).keys), ["lat", "lng", "radius"])
        XCTAssertEqual(events.items.count, 2)
        XCTAssertEqual(events.items[0].id, "activity-31")
        XCTAssertEqual(events.items[0].title, "城墙夜跑")
        XCTAssertEqual(events.items[0].addressName, "人民广场 2 号口")
        XCTAssertEqual(events.items[0].startDate, "2026-12-01 19:00")
        XCTAssertEqual(events.items[0].distance, 420.5)
        XCTAssertEqual(events.items[0].productType, 1)
        XCTAssertEqual(events.items[1].title, "老城寻味")
        XCTAssertEqual(events.items[1].coordinate?.latitude, 31.22)
        XCTAssertEqual(events.items[1].distance, 880)
        XCTAssertEqual(events.radius, 3000)
        XCTAssertEqual(events.suggestedRadius, 5000)
        XCTAssertEqual(events.suggestedCount, 6)
    }

    func testNearbyRunnersIsMultipartPostWithLatLngRadiusAndDecodesCoarseRunners() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":[{"memberId":9001,"nickname":"晨跑小王","lat":31.230456,"lng":121.473789,"explorePct":42,"shops":3,"elapsedSec":1500},{"memberId":9002,"nickname":"no fix"}]}"#.utf8)]
        let runners = try await mapService(t).players(area: try mapArea(), token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/nearby-runners")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(mapMultipartNames(request), ["lat", "lng", "radius"])
        XCTAssertTrue(mapMultipartHas(request, "radius", "3000"))
        XCTAssertEqual(runners.count, 1)
        XCTAssertEqual(runners[0].id, 9001)
        XCTAssertEqual(runners[0].nickname, "晨跑小王")
        XCTAssertEqual(runners[0].approximateCoordinate?.latitude, 31.230)
        XCTAssertEqual(runners[0].approximateCoordinate?.longitude, 121.473)
        XCTAssertEqual(runners[0].explorePct, 42)
        XCTAssertEqual(runners[0].shops, 3)
        XCTAssertEqual(runners[0].elapsedSec, 1500)
    }

    func testNearbyExploreDayIsGetWithLatLngOnlyAndDecodesCandidate() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"activityId":"88","title":"周末自由探索","subtitle":"6 个据点 · 约 2 小时","meetingPoint":"南京东路地铁站 3 号口","distanceM":640}}"#.utf8)]
        let day = try await mapService(t).exploreDay(area: try mapArea(), token: mapToken)
        let value = try XCTUnwrap(day)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/nearby-exploreday")
        XCTAssertEqual(Set(mapQuery(request).keys), ["lat", "lng"])
        XCTAssertEqual(value.id, 88)
        XCTAssertEqual(value.title, "周末自由探索")
        XCTAssertEqual(value.subtitle, "6 个据点 · 约 2 小时")
        XCTAssertEqual(value.meetingPoint, "南京东路地铁站 3 号口")
        XCTAssertEqual(value.distanceM, 640)
    }

    func testEntryNearbyIsGetWithFixedRadiusAndDecodesActivityPeek() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"radius":3000,"items":[{"id":41,"kind":"activity","name":"城市定向 · 外滩","picUrl":"https://cdn.roam-map.test/a41.jpg","topicId":77,"productType":1,"viewerHasTicket":1,"latitude":31.24,"longitude":121.49,"addressName":"外滩源","distance":1200,"startDate":"2026-12-06 09:00:00","endDate":"2026-12-06 18:00:00","postImages":["https://cdn.roam-map.test/p1.jpg",null,""]},{"id":42,"kind":"hangout","name":"retired"}]}}"#.utf8)]
        let request = try RoamEntryNearbyRoute.request(baseURL: mapBase, area: try mapArea(), token: mapToken)
        let (data, status) = try await t.send(request)
        let rows = try RoamEntryNearbyRoute.decode(data, status: status)
        let guest = try RoamEntryNearbyRoute.publicRequest(baseURL: mapBase, area: try mapArea())
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/entry/nearby")
        XCTAssertEqual(Set(mapQuery(request).keys), ["lat", "lng", "radius"])
        XCTAssertEqual(mapQuery(request)["radius"], "3000")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), mapToken)
        XCTAssertNil(guest.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].title, "城市定向 · 外滩")
        XCTAssertEqual(rows[0].coverURL, "https://cdn.roam-map.test/a41.jpg")
        XCTAssertEqual(rows[0].topicID, 77)
        XCTAssertEqual(rows[0].linkedTopicID, 77)
        XCTAssertTrue(rows[0].viewerHasTicket)
        XCTAssertEqual(rows[0].addressName, "外滩源")
        XCTAssertEqual(rows[0].distance, 1200)
        XCTAssertEqual(rows[0].endDate, "2026-12-06 18:00:00")
        XCTAssertEqual(rows[0].postImageURLs, ["https://cdn.roam-map.test/p1.jpg"])
    }

    // MARK: RoamExperienceService reads

    func testSessionIsGetWithSessionIDAndDecodesFinishedSettlement() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"state":"FINISHED","sessionId":41,"clientSessionKey":"0123456789abcdef0123456789abcdef","resultComplete":true,"result":{"tileXp":30,"poiXp":20,"totalXp":50,"newTiles":6,"newPois":2,"tilesEver":118,"medal":"城市漫游者","sessionShops":3,"shopMedal":{"code":"SHOP_STREAK_3","name":"三店连游"},"routeStory":"从外滩走到豫园"}}}"#.utf8)]
        let fact = try await mapExperience(t).sessionFact(.sessionID(41), token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/session")
        XCTAssertEqual(mapQuery(request), ["sessionId": "41"])
        XCTAssertEqual(fact.state, .finished)
        XCTAssertEqual(fact.sessionID, 41)
        XCTAssertEqual(fact.clientSessionKey, "0123456789abcdef0123456789abcdef")
        XCTAssertTrue(fact.hasCompleteSettlement)
        let result = try XCTUnwrap(fact.result)
        XCTAssertEqual(result.tileXp, 30)
        XCTAssertEqual(result.poiXp, 20)
        XCTAssertEqual(result.totalXp, 50)
        XCTAssertEqual(result.newTiles, 6)
        XCTAssertEqual(result.newPois, 2)
        XCTAssertEqual(result.tilesEver, 118)
        XCTAssertEqual(result.medal, "城市漫游者")
        XCTAssertEqual(result.sessionShops, 3)
        XCTAssertEqual(result.shopMedal?.code, "SHOP_STREAK_3")
        XCTAssertEqual(result.routeStory, "从外滩走到豫园")
    }

    func testStampListIsMultipartPostWithPageAndDecodesVisibleAlbum() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"total":21,"pageNum":1,"pageSize":20,"list":[{"id":301,"picUrl":"https://cdn.roam-map.test/s301.jpg","caption":"外滩的风","kind":1,"checkState":1,"createTime":"2026-11-20 18:30:00"},{"id":302,"picUrl":"https://cdn.roam-map.test/s302.jpg","kind":0,"checkState":2}]}}"#.utf8)]
        let album = try await mapExperience(t).album(page: 1, pageSize: 20, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/stamp/list")
        XCTAssertEqual(mapMultipartNames(request), ["pageNum", "pageSize"])
        XCTAssertTrue(mapMultipartHas(request, "pageSize", "20"))
        XCTAssertEqual(album.total, 21)
        XCTAssertTrue(album.hasMore)
        XCTAssertEqual(album.list.count, 2)
        XCTAssertEqual(album.list[0].id, 301)
        XCTAssertEqual(album.list[0].picUrl, "https://cdn.roam-map.test/s301.jpg")
        XCTAssertEqual(album.list[0].caption, "外滩的风")
        XCTAssertEqual(album.list[0].kind, 1)
        XCTAssertEqual(album.list[0].createTime, "2026-11-20 18:30:00")
        XCTAssertTrue(album.list[0].isVisible)
        XCTAssertFalse(album.list[1].isVisible)
    }

    func testTilesPageIsGetWithAfterIDAndLimitAndDecodesCursor() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"tiles":["wtw3sjq","wtw3sjr"],"nextAfterId":812,"hasMore":true}}"#.utf8)]
        let page = try await mapExperience(t).tilePage(afterID: 0, limit: 1000, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/tiles/page")
        XCTAssertEqual(mapQuery(request), ["afterId": "0", "limit": "1000"])
        XCTAssertEqual(page.tiles, ["wtw3sjq", "wtw3sjr"])
        XCTAssertEqual(page.nextAfterId, 812)
        XCTAssertTrue(page.hasMore)
    }

    func testTilesIsGetWithOptionalLimitAndDecodesStringAndObjectRows() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":["wtw3sjq",{"tileKey":"wtw3sjr"},{"key":"wtw3sjw"}]}"#.utf8)]
        let tiles = try await mapExperience(t).historicalTiles(limit: 500, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/tiles")
        XCTAssertEqual(mapQuery(request), ["limit": "500"])
        XCTAssertEqual(tiles, ["wtw3sjq", "wtw3sjr", "wtw3sjw"])
    }

    // MARK: Roam session writes (RoamService.writeMutation, the live write path; switches unchanged)

    func testRevealIsMultipartPostWithSessionIDAndTilesAndDecodesNewlyRevealed() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"sessionId":41,"newlyRevealed":2}}"#.utf8)]
        let mutation = RoamExperienceMutation.reveal(sessionID: 41, tiles: ["wtw3sjq", "wtw3sjr"])
        let data = try await mapService(t).writeMutation(mutation, token: mapToken)
        let receipt = try RoamMutationReceiptDecoder.value(RoamLiveRevealReceipt.self, from: data)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/reveal")
        XCTAssertEqual(mapMultipartNames(request), ["sessionId", "tiles"])
        XCTAssertTrue(mapMultipartHas(request, "tiles", "wtw3sjq,wtw3sjr"))
        XCTAssertEqual(receipt.sessionId, 41)
        XCTAssertEqual(receipt.newlyRevealed, 2)
        XCTAssertFalse(mutation.productionEnabled)
    }

    func testPoiDiscoverIsMultipartPostWithSessionPoiAndFixAndDecodesDiscovery() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"discovered":true,"poiId":501,"meaning":"FIRST_DISCOVERY","xp":10}}"#.utf8)]
        let mutation = RoamExperienceMutation.discover(sessionID: 41, poiID: 501, fix: try mapFix())
        let data = try await mapService(t).writeMutation(mutation, token: mapToken)
        let receipt = try RoamMutationReceiptDecoder.value(RoamLiveDiscoveryReceipt.self, from: data)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/poi/discover")
        XCTAssertEqual(mapMultipartNames(request), ["sessionId", "poiId", "lat", "lng"])
        XCTAssertTrue(receipt.discovered)
        XCTAssertEqual(receipt.poiId, 501)
        XCTAssertEqual(receipt.meaning, "FIRST_DISCOVERY")
    }

    func testShopVisitIsMultipartPostWithSessionSourceAndFixAndDecodesRecorded() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"recorded":true}}"#.utf8)]
        let mutation = RoamExperienceMutation.shopVisit(sessionID: 41, sourceType: 2, sourceID: 602, fix: try mapFix())
        let data = try await mapService(t).writeMutation(mutation, token: mapToken)
        let receipt = try RoamMutationReceiptDecoder.value(RoamLiveShopReceipt.self, from: data)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/shop/visit")
        XCTAssertEqual(mapMultipartNames(request), ["sessionId", "sourceType", "sourceId", "lat", "lng"])
        XCTAssertTrue(mapMultipartHas(request, "sourceType", "2"))
        XCTAssertTrue(receipt.recorded)
    }

    func testFinishIsMultipartPostWithSessionPoisDistanceAndTrack() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)]
        let a = try XCTUnwrap(RoamCoordinate(latitude: 31.2304, longitude: 121.4737))
        let b = try XCTUnwrap(RoamCoordinate(latitude: 31.2397, longitude: 121.4905))
        let mutation = RoamExperienceMutation.finish(sessionID: 41, poiIDs: [501, 502], distanceMeters: 2380, track: [a, b])
        _ = try await mapService(t).writeMutation(mutation, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/finish")
        XCTAssertEqual(mapMultipartNames(request), ["sessionId", "poiIds", "distanceM", "track"])
        XCTAssertTrue(mapMultipartHas(request, "poiIds", "501,502"))
        XCTAssertTrue(mapMultipartHas(request, "distanceM", "2380"))
        XCTAssertTrue(mapMultipartHas(request, "track", "[[31.2304,121.4737],[31.2397,121.4905]]"))
        XCTAssertFalse(mutation.productionEnabled)
    }

    func testPresenceIsMultipartPostWithSessionFixAndExplorePctAndStaysOff() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok"}"#.utf8)]
        let mutation = RoamExperienceMutation.presence(sessionID: 41, fix: try mapFix(), explorationPercent: 42)
        _ = try await mapService(t).writeMutation(mutation, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/presence")
        XCTAssertEqual(mapMultipartNames(request), ["sessionId", "lat", "lng", "explorePct"])
        XCTAssertTrue(mapMultipartHas(request, "explorePct", "42"))
        XCTAssertFalse(mutation.productionEnabled)
        XCTAssertFalse(RoamExperienceCapabilities.presence)
    }

    func testCheckinIsMultipartPostWithNamePoiAndCurrentFixAndDecodesLitDisposition() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"participating":false,"firstVisit":true,"xp":15}}"#.utf8)]
        let place = try XCTUnwrap(RoamCoordinate(latitude: 31.2397, longitude: 121.4905))
        let mutation = RoamExperienceMutation.checkin(name: "外滩观景台", place: place, fix: try mapFix())
        let data = try await mapService(t).writeMutation(mutation, token: mapToken)
        let receipt = try RoamMutationReceiptDecoder.value(RoamCheckinReceipt.self, from: data)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/checkin")
        XCTAssertEqual(mapMultipartNames(request), ["name", "poiLat", "poiLng", "curLat", "curLng"])
        XCTAssertEqual(receipt.disposition, .lit(firstVisit: true, awardedXP: 15))
    }

    func testStampCreateIsMultipartPostWithPictureCaptionAndIdempotencyKeyAndDecodesID() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"id":9001,"idempotent":false}}"#.utf8)]
        let mutation = RoamExperienceMutation.createStamp(pictureURL: "https://cdn.roam-map.test/up/s.jpg", caption: "外滩的风", idempotencyKey: "stamp-key-1")
        let data = try await mapService(t).writeMutation(mutation, token: mapToken)
        let receipt = try RoamMutationReceiptDecoder.value(RoamStampCreatedReceipt.self, from: data)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/stamp/create")
        XCTAssertEqual(mapMultipartNames(request), ["picUrl", "caption", "idempotencyKey"])
        XCTAssertTrue(mapMultipartHas(request, "idempotencyKey", "stamp-key-1"))
        XCTAssertEqual(receipt.id, 9001)
        XCTAssertFalse(receipt.idempotent)
        XCTAssertTrue(mutation.productionEnabled)
    }

    func testStampExchangeIsMultipartPostWithGivenStampIDAndDecodesReceivedStamp() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"exchanged":true,"reason":null,"idempotent":false,"stamp":{"id":9100,"picUrl":"https://cdn.roam-map.test/s9100.jpg","caption":"豫园的雨","kind":1,"checkState":1,"createTime":"2026-11-28 10:00:00"}}}"#.utf8)]
        let receipt = try await mapService(t).exchangeStamp(givenStampID: 9001, token: mapToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/stamp/exchange")
        XCTAssertEqual(mapMultipartNames(request), ["givenStampId"])
        XCTAssertTrue(mapMultipartHas(request, "givenStampId", "9001"))
        XCTAssertTrue(receipt.exchanged)
        XCTAssertNil(receipt.reason)
        XCTAssertEqual(receipt.stamp?.id, 9100)
        XCTAssertEqual(receipt.stamp?.caption, "豫园的雨")
        XCTAssertEqual(receipt.stamp?.picUrl, "https://cdn.roam-map.test/s9100.jpg")
    }

    // MARK: RoamTerritoryService (points only, no money route)

    private let territoryBase = URL(string: "https://city.k60-roam.test/")!

    private func territoryService(_ t: RoamMapRecorder) throws -> RoamTerritoryService {
        let lease = try XCTUnwrap(CityGameProductionLease(host: "city.k60-roam.test", regionID: "r1"))
        return try RoamTerritoryService(configuration: try APIConfiguration(baseURL: territoryBase), token: mapToken,
                                        lease: lease, transport: t, isCurrent: { true })
    }

    func testTerritoryNearbyIsGetWithLatLngRadiusRegionAndDecodesLiveTerritoriesKey() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"boardId":"b1","regionId":"r1","seasonId":"s1","revenueMode":"POINTS","territories":[{"territoryId":"terr-1","poiId":42,"boardId":"b1","seasonId":"s1","propertyId":"prop-1","pointId":"pt-1","trackIndex":0,"title":"西门广场","latitude":31.23,"longitude":121.47,"radiusM":120,"ownerMemberId":77,"ownerNickname":"阿青","claimed":true,"status":"PROTECTED","protectedUntilMillis":1796000000000,"isProtected":true,"claimPhotoUrl":"https://cdn.roam-map.test/claim.jpg","checkinTollPoints":10,"ownerRevenuePoints":8,"checkinCount":4,"revenueTotalPoints":32,"distanceM":18.5,"upgradeLevel":1,"districtId":"d2","districtName":"老城厢","districtColorToken":"district.c2","deedSerial":17}]}}"#.utf8)]
        let nearby = try await territoryService(t).nearby(lat: 31.2304, lng: 121.4737, radius: 3000, boardId: "b1")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/territory/nearby")
        XCTAssertEqual(Set(mapQuery(request).keys), ["lat", "lng", "radius", "boardId", "regionId"])
        XCTAssertEqual(mapQuery(request)["regionId"], "r1")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(nearby.revenueMode, "POINTS")
        XCTAssertEqual(nearby.items.count, 1)
        let item = nearby.items[0]
        XCTAssertEqual(item.id, "terr-1")
        XCTAssertEqual(item.title, "西门广场")
        XCTAssertEqual(item.ownerNickname, "阿青")
        XCTAssertEqual(item.status, "PROTECTED")
        XCTAssertTrue(item.isProtected)
        XCTAssertEqual(item.checkinTollPoints, 10)
        XCTAssertEqual(item.ownerRevenuePoints, 8)
        XCTAssertEqual(item.checkinCount, 4)
        XCTAssertEqual(item.revenueTotalPoints, 32)
        XCTAssertEqual(item.distanceM, 18.5)
        XCTAssertEqual(item.districtName, "老城厢")
        XCTAssertEqual(item.districtColorToken, "district.c2")
        XCTAssertEqual(item.deedSerial, 17)
    }

    func testTerritoryClaimIsJSONPostWithRequestFixPhotoAndPlaceAndDecodesProtection() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"idempotentReplay":false,"territoryId":"terr-1","boardId":"b1","seasonId":"s1","propertyId":"prop-1","poiId":42,"ownerMemberId":99,"plausibilityStatus":"PLAUSIBLE","proofMethod":"PHOTO_GPS","protectionSeconds":3600,"protectedUntilMillis":1796003600000}}"#.utf8)]
        let payload = RoamTerritoryClaimRequest(requestId: "req-claim-1", lat: 31.23, lng: 121.47, accuracyM: 9,
                                                photoUrl: "https://cdn.roam-map.test/proof.jpg", poiId: 42, boardId: "b1")
        let receipt = try await territoryService(t).claim(payload)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/territory/claim")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try mapJSONKeys(request), ["requestId", "lat", "lng", "accuracyM", "photoUrl", "poiId", "boardId"])
        XCTAssertEqual(receipt.territoryId, "terr-1")
        XCTAssertEqual(receipt.ownerMemberId, 99)
        XCTAssertEqual(receipt.plausibilityStatus, "PLAUSIBLE")
        XCTAssertEqual(receipt.proofMethod, "PHOTO_GPS")
        XCTAssertEqual(receipt.protectionSeconds, 3600)
        XCTAssertEqual(receipt.protectedUntilMillis, 1796003600000)
        XCTAssertEqual(receipt.idempotentReplay, false)
    }

    func testTerritoryCheckinIsJSONPostWithRequestTerritoryAndFixAndDecodesPointsToll() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"idempotentReplay":false,"checkinId":"chk-1","territoryId":"terr-1","ownerMemberId":77,"selfVisit":false,"cooldownActive":false,"visitorPointsSpent":10,"ownerRevenuePoints":8,"revenueMode":"POINTS","plausibilityStatus":"PLAUSIBLE","distanceM":12.0}}"#.utf8)]
        let payload = RoamTerritoryCheckinRequest(requestId: "req-chk-1", territoryId: "terr-1", lat: 31.23, lng: 121.47)
        let receipt = try await territoryService(t).checkin(payload)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/territory/checkin")
        XCTAssertEqual(try mapJSONKeys(request), ["requestId", "territoryId", "lat", "lng"])
        XCTAssertEqual(receipt.checkinId, "chk-1")
        XCTAssertFalse(receipt.selfVisit)
        XCTAssertFalse(receipt.cooldownActive)
        XCTAssertEqual(receipt.visitorPointsSpent, 10)
        XCTAssertEqual(receipt.ownerRevenuePoints, 8)
        XCTAssertEqual(receipt.revenueMode, "POINTS")
        XCTAssertEqual(receipt.distanceM, 12.0)
    }

    func testTerritoryLeaderboardIsGetWithRegionAndLimitAndDecodesLeadersAndTopTerritories() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"boardId":"b1","seasonId":"s1","revenueMode":"POINTS","leaders":[{"ownerMemberId":77,"ownerNickname":"阿青","territoryCount":5,"totalCheckins":40,"totalRevenuePoints":320}],"topTerritories":[{"territoryId":"terr-1","title":"西门广场","boardId":"b1","seasonId":"s1","propertyId":"prop-1","poiId":42,"ownerMemberId":77,"ownerNickname":"阿青","checkinCount":14,"revenueTotalPoints":112}]}}"#.utf8)]
        let board = try await territoryService(t).leaderboard(limit: 20)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/territory/leaderboard")
        XCTAssertEqual(mapQuery(request), ["regionId": "r1", "limit": "20"])
        XCTAssertEqual(board.revenueMode, "POINTS")
        XCTAssertEqual(board.leaders.first?.ownerNickname, "阿青")
        XCTAssertEqual(board.leaders.first?.territoryCount, 5)
        XCTAssertEqual(board.leaders.first?.totalCheckins, 40)
        XCTAssertEqual(board.leaders.first?.totalRevenuePoints, 320)
        XCTAssertEqual(board.topTerritories.first?.id, "terr-1")
        XCTAssertEqual(board.topTerritories.first?.checkinCount, 14)
        XCTAssertEqual(board.topTerritories.first?.revenueTotalPoints, 112)
    }

    func testTerritoryMyIsBodylessGetWithoutQueryAndDecodesOwnedRows() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":[{"territoryId":"terr-1","poiId":42,"boardId":"b1","seasonId":"s1","title":"西门广场","latitude":31.23,"longitude":121.47,"radiusM":120,"ownerMemberId":77,"claimPhotoUrl":"https://cdn.roam-map.test/claim.jpg","checkinTollPoints":10,"ownerRevenuePoints":8,"revenueMode":"POINTS","checkinCount":4,"revenueTotalPoints":32,"status":"PROTECTED","version":3,"claimedAtMillis":1795996400000,"protectedUntilMillis":1796000000000}]}"#.utf8)]
        let rows = try await territoryService(t).myTerritories()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/territory/my")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].id, "terr-1")
        XCTAssertEqual(rows[0].title, "西门广场")
        XCTAssertEqual(rows[0].claimPhotoUrl, "https://cdn.roam-map.test/claim.jpg")
        XCTAssertEqual(rows[0].revenueMode, "POINTS")
        XCTAssertEqual(rows[0].revenueTotalPoints, 32)
        XCTAssertEqual(rows[0].version, 3)
        XCTAssertEqual(rows[0].claimedAtMillis, 1795996400000)
    }

    // MARK: RoamPlayerExtrasService (url-encoded form posts)

    private func extras(_ t: RoamMapRecorder) -> RoamPlayerExtrasService {
        RoamPlayerExtrasService(client: PlayerCapabilityClient(baseURL: mapBase, token: mapToken, transport: t))
    }

    func testSessionRecordsIsFormPostWithSessionKeyAndRecordsAndRequiresEcho() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":{"sessionId":41,"evidenceType":"CLIENT_REPORTED","acceptedRecords":2}}"#.utf8)]
        let records = [RoamPlayerExtrasService.TileRecord(tile: "wtw3sjq", collectedAt: 1795996400000),
                       RoamPlayerExtrasService.TileRecord(tile: "wtw3sjr", collectedAt: 1795996460000)]
        let accepted = try await extras(t).archive(sessionID: 41, clientSessionKey: "0123456789abcdef0123456789abcdef", records: records)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/session/records")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("application/x-www-form-urlencoded") == true)
        XCTAssertEqual(mapURLFormNames(request), ["sessionId", "clientSessionKey", "records"])
        XCTAssertTrue(mapBodyText(request).contains("collectedAt"))
        XCTAssertEqual(accepted, 2)
    }

    func testShareRevokeIsEmptyFormPostAndReportsSuccess() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{}}"#.utf8)]
        let revoked = await extras(t).revokeShareSnapshots()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/share/revoke")
        XCTAssertEqual(mapURLFormNames(request), [])
        XCTAssertTrue(revoked)
    }

    func testShopVisitorsIsFormPostWithSourceTypeAndIDsAndDecodesFaceStack() async throws {
        let t = RoamMapRecorder()
        t.replies = [Data(#"{"code":200,"data":[{"sourceId":602,"total":12,"avatars":["https://cdn.roam-map.test/a1.jpg","data:image/png;base64,AAAA","https://cdn.roam-map.test/a2.jpg"]},{"sourceId":603,"total":0,"avatars":[]}]}"#.utf8)]
        let source = RoamPlayerExtrasService.VisitorSource(sourceType: 2, sourceID: 602)
        let other = RoamPlayerExtrasService.VisitorSource(sourceType: 2, sourceID: 603)
        let merged = await extras(t).visitors(for: [source, other])
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/roam/shop/visitors")
        XCTAssertEqual(mapURLFormNames(request), ["sourceType", "sourceIds"])
        XCTAssertEqual(mapBodyText(request), "sourceType=2&sourceIds=602%2C603")
        let row = try XCTUnwrap(merged[source])
        XCTAssertEqual(row.total, 12)
        XCTAssertEqual(row.faces.count, 2)
        XCTAssertEqual(row.label, "12 人打过卡")
        XCTAssertNil(merged[other])
    }
}
