import XCTest
@testable import QuestifyCore

/// Wire shapes from chengyin `docs/api/collectibles.md` (#425) and
/// `docs/api/station-reveal.md` (#435), decoded and encoded through the client types.
final class CollectibleContractTests: XCTestCase {
    func testMerchantItemAndList() throws {
        let json = #"""
        {"code":200,"msg":"操作成功","data":{"items":[{"itemId":42,"status":"LIVE","name":"河畔铜壶","story":"老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。",
          "rarity":"COMMON","variantOfItemId":null,"window":{"startsAt":"2026-12-01T00:00:00Z","endsAt":"2026-12-15T16:00:00Z"},
          "hiddenRule":{"type":"TIME_OF_DAY","fromMinute":1200,"toMinute":1440},"hiddenHint":"有人在晚上 8 点以后见过它","hiddenSwitchOn":false,
          "timeZone":"Asia/Shanghai","cityName":"上海","districtName":"静安",
          "location":{"lat":31.2421,"lng":121.4605,"coordSystem":"WGS84","radiusM":100},"shopCode":"AB3C9D",
          "model":{"assetId":100,"format":"USDZ","reviewState":"APPROVED"},"thumbnail":{"assetId":101,"reviewState":"APPROVED","url":"https://x.signed"},
          "reviewReason":null,"collectors":118,"weekFinds":23,"tradable":false,"version":5,"submittedAt":"2026-12-18T07:00:00Z",
          "liveAt":"2026-12-18T09:12:00Z","retiredAt":null,"createdAt":"2026-12-18T06:40:00Z","updatedAt":"2026-12-18T09:12:00Z"}],
         "activeLimit":6,"tradable":false}}
        """#
        let list = try FeatureAPIClient.decode(Data(json.utf8), status: 200, as: MerchantCollectibleList.self)
        let item = try XCTUnwrap(list.items.first)
        XCTAssertEqual(item.status, .live); XCTAssertEqual(item.version, 5); XCTAssertFalse(item.tradable)
        XCTAssertEqual(item.hiddenRule?.type, .timeOfDay); XCTAssertEqual(item.model?.format, "USDZ")
        XCTAssertEqual(list.activeLimit, 6)
    }

    func testCreateBodyMatchesTheContract() throws {
        var draft = MerchantCollectibleDraft(name: "河畔铜壶", story: "老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。", rarity: .hidden,
                                             variantOfItemId: 41, hiddenRule: .init(type: .weekday, days: [5]), hiddenHint: "周五晚上的唱片行会换一张碟",
                                             cityName: "上海", districtName: "静安",
                                             location: .init(lat: 31.2442, lng: 121.4651, coordSystem: .gcj02, radiusM: 100),
                                             modelAssetId: 100, thumbnailAssetId: 101)
        XCTAssertNil(draft.issue)
        draft.requestId = "6f1c2d9e-make-001"
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: FeatureAPIClient.encoder.encode(draft)) as? [String: Any])
        XCTAssertEqual(sent["requestId"] as? String, "6f1c2d9e-make-001")
        XCTAssertEqual(sent["rarity"] as? String, "HIDDEN")
        XCTAssertEqual((sent["hiddenRule"] as? [String: Any])?["days"] as? [Int], [5])
        XCTAssertEqual((sent["location"] as? [String: Any])?["coordSystem"] as? String, "GCJ02")
        XCTAssertNil(sent["itemId"]); XCTAssertNil(sent["window"])
        XCTAssertNil(sent["probability"], "hidden items are never random")

        draft.name = String(repeating: "壶", count: 21)
        XCTAssertEqual(draft.issue, .badRequest)
        draft.name = "壶"; draft.location.radiusM = 20
        XCTAssertEqual(draft.issue, .badRequest)
        draft.location.radiusM = 100; draft.rarity = .limited
        XCTAssertEqual(draft.issue, .badRequest, "limited needs a window")
    }

    func testPlayerItemsCollectAndCollection() throws {
        let item = try FeatureAPIClient.decode(Data(#"""
        {"code":200,"data":{"itemId":42,"rarity":"COMMON","availability":"AVAILABLE","locked":false,"silhouette":false,"name":"河畔铜壶",
         "story":"…","hint":null,"thumbnailUrl":"https://t","model":{"format":"USDZ","url":"https://m"},
         "window":{"startsAt":"2026-12-01T00:00:00Z","endsAt":"2026-12-15T16:00:00Z"},
         "place":{"merchantId":5,"merchantName":"河畔咖啡","address":"静安区南苏州路 1247 号","cityName":"上海","districtName":"静安",
                  "lat":31.2421,"lng":121.4605,"coordSystem":"WGS84","timeZone":"Asia/Shanghai"},
         "found":{"findId":900,"collectorNo":23,"foundAt":"2026-12-18T07:42:00Z","proof":"SHOP_CODE","locationRecorded":false},"tradable":false}}
        """#.utf8), status: 200, as: PlayerCollectible.self)
        XCTAssertEqual(item.found?.collectorNo, 23); XCTAssertEqual(item.place?.merchantId, 5); XCTAssertEqual(item.availability, .available)
        let locked = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"itemId":43,"rarity":"HIDDEN","availability":"HIDDEN_NOT_NOW","locked":true,"silhouette":true,"name":null,"story":null,"hint":"有人在晚上 8 点以后见过它","thumbnailUrl":null,"model":{"format":"USDZ","url":null},"found":null,"tradable":false}}"#.utf8), status: 200, as: PlayerCollectible.self)
        XCTAssertTrue(locked.locked); XCTAssertNil(locked.name); XCTAssertNil(locked.model?.url)

        let collect = try XCTUnwrap(CollectibleCollectBody(itemId: 42, requestId: "c0ffee-collect-0001", shopCode: " AB3C9D ",
                                                           location: .init(lat: 31.2421, lng: 121.4605, accuracyM: 15), recordLocation: true))
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: FeatureAPIClient.encoder.encode(collect)) as? [String: Any])
        XCTAssertEqual(sent["shopCode"] as? String, "AB3C9D")
        XCTAssertEqual(sent["recordLocation"] as? Bool, true)
        XCTAssertEqual((sent["location"] as? [String: Any])?["accuracyM"] as? Double, 15)
        XCTAssertNil(CollectibleCollectBody(itemId: 42, requestId: "c0ffee-collect-0002", shopCode: "", location: .init(lat: 31.2, lng: 121.4, accuracyM: 150), recordLocation: true),
                     "neither a code nor a 100 m fix: no proof, nothing sent")
        let codeOnly = try XCTUnwrap(CollectibleCollectBody(itemId: 42, requestId: "c0ffee-collect-0003", shopCode: "AB3C9D", location: .init(lat: 31.2, lng: 121.4, accuracyM: 150), recordLocation: true))
        XCTAssertNil(codeOnly.location); XCTAssertFalse(codeOnly.recordLocation, "a dropped fix is never recorded")

        let collected = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"already":false,"findId":900,"collectorNo":23,"foundAt":"2026-12-18T07:42:00Z","proof":"SHOP_CODE","locationRecorded":false,"item":null}}"#.utf8), status: 200, as: CollectibleCollectResult.self)
        XCTAssertEqual(collected.proof, "SHOP_CODE")
        let collection = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"cityName":"上海","districtName":null,"districts":[{"districtName":"黄浦","total":7,"found":5},{"districtName":"静安","total":2,"found":1}],"total":12,"found":8,"items":[],"tradable":false}}"#.utf8), status: 200, as: CollectibleCollection.self)
        XCTAssertEqual(collection.districts.map(\.found), [5, 1])
        let cities = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"cities":[{"cityName":"上海","liveCount":12,"foundCount":8}]}}"#.utf8), status: 200, as: CollectibleCities.self)
        XCTAssertEqual(cities.cities.first?.liveCount, 12)
    }

    func testErrorCodes() {
        func failure(_ json: String) -> FeatureAPIError? {
            do { _ = try FeatureAPIClient.decode(Data(json.utf8), status: 200, as: FeatureAPIEmpty.self); return nil }
            catch { return error as? FeatureAPIError }
        }
        let off = failure(#"{"code":404,"msg":"功能未开放","errorCode":"COLLECTIBLE_DISABLED"}"#)
        XCTAssertEqual(off?.kind, .featureOff); XCTAssertEqual(off.map { CollectibleFailure($0) }, CollectibleFailure?.some(.disabled))
        let ended = failure(#"{"code":409,"msg":"已结束","errorCode":"COLLECTIBLE_NOT_AVAILABLE","data":{"availability":"ENDED"}}"#)
        XCTAssertEqual(ended.map { CollectibleFailure($0) }, .notAvailable)
        XCTAssertEqual(ended.flatMap(CollectibleFailure.availability), .ended)
        XCTAssertEqual(failure(#"{"code":403,"msg":"不在店里","errorCode":"COLLECTIBLE_NOT_AT_SHOP"}"#).map { CollectibleFailure($0) }, .notAtShop)
        XCTAssertEqual(failure(#"{"code":422,"msg":"定位不准","errorCode":"COLLECTIBLE_LOCATION_UNKNOWN"}"#).map { CollectibleFailure($0) }, .locationUnknown)
        XCTAssertEqual(failure(#"{"code":409,"msg":"版本冲突","errorCode":"COLLECTIBLE_VERSION_CONFLICT"}"#).map { CollectibleFailure($0) }, .versionConflict)
        XCTAssertEqual(failure(#"{"code":403,"msg":"无商家权限"}"#).map { CollectibleFailure($0) }, .merchantDenied)
        for reason in CollectibleFailure.allCases { XCTAssertTrue(reason.labelKey.hasPrefix("collectible.error.")) }
    }
}

final class FeatureAPIClientTests: XCTestCase {
    private struct Recorder: HTTPTransport {
        let reply: Data
        let sent: Box
        final class Box: @unchecked Sendable { var requests: [URLRequest] = [] }
        func send(_ request: URLRequest) async throws -> (Data, Int) { sent.requests.append(request); return (reply, 200) }
    }

    func testFlagOffSendsNothingAndSignedOutNeverLeaves() async {
        let box = Recorder.Box()
        let off = FeatureAPIClient(baseURL: URL(string: "https://test.example.com/")!, transport: Recorder(reply: Data(), sent: box),
                                   token: { "Bearer a.b.c" }, featureOn: { false })
        do { _ = try await CollectibleClient(api: off).cities(); XCTFail() } catch { XCTAssertEqual((error as? FeatureAPIError)?.kind, .featureOff) }
        let signedOut = FeatureAPIClient(baseURL: URL(string: "https://test.example.com/")!, transport: Recorder(reply: Data(), sent: box),
                                         token: { nil }, featureOn: { true })
        do { _ = try await CollectibleClient(api: signedOut).cities(); XCTFail() } catch { XCTAssertEqual((error as? FeatureAPIError)?.kind, .signedOut) }
        XCTAssertTrue(box.requests.isEmpty)
    }

    func testRequestsCarryTheTokenAndTheContractMethod() async throws {
        let box = Recorder.Box()
        let api = FeatureAPIClient(baseURL: URL(string: "https://test.example.com/")!,
                                   transport: Recorder(reply: Data(#"{"code":200,"data":{"cities":[]}}"#.utf8), sent: box),
                                   token: { "Bearer a.b.c" }, featureOn: { true })
        _ = try await CollectibleClient(api: api).cities()
        _ = try? await CollectibleClient(api: api).collection(city: "上海", district: nil)
        _ = try? await CollectibleClient(api: api).deleteFind(900)
        XCTAssertEqual(box.requests.map(\.httpMethod), ["GET", "GET", "POST"])
        XCTAssertEqual(box.requests[0].url?.path, "/api/collectible/cities")
        XCTAssertEqual(URLComponents(url: box.requests[1].url!, resolvingAgainstBaseURL: false)?.queryItems, [URLQueryItem(name: "city", value: "上海")])
        XCTAssertEqual(box.requests[2].url?.path, "/api/collectible/find/delete")
        XCTAssertEqual(String(decoding: box.requests[2].httpBody ?? Data(), as: UTF8.self), #"{"findId":900}"#)
        XCTAssertEqual(box.requests[0].value(forHTTPHeaderField: "Authorization"), "Bearer a.b.c")
    }

    func testRequestIDsFitBothContracts() {
        let id = FeatureAPIClient.newRequestID("mt")
        XCTAssertTrue((8...64).contains(id.count))
        XCTAssertNotNil(id.range(of: #"^[A-Za-z0-9_-]{8,64}$"#, options: .regularExpression))
    }

    func testFlagKeysAreKnownAndGateModelFormats() throws {
        let none = LaunchFeatureFlags.allOff
        XCTAssertEqual(TemplateScanAR.serverModelExtensions(flags: none), ["glb"])
        let flags = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"miniTemplate":true,"collectibles":true,"arRevealFields":false}}"#.utf8))
        XCTAssertFalse(flags.isOn("miniTemplate"), "creator mini templates were dropped (owner 12-19)")
        XCTAssertTrue(flags.isOn(LaunchFeatureFlags.collectiblesKey))
        XCTAssertEqual(TemplateScanAR.serverModelExtensions(flags: flags), ["glb", "usdz"])
        let reveal = LaunchFeatureFlags(enabled: [LaunchFeatureFlags.arRevealFieldsKey])
        XCTAssertEqual(TemplateScanAR.serverModelExtensions(flags: reveal), ["glb", "usdz", "reality"])
    }

    func testRealityUploadAndReceipt() throws {
        let uploader = TemplateScanMediaUploader(baseURL: URL(string: "https://test.example.com/")!)
        let request = try uploader.uploadRequest(Data([0x50, 0x4B, 3, 4]), kind: .model(fileName: "kettle.reality"), token: "Bearer a.b.c", boundary: "B")
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("Content-Type: model/vnd.reality"))
        let thumb = try TemplateScanMediaUploader.parseReceipt(Data(#"{"code":200,"url":"https://cdn.example.com/upload/t.png","assetId":101,"reviewState":"APPROVED"}"#.utf8), status: 200)
        XCTAssertEqual(thumb.assetID, "101"); XCTAssertEqual(thumb.outcome, .approved(url: "https://cdn.example.com/upload/t.png"))
        let model = try TemplateScanMediaUploader.parseReceipt(Data(#"{"code":200,"assetId":100,"reviewState":"HOLD","url":null}"#.utf8), status: 200)
        XCTAssertEqual(model.outcome, .reviewing(assetID: "100"))
    }

    /// #435 scan block after `SUBMIT_SCAN`: the sizes the creator authored reach the player as numbers.
    func testStationRevealSizesFromTheContract() throws {
        let scan = try JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: Data(#"""
        {"enabled":true,"kind":"OVERLAY","overlayUrl":"https://o/x.png","overlayScale":60,"arMode":"MARKER","markerUrl":"https://m/x.jpg",
         "modelUrl":"https://c/kettle.usdz","markerWidthCm":21.5,"modelSizeCm":40,"xp":0,"reply":""}
        """#.utf8))
        XCTAssertNil(TemplateScanAR.issue(scan))
        let sent = TemplateScanAR.normalize(scan)
        XCTAssertEqual(sent["markerWidthCm"], .number(21.5)); XCTAssertEqual(sent["modelSizeCm"], .number(40))
        var tooWide = scan; tooWide["markerWidthCm"] = .number(301)
        XCTAssertEqual(TemplateScanAR.issue(tooWide), .markerWidth)
        var reality = scan; reality["modelUrl"] = .string("https://c/kettle.reality?Signature=x")
        XCTAssertNil(TemplateScanAR.issue(reality))
    }
}
