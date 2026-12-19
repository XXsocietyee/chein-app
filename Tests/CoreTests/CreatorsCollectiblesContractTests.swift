import XCTest
@testable import QuestifyCore

/// Wire shapes from chengyin `docs/api/mini-template.md` (#421 / #427), `docs/api/collectibles.md` (#425) and
/// `docs/api/station-reveal.md` (#435), decoded and encoded through the client types.
final class MiniTemplateContractTests: XCTestCase {
    private let validateExample = #"""
    {"topicId":null,"title":"外滩老建筑 20 分钟","description":"三栋楼三个问题","coverUrl":"https://oss.example/cover.jpg",
     "difficulty":"EASY","cityCode":"310100","allowForks":true,"coordSystem":"WGS84","trackDraftId":null,"stops":[
      {"name":"和平饭店","lng":121.4905,"lat":31.2400,"address":"南京东路20号","task":{"type":"QUESTION","prompt":"门口铜牌上写的年份?","answer":"1929"}},
      {"name":"海关大楼","lng":121.4912,"lat":31.2385,"task":{"type":"QUESTION","prompt":"钟楼几面钟?","options":["2","4","6"],"correctOption":"B"}},
      {"name":"外滩源","lng":121.4890,"lat":31.2425,"task":{"type":"PHOTO","prompt":"拍下拱门和天空"}},
      {"name":"情人墙","lng":121.4930,"lat":31.2360,"task":{"type":"SCAN","prompt":"找到站牌二维码扫一扫"}}]}
    """#

    func testRequestExampleRoundTripsAndPassesTheDeviceRules() throws {
        let request = try JSONDecoder().decode(MiniTemplateRequest.self, from: Data(validateExample.utf8))
        XCTAssertEqual(request.stops.count, 4)
        XCTAssertEqual(request.stops[1].task?.correctOption, "B")
        XCTAssertEqual(request.difficulty, .easy)
        XCTAssertEqual(MiniTemplateRules.issues(request), [])
        let body = MiniTemplateSubmitBody(request: request, requestId: "mt-7f3c2a9e-01", mode: .submit)
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: FeatureAPIClient.encoder.encode(body)) as? [String: Any])
        XCTAssertEqual(sent["requestId"] as? String, "mt-7f3c2a9e-01")
        XCTAssertEqual(sent["mode"] as? String, "SUBMIT")
        XCTAssertEqual(sent["title"] as? String, "外滩老建筑 20 分钟")
        XCTAssertNil(sent["topicId"], "nil fields stay off the wire")
        XCTAssertEqual((sent["stops"] as? [[String: Any]])?.count, 4)
    }

    func testDeviceRulesUseTheServerIssueCodes() throws {
        var request = try JSONDecoder().decode(MiniTemplateRequest.self, from: Data(validateExample.utf8))
        request.stops[1].task?.correctOption = "D"
        request.stops[2].lng = request.stops[0].lng + 0.0001
        request.stops[2].lat = request.stops[0].lat
        request.coverUrl = " "
        let codes = MiniTemplateRules.issues(request).map(\.code)
        XCTAssertEqual(Set(codes), ["TASK_OPTIONS", "STOP_TOO_CLOSE", "COVER"])
        request.stops = Array(request.stops.prefix(2))
        XCTAssertTrue(MiniTemplateRules.issues(request).map(\.code).contains("STOPS_COUNT"))
    }

    func testValidateAndSubmitReplies() throws {
        let invalid = Data(#"{"code":200,"data":{"valid":false,"issues":[{"field":"stops[1].task.correctOption","code":"TASK_OPTIONS","message":"正确选项超出范围"}]}}"#.utf8)
        let validation = try FeatureAPIClient.decode(invalid, status: 200, as: MiniTemplateValidation.self)
        XCTAssertFalse(validation.valid)
        XCTAssertEqual(validation.issues.first?.code, "TASK_OPTIONS")

        let submitted = Data(#"""
        {"code":200,"msg":"操作成功","data":{"topicId":7002,"mode":"SUBMIT","message":"已提交审核","reviewState":"PENDING","published":false,
         "stops":[{"index":0,"templateId":88101},{"index":1,"templateId":88102},{"index":2,"templateId":88103},{"index":3,"templateId":88104}],
         "lineage":{"origin":"BUILDER","allowForks":true,"forkedFromTopicId":null,"forkedFromRevisionId":null,"rootTopicId":7002,"depth":0}}}
        """#.utf8)
        let result = try FeatureAPIClient.decode(submitted, status: 200, as: MiniTemplateSubmitResult.self)
        XCTAssertEqual(result.topicId, 7002)
        XCTAssertEqual(result.reviewState, "PENDING")
        XCTAssertEqual(result.stops?.map(\.templateId), [88101, 88102, 88103, 88104])
        XCTAssertEqual(result.lineage?.origin, .builder)
        XCTAssertEqual(result.lineage?.depth, 0)
    }

    func testErrorEnvelopesMapToStableFailures() {
        func failure(_ json: String) -> FeatureAPIError? {
            do { _ = try FeatureAPIClient.decode(Data(json.utf8), status: 200, as: FeatureAPIEmpty.self); return nil }
            catch { return error as? FeatureAPIError }
        }
        let off = failure(#"{"code":404,"msg":"功能未开放","data":{"feature":"miniTemplate"}}"#)
        XCTAssertEqual(off?.kind, .featureOff)
        XCTAssertEqual(off.map(MiniTemplateFailure.init), .featureOff)
        XCTAssertEqual(failure(#"{"code":404,"msg":"模板不存在"}"#).map(MiniTemplateFailure.init), .notFound)
        XCTAssertEqual(failure(#"{"code":401,"msg":"请先登录"}"#).map(MiniTemplateFailure.init), .signedOut)
        XCTAssertEqual(failure(#"{"code":403,"msg":"请先同意记录行走轨迹"}"#).map(MiniTemplateFailure.init), .consentRequired)
        XCTAssertEqual(failure(#"{"code":403,"msg":"作者关闭了复刻"}"#).map(MiniTemplateFailure.init), .forkClosed)
        XCTAssertEqual(failure(#"{"code":403,"msg":"无权操作"}"#).map(MiniTemplateFailure.init), .notOwner)
        XCTAssertEqual(failure(#"{"code":400,"msg":"不能复刻自己的模板"}"#).map(MiniTemplateFailure.init), .forkOwn)
        XCTAssertEqual(failure(#"{"code":400,"msg":"来源尚无可采用的真实发布修订"}"#).map(MiniTemplateFailure.init), .noPublishedRevision)
        XCTAssertEqual(failure(#"{"code":409,"msg":"原请求结果待确认"}"#).map(MiniTemplateFailure.init), .outcomePending)
        XCTAssertEqual(failure(#"{"code":409,"msg":"原请求号对应的内容不一致"}"#).map(MiniTemplateFailure.init), .requestReused)
        let stage = failure(#"{"code":400,"msg":"内容含敏感词","data":{"stage":"TEMPLATE","stopIndex":2}}"#)
        XCTAssertEqual(stage?.detail["stage"], "TEMPLATE")
        XCTAssertEqual(stage?.detail["stopIndex"], "2")
        XCTAssertEqual(failure(#"{"code":500,"msg":"系统繁忙"}"#).map(MiniTemplateFailure.init), .server)
        for reason in MiniTemplateFailure.allCases { XCTAssertTrue(reason.labelKey.hasPrefix("miniTemplate.error.")) }
    }

    func testWalkForkAndStatsReplies() throws {
        let saved = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"trackDraftId":501,"pointCount":2380,"storedPointCount":214,"distanceM":1834,"durationS":1260,"stops":1}}"#.utf8), status: 200, as: WalkSaveResult.self)
        XCTAssertEqual(saved.trackDraftId, 501); XCTAssertEqual(saved.storedPointCount, 214)
        let consent = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"agreed":true,"docVersion":"2026-11-01","occurredAt":"2026-12-19T03:04:05Z","purgedDrafts":0}}"#.utf8), status: 200, as: WalkConsentState.self)
        XCTAssertTrue(consent.agreed)
        let list = try FeatureAPIClient.decode(Data(#"{"code":200,"data":[{"trackDraftId":501,"name":"周六外滩","distanceM":1834,"durationS":1260,"stops":1,"status":"DRAFT","createdAt":"2026-12-19T03:04:05Z"}]}"#.utf8), status: 200, as: [WalkDraftRow].self)
        XCTAssertEqual(list.first?.status, .draft)
        let prefill = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"trackDraftId":501,"coordSystem":"WGS84","title":"周六外滩","stops":[{"name":"和平饭店","lng":121.4905,"lat":31.24,"task":null}],"routeGeometry":[[121.4905,31.24],[121.4906,31.2401]]}}"#.utf8), status: 200, as: MiniTemplatePrefill.self)
        XCTAssertNil(prefill.stops.first?.task)
        XCTAssertEqual(prefill.routeGeometry?.count, 2)
        let fork = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"topicId":7105,"forkedFromTopicId":7002,"forkedFromRevisionId":3301,"rootTopicId":7002,"depth":1,"cityCode":"110100","bindingIntent":"NEW_CITY","pendingRebindSlotKeys":["n1","n2","n3","n4"]}}"#.utf8), status: 200, as: ForkResult.self)
        XCTAssertEqual(fork.bindingIntent, "NEW_CITY"); XCTAssertEqual(fork.pendingRebindSlotKeys?.count, 4)
        let credits = try FeatureAPIClient.decode(Data(#"""
        {"code":200,"data":{"topicId":7105,"allowForks":true,"chain":[
          {"topicId":7002,"revisionId":3301,"authorMemberId":12,"authorNickname":"小鹿","authorAvatar":"https://a","cityCode":"310100"},
          {"topicId":7105,"revisionId":null,"authorMemberId":34,"authorNickname":"阿森","authorAvatar":"https://b","cityCode":"110100"}],
         "runningCities":{"count":6,"cities":[{"cityCode":"310100","topicId":7002,"authorNickname":"小鹿"}]},"forkCount":9}}
        """#.utf8), status: 200, as: ForkCredits.self)
        XCTAssertEqual(credits.chain.map(\.authorNickname), ["小鹿", "阿森"])
        XCTAssertEqual(credits.runningCities.count, 6)
        let stats = try FeatureAPIClient.decode(Data(#"{"code":200,"data":{"memberId":12,"templates":4,"plays":312,"completions":201,"cities":6,"forks":9,"isNewCreator":false}}"#.utf8), status: 200, as: CreatorStats.self)
        XCTAssertEqual(stats.plays, 312)
        let rows = try FeatureAPIClient.decode(Data(#"{"code":200,"data":[{"topicId":7002,"title":"外滩","cityCode":"310100","coverUrl":"https://c","origin":"WALK","allowForks":true,"reviewState":"PUBLISHED","published":true,"forkedFromTopicId":null,"createdAt":"2026-12-19T03:04:05Z"}]}"#.utf8), status: 200, as: [CreatorTemplateRow].self)
        XCTAssertEqual(rows.first?.origin, .walk)
    }
}

final class WalkTrackSimplifierTests: XCTestCase {
    func testStraightLineCollapsesToItsEnds() {
        let line = (0...1000).map { WalkTrackPoint(lng: 121.49 + Double($0) * 0.00001, lat: 31.24) }
        let simplified = WalkTrackSimplifier.simplify(line)
        XCTAssertEqual(simplified, [line.first!, line.last!])
    }

    func testCornersStayAndNoiseUnderEightMetresGoes() {
        // An L-shaped walk with ±2 m jitter: the corner survives, the jitter does not.
        var points: [WalkTrackPoint] = []
        for i in 0...200 { points.append(.init(lng: 121.49 + Double(i) * 0.00001, lat: 31.24 + (i % 2 == 0 ? 0.00002 : -0.00002))) }
        for i in 1...200 { points.append(.init(lng: 121.492, lat: 31.24 + Double(i) * 0.00001)) }
        let simplified = WalkTrackSimplifier.simplify(points)
        XCTAssertLessThanOrEqual(simplified.count, 5)
        XCTAssertTrue(simplified.contains { abs($0.lng - 121.492) < 0.00002 && abs($0.lat - 31.24) < 0.00003 }, "corner kept")
        XCTAssertEqual(simplified.first, points.first); XCTAssertEqual(simplified.last, points.last)
    }

    func testCapAndBadFixes() {
        let zigzag = (0..<5000).map { WalkTrackPoint(lng: 121.4 + Double($0) * 0.0002, lat: 31.2 + ($0 % 2 == 0 ? 0.001 : 0)) }
        XCTAssertLessThanOrEqual(WalkTrackSimplifier.simplify(zigzag).count, WalkTrackSimplifier.maximumPoints)
        let bad = [WalkTrackPoint(lng: 0, lat: 0), .init(lng: .nan, lat: 31), .init(lng: 200, lat: 31), .init(lng: 121.49, lat: 31.24)]
        XCTAssertEqual(WalkTrackSimplifier.simplify(bad), [.init(lng: 121.49, lat: 31.24)])
    }

    func testRecorderDropsInaccurateAndStationaryFixes() {
        var recorder = WalkTrackRecorder()
        let start = Date(timeIntervalSince1970: 0)
        XCTAssertTrue(recorder.append(.init(lng: 121.49, lat: 31.24), accuracy: 10, at: start))
        XCTAssertFalse(recorder.append(.init(lng: 121.49001, lat: 31.24), accuracy: 10, at: start + 1), "~1 m step")
        XCTAssertFalse(recorder.append(.init(lng: 121.4910, lat: 31.24), accuracy: 80, at: start + 2), "worse than 50 m")
        XCTAssertTrue(recorder.append(.init(lng: 121.4910, lat: 31.24), accuracy: 5, at: start + 60))
        XCTAssertEqual(recorder.durationSeconds, 60)
        XCTAssertEqual(recorder.uploadPoints()?.count, 2)
        recorder.clear()
        XCTAssertNil(recorder.uploadPoints())
    }

    func testSaveBodySendsOnlyTheSimplifiedLine() throws {
        let raw = (0...3000).map { WalkTrackPoint(lng: 121.49 + Double($0) * 0.000005, lat: 31.24) }
        let body = try XCTUnwrap(WalkSaveBody.simplified(name: "周六外滩", track: raw, durationS: 1260,
                                                         stops: (0..<7).map { WalkStop(lng: 121.49, lat: 31.24 + Double($0) * 0.001) }))
        XCTAssertEqual(body.points.count, 2)
        XCTAssertEqual(body.points.first, [121.49, 31.24])
        XCTAssertEqual(body.stops.count, 5, "server takes 0–5 stops")
        XCTAssertNil(WalkSaveBody.simplified(name: "x", track: [raw[0]], durationS: 0, stops: []))
    }
}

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
        do { _ = try await MiniTemplateClient(api: off).walks(); XCTFail() } catch { XCTAssertEqual((error as? FeatureAPIError)?.kind, .featureOff) }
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
        _ = try? await MiniTemplateClient(api: api).forkCredits(topicId: 7105)
        XCTAssertEqual(box.requests.map(\.httpMethod), ["GET", "GET", "POST"])
        XCTAssertEqual(box.requests[0].url?.path, "/api/collectible/cities")
        XCTAssertEqual(URLComponents(url: box.requests[1].url!, resolvingAgainstBaseURL: false)?.queryItems, [URLQueryItem(name: "city", value: "上海")])
        XCTAssertEqual(box.requests[2].url?.path, "/api/creator/fork/credits")
        XCTAssertEqual(String(decoding: box.requests[2].httpBody ?? Data(), as: UTF8.self), #"{"topicId":7105}"#)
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
        XCTAssertTrue(flags.isOn(LaunchFeatureFlags.miniTemplateKey)); XCTAssertTrue(flags.isOn(LaunchFeatureFlags.collectiblesKey))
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
